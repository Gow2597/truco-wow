-- Ventana del póker: jugadas de mayor a menor, mesa, apuestas y registro.
local T = Truco
local PC = T.PokerCards
local W = T.Widgets
local UI = {}
T.PokerUI = UI

local FOLDER = "Poker\\"
local ROUNDING = 10 -- la barra se mueve de a 10 fichas

local BUTTONS = {
    { code = "F", label = "No voy" },
    { code = "C", label = "Paso" },
    { code = "R", label = "Subir" },
    { code = "A", label = "Todo" },
}

-- Panel izquierdo, de la más fuerte a la más débil: categoría, nombre y ejemplo.
local RANKING = {
    { 9, "Escalera real", { "14P", "13P", "12P", "11P", "10P" } },
    { 8, "Escalera de color", { "9C", "8C", "7C", "6C", "5C" } },
    { 7, "Póker (cuatro iguales)", { "8P", "8C", "8D", "8T" } },
    { 6, "Full (trío y pareja)", { "13P", "13C", "13T", "4D", "4C" } },
    { 5, "Color (mismo palo)", { "13D", "10D", "7D", "6D", "2D" } },
    { 4, "Escalera (seguidas)", { "8T", "7D", "6P", "5C", "4T" } },
    { 3, "Trío", { "7P", "7C", "7D" } },
    { 2, "Doble pareja", { "11P", "11D", "3C", "3T" } },
    { 1, "Pareja", { "10C", "10P" } },
    { 0, "Carta alta", { "14C" } },
}

local function createRanking(f)
    local p = W.SidePanel(f)
    W.Text(p, "GameFontNormal", 20, -18):SetText("Jugadas")
    W.Text(p, "GameFontDisableSmall", 20, -34):SetText("De la más fuerte a la más débil")
    local bars = {}
    for i, row in ipairs(RANKING) do
        local y = -50 - (i - 1) * 44
        local bar = p:CreateTexture(nil, "BORDER")
        bar:SetTexture(W.WHITE)
        bar:SetVertexColor(1, 0.82, 0, 0.3)
        bar:SetPoint("TOPLEFT", p, "TOPLEFT", 14, y + 1)
        bar:SetWidth(W.PANEL_WIDTH - 30)
        bar:SetHeight(43)
        bar:Hide()
        bars[row[1]] = bar
        W.Text(p, "GameFontHighlightSmall", 20, y - 1):SetText(row[2])
        for k, id in ipairs(row[3]) do
            local art = p:CreateTexture(nil, "ARTWORK")
            art:SetTexture(W.TEX .. FOLDER .. id)
            art:SetWidth(19)
            art:SetHeight(28)
            art:SetPoint("TOPLEFT", p, "TOPLEFT", 20 + (k - 1) * 22, y - 13)
        end
    end
    return bars
end

function UI:Build()
    if self.frame then return end
    local f = W.Window("TrucoPokerFrame", "pokerPos", "Póker")
    self.frame = f
    self.title = f.title
    self.bars = createRanking(f)

    local function card(x, y, w, h)
        local c = W.Card(f, w, h, FOLDER)
        c:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
        W.CardTooltip(c, PC.Name)
        return c
    end

    -- Rival
    self.oppCards = { card(24, -42, 50, 75), card(80, -42, 50, 75) }
    self.oppName = W.Text(f, "GameFontNormal", 146, -44)
    self.oppName:SetWidth(260)
    self.oppName:SetHeight(14)
    self.oppInfo = W.Text(f, "GameFontHighlight", 146, -62)
    self.oppInfo:SetWidth(260)

    -- Mesa
    W.Felt(f, -126, 138)
    self.board = {}
    for i = 1, 5 do self.board[i] = card(31 + (i - 1) * 75, -134, 66, 99) end
    self.potText = W.Text(f, "GameFontNormal", 31, -242)
    self.potText:SetWidth(366)

    self.status = W.Text(f, "GameFontHighlightLarge", 24, -272)
    self.status:SetWidth(386)
    self.sub = W.Text(f, "GameFontNormalSmall", 24, -294)
    self.sub:SetWidth(386)

    -- Tus cartas
    self.hand = { card(24, -332, 66, 99), card(98, -332, 66, 99) }
    self.myName = W.Text(f, "GameFontNormal", 184, -334)
    self.myInfo = W.Text(f, "GameFontHighlight", 184, -352)
    self.myInfo:SetWidth(226)
    self.handName = W.Text(f, "GameFontNormal", 184, -402)
    self.handName:SetWidth(226)

    -- Sin partida: con quién jugar. En partida: el consejo.
    self.idle = {
        W.Button(f, "TrucoPokerBotButton", 124, 24, 24, -450, "Contra la máquina",
            function() T.Comm.StartBot("poker") end),
        W.Button(f, "TrucoPokerRankedButton", 124, 24, 154, -450, "Clasificatoria",
            function() T.InviteTarget(nil, true, "poker") end),
        W.Button(f, "TrucoPokerBackButton", 124, 24, 284, -450, "Ir al Truco",
            function() T.ShowTable("truco") end),
    }
    self.idle[2]:SetScript("OnEnter", function(b)
        W.ShowTooltip(b, "Invita al jugador que tengas seleccionado\na una partida más corta, con registro aparte.")
    end)
    self.idle[2]:SetScript("OnLeave", W.HideTooltip)
    self.adviceButton = W.Button(f, "TrucoPokerAdviceButton", 150, 24, 24, -450, "¿Qué hago?",
        function() UI:ShowAdvice() end)
    self.adviceButton:Hide()

    -- Apuestas
    self.buttons = {}
    for i, def in ipairs(BUTTONS) do
        self.buttons[def.code] = W.Button(f, "TrucoPokerButton" .. def.code, 190, 22, 425, -40 - (i - 1) * 26, def.label,
            function() T.Comm.DoAction(def.code, def.code == "R" and UI.amount or nil) end)
    end
    local slider = CreateFrame("Slider", "TrucoPokerSlider", f, "OptionsSliderTemplate")
    slider:SetWidth(186)
    slider:SetHeight(16)
    slider:SetPoint("TOPLEFT", f, "TOPLEFT", 427, -152)
    slider:SetMinMaxValues(0, 1)
    slider:SetValueStep(1)
    slider:SetValue(0)
    for _, part in ipairs({ "Low", "High", "Text" }) do
        local fs = _G["TrucoPokerSlider" .. part]
        if fs then fs:SetText("") end
    end
    slider:SetScript("OnValueChanged", function(_, value)
        if not UI.settingSlider then UI:SetAmount(value, true) end
    end)
    self.slider = slider
    -- Atajos: la apuesta mínima o una parte del pozo.
    self.presets = {}
    for i, def in ipairs({ { "Mínimo", 0 }, { "1/2 pozo", 0.5 }, { "Pozo", 1 } }) do
        self.presets[i] = W.Button(f, "TrucoPokerPreset" .. i, 62, 20, 425 + (i - 1) * 64, -174, def[1], function()
            local v = UI.view
            if not v then return end
            local pot = v.pot + v.myBet + v.oppBet + v.toCall
            UI:SetAmount(def[2] == 0 and v.minTo or math.max(v.myBet, v.oppBet) + def[2] * pot)
        end)
    end

    self.log = W.Log(f, -204, 284)

    self:RestorePosition()
    self:ClearTable()
    self:Lock()
    self.status:SetText("Sin partida")
    self.sub:SetText("Usá /poker invitar <Nombre> o jugá contra la máquina.")
end

function UI:RestorePosition()
    W.RestorePosition(self.frame, "pokerPos")
end

function UI:Toggle()
    self:Build()
    if self.frame:IsShown() then self.frame:Hide() else self.frame:Show() end
end

function UI:AddLog(msg)
    self:Build()
    self.log:AddMessage(msg)
end

local function eachCard(self, fn)
    for _, list in ipairs({ self.oppCards, self.board, self.hand }) do
        for i, c in ipairs(list) do fn(c, i) end
    end
end

function UI:ClearTable()
    self.view = nil
    eachCard(self, function(c)
        W.SetCard(c, nil, "empty")
        c.glow:Hide()
        c:SetAlpha(1)
    end)
    for _, fs in ipairs({ self.oppName, self.oppInfo, self.myName, self.myInfo, self.handName, self.potText }) do
        fs:SetText("")
    end
    for _, bar in pairs(self.bars) do bar:Hide() end
end

function UI:StartSession(oppName, ranked)
    self:Build()
    self.log:Clear()
    self:ClearTable()
    self:Lock()
    for _, b in ipairs(self.idle) do b:Hide() end
    self.adviceButton:Show()
    self.status:SetText("Repartiendo...")
    self.sub:SetText("")
    self.title:SetText((ranked and "Póker clasificatorio contra " or "Póker contra ") .. oppName)
    self.frame:Show()
end

function UI:EndSession()
    if not self.frame then return end
    self:Lock()
    self.adviceButton:Hide()
    for _, b in ipairs(self.idle) do b:Show() end
    -- Si terminó por fichas, queda a la vista el resultado.
    if not self.view or self.view.phase ~= "gameOver" then
        self.status:SetText("Partida terminada")
        self.sub:SetText("")
    end
end

---------------------------------------------------------------------------
-- Monto de la apuesta
---------------------------------------------------------------------------
-- Redondea y deja el monto dentro de lo permitido.
function UI:SetAmount(value, fromSlider)
    local v = self.view
    if not v or not self:Can("R") then return end
    value = math.floor(value / ROUNDING + 0.5) * ROUNDING
    self.amount = math.max(v.minTo, math.min(v.maxTo, value))
    self.buttons.R:SetText((v.oppBet + v.myBet == 0 and "Apuesto " or "Subo a ") .. self.amount)
    if not fromSlider then
        self.settingSlider = true
        self.slider:SetValue(self.amount)
        self.settingSlider = false
    end
end

function UI:EnableAmount(on)
    self.slider:EnableMouse(on)
    self.slider:SetAlpha(on and 1 or 0.4)
    for _, b in ipairs(self.presets) do
        if on then b:Enable() else b:Disable() end
    end
end

function UI:Can(code)
    return string.find(self.allowed or "", code, 1, true) ~= nil
end

---------------------------------------------------------------------------
-- Consejos
---------------------------------------------------------------------------
function UI:ClearAdvice()
    self.advised = false
    for _, b in pairs(self.buttons) do b:UnlockHighlight() end
end

-- Sugiere una jugada, la resalta y prepara el monto. No juega por el usuario.
function UI:ShowAdvice()
    if not self.view or (self.allowed or "") == "" then
        T.Print("Esperá tu turno para pedir un consejo.")
        return
    end
    if self.advised then return end -- ya está a la vista el de esta jugada
    local code, amount, why = T.PokerBot.Advise(self.view)
    if not code then return end
    self.advised = true
    if amount then self:SetAmount(amount) end
    self.buttons[code]:LockHighlight()
    self:AddLog("|cff66ccffConsejo: " .. why .. "|r")
end

-- Deshabilita todo (sin partida o esperando respuesta del anfitrión).
function UI:Lock()
    if not self.frame then return end
    self.allowed = ""
    self:ClearAdvice()
    self.adviceButton:Disable()
    for _, b in pairs(self.buttons) do b:Disable() end
    self:EnableAmount(false)
end

---------------------------------------------------------------------------
-- Dibujo del estado
---------------------------------------------------------------------------
-- Compara con la vista anterior para saber qué acaba de pasar.
local function playSounds(old, v)
    if v.phase == "gameOver" then
        T.Sound(v.winner == "me" and "igQuestListComplete" or "igQuestLogAbandonQuest")
    elseif not old or old.round ~= v.round or #old.board ~= #v.board then
        T.Sound("igAbiliityPageTurn") -- así está escrito en el cliente
    elseif v.active and v.toCall > 0 then
        T.Sound("igPlayerInvite")
    end
end

local function chips(stack, bet)
    local s = "Fichas: " .. stack
    if stack == 0 then s = "Fichas: 0 (con todo)" end
    return s .. (bet > 0 and "\nApuesta de esta ronda: " .. bet or "")
end

local function statusText(v, opp)
    if v.phase == "gameOver" then
        return v.winner == "me" and "|cff00ff00¡GANASTE LA PARTIDA!|r" or "|cffff4040Perdiste la partida|r",
            "Para otra: /poker " .. (v.ranked and "clasificatoria" or "invitar") .. " <Nombre>"
    elseif v.result == "me" then
        return "|cff00ff00Ganaste " .. v.won .. "|r", "Repartiendo..."
    elseif v.result == "opp" then
        return "|cffff4040" .. opp .. " gana " .. v.won .. "|r", "Repartiendo..."
    elseif v.result == "tie" then
        return "|cffffff00Empate|r", "Se reparten el pozo. Repartiendo..."
    elseif not v.active then
        return "Turno de " .. opp, ""
    elseif v.toCall > 0 then
        return "|cff00ff00Tu turno|r", "Para seguir tenés que poner " .. v.toCall .. "."
    end
    return "|cff00ff00Tu turno|r", "Podés pasar gratis o apostar."
end

function UI:Render(v)
    self:Build()
    playSounds(self.view, v)
    self.view = v
    self.allowed = v.allowed or ""
    self:ClearAdvice()
    if self.allowed ~= "" then self.adviceButton:Enable() else self.adviceButton:Disable() end

    local opp = v.oppName or "Rival"
    self.oppName:SetText("|cffff8080" .. opp .. "|r" .. (v.dealer and "" or "  (reparte)"))
    self.myName:SetText("|cff00ff00Vos|r" .. (v.dealer and "  (reparte)" or ""))
    self.oppInfo:SetText(chips(v.oppStack, v.oppBet))
    self.myInfo:SetText(chips(v.myStack, v.myBet))
    if v.result == "" then
        self.potText:SetText("Pozo: " .. (v.pot + v.myBet + v.oppBet)
            .. "   |cffaaaaaaCiegas " .. v.big / 2 .. "/" .. v.big .. ", suben en " .. v.blindsIn
            .. (v.blindsIn == 1 and " mano|r" or " manos|r"))
    else
        self.potText:SetText("Pozo: " .. v.pot)
    end

    -- Cartas
    local showdown = #v.oppHand == 2
    for i = 1, 5 do W.SetCard(self.board[i], v.board[i], v.board[i] and "face" or "empty") end
    for i = 1, 2 do
        W.SetCard(self.hand[i], v.hand[i], "face")
        W.SetCard(self.oppCards[i], v.oppHand[i], showdown and "face" or "back")
    end

    local score = PC.Score(v.hand, v.board)
    self.handName:SetText("Tenés: " .. PC.Describe(score))
    if showdown then
        self.oppInfo:SetText(chips(v.oppStack, 0) .. "\n" .. PC.Describe(PC.Score(v.oppHand, v.board)))
    end
    local cat = PC.Category(score)
    for c, bar in pairs(self.bars) do
        if c == cat then bar:Show() else bar:Hide() end
    end

    -- Al mostrar las cartas se resaltan las 5 que ganaron.
    local best = {}
    if showdown then best = PC.BestFive(v.result == "opp" and v.oppHand or v.hand, v.board) end
    eachCard(self, function(c)
        local used = c.id and best[c.id]
        if used then c.glow:Show() else c.glow:Hide() end
        c:SetAlpha((showdown and not used) and 0.5 or 1)
    end)

    local status, sub = statusText(v, opp)
    if showdown and v.result ~= "tie"
        and PC.Describe(score) == PC.Describe(PC.Score(v.oppHand, v.board)) then
        sub = "Tienen la misma jugada: desempatan las otras cartas, de mayor a menor.\n" .. sub
    end
    self.status:SetText(status)
    self.sub:SetText(sub)

    -- Botones
    for code, b in pairs(self.buttons) do
        if self:Can(code) then b:Enable() else b:Disable() end
    end
    self.buttons.C:SetText(v.toCall == 0 and "Paso"
        or "Igualo " .. v.toCall .. (v.toCall == v.myStack and " (todo)" or ""))
    self.buttons.A:SetText(self:Can("A") and "Todo (" .. v.maxTo .. ")" or "Todo")
    self.buttons.R:SetText("Subir")
    self:EnableAmount(self:Can("R"))
    if self:Can("R") then
        self.settingSlider = true
        self.slider:SetMinMaxValues(v.minTo, v.maxTo)
        self.settingSlider = false
        self:SetAmount(v.minTo)
    end
end
