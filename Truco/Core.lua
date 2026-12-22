-- Núcleo: namespace, mensajes, timers, comandos y datos guardados.
Truco = Truco or {}
local T = Truco

T.VERSION = "1.2"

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
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, name)
    if name ~= "Truco" then return end
    TrucoDB = TrucoDB or {}
    TrucoDB.wins = TrucoDB.wins or 0
    TrucoDB.losses = TrucoDB.losses or 0
    TrucoDB.botWins = TrucoDB.botWins or 0
    TrucoDB.botLosses = TrucoDB.botLosses or 0
    if TrucoDB.sound == nil then TrucoDB.sound = true end
    if T.UI and T.UI.RestorePosition then T.UI:RestorePosition() end
    self:UnregisterEvent("ADDON_LOADED")
    T.Print("cargado. Escribí |cffffff00/truco ayuda|r para ver los comandos.")
end)

---------------------------------------------------------------------------
-- Comandos
---------------------------------------------------------------------------
local function help()
    T.Print("Comandos:")
    T.Print("  /truco invitar <Nombre>  - invita a un jugador (o a tu objetivo)")
    T.Print("  /truco <Nombre>          - lo mismo, más corto")
    T.Print("  /truco bot               - juega contra la máquina")
    T.Print("  /truco consejo           - te sugiere qué hacer (contra la máquina)")
    T.Print("  /truco mostrar           - muestra u oculta la mesa")
    T.Print("  /truco abandonar         - abandona la partida actual")
    T.Print("  /truco stats             - tus partidas ganadas y perdidas")
    T.Print("  /truco sonido            - activa o desactiva los sonidos")
end

local function inviteTarget(name)
    if not name or name == "" then
        if UnitExists("target") and UnitIsPlayer("target") then
            name = UnitName("target")
        else
            T.Print("Indicá un nombre: /truco invitar <Nombre>")
            return
        end
    end
    T.Comm.Invite(name)
end

SLASH_TRUCO1 = "/truco"
SlashCmdList["TRUCO"] = function(msg)
    local word, rest = string.match(msg or "", "^%s*(%S*)%s*(.-)%s*$")
    local cmd = string.lower(word or "")
    if cmd == "" then
        T.UI:Toggle()
        if not T.Comm.session then help() end
    elseif cmd == "mostrar" or cmd == "show" then
        T.UI:Toggle()
    elseif cmd == "invitar" or cmd == "inv" or cmd == "invite" then
        inviteTarget(rest)
    elseif cmd == "abandonar" or cmd == "salir" or cmd == "quit" then
        T.Comm.Leave()
    elseif cmd == "stats" then
        T.Print(string.format("Ganadas: %d  |  Perdidas: %d", TrucoDB.wins, TrucoDB.losses))
        T.Print(string.format("Contra la máquina: %d ganadas  |  %d perdidas", TrucoDB.botWins, TrucoDB.botLosses))
    elseif cmd == "bot" then
        T.Comm.StartBot()
    elseif cmd == "consejo" then
        T.UI:ShowAdvice()
    elseif cmd == "sonido" then
        TrucoDB.sound = not TrucoDB.sound
        T.Print("Sonidos " .. (TrucoDB.sound and "activados." or "desactivados."))
    elseif cmd == "ayuda" or cmd == "help" then
        help()
    else
        inviteTarget(word)
    end
end
