-- Baraja española de 40 cartas y reglas de valor del Truco argentino.
Truco = Truco or {}
local Cards = {}
Truco.Cards = Cards

Cards.SUITS = { "E", "B", "O", "C" }
Cards.NUMBERS = { 1, 2, 3, 4, 5, 6, 7, 10, 11, 12 }
Cards.SUIT_NAMES = { E = "Espadas", B = "Bastos", O = "Oro", C = "Copas" }

-- Jerarquía del truco: número más alto = carta más fuerte.
local SPECIAL = { ["1E"] = 14, ["1B"] = 13, ["7E"] = 12, ["7O"] = 11 }
local BY_NUMBER = { [3] = 10, [2] = 9, [1] = 8, [12] = 7, [11] = 6, [10] = 5, [7] = 4, [6] = 3, [5] = 2, [4] = 1 }

function Cards.NewDeck()
    local deck = {}
    for _, s in ipairs(Cards.SUITS) do
        for _, n in ipairs(Cards.NUMBERS) do
            deck[#deck + 1] = n .. s
        end
    end
    return deck
end

function Cards.Shuffle(deck)
    for i = #deck, 2, -1 do
        local j = math.random(i)
        deck[i], deck[j] = deck[j], deck[i]
    end
    return deck
end

function Cards.Parse(id)
    local n, s = string.match(id or "", "^(%d+)(%a)$")
    return tonumber(n), s
end

function Cards.Rank(id)
    if SPECIAL[id] then return SPECIAL[id] end
    local n = Cards.Parse(id)
    return BY_NUMBER[n] or 0
end

function Cards.Name(id)
    local n, s = Cards.Parse(id)
    if not n then return "?" end
    return n .. " de " .. Cards.SUIT_NAMES[s]
end

-- Las figuras (10, 11, 12) valen 0 para el envido.
local function envidoValue(n)
    if n >= 10 then return 0 end
    return n
end

-- Puntos de envido de una mano de 3 cartas.
function Cards.Envido(hand)
    local best = 0
    local parsed = {}
    for i, id in ipairs(hand) do
        local n, s = Cards.Parse(id)
        parsed[i] = { v = envidoValue(n), s = s }
        if parsed[i].v > best then best = parsed[i].v end
    end
    for i = 1, #parsed do
        for j = i + 1, #parsed do
            if parsed[i].s == parsed[j].s then
                local pts = 20 + parsed[i].v + parsed[j].v
                if pts > best then best = pts end
            end
        end
    end
    return best
end
