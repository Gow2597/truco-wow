-- Núcleo: namespace, mensajes, timers, comandos y datos guardados.
Truco = Truco or {}
local T = Truco

T.VERSION = "1.4"

function T.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00[Truco]|r " .. tostring(msg))
end

function T.Sound(name)
    if TrucoDB and TrucoDB.sound then PlaySound(name) end
end

---------------------------------------------------------------------------
-- Timers (3.3.5a no tiene C_Timer)
---------------------------------------------------------------------------
local timers = {}
local timerFrame = CreateFrame("Frame")
timerFrame:SetScript("OnUpdate", function()
    local now = GetTime()
    for i = #timers, 1, -1 do
        local t = timers[i]
        if t and now >= t.at then
            table.remove(timers, i)
            t.fn()
        end
    end
end)

function T.After(seconds, fn)
    local t = { at = GetTime() + seconds, fn = fn }
    timers[#timers + 1] = t
    return t
end

function T.Cancel(t)
    if not t then return end
    for i = #timers, 1, -1 do
        if timers[i] == t then table.remove(timers, i) end
    end
end

---------------------------------------------------------------------------
-- Datos guardados
---------------------------------------------------------------------------
-- Contador de partidas. mode: "" (amistosa), "ranked" o "bot".
-- Ejemplos: wins, rankedLosses, pokerWins, pokerBotLosses.
local function statKey(kind, mode, won)
    local key = (kind == "poker" and "poker" or "") .. "|" .. mode .. "|" .. (won and "wins" or "losses")
    key = string.gsub(key, "^|+", "")
    key = string.gsub(key, "|+(%a)", string.upper)
    return key
end

function T.Stat(kind, mode, won)
    return TrucoDB[statKey(kind, mode, won)] or 0
end

function T.AddStat(kind, mode, won)
    TrucoDB[statKey(kind, mode, won)] = T.Stat(kind, mode, won) + 1
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, name)
    if name ~= "Truco" then return end
    TrucoDB = TrucoDB or {}
    if TrucoDB.rankedOpen then
        -- Quedó una clasificatoria sin terminar (/reload o salida del juego).
        local kind = TrucoDB.rankedOpenKind or "truco"
        T.AddStat(kind, "ranked", false)
        T.Print("Saliste en medio de la clasificatoria " .. (kind == "poker" and "de póker " or "") .. "contra " .. TrucoDB.rankedOpen .. ": cuenta como perdida.")
        TrucoDB.rankedOpen, TrucoDB.rankedOpenKind = nil, nil
    end
    if TrucoDB.sound == nil then TrucoDB.sound = true end
    T.UI:RestorePosition()
    T.PokerUI:RestorePosition()
    self:UnregisterEvent("ADDON_LOADED")
    T.Print("cargado. Escribí |cffffff00/truco ayuda|r para ver los comandos, o |cffffff00/poker|r para jugar al póker.")
end)

---------------------------------------------------------------------------
-- Comandos: los mismos para los dos juegos (/truco y /poker)
---------------------------------------------------------------------------
local SLASH = { truco = "/truco", poker = "/poker" }

local function help(kind)
    local c = SLASH[kind]
    T.Print(kind == "poker" and "Comandos del póker (también /truco poker ...):" or "Comandos:")
    T.Print("  " .. c .. " invitar <Nombre>  - invita a un jugador (o a tu objetivo)")
    T.Print("  " .. c .. " <Nombre>          - lo mismo, más corto")
    T.Print("  " .. c .. " clasificatoria <Nombre> - partida "
        .. (kind == "poker" and "más corta" or "a 15 puntos") .. " con registro aparte")
    T.Print("  " .. c .. " bot               - juega contra la máquina")
    T.Print("  " .. c .. " consejo           - te sugiere qué hacer en tu turno")
    T.Print("  " .. c .. " mostrar           - muestra u oculta la mesa")
    T.Print("  " .. c .. " abandonar         - abandona la partida actual")
    T.Print("  " .. c .. " stats             - tus partidas ganadas y perdidas")
    T.Print("  " .. c .. " sonido            - activa o desactiva los sonidos")
    if kind == "truco" then T.Print("  /poker                   - abre la mesa de póker") end
end

local function stats(kind)
    for _, row in ipairs({ { "", "Amistosas" }, { "ranked", "Clasificatorias" }, { "bot", "Contra la máquina" } }) do
        T.Print(string.format("%s%s: %d ganadas  |  %d perdidas", kind == "poker" and "Póker - " or "",
            row[2], T.Stat(kind, row[1], true), T.Stat(kind, row[1], false)))
    end
end

-- Abre la mesa de un juego y cierra la del otro.
function T.ShowTable(kind)
    local ui, other = T.UI, T.PokerUI
    if kind == "poker" then ui, other = other, ui end
    if other.frame then other.frame:Hide() end
    ui:Build()
    ui.frame:Show()
end

-- Sin nombre, invita al jugador que está en objetivo.
function T.InviteTarget(name, ranked, kind)
    if not name or name == "" then
        if UnitExists("target") and UnitIsPlayer("target") then
            name = UnitName("target")
        else
            T.Print("Seleccioná a un jugador o indicá un nombre: " .. SLASH[kind or "truco"] .. " "
                .. (ranked and "clasificatoria" or "invitar") .. " <Nombre>")
            return
        end
    end
    T.Comm.Invite(name, ranked, kind)
end

local function run(kind, msg)
    local word, rest = string.match(msg or "", "^%s*(%S*)%s*(.-)%s*$")
    local cmd = string.lower(word or "")
    if kind == "truco" and (cmd == "poker" or cmd == "póker") then
        run("poker", rest)
    elseif cmd == "" then
        T.Comm.UI(kind):Toggle()
        if not T.Comm.session then help(kind) end
    elseif cmd == "mostrar" or cmd == "show" then
        T.Comm.UI(kind):Toggle()
    elseif cmd == "invitar" or cmd == "inv" or cmd == "invite" then
        T.InviteTarget(rest, false, kind)
    elseif cmd == "clasificatoria" or cmd == "ranked" then
        T.InviteTarget(rest, true, kind)
    elseif cmd == "abandonar" or cmd == "salir" or cmd == "quit" then
        T.Comm.Leave()
    elseif cmd == "stats" then
        stats(kind)
    elseif cmd == "bot" then
        T.Comm.StartBot(kind)
    elseif cmd == "consejo" then
        T.Comm.UI():ShowAdvice() -- siempre el de la partida en curso
    elseif cmd == "sonido" then
        TrucoDB.sound = not TrucoDB.sound
        T.Print("Sonidos " .. (TrucoDB.sound and "activados." or "desactivados."))
    elseif cmd == "ayuda" or cmd == "help" then
        help(kind)
    else
        T.InviteTarget(word, false, kind)
    end
end

SLASH_TRUCO1 = "/truco"
SlashCmdList["TRUCO"] = function(msg) run("truco", msg) end
SLASH_TRUCOPOKER1 = "/poker"
SlashCmdList["TRUCOPOKER"] = function(msg) run("poker", msg) end
