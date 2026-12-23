-- Motor de reglas del póker: Texas Hold'em sin límite, 1 contra 1.
-- Lógica pura: no usa la API de WoW. Solo lo ejecuta el anfitrión.
--
-- Códigos de acción:
--   F = No voy (retirarse)      C = Paso, o igualar la apuesta
--   R = Subir (arg = apuesta total de esta ronda)     A = Ir con todo
local T = Truco
local PC = T.PokerCards

local Game = {}
Game.__index = Game
T.PokerGame = Game

Game.STACK = 1000          -- fichas con las que empieza cada uno
Game.SMALL_BLIND = 10      -- la ciega grande es el doble
Game.HANDS_PER_LEVEL = 10  -- cada cuántas manos se duplican las ciegas
Game.RANKED_HANDS_PER_LEVEL = 5

local FOLD_DELAY, SHOWDOWN_DELAY = 3, 7
local BOARD_CARDS = { [0] = 0, 3, 4, 5 } -- cartas en la mesa en cada ronda
local STREETS = { "Flop (las primeras tres)", "Turn (la cuarta)", "River (la última)" }

local function other(p) return 3 - p end

function Game.New(name1, name2, logFn, ranked)
    local g = setmetatable({}, Game)
    g.names = { name1, name2 }
    g.stack = { Game.STACK, Game.STACK }
    g.handsPerLevel = ranked and Game.RANKED_HANDS_PER_LEVEL or Game.HANDS_PER_LEVEL
    g.log = logFn or function() end
    g.dealer = math.random(2)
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
    if self.round > 1 then self.dealer = other(self.dealer) end
    local level = math.floor((self.round - 1) / self.handsPerLevel)
    self.small = Game.SMALL_BLIND * 2 ^ level
    self.big = self.small * 2

    local deck = T.Cards.Shuffle(PC.NewDeck())
    self.hands = { { deck[1], deck[3] }, { deck[2], deck[4] } }
    self.runout = { deck[5], deck[6], deck[7], deck[8], deck[9] }
    self.street = 0
    self.pot = 0             -- lo juntado en las rondas anteriores
    self.bet = { 0, 0 }      -- lo puesto en esta ronda
    self.acted = { false, false }
    self.minRaise = self.big
    self.shown = false       -- si hubo que mostrar las cartas
    self.roundWinner = nil   -- 1, 2 o 0 (empate)
    self.won = 0
    self.phase = "play"

    self:Log("--- Mano %d (reparte %s) ---", self.round, self.names[self.dealer])
    if self.round > 1 and (self.round - 1) % self.handsPerLevel == 0 then
        self:Log("Suben las ciegas: %d y %d", self.small, self.big)
    end
    self:Put(self.dealer, self.small)
    self:Put(other(self.dealer), self.big)
    self:Log("Ciegas: %s pone %d, %s pone %d", self.names[self.dealer], self.bet[self.dealer],
        self.names[other(self.dealer)], self.bet[other(self.dealer)])
    self:Continue(self.dealer)
end

-- Pasa fichas de p a la mesa (las que tenga).
function Game:Put(p, amount)
    amount = math.min(amount, self.stack[p])
    self.stack[p] = self.stack[p] - amount
    self.bet[p] = self.bet[p] + amount
end

---------------------------------------------------------------------------
-- Turnos y rondas
---------------------------------------------------------------------------
function Game:MustAct(p)
    local o = other(p)
    if self.stack[p] == 0 then return false end
    if self.bet[p] < self.bet[o] then return true end
    return not self.acted[p] and self.stack[o] > 0
end

-- Da el turno a first, si no al otro; si nadie tiene que hablar, sigue la mano.
function Game:Continue(first)
    while self.phase == "play" do
        if self:MustAct(first) then self.turn = first return end
        if self:MustAct(other(first)) then self.turn = other(first) return end
        self:CollectBets()
        if self.street == 3 then
            self:Showdown()
            return
        end
        self.street = self.street + 1
        self.acted = { false, false }
        self.minRaise = self.big
        local names = {}
        for i = BOARD_CARDS[self.street - 1] + 1, BOARD_CARDS[self.street] do
            names[#names + 1] = PC.Name(self.runout[i])
        end
        self:Log("%s: %s", STREETS[self.street], table.concat(names, ", "))
        first = other(self.dealer)
    end
end

-- Junta las apuestas en el pozo y devuelve lo que el rival no pudo cubrir.
function Game:CollectBets()
    local b = self.bet
    local p = b[1] > b[2] and 1 or 2
    local extra = b[p] - b[other(p)]
    if extra > 0 then
        self.stack[p] = self.stack[p] + extra
        b[p] = b[p] - extra
    end
    self.pot = self.pot + b[1] + b[2]
    self.bet = { 0, 0 }
end

function Game:Board()
    local board = {}
    for i = 1, BOARD_CARDS[self.street] do board[i] = self.runout[i] end
    return board
end

function Game:Showdown()
    self.shown = true
    local score = {}
    for i, p in ipairs({ other(self.dealer), self.dealer }) do
        score[p] = PC.Score(self.hands[p], self.runout)
        self:Log("%s: %s y %s. %s", self.names[p], PC.Name(self.hands[p][1]), PC.Name(self.hands[p][2]),
            PC.Describe(score[p]))
    end
    if score[1] == score[2] then
        self:EndRound(0)
    else
        self:EndRound(score[1] > score[2] and 1 or 2)
    end
end

function Game:EndRound(w)
    self.roundWinner = w
    self.turn = nil
    self.phase = "roundEnd"
    self.roundDelay = self.shown and SHOWDOWN_DELAY or FOLD_DELAY
    if w == 0 then
        local half = math.floor(self.pot / 2)
        self.won = half
        self.stack[self.dealer] = self.stack[self.dealer] + half
        self.stack[other(self.dealer)] = self.stack[other(self.dealer)] + self.pot - half
        self:Log("Empate: se reparten el pozo de %d", self.pot)
    else
        self.won = self.pot
        self.stack[w] = self.stack[w] + self.pot
        self:Log("%s se lleva el pozo de %d", self.names[w], self.pot)
        if self.stack[other(w)] == 0 then
            self.phase = "gameOver"
            self.winner = w
            self:Log("¡%s se queda con todas las fichas y gana la partida!", self.names[w])
        end
    end
end

---------------------------------------------------------------------------
-- Acciones
---------------------------------------------------------------------------
function Game:ActivePlayer()
    if self.phase ~= "play" then return nil end
    return self.turn
end

function Game:ToCall(p)
    return math.min(self.stack[p], math.max(0, self.bet[other(p)] - self.bet[p]))
end

-- Apuesta total mínima y máxima al subir. No se apuesta más de lo que el rival puede cubrir.
function Game:RaiseRange(p)
    local o = other(p)
    local max = math.min(self.bet[p] + self.stack[p], self.bet[o] + self.stack[o])
    local min = math.max(self.bet[p], self.bet[o]) + self.minRaise
    return math.min(min, max), max
end

function Game:Allowed(p)
    local a = {}
    if self:ActivePlayer() ~= p then return a end
    local top = math.max(self.bet[1], self.bet[2])
    a.C = true
    if self:ToCall(p) > 0 then a.F = true end
    local min, max = self:RaiseRange(p)
    if max > top then
        a.A = true
        if min < max then a.R = true end
    end
    return a
end

function Game:AllowedString(p)
    local s = ""
    local a = self:Allowed(p)
    for _, c in ipairs({ "F", "C", "R", "A" }) do
        if a[c] then s = s .. c end
    end
    return s
end

function Game:Act(p, code, arg)
    if not self:Allowed(p)[code] then return false, "Esa acción no está permitida ahora." end
    local name = self.names[p]
    if code == "F" then
        self:Log("%s no va", name)
        self:CollectBets()
        self:EndRound(other(p))
        return true
    elseif code == "C" then
        local n = self:ToCall(p)
        self:Put(p, n)
        if n == 0 then
            self:Log("%s pasa", name)
        else
            self:Log("%s iguala %d%s", name, n, self.stack[p] == 0 and " con todo lo que tiene" or "")
        end
    else
        local min, max = self:RaiseRange(p)
        local total = max
        if code == "R" then
            total = tonumber(string.match(tostring(arg or ""), "^%d+$"))
            if not total or total < min or total > max then
                return false, string.format("La apuesta tiene que ser de %d a %d.", min, max)
            end
        end
        local top = math.max(self.bet[1], self.bet[2])
        self.minRaise = math.max(self.minRaise, total - top)
        self:Put(p, total - self.bet[p])
        self:Log("%s %s %d%s", name, top == 0 and "apuesta" or "sube a", total, total == max and " (¡todo!)" or "")
    end
    self.acted[p] = true
    self:Continue(other(p))
    return true
end

---------------------------------------------------------------------------
-- Vista del estado desde el punto de vista de un jugador (sin cartas ocultas)
---------------------------------------------------------------------------
function Game:View(p)
    local o = other(p)
    local min, max = self:RaiseRange(p)
    local v = {
        phase = self.phase,
        round = self.round,
        active = self:ActivePlayer() == p,
        dealer = self.dealer == p,
        big = self.big,
        blindsIn = self.handsPerLevel - (self.round - 1) % self.handsPerLevel,
        myStack = self.stack[p],
        oppStack = self.stack[o],
        myBet = self.bet[p],
        oppBet = self.bet[o],
        pot = self.pot,
        hand = { self.hands[p][1], self.hands[p][2] },
        oppHand = self.shown and { self.hands[o][1], self.hands[o][2] } or {},
        board = self:Board(),
        allowed = self:AllowedString(p),
        toCall = self:ToCall(p),
        minTo = min,
        maxTo = max,
        result = "",
        won = self.won,
        winner = "",
    }
    if self.roundWinner then
        v.result = self.roundWinner == 0 and "tie" or (self.roundWinner == p and "me" or "opp")
    end
    if self.phase == "gameOver" then v.winner = self.winner == p and "me" or "opp" end
    return v
end

-- Campos que viajan al invitado, en orden: n = número, s = texto, b = sí/no, l = lista.
local FIELDS = {
    { "phase", "s" }, { "round", "n" }, { "active", "b" }, { "dealer", "b" }, { "big", "n" },
    { "blindsIn", "n" }, { "myStack", "n" }, { "oppStack", "n" }, { "myBet", "n" }, { "oppBet", "n" },
    { "pot", "n" }, { "hand", "l" }, { "oppHand", "l" }, { "board", "l" }, { "allowed", "s" },
    { "toCall", "n" }, { "minTo", "n" }, { "maxTo", "n" }, { "result", "s" }, { "won", "n" }, { "winner", "s" },
}

function Game.SerializeView(v)
    local out = {}
    for i, f in ipairs(FIELDS) do
        local x = v[f[1]]
        if f[2] == "b" then x = x and 1 or 0
        elseif f[2] == "l" then x = table.concat(x, ".") end
        out[i] = x
    end
    return table.concat(out, ";")
end

function Game.DeserializeView(s)
    local parts = T.Split(s, ";")
    if #parts < #FIELDS then return nil end
    local v = {}
    for i, f in ipairs(FIELDS) do
        local x = parts[i]
        if f[2] == "n" then x = tonumber(x) or 0
        elseif f[2] == "b" then x = x == "1"
        elseif f[2] == "l" then x = x == "" and {} or T.Split(x, ".") end
        v[f[1]] = x
    end
    return v
end
