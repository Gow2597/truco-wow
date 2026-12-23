-- Motor de reglas del Truco argentino (1 vs 1, a 30 o 15 puntos, sin Flor).
-- Lógica pura: no usa la API de WoW. Solo lo ejecuta el anfitrión.
--
-- Códigos de acción:
--   P = jugar carta (arg = índice 1..3)   T = Truco / Retruco / Vale Cuatro
--   E = Envido   R = Real Envido   F = Falta Envido
--   Q = Quiero   N = No quiero     M = Irse al mazo
Truco = Truco or {}
local T = Truco
local Cards = T.Cards

T.WIN_POINTS = 30
T.RANKED_POINTS = 15 -- las clasificatorias son más cortas
T.HALF_POINTS = 15
T.TRUCO_NAMES = { [2] = "Truco", [3] = "Retruco", [4] = "Vale Cuatro" }
T.ENV_NAMES = { ENV = "Envido", REAL = "Real Envido", FALTA = "Falta Envido" }

local TRUCO_NAMES, ENV_NAMES = T.TRUCO_NAMES, T.ENV_NAMES
local ENV_CODES = { E = "ENV", R = "REAL", F = "FALTA" }

local Game = {}
Game.__index = Game
T.Game = Game

local function other(p) return 3 - p end

local function copy(t)
    local c = {}
    for i, v in ipairs(t) do c[i] = v end
    return c
end

-- Devuelve el ganador de la mano según las bazas (1, 2) o nil si sigue.
-- r[i] = 0 (parda), 1 o 2.
local function roundWinner(r, mano)
    local w = { 0, 0 }
    for _, v in ipairs(r) do
        if v > 0 then w[v] = w[v] + 1 end
    end
    if w[1] >= 2 then return 1 end
    if w[2] >= 2 then return 2 end
    local n = #r
    if n >= 2 then
        if r[1] == 0 and r[2] ~= 0 then return r[2] end
        if r[1] ~= 0 and r[2] == 0 then return r[1] end
    end
    if n == 3 then
        if r[3] ~= 0 then return r[3] end
        if r[1] ~= 0 then return r[1] end
        return mano
    end
    return nil
end
Game.RoundWinner = roundWinner

-- target: puntos para ganar la partida (30 si no se indica).
function Game.New(name1, name2, logFn, target)
    local g = setmetatable({}, Game)
    g.names = { name1, name2 }
    g.score = { 0, 0 }
    g.target = target or T.WIN_POINTS
    g.log = logFn or function() end
    g.mano = math.random(2)
    g.round = 0
    g.phase = "init"
    return g
end

function Game:Log(fmt, ...)
    self.log(string.format(fmt, ...))
end

function Game:NewRound()
    if self.phase == "gameOver" then return end
    self.round = self.round + 1
    if self.round > 1 then self.mano = other(self.mano) end
    local deck = Cards.Shuffle(Cards.NewDeck())
    self.hands = { { deck[1], deck[3], deck[5] }, { deck[2], deck[4], deck[6] } }
    self.used = { { false, false, false }, { false, false, false } }
    self.played = { {}, {} }
    self.results = {}
    self.turn = self.mano
    self.trucoLevel = 1      -- puntos en juego por la mano
    self.trucoOwner = nil    -- quién puede subir la apuesta (nil = cualquiera)
    self.pending = nil       -- canto esperando respuesta
    self.suspended = nil     -- truco en espera mientras se resuelve el envido
    self.envidoDone = false
    self.roundWinner = nil
    self.phase = "play"
    self:Log("--- Mano %d (es mano %s) ---", self.round, self.names[self.mano])
end

function Game:AddPoints(p, n)
    if self.phase == "gameOver" or n <= 0 then return end
    self.score[p] = math.min(self.target, self.score[p] + n)
    if self.score[p] >= self.target then
        self.phase = "gameOver"
        self.winner = p
        self:Log("¡%s gana la partida %d a %d!", self.names[p], self.score[p], self.score[other(p)])
    end
end

function Game:EndRound(w)
    if self.phase == "gameOver" then return end
    self.roundWinner = w
    self.pending = nil
    self.suspended = nil
    self:Log("%s gana la mano (+%d)", self.names[w], self.trucoLevel)
    self:AddPoints(w, self.trucoLevel)
    if self.phase ~= "gameOver" then self.phase = "roundEnd" end
end

-- Quién tiene que actuar ahora.
function Game:ActivePlayer()
    if self.phase ~= "play" then return nil end
    if self.pending then return other(self.pending.by) end
    return self.turn
end

function Game:CanEnvido(p)
    if self.envidoDone or #self.results > 0 or #self.played[p] > 0 or self.trucoLevel > 1 then
        return false
    end
    local pd = self.pending
    if not pd then return self.turn == p end
    -- "El envido está primero": se puede responder a un Truco con Envido.
    return pd.kind == "truco" and pd.level == 2 and pd.by ~= p
end

local function envidoOptions(chain)
    local nEnv, hasReal, hasFalta = 0, false, false
    for _, c in ipairs(chain) do
        if c == "ENV" then nEnv = nEnv + 1
        elseif c == "REAL" then hasReal = true
        elseif c == "FALTA" then hasFalta = true end
    end
    local o = {}
    if hasFalta then return o end
    o.FALTA = true
    if not hasReal then
        o.REAL = true
        if nEnv < 2 then o.ENV = true end
    end
    return o
end

function Game:Allowed(p)
    local a = {}
    if self.phase ~= "play" then return a end
    local pd = self.pending
    if pd then
        if pd.by == p then return a end
        a.Q, a.N, a.M = true, true, true
        if pd.kind == "truco" then
            if pd.level < 4 then a.T = true end
            if self:CanEnvido(p) then a.E, a.R, a.F = true, true, true end
        else
            local o = envidoOptions(pd.chain)
            a.E, a.R, a.F = o.ENV, o.REAL, o.FALTA
        end
        return a
    end
    if self.turn ~= p then return a end
    a.P, a.M = true, true
    if self.trucoLevel < 4 and (self.trucoOwner == nil or self.trucoOwner == p) then a.T = true end
    if self:CanEnvido(p) then a.E, a.R, a.F = true, true, true end
    return a
end

function Game:AllowedString(p)
    local s = ""
    local a = self:Allowed(p)
    for _, c in ipairs({ "P", "T", "E", "R", "F", "Q", "N", "M" }) do
        if a[c] then s = s .. c end
    end
    return s
end

function Game:Act(p, code, arg)
    if not self:Allowed(p)[code] then return false, "Esa acción no está permitida ahora." end
    if code == "P" then return self:DoPlay(p, tonumber(arg))
    elseif code == "T" then return self:DoTruco(p)
    elseif ENV_CODES[code] then return self:DoEnvido(p, ENV_CODES[code])
    elseif code == "Q" then return self:DoQuiero(p)
    elseif code == "N" then return self:DoNoQuiero(p)
    elseif code == "M" then return self:DoMazo(p)
    end
    return false, "Acción desconocida."
end

function Game:DoPlay(p, idx)
    if not idx or idx < 1 or idx > 3 or self.used[p][idx] then
        return false, "Carta inválida."
    end
    self.used[p][idx] = true
    local card = self.hands[p][idx]
    table.insert(self.played[p], card)
    self:Log("%s juega el %s", self.names[p], Cards.Name(card))

    local o = other(p)
    if #self.played[o] < #self.played[p] then
        self.turn = o
        return true
    end

    local n = #self.played[p]
    local r1, r2 = Cards.Rank(self.played[1][n]), Cards.Rank(self.played[2][n])
    local res = 0
    if r1 > r2 then res = 1 elseif r2 > r1 then res = 2 end
    self.results[n] = res
    if res == 0 then
        self:Log("Baza %d: parda", n)
        self.turn = self.mano
    else
        self:Log("Baza %d: la gana %s", n, self.names[res])
        self.turn = res
    end
    local w = roundWinner(self.results, self.mano)
    if w then self:EndRound(w) end
    return true
end

function Game:DoTruco(p)
    local pd = self.pending
    local newLevel
    if pd and pd.kind == "truco" then
        -- Subir la apuesta implica aceptar la anterior.
        self.trucoLevel = pd.level
        newLevel = pd.level + 1
    else
        newLevel = self.trucoLevel + 1
    end
    self.pending = { kind = "truco", by = p, level = newLevel }
    self:Log("%s: ¡%s!", self.names[p], TRUCO_NAMES[newLevel])
    return true
end

function Game:DoEnvido(p, kind)
    local pd = self.pending
    if pd and pd.kind == "envido" then
        table.insert(pd.chain, kind)
        pd.by = p
    else
        if pd and pd.kind == "truco" then self.suspended = pd end
        self.pending = { kind = "envido", by = p, chain = { kind } }
    end
    self:Log("%s: ¡%s!", self.names[p], ENV_NAMES[kind])
    return true
end

function Game:FaltaValue()
    return self.target - math.max(self.score[1], self.score[2])
end

-- Valor "querido" de los primeros n cantos de la cadena de envido.
function Game:ChainValue(chain, n)
    local s = 0
    for i = 1, n do
        local c = chain[i]
        if c == "FALTA" then return self:FaltaValue() end
        s = s + (c == "ENV" and 2 or 3)
    end
    return s
end

function Game:NoQuieroValue(chain)
    local n = #chain
    if n <= 1 then return 1 end
    return self:ChainValue(chain, n - 1)
end

function Game:ResolveEnvido(points)
    self.envidoDone = true
    local e = { Cards.Envido(self.hands[1]), Cards.Envido(self.hands[2]) }
    local m = self.mano
    self:Log("%s tiene %d", self.names[m], e[m])
    self:Log("%s tiene %d", self.names[other(m)], e[other(m)])
    local w
    if e[1] > e[2] then w = 1 elseif e[2] > e[1] then w = 2 else
        w = m
        self:Log("Empate: gana la mano")
    end
    self:Log("%s gana el envido (+%d)", self.names[w], points)
    self:AddPoints(w, points)
end

function Game:AfterEnvido()
    if self.phase == "gameOver" then return end
    self.pending = self.suspended
    self.suspended = nil
end

function Game:DoQuiero(p)
    local pd = self.pending
    self:Log("%s: ¡Quiero!", self.names[p])
    self.pending = nil
    if pd.kind == "truco" then
        self.trucoLevel = pd.level
        self.trucoOwner = p
    else
        self:ResolveEnvido(self:ChainValue(pd.chain, #pd.chain))
        self:AfterEnvido()
    end
    return true
end

function Game:DoNoQuiero(p)
    local pd = self.pending
    self:Log("%s: No quiero", self.names[p])
    self.pending = nil
    if pd.kind == "truco" then
        self:EndRound(pd.by)
    else
        self.envidoDone = true
        local pts = self:NoQuieroValue(pd.chain)
        self:Log("%s suma %d por el envido", self.names[pd.by], pts)
        self:AddPoints(pd.by, pts)
        self:AfterEnvido()
    end
    return true
end

function Game:DoMazo(p)
    local o = other(p)
    self:Log("%s se va al mazo", self.names[p])
    local pd = self.pending
    if pd and pd.kind == "envido" then
        -- Irse al mazo con un envido cantado equivale a no quererlo.
        self.envidoDone = true
        self:AddPoints(pd.by, self:NoQuieroValue(pd.chain))
    elseif not self.envidoDone and #self.results == 0 then
        -- En primera, sin envido jugado, el rival suma 1 punto extra.
        self.envidoDone = true
        self:Log("%s suma 1 por el envido no jugado", self.names[o])
        self:AddPoints(o, 1)
    end
    self.pending = nil
    self.suspended = nil
    self:EndRound(o)
    return true
end

---------------------------------------------------------------------------
-- Vista del estado desde el punto de vista de un jugador (sin cartas ocultas)
---------------------------------------------------------------------------
function Game:View(p)
    local o = other(p)
    local pd = self.pending
    local v = {
        myScore = self.score[p],
        oppScore = self.score[o],
        mano = (self.mano == p),
        phase = self.phase,
        active = (self:ActivePlayer() == p),
        hand = {},
        myPlayed = copy(self.played[p]),
        oppPlayed = copy(self.played[o]),
        oppLeft = 3 - #self.played[o],
        results = "",
        trucoLevel = self.trucoLevel,
        pending = "",
        pendingMine = false,
        allowed = self:AllowedString(p),
        nextTruco = "",
        winner = "",
        round = self.round,
        target = self.target,
    }
    for i = 1, 3 do
        v.hand[i] = self.used[p][i] and "" or self.hands[p][i]
    end
    for _, r in ipairs(self.results) do
        v.results = v.results .. (r == 0 and "P" or (r == p and "W" or "L"))
    end
    if pd then
        v.pendingMine = (pd.by == p)
        if pd.kind == "truco" then
            v.pending = TRUCO_NAMES[pd.level]
        else
            local names = {}
            for i, c in ipairs(pd.chain) do names[i] = ENV_NAMES[c] end
            v.pending = table.concat(names, ", ")
        end
    end
    local nextLevel = (pd and pd.kind == "truco") and pd.level + 1 or self.trucoLevel + 1
    v.nextTruco = TRUCO_NAMES[nextLevel] or ""
    if self.phase == "gameOver" then
        v.winner = (self.winner == p) and "me" or "opp"
    end
    return v
end

local function split(s, sep)
    local t, start = {}, 1
    while true do
        local i = string.find(s, sep, start, true)
        if not i then
            t[#t + 1] = string.sub(s, start)
            return t
        end
        t[#t + 1] = string.sub(s, start, i - 1)
        start = i + 1
    end
end
T.Split = split

local function list(s)
    if s == nil or s == "" then return {} end
    return split(s, ".")
end

function Game.SerializeView(v)
    local hand = {}
    for i = 1, 3 do hand[i] = (v.hand[i] == "" and "x" or v.hand[i]) end
    return table.concat({
        v.myScore, v.oppScore, v.mano and 1 or 0, v.phase, v.active and 1 or 0,
        table.concat(hand, "."), table.concat(v.myPlayed, "."), table.concat(v.oppPlayed, "."),
        v.oppLeft, v.results, v.trucoLevel, v.pending, v.pendingMine and 1 or 0,
        v.allowed, v.nextTruco, v.winner, v.round, v.target,
    }, ";")
end

function Game.DeserializeView(s)
    local f = split(s, ";")
    if #f < 17 then return nil end
    local hand = list(f[6])
    for i = 1, 3 do
        if hand[i] == nil or hand[i] == "x" then hand[i] = "" end
    end
    return {
        myScore = tonumber(f[1]) or 0,
        oppScore = tonumber(f[2]) or 0,
        mano = f[3] == "1",
        phase = f[4],
        active = f[5] == "1",
        hand = hand,
        myPlayed = list(f[7]),
        oppPlayed = list(f[8]),
        oppLeft = tonumber(f[9]) or 0,
        results = f[10],
        trucoLevel = tonumber(f[11]) or 1,
        pending = f[12],
        pendingMine = f[13] == "1",
        allowed = f[14],
        nextTruco = f[15],
        winner = f[16],
        round = tonumber(f[17]) or 0,
        target = tonumber(f[18]) or T.WIN_POINTS, -- la versión 1.2 no lo envía
    }
end
