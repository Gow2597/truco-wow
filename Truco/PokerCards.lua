-- Baraja francesa de 52 cartas y valor de las manos de póker.
-- Una carta es número + palo: 2..10, 11 = J, 12 = Q, 13 = K, 14 = As ("14P").
local T = Truco
local PC = {}
T.PokerCards = PC

PC.SUITS = { "P", "C", "D", "T" }
PC.SUIT_NAMES = { P = "Picas", C = "Corazones", D = "Diamantes", T = "Tréboles" }

local SUIT_INDEX = {}
for i, s in ipairs(PC.SUITS) do SUIT_INDEX[s] = i end

local ONE = { [11] = "Jota", [12] = "Reina", [13] = "Rey", [14] = "As" }
local MANY = { [11] = "Jotas", [12] = "Reinas", [13] = "Reyes", [14] = "Ases" }

local function one(r) return ONE[r] or tostring(r) end
local function many(r) return MANY[r] or tostring(r) end
local function to(r) return (r == 12 and "a la " or "al ") .. one(r) end

-- Categorías, de la más baja a la más alta.
PC.HIGH, PC.PAIR, PC.TWO_PAIR, PC.TRIPS, PC.STRAIGHT = 0, 1, 2, 3, 4
PC.FLUSH, PC.FULL, PC.QUADS, PC.STRAIGHT_FLUSH, PC.ROYAL = 5, 6, 7, 8, 9

function PC.NewDeck()
    local deck = {}
    for _, s in ipairs(PC.SUITS) do
        for r = 2, 14 do deck[#deck + 1] = r .. s end
    end
    return deck
end

-- Número (2..14) y palo como índice (1..4).
function PC.Parse(id)
    local r, s = T.Cards.Parse(id)
    return r, SUIT_INDEX[s]
end

function PC.Name(id)
    local r, s = T.Cards.Parse(id)
    if not r or not PC.SUIT_NAMES[s] then return "?" end
    return one(r) .. " de " .. PC.SUIT_NAMES[s]
end

---------------------------------------------------------------------------
-- Evaluador
---------------------------------------------------------------------------
-- El puntaje es categoría y hasta 5 desempates en base 15: a mayor número, mejor mano.
local B1, B2, B3, B4, B5 = 15, 15 ^ 2, 15 ^ 3, 15 ^ 4, 15 ^ 5

local function encode(cat, a, b, c, d, e)
    return cat * B5 + (a or 0) * B4 + (b or 0) * B3 + (c or 0) * B2 + (d or 0) * B1 + (e or 0)
end

-- Carta más alta de la escalera que hay en set (set[r] es verdadero o mayor que 0).
local function straightHigh(has)
    local run = 0
    for r = 14, 2, -1 do
        if has[r] then
            run = run + 1
            if run == 5 then return r + 4 end
        else
            run = 0
        end
    end
    -- A-2-3-4-5: el As vale como 1 y la escalera es al 5.
    if run == 4 and has[14] then return 5 end
    return nil
end

local suitCount = {}

-- ranks y suits: listas paralelas de n cartas (de 1 a 7). Devuelve el puntaje de
-- la mejor mano de 5. Con menos de 5 cartas vale igual: pares, tríos, etc.
function PC.ScoreRaw(ranks, suits, n)
    local count, has = {}, {}
    suitCount[1], suitCount[2], suitCount[3], suitCount[4] = 0, 0, 0, 0
    for i = 1, n do
        local r, s = ranks[i], suits[i]
        count[r] = (count[r] or 0) + 1
        has[r] = true
        suitCount[s] = suitCount[s] + 1
    end

    local flush
    for s = 1, 4 do
        if suitCount[s] >= 5 then flush = s end
    end
    local f
    if flush then
        local inSuit = {}
        for i = 1, n do
            if suits[i] == flush then inSuit[ranks[i]] = true end
        end
        local high = straightHigh(inSuit)
        if high then return encode(high == 14 and 9 or 8, high) end
        f = {}
        for r = 14, 2, -1 do
            if inSuit[r] then f[#f + 1] = r end
        end
    end

    -- Los más repetidos y las sueltas, de mayor a menor.
    local quads, trips, trips2, pair, pair2, pair3
    local k1, k2, k3, k4, k5
    for r = 14, 2, -1 do
        local c = count[r]
        if c == 4 then
            quads = quads or r
        elseif c == 3 then
            if not trips then trips = r else trips2 = trips2 or r end
        elseif c == 2 then
            if not pair then pair = r elseif not pair2 then pair2 = r else pair3 = pair3 or r end
        elseif c == 1 then
            if not k1 then k1 = r elseif not k2 then k2 = r elseif not k3 then k3 = r
            elseif not k4 then k4 = r elseif not k5 then k5 = r end
        end
    end

    if quads then
        return encode(7, quads, math.max(trips or 0, pair or 0, k1 or 0))
    end
    if trips and (trips2 or pair) then
        return encode(6, trips, math.max(trips2 or 0, pair or 0))
    end
    if f then return encode(5, f[1], f[2], f[3], f[4], f[5]) end
    local high = straightHigh(has)
    if high then return encode(4, high) end
    if trips then return encode(3, trips, k1, k2) end
    if pair2 then return encode(2, pair, pair2, math.max(pair3 or 0, k1 or 0)) end
    if pair then return encode(1, pair, k1, k2, k3) end
    return encode(0, k1, k2, k3, k4, k5)
end

local function parseAll(...)
    local ranks, suits = {}, {}
    for i = 1, select("#", ...) do
        for _, id in ipairs((select(i, ...))) do
            ranks[#ranks + 1], suits[#suits + 1] = PC.Parse(id)
        end
    end
    return ranks, suits
end
PC.ParseAll = parseAll

-- Puntaje de una o más listas de cartas juntas: PC.Score(mano, mesa).
function PC.Score(...)
    local ranks, suits = parseAll(...)
    return PC.ScoreRaw(ranks, suits, #ranks)
end

function PC.Category(score) return math.floor(score / B5) end

function PC.Describe(score)
    local cat = PC.Category(score)
    local a = math.floor(score / B4) % 15
    local b = math.floor(score / B3) % 15
    if cat == 9 then return "Escalera real" end
    if cat == 8 then return "Escalera de color " .. to(a) end
    if cat == 7 then return "Póker de " .. many(a) end
    if cat == 6 then return "Full de " .. many(a) .. " y " .. many(b) end
    if cat == 5 then return "Color " .. to(a) end
    if cat == 4 then return "Escalera " .. to(a) end
    if cat == 3 then return "Trío de " .. many(a) end
    if cat == 2 then return "Doble pareja de " .. many(a) .. " y " .. many(b) end
    if cat == 1 then return "Pareja de " .. many(a) end
    return "Carta alta: " .. one(a)
end

-- Conjunto { [id] = true } con las 5 cartas que forman la mejor mano de 7.
function PC.BestFive(hand, board)
    local ids = {}
    for _, id in ipairs(hand) do ids[#ids + 1] = id end
    for _, id in ipairs(board) do ids[#ids + 1] = id end
    local best = PC.Score(ids)
    local n = #ids
    for a = 1, n - 4 do
        for b = a + 1, n - 3 do
            for c = b + 1, n - 2 do
                for d = c + 1, n - 1 do
                    for e = d + 1, n do
                        if PC.Score({ ids[a], ids[b], ids[c], ids[d], ids[e] }) == best then
                            return { [ids[a]] = true, [ids[b]] = true, [ids[c]] = true, [ids[d]] = true, [ids[e]] = true }
                        end
                    end
                end
            end
        end
    end
    return {}
end
