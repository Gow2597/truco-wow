-- Ventana de juego: valor de las cartas, marcador, cartas, mesa, botones de cantos y registro.
local T = Truco
local Cards = T.Cards
local W = T.Widgets
local UI = {}
T.UI = UI

local WHITE, TEX = W.WHITE, W.TEX
local createCard, setCard, text = W.Card, W.SetCard, W.Text

local BUTTONS = {
    { code = "T", label = "Truco" },
    { code = "E", label = "Envido" },
    { code = "R", label = "Real Envido" },
    { code = "F", label = "Falta Envido" },
    { code = "Q", label = "Quiero" },
    { code = "N", label = "No quiero" },
    { code = "M", label = "Irse al mazo" },
}

---------------------------------------------------------------------------
-- Fósforos: grupos de 5, tres de malas y tres de buenas
---------------------------------------------------------------------------
local function createMatches(parent, x, y)
    local row = {}
    for i = 1, 6 do
        local t = parent:CreateTexture(nil, "ARTWORK")
        t:SetWidth(24)
        t:SetHeight(24)
        t:SetPoint("TOPLEFT", parent, "TOPLEFT", x + (i - 1) * 27 + (i > 3 and 14 or 0), y)
        t:Hide()
        row[i] = t
    end
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetTexture(WHITE)
    line:SetVertexColor(1, 0.82, 0, 0.6)
    line:SetWidth(2)
    line:SetHeight(24)
    line:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 3 * 27 + 4, y)
    row.line = line
    return row
end

local function setMatches(row, points)
    for i = 1, 6 do
        local n = math.min(5, points - (i - 1) * 5)
        if n > 0 then
            row[i]:SetTexture(TEX .. "Fosforos" .. n)
            row[i]:Show()
        else
            row[i]:Hide()
        end
    end
end

---------------------------------------------------------------------------
-- Panel izquierdo: las cartas de la más fuerte a la más débil
---------------------------------------------------------------------------
-- Cartas agrupadas por valor: { rank, id (una de ellas), name }.
local function cardTiers()
    local byRank, tiers = {}, {}
    for _, id in ipairs(Cards.NewDeck()) do
        local r = Cards.Rank(id)
        byRank[r] = byRank[r] or {}
        table.insert(byRank[r], id)
    end
    for r, ids in pairs(byRank) do
        local n = Cards.Parse(ids[1])
        local name
        if #ids == #Cards.SUITS then
            name = "Los " .. n
        else
            local suits = {}
            for i, id in ipairs(ids) do
                local _, s = Cards.Parse(id)
                suits[i] = Cards.SUIT_NAMES[s]
            end
            name = n .. " de " .. table.concat(suits, " y ")
        end
        tiers[#tiers + 1] = { rank = r, id = ids[1], name = name }
    end
    table.sort(tiers, function(a, b) return a.rank > b.rank end)
    return tiers
end

local function createValues(f)
    local p = W.SidePanel(f)
    text(p, "GameFontNormal", 20, -18):SetText("Valor de las cartas")
    text(p, "GameFontDisableSmall", 20, -34):SetText("Gana la de valor más alto")
    for i, tier in ipairs(cardTiers()) do
        local y = -50 - (i - 1) * 27
        text(p, "GameFontNormal", 20, y - 6):SetText(tier.rank)
        local art = p:CreateTexture(nil, "ARTWORK")
        art:SetTexture(TEX .. tier.id)
        art:SetWidth(17)
        art:SetHeight(25)
        art:SetPoint("TOPLEFT", p, "TOPLEFT", 44, y)
        text(p, "GameFontHighlightSmall", 68, y - 7):SetText(tier.name)
    end
    local envido = text(p, "GameFontHighlightSmall", 20, -432)
    envido:SetWidth(W.PANEL_WIDTH - 40)
    envido:SetText("|cffffcc00Envido:|r cada carta vale su número; 10, 11 y 12 valen 0. Dos del mismo palo se suman, más 20.")
end

---------------------------------------------------------------------------
-- Construcción de la ventana
---------------------------------------------------------------------------
function UI:Build()
    if self.frame then return end
    local f = W.Window("TrucoFrame", "pos", "Truco")
    self.frame = f
    self.title = f.title
    createValues(f)

    -- Marcador: nombre, fósforos y número
    self.names, self.matches, self.points = {}, {}, {}
    for i = 1, 2 do
        local y = -42 - (i - 1) * 28
        self.names[i] = text(f, "GameFontNormal", 24, y - 6)
        self.names[i]:SetWidth(105)
        self.names[i]:SetHeight(14)
        self.matches[i] = createMatches(f, 135, y)
        self.points[i] = text(f, "GameFontHighlight", 325, y - 6)
    end

    -- Mano del rival (boca abajo) y estado
    text(f, "GameFontNormalSmall", 24, -104):SetText("Rival")
    self.oppCards = {}
    for i = 1, 3 do
        local c = createCard(f, 46, 66)
        c:SetPoint("TOPLEFT", f, "TOPLEFT", 24 + (i - 1) * 52, -118)
        c:EnableMouse(false)
        self.oppCards[i] = c
    end
    self.status = text(f, "GameFontHighlightLarge", 190, -120)
    self.status:SetWidth(220)
    self.sub = text(f, "GameFontNormalSmall", 190, -154)
    self.sub:SetWidth(220)

    -- Mesa (paño verde)
    W.Felt(f, -192, 180)
    self.oppPlayed, self.myPlayed, self.bazaLabels = {}, {}, {}
    for i = 1, 3 do
        local x = 40 + (i - 1) * 125
        local o = createCard(f, 50, 75)
        o:SetPoint("TOPLEFT", f, "TOPLEFT", x, -200)
        W.CardTooltip(o, Cards.Name)
        self.oppPlayed[i] = o
        local m = createCard(f, 50, 75)
        m:SetPoint("TOPLEFT", f, "TOPLEFT", x, -288)
        W.CardTooltip(m, Cards.Name)
        self.myPlayed[i] = m
        local lbl = text(f, "GameFontNormalSmall", x + 56, -274)
        self.bazaLabels[i] = lbl
    end

    -- Tu mano
    text(f, "GameFontNormalSmall", 24, -374):SetText("Tus cartas")
    self.hand = {}
    for i = 1, 3 do
        local c = createCard(f, 66, 99)
        c:SetPoint("TOPLEFT", f, "TOPLEFT", 24 + (i - 1) * 76, -389)
        c:SetScript("OnClick", function() UI:OnCardClick(i) end)
        W.CardTooltip(c, Cards.Name)
        self.hand[i] = c
    end
    self.handHint = text(f, "GameFontDisableSmall", 262, -400)
    self.handHint:SetWidth(150)

    -- Late el resplandor de las cartas mientras se puede jugar.
    f:SetScript("OnUpdate", function()
        local a = 0.55 + 0.35 * math.sin(GetTime() * 4)
        for i = 1, 3 do self.hand[i].glow:SetAlpha(a) end
    end)

    self.botButton = W.Button(f, "TrucoBotButton", 150, 24, 260, -415, "Contra la máquina",
        function() T.Comm.StartBot() end)
    self.rankedButton = W.Button(f, "TrucoRankedButton", 150, 24, 260, -441, "Clasificatoria",
        function() T.InviteTarget(nil, true) end)
    self.rankedButton:SetScript("OnEnter", function(b)
        W.ShowTooltip(b, "Invita al jugador que tengas seleccionado\na una partida a " .. T.RANKED_POINTS .. " puntos.")
    end)
    self.rankedButton:SetScript("OnLeave", W.HideTooltip)
    self.pokerButton = W.Button(f, "TrucoPokerButton", 150, 24, 260, -467, "Ir al póker",
        function() T.ShowTable("poker") end)

    self.adviceButton = W.Button(f, "TrucoAdviceButton", 150, 24, 260, -440, "¿Qué hago?",
        function() UI:ShowAdvice() end)
    self.adviceButton:Hide()

    -- Botones de cantos
    self.buttons = {}
    for i, def in ipairs(BUTTONS) do
        local b = W.Button(f, "TrucoButton" .. def.code, 190, 22, 425, -40 - (i - 1) * 26, def.label,
            function() T.Comm.DoAction(def.code) end)
        self.buttons[def.code] = b
    end

    -- Registro
    self.log = W.Log(f, -228, 260)

    self:RestorePosition()
    self:ClearTable()
    self:Lock()
    self.status:SetText("Sin partida")
    self.sub:SetText("Usá /truco invitar <Nombre>\no jugá contra la máquina.")
end

function UI:ClearTable()
    self.view = nil
    self.handHint:SetText("")
    for i = 1, 2 do
        self.names[i]:SetText("")
        self.points[i]:SetText("")
        setMatches(self.matches[i], 0)
        self.matches[i].line:Hide()
    end
    for i = 1, 3 do
        setCard(self.oppCards[i], nil, "empty")
        setCard(self.oppPlayed[i], nil, "empty")
        setCard(self.myPlayed[i], nil, "empty")
        setCard(self.hand[i], nil, "empty")
        self.hand[i]:SetAlpha(1)
        self.bazaLabels[i]:SetText("")
    end
end

function UI:RestorePosition()
    W.RestorePosition(self.frame, "pos")
end

function UI:Toggle()
    self:Build()
    if self.frame:IsShown() then self.frame:Hide() else self.frame:Show() end
end

function UI:AddLog(msg)
    self:Build()
    self.log:AddMessage(msg)
end

function UI:StartSession(oppName, ranked)
    self:Build()
    self.log:Clear()
    self:ClearTable()
    self:Lock()
    self.botButton:Hide()
    self.rankedButton:Hide()
    self.pokerButton:Hide()
    self.adviceButton:Show()
    self.status:SetText("Repartiendo...")
    self.sub:SetText("")
    self.title:SetText((ranked and "Clasificatoria contra " or "Truco contra ") .. oppName)
    self.frame:Show()
end

function UI:ClearAdvice()
    self.advised = false
    for _, b in pairs(self.buttons) do b:UnlockHighlight() end
end

-- Sugiere una jugada y la resalta. No juega por el usuario.
function UI:ShowAdvice()
    if not T.Comm.session then
        T.Print("Los consejos funcionan durante una partida. Para practicar: /truco bot.")
        return
    end
    if not self.view or (self.allowed or "") == "" then
        T.Print("Esperá tu turno para pedir un consejo.")
        return
    end
    if self.advised then return end -- ya está a la vista el de esta jugada
    local code, slot, why = T.Bot.Advise(self.view)
    if not code then return end
    self.advised = true
    for i = 1, 3 do
        if i == slot then self.hand[i].glow:Show() else self.hand[i].glow:Hide() end
    end
    if self.buttons[code] then self.buttons[code]:LockHighlight() end
    self:AddLog("|cff66ccffConsejo: " .. why .. "|r")
end

-- Deshabilita todo (sin partida o esperando respuesta del anfitrión).
function UI:Lock()
    if not self.frame then return end
    self.allowed = ""
    self:ClearAdvice()
    self.adviceButton:Disable()
    for _, b in pairs(self.buttons) do b:Disable() end
    for i = 1, 3 do
        self.hand[i]:EnableMouse(false)
        self.hand[i].glow:Hide()
    end
    self.handHint:SetText("")
end

function UI:EndSession()
    if not self.frame then return end
    self:Lock()
    self.adviceButton:Hide()
    self.botButton:Show()
    self.rankedButton:Show()
    self.pokerButton:Show()
    -- Si terminó por puntos, queda a la vista el resultado.
    if not self.view or self.view.phase ~= "gameOver" then
        self.status:SetText("Partida terminada")
        self.sub:SetText("")
    end
end

-- Compara con la vista anterior para saber qué acaba de pasar.
local function playSounds(old, v)
    if v.phase == "gameOver" then
        T.Sound(v.winner == "me" and "igQuestListComplete" or "igQuestLogAbandonQuest")
    elseif v.pending ~= "" and v.pending ~= (old and old.pending or "") then
        T.Sound("igPlayerInvite")
    elseif not old or old.round ~= v.round
        or #old.myPlayed + #old.oppPlayed ~= #v.myPlayed + #v.oppPlayed then
        T.Sound("igAbiliityPageTurn") -- así está escrito en el cliente
    end
end

-- Las malas y las buenas solo existen en las partidas a 30.
local function fmtScore(n, target)
    if target ~= T.WIN_POINTS then return n .. " de " .. target end
    if n >= target then return tostring(n) end
    if n < T.HALF_POINTS then return n .. " malas" end
    return (n - T.HALF_POINTS) .. " buenas"
end

function UI:OnCardClick(i)
    local v = self.view
    if not v or not string.find(self.allowed or "", "P", 1, true) then return end
    if v.hand[i] == "" then return end
    T.Comm.DoAction("P", i)
end

function UI:Render(v)
    self:Build()
    playSounds(self.view, v)
    self.view = v
    self.allowed = v.allowed or ""
    self:ClearAdvice()
    if self.allowed ~= "" then self.adviceButton:Enable() else self.adviceButton:Disable() end

    self.names[1]:SetText("|cff00ff00Vos|r")
    self.names[2]:SetText("|cffff8080" .. (v.oppName or "Rival") .. "|r")
    for i, n in ipairs({ v.myScore, v.oppScore }) do
        setMatches(self.matches[i], n)
        self.points[i]:SetText(fmtScore(n, v.target))
        if v.target > T.HALF_POINTS then self.matches[i].line:Show() else self.matches[i].line:Hide() end
    end

    for i = 1, 3 do
        setCard(self.oppCards[i], nil, i <= v.oppLeft and "back" or "empty")
        local op, mp = v.oppPlayed[i], v.myPlayed[i]
        setCard(self.oppPlayed[i], op, op and "face" or "empty")
        setCard(self.myPlayed[i], mp, mp and "face" or "empty")
        local r = string.sub(v.results or "", i, i)
        local lbl = self.bazaLabels[i]
        if r == "W" then lbl:SetText("|cff00ff00Ganada|r")
        elseif r == "L" then lbl:SetText("|cffff4040Perdida|r")
        elseif r == "P" then lbl:SetText("|cffffff00Parda|r")
        else lbl:SetText("") end
    end

    local canPlay = string.find(self.allowed, "P", 1, true) ~= nil
    for i = 1, 3 do
        local id = v.hand[i]
        local c = self.hand[i]
        if id and id ~= "" then
            setCard(c, id, "face")
            c:SetAlpha(canPlay and 1 or 0.75)
        else
            setCard(c, nil, "empty")
            c:SetAlpha(1)
        end
        if canPlay and id and id ~= "" then c.glow:Show() else c.glow:Hide() end
        c:EnableMouse(true)
    end
    self.handHint:SetText(canPlay and "Hacé clic en una carta para jugarla" or "")

    -- Estado
    local opp = v.oppName or "El rival"
    local status, sub
    if v.phase == "gameOver" then
        status = (v.winner == "me") and "|cff00ff00¡GANASTE!|r" or "|cffff4040Perdiste|r"
        sub = "Para otra: /truco " .. (v.ranked and "clasificatoria" or "invitar") .. " <Nombre>"
    elseif v.phase == "roundEnd" then
        status = "Fin de la mano"
        sub = "Repartiendo..."
    elseif v.pending ~= "" then
        if v.pendingMine then
            status = "Cantaste " .. v.pending
            sub = "Esperando la respuesta de " .. opp .. "..."
        else
            status = "|cffffff00" .. opp .. " canta: " .. v.pending .. "|r"
            sub = "¿Querés?"
        end
    elseif v.active then
        status = "|cff00ff00Tu turno|r"
        sub = ""
    else
        status = "Turno de " .. opp
        sub = ""
    end
    local extra = {}
    if v.phase ~= "gameOver" then
        extra[#extra + 1] = v.mano and "Sos mano." or (opp .. " es mano.")
        if v.trucoLevel > 1 then
            extra[#extra + 1] = "En juego: " .. (T.TRUCO_NAMES[v.trucoLevel] or "") .. " (" .. v.trucoLevel .. ")"
        end
    end
    if sub ~= "" then table.insert(extra, 1, sub) end
    self.status:SetText(status)
    self.sub:SetText(table.concat(extra, "\n"))

    -- Botones
    self.buttons.T:SetText(v.nextTruco ~= "" and v.nextTruco or "Truco")
    for code, b in pairs(self.buttons) do
        if string.find(self.allowed, code, 1, true) then b:Enable() else b:Disable() end
    end
end
