-- Máquina y consejos del póker.
-- Solo reciben la vista de su lado (PokerGame:View): no conocen las cartas del rival.
local T = Truco
local PC = T.PokerCards
local Bot = {}
T.PokerBot = Bot

local SAMPLES = 200 -- repartos imaginarios para estimar la chance de ganar
local ADVICE_SAMPLES = 500

-- Umbrales compartidos por la máquina y los consejos.
local BET_LIMIT = 0.58    -- apostar cuando nadie apostó
local RAISE_LIMIT = 0.72  -- subir una apuesta del rival
local ALL_IN_SHARE = 0.7  -- si la apuesta es casi todo lo que queda, va todo

local function chance(p) return math.random() < p end

-- Probabilidad de ganar contra cartas al azar. Un empate cuenta como medio.
function Bot.WinChance(v, samples)
    local ranks, suits = PC.ParseAll(v.hand, v.board)
    local oppR, oppS = {}, {}
    local seen = {}
    for _, id in ipairs(v.hand) do seen[id] = true end
    for _, id in ipairs(v.board) do seen[id] = true end
    local left = {}
    for _, id in ipairs(PC.NewDeck()) do
        if not seen[id] then left[#left + 1] = id end
    end
    local poolR, poolS = PC.ParseAll(left)
    local nBoard, total = #v.board, #left
    local draw = 2 + 5 - nBoard
    for i = 1, nBoard do oppR[2 + i], oppS[2 + i] = ranks[2 + i], suits[2 + i] end

    local wins = 0
    for _ = 1, samples do
        for i = 1, draw do
            local j = math.random(i, total)
            poolR[i], poolR[j] = poolR[j], poolR[i]
            poolS[i], poolS[j] = poolS[j], poolS[i]
        end
        oppR[1], oppS[1], oppR[2], oppS[2] = poolR[1], poolS[1], poolR[2], poolS[2]
        for i = 3, draw do
            local k = nBoard + i -- las propias ocupan 1 y 2; la mesa, de 3 a 7
            ranks[k], suits[k] = poolR[i], poolS[i]
            oppR[k], oppS[k] = poolR[i], poolS[i]
        end
        local mine, opp = PC.ScoreRaw(ranks, suits, 7), PC.ScoreRaw(oppR, oppS, 7)
        if mine > opp then wins = wins + 1 elseif mine == opp then wins = wins + 0.5 end
    end
    return wins / samples
end

-- Lo que hay en juego en el centro, sin contar lo que el rival puso de más y
-- que se le devuelve porque no llegamos a cubrirlo.
local function potNow(v)
    return v.pot + v.myBet + math.min(v.oppBet, v.myBet + v.toCall)
end

-- El que apuesta fuerte suele tener algo: se descuenta según el tamaño.
local function adjusted(v, p)
    if v.toCall == 0 then return p end
    local before = math.max(1, potNow(v) - v.toCall)
    -- La ciega grande es obligatoria: no dice nada de las cartas del rival.
    if #v.board == 0 and v.oppBet <= v.big then return p end
    return p - 0.14 * math.min(1, v.toCall / before)
end

-- Parte del pozo final que hay que poner para seguir: la chance mínima que conviene.
local function price(v) return v.toCall / (potNow(v) + v.toCall) end

-- Código y monto para subir, con una apuesta de share veces el pozo.
local function raise(v, share)
    local function can(code) return string.find(v.allowed, code, 1, true) ~= nil end
    local base = math.max(v.myBet, v.oppBet)
    local to = base + share * (potNow(v) + v.toCall)
    to = math.floor(to / 10 + 0.5) * 10
    if can("R") and to < v.maxTo * ALL_IN_SHARE then
        return "R", math.max(v.minTo, to)
    elseif can("A") then
        return "A"
    end
    return "C"
end

-- Devuelve código de acción y argumento (ver códigos en PokerGame.lua).
function Bot.Decide(v)
    if v.allowed == "" then return nil end
    local p = adjusted(v, Bot.WinChance(v, SAMPLES))
    if v.toCall == 0 then
        if p > BET_LIMIT and chance(0.8) then return raise(v, 0.5 + 0.3 * math.random()) end
        -- Farol: solo si no le cuesta casi todo.
        if chance(0.12) then
            local code, to = raise(v, 0.5)
            if code == "R" then return code, to end
        end
        return "C"
    end
    if p > RAISE_LIMIT and chance(0.75) then return raise(v, 0.6 + 0.4 * math.random()) end
    if p > price(v) + 0.02 then
        if #v.board == 0 and v.oppBet <= v.big and p > 0.52 and chance(0.5) then return raise(v, 0.5) end
        return "C"
    end
    if chance(0.04) then
        local code, to = raise(v, 0.6)
        if code == "R" then return code, to end
    end
    return "F"
end

---------------------------------------------------------------------------
-- Consejos para el jugador: mismos criterios, pero sin farolear ni usar el azar
---------------------------------------------------------------------------
local function oddsText(p)
    local n = math.floor(p * 10 + 0.5)
    if n >= 10 then return "ganás casi siempre" end
    if n <= 0 then return "casi nunca ganás" end
    return "ganás unas " .. n .. " de cada 10 veces"
end

-- Devuelve código de acción, monto y explicación.
function Bot.Advise(v)
    if v.allowed == "" then return nil end
    local raw = Bot.WinChance(v, ADVICE_SAMPLES)
    local p = adjusted(v, raw)
    local have = "Tenés " .. PC.Describe(PC.Score(v.hand, v.board))
        .. ". Contra cartas al azar, " .. oddsText(raw) .. "."
    if v.toCall == 0 then
        if p > BET_LIMIT then
            local code, to = raise(v, 0.6)
            if code == "R" then
                return code, to, "subí a " .. to .. ". " .. have .. " Conviene que el pozo crezca mientras vas adelante."
            elseif code == "A" then
                return code, nil, "andá con todo. " .. have .. " Quedan pocas fichas para el tamaño del pozo."
            end
        end
        return "C", nil, "pasá: seguir es gratis. " .. have .. " No alcanza para apostar tranquilo."
    end
    if p > RAISE_LIMIT then
        local code, to = raise(v, 0.8)
        if code == "R" then
            return code, to, "subí a " .. to .. ". " .. have .. " Es muy buena: hacé que el rival pague por seguir."
        elseif code == "A" then
            return code, nil, "andá con todo. " .. have .. " Es muy buena para las fichas que quedan."
        end
    end
    local cost = string.format("Seguir cuesta %d para ganar un pozo de %d", v.toCall, potNow(v))
    if p > price(v) + 0.02 then
        return "C", nil, "igualá. " .. have .. " " .. cost .. ": vale la pena."
    end
    local fear = raw - p > 0.03 and " y el que apuesta fuerte suele tener buenas cartas" or ""
    return "F", nil, "no vayas. " .. have .. " " .. cost .. fear .. ": es caro para lo que tenés."
end
