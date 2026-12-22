-- Rival controlado por la máquina.
-- Solo recibe la vista de su lado (Game:View), así que no conoce las cartas del jugador.
local T = Truco
local Cards = T.Cards
local Bot = {}
T.Bot = Bot

local SAMPLES = 60 -- repartos imaginarios para estimar la mano
local ADVICE_SAMPLES = 150 -- los consejos afinan más, para no cambiar por azar

local function chance(p) return math.random() < p end

local function removeAt(list, idx)
    local r = {}
    for i, c in ipairs(list) do
        if i ~= idx then r[#r + 1] = c end
    end
    return r
end

-- Carta para el que responde: la más baja que gana; si ninguna gana, la peor.
local function followIndex(cards, target)
    local win, low
    for i, c in ipairs(cards) do
        if not low or c < cards[low] then low = i end
        if c > target and (not win or c < cards[win]) then win = i end
    end
    return win or low
end

local function highIndex(cards)
    local h = 1
    for i, c in ipairs(cards) do
        if c > cards[h] then h = i end
    end
    return h
end

-- Termina una mano imaginaria (valores, no ids) y dice si gana la máquina.
-- turn: 1 = máquina, 2 = rival. onTable: carta ya tirada por el que no tiene el turno.
local function playout(mine, opp, results, turn, onTable, mano)
    local res = {}
    for i, r in ipairs(results) do res[i] = r end
    while true do
        local w = T.Game.RoundWinner(res, mano)
        if w then return w == 1 end
        local hands = { mine, opp }
        if not onTable then
            local i = highIndex(hands[turn])
            onTable = hands[turn][i]
            hands[turn] = removeAt(hands[turn], i)
            turn = 3 - turn
        end
        local j = followIndex(hands[turn], onTable)
        local reply = hands[turn][j]
        hands[turn] = removeAt(hands[turn], j)
        mine, opp = hands[1], hands[2]
        if reply > onTable then
            res[#res + 1] = turn
        elseif reply < onTable then
            turn = 3 - turn
            res[#res + 1] = turn
        else
            res[#res + 1] = 0
            turn = mano
        end
        onTable = nil
    end
end

-- Datos de la mano, sacados solo de lo que la máquina puede ver.
local function readView(v)
    local s = { ids = {}, slots = {}, ranks = {}, results = {}, all = {} }
    local seen = {}
    for i = 1, 3 do
        local id = v.hand[i]
        if id and id ~= "" then
            s.ids[#s.ids + 1] = id
            s.slots[#s.slots + 1] = i
            s.ranks[#s.ranks + 1] = Cards.Rank(id)
            s.all[#s.all + 1] = id
            seen[id] = true
        end
    end
    for _, id in ipairs(v.myPlayed) do
        s.all[#s.all + 1] = id
        seen[id] = true
    end
    for _, id in ipairs(v.oppPlayed) do seen[id] = true end
    for i = 1, string.len(v.results) do
        local r = string.sub(v.results, i, i)
        s.results[i] = (r == "W" and 1) or (r == "L" and 2) or 0
    end
    s.mano = v.mano and 1 or 2

    local nMine, nOpp = #v.myPlayed, #v.oppPlayed
    if nOpp > nMine then
        s.turn, s.onTable = 1, Cards.Rank(v.oppPlayed[nOpp])
    elseif nMine > nOpp then
        s.turn, s.onTable = 2, Cards.Rank(v.myPlayed[nMine])
    else
        local last = s.results[#s.results]
        s.turn = (last and last > 0) and last or s.mano
    end

    s.unseen = {}
    for _, id in ipairs(Cards.NewDeck()) do
        if not seen[id] then s.unseen[#s.unseen + 1] = Cards.Rank(id) end
    end
    s.oppLeft = v.oppLeft
    return s
end

local function sampleOpp(s)
    local pool, hand = s.unseen, {}
    for i = 1, s.oppLeft do
        local j = math.random(i, #pool)
        pool[i], pool[j] = pool[j], pool[i]
        hand[i] = pool[i]
    end
    return hand
end

-- Probabilidad estimada de ganar la mano.
local function winChance(s)
    local wins = 0
    for _ = 1, SAMPLES do
        if playout(s.ranks, sampleOpp(s), s.results, s.turn, s.onTable, s.mano) then
            wins = wins + 1
        end
    end
    return wins / SAMPLES
end

-- Elige la carta que más veces gana. Entre las que rinden casi igual prefiere
-- ganar la baza que está en la mesa y, después, gastar la más baja.
local function chooseCard(s, samples)
    samples = samples or SAMPLES
    local wins = {}
    for i = 1, #s.ranks do wins[i] = 0 end
    for _ = 1, samples do
        local opp = sampleOpp(s)
        for i, card in ipairs(s.ranks) do
            local rest = removeAt(s.ranks, i)
            local won
            if s.onTable then
                local res, turn = {}, nil
                for k, r in ipairs(s.results) do res[k] = r end
                if card > s.onTable then turn = 1; res[#res + 1] = 1
                elseif card < s.onTable then turn = 2; res[#res + 1] = 2
                else turn = s.mano; res[#res + 1] = 0 end
                won = playout(rest, opp, res, turn, nil, s.mano)
            else
                won = playout(rest, opp, s.results, 2, card, s.mano)
            end
            if won then wins[i] = wins[i] + 1 end
        end
    end
    local top = math.max(unpack(wins))
    local best
    for i, card in ipairs(s.ranks) do
        if wins[i] >= top - samples * 0.05 then
            local takes = s.onTable ~= nil and card > s.onTable
            local bestTakes = best and s.onTable ~= nil and s.ranks[best] > s.onTable
            if not best or (takes and not bestTakes)
                or (takes == bestTakes and card < s.ranks[best]) then
                best = i
            end
        end
    end
    return s.slots[best]
end

---------------------------------------------------------------------------
-- Umbrales compartidos por la máquina y los consejos
---------------------------------------------------------------------------
local LEVEL = {}
for level, name in pairs(T.TRUCO_NAMES) do LEVEL[name] = level end

-- Envido mínimo para querer lo que está cantado.
local function envidoNeed(v)
    if string.find(v.pending, "Falta", 1, true) then
        local stake = T.WIN_POINTS - math.max(v.myScore, v.oppScore)
        return (stake <= 3 and 26) or (stake <= 8 and 28) or 30
    elseif string.find(v.pending, "Real", 1, true) then
        return 28
    elseif string.find(v.pending, ",", 1, true) then
        return 27
    end
    return 25
end

-- Puntos que se lleva el rival si no se quiere: todo menos el último canto (mínimo 1).
local function envidoRefusal(v)
    local calls = T.Split(v.pending, ", ")
    local pts = 0
    for i = 1, #calls - 1 do
        pts = pts + (calls[i] == T.ENV_NAMES.REAL and 3 or 2)
    end
    return math.max(1, pts)
end

-- El que canta suele tener buenas cartas: se descuenta un poco.
local function answerChance(s, level) return winChance(s) - 0.05 * (level - 1) end
local function acceptLimit(level) return 0.32 + 0.04 * (level - 2) end
local function callLimit(level) return 0.62 + 0.07 * (level - 1) end
local RAISE_LIMIT = 0.78

local function answerEnvido(v, can, env)
    local pts = env + (v.mano and 0.5 or 0)
    if can("F") and pts >= 32 and chance(0.5) then return "F" end
    if can("R") and pts >= 30 and chance(0.6) then return "R" end
    if can("E") and pts >= 29 and chance(0.5) then return "E" end
    -- Si no querer ya le da la partida al rival, no hay nada que perder.
    if v.oppScore + envidoRefusal(v) >= T.WIN_POINTS or pts >= envidoNeed(v) then return "Q" end
    return "N"
end

local function openEnvido(v, can, env)
    if not can("E") then return nil end
    if v.oppScore >= T.WIN_POINTS - 4 and env >= 28 then return "F" end
    if env >= 30 and chance(0.4) then return "R" end
    if env >= 27 and chance(0.8) then return "E" end
    if env >= 25 and chance(0.3) then return "E" end
    if chance(0.06) then return "E" end
    return nil
end

local function answerTruco(v, can, s)
    local level = LEVEL[v.pending] or 2
    if v.oppScore + level - 1 >= T.WIN_POINTS then
        return can("T") and "T" or "Q"
    end
    local p = answerChance(s, level)
    if can("T") and p > RAISE_LIMIT and chance(0.6) then return "T" end
    if p > acceptLimit(level) then return "Q" end
    if can("T") and chance(0.04) then return "T" end
    return "N"
end

local function openTruco(v, can, s)
    if not can("T") or v.myScore + v.trucoLevel >= T.WIN_POINTS then return nil end
    local p = winChance(s)
    if p > callLimit(v.trucoLevel) and chance(0.55) then return "T" end
    if p < 0.3 and v.trucoLevel == 1 and chance(0.07) then return "T" end
    return nil
end

-- Devuelve código de acción y argumento (ver códigos en Game.lua).
function Bot.Decide(v)
    local function can(code) return string.find(v.allowed, code, 1, true) ~= nil end
    if v.allowed == "" then return nil end
    local s = readView(v)
    local env = Cards.Envido(s.all)
    if v.pending ~= "" then
        if LEVEL[v.pending] then
            return openEnvido(v, can, env) or answerTruco(v, can, s)
        end
        return answerEnvido(v, can, env)
    end
    local call = openEnvido(v, can, env) or openTruco(v, can, s)
    if call then return call end
    return "P", chooseCard(s)
end

---------------------------------------------------------------------------
-- Consejos para el jugador: mismos criterios, pero sin mentir ni usar el azar
---------------------------------------------------------------------------
local function chanceWord(p)
    if p >= 0.7 then return "muy buena" end
    if p >= 0.55 then return "buena" end
    if p >= 0.4 then return "pareja" end
    if p >= 0.25 then return "baja" end
    return "muy baja"
end

local function points(n) return n == 1 and "1 punto" or n .. " puntos" end

-- "29 (7 y 2 de Copas: 7 + 2 + 20)"
local function envidoDetail(ids, env)
    for i = 1, #ids do
        for j = i + 1, #ids do
            local n1, s1 = Cards.Parse(ids[i])
            local n2, s2 = Cards.Parse(ids[j])
            if s1 == s2 and Cards.Envido({ ids[i], ids[j] }) == env then
                local v1, v2 = n1 >= 10 and 0 or n1, n2 >= 10 and 0 or n2
                return string.format("%d (%d y %d de %s: %d + %d + 20)", env, n1, n2, Cards.SUIT_NAMES[s1], v1, v2)
            end
        end
    end
    return env .. " (no tenés dos cartas del mismo palo, así que vale solo la más alta)"
end

local function adviseEnvidoAnswer(v, can, env, detail)
    local pts = env + (v.mano and 0.5 or 0)
    local lost = envidoRefusal(v)
    if can("F") and pts >= 32 then
        return "F", "subí a Falta Envido. Tenés " .. detail .. " y el máximo es 33: es casi imposible que te ganen."
    elseif can("R") and pts >= 30 then
        return "R", "subí a Real Envido (suma 3 puntos). Tenés " .. detail .. ", muy alto: el máximo es 33."
    elseif can("E") and pts >= 29 then
        return "E", "subí con otro Envido (suma 2 puntos). Tenés " .. detail .. ", muy alto: el máximo es 33."
    elseif pts >= envidoNeed(v) then
        return "Q", "decí Quiero. Tenés " .. detail .. ", suficiente para aceptar."
    elseif v.oppScore + lost >= T.WIN_POINTS then
        return "Q", "decí Quiero. Tu envido es " .. detail .. ", pero si no querés el rival llega a 30 y gana la partida."
    end
    return "N", "decí No quiero. Tu envido es " .. detail .. ", bajo para aceptar: así perdés solo " .. points(lost) .. "."
end

local function adviseEnvidoOpen(v, can, env, detail)
    if not can("E") then return nil end
    local first = v.pending ~= "" and " Se puede cantar antes de contestar el Truco: el envido está primero." or ""
    if v.oppScore >= T.WIN_POINTS - 4 and env >= 28 then
        return "F", "cantá Falta Envido. Tenés " .. detail .. " y el rival está cerca de ganar: es momento de arriesgar." .. first
    elseif env >= 30 then
        return "R", "cantá Real Envido (3 puntos). Tenés " .. detail .. " y el máximo es 33." .. first
    elseif env >= 27 then
        return "E", "cantá Envido (2 puntos). Tenés " .. detail .. " y el máximo es 33." .. first
    end
    return nil
end

local function adviseTrucoAnswer(v, can, s)
    local level = LEVEL[v.pending] or 2
    local p = answerChance(s, level)
    local odds = "Tu chance de ganar la mano es " .. chanceWord(p)
    if can("T") and p > RAISE_LIMIT then
        return "T", "subí a " .. v.nextTruco .. " (" .. points(level + 1) .. "). " .. odds .. "."
    elseif p > acceptLimit(level) then
        return "Q", "decí Quiero. " .. odds .. ", y alcanza para aceptar: la mano pasa a valer " .. points(level) .. "."
    elseif v.oppScore + level - 1 >= T.WIN_POINTS then
        return "Q", "decí Quiero. " .. odds .. ", pero si no querés el rival llega a 30 y gana la partida."
    end
    return "N", "decí No quiero. " .. odds .. ": así perdés solo " .. points(level - 1) .. " en lugar de " .. level .. "."
end

local function adviseTrucoOpen(v, can, s)
    if not can("T") or v.myScore + v.trucoLevel >= T.WIN_POINTS then return nil end
    local p = winChance(s)
    if p <= callLimit(v.trucoLevel) then return nil end
    return "T", string.format("cantá %s. Tu chance de ganar la mano es %s: si el rival quiere, vale %s; si no quiere, te llevás %s.",
        v.nextTruco, chanceWord(p), points(v.trucoLevel + 1), points(v.trucoLevel))
end

local function adviseCard(v, s)
    local slot = chooseCard(s, ADVICE_SAMPLES)
    local id = v.hand[slot]
    local rank, best, bestId = Cards.Rank(id), 0, nil
    for i, r in ipairs(s.ranks) do
        if r > best then best, bestId = r, s.ids[i] end
    end
    local first = s.results[1]
    local why
    if #s.ids == 1 then
        why = "Es la única carta que te queda."
    elseif s.onTable then
        local rival = "al " .. Cards.Name(v.oppPlayed[#v.oppPlayed])
        if rank > s.onTable then
            why = "Le gana " .. rival .. "."
            if first == 2 then
                why = why .. " Perdiste la primera, así que esta la tenés que ganar."
            elseif best > rank then
                why = why .. " Con esa alcanza, y te guardás el " .. Cards.Name(bestId) .. "."
            end
        elseif rank == s.onTable then
            why = "Empata (eso se llama parda)."
            if first == 1 then
                why = why .. " Como ganaste la primera, con empatar ganás la mano."
            elseif not first then
                why = why .. " Entonces gana la mano el que gane la próxima baza."
            end
        elseif best > s.onTable then
            why = "Podrías ganar esta baza, pero conviene guardar el " .. Cards.Name(bestId) .. " para después."
        elseif first == 2 or first == 0 then
            why = "Ninguna de tus cartas le gana " .. rival .. ": esta mano ya está perdida."
        else
            why = "Ninguna de tus cartas le gana " .. rival .. ": tirá una floja y guardá la mejor."
        end
    elseif first == 0 then
        why = "La primera fue parda (empate): el que gana esta baza se lleva la mano."
    elseif first == 1 then
        why = "Ganaste la primera: si ganás o empatás esta, te llevás la mano."
        if best > rank then why = why .. " Y te guardás el " .. Cards.Name(bestId) .. " para la última." end
    elseif rank == best then
        why = "Es tu mejor carta. Ganar la primera baza ayuda mucho: si después hay un empate, ganás vos."
    else
        why = "Empezás sin mostrar tu mejor carta, el " .. Cards.Name(bestId) .. "."
    end
    return slot, "jugá el " .. Cards.Name(id) .. ". " .. why
end

-- Devuelve código de acción, argumento y explicación.
function Bot.Advise(v)
    local function can(code) return string.find(v.allowed, code, 1, true) ~= nil end
    if v.allowed == "" then return nil end
    local s = readView(v)
    local env = Cards.Envido(s.all)
    local detail = envidoDetail(s.all, env)
    local code, why
    if v.pending ~= "" and not LEVEL[v.pending] then
        code, why = adviseEnvidoAnswer(v, can, env, detail)
        return code, nil, why
    end
    code, why = adviseEnvidoOpen(v, can, env, detail)
    if not code then
        if v.pending ~= "" then
            code, why = adviseTrucoAnswer(v, can, s)
        else
            code, why = adviseTrucoOpen(v, can, s)
        end
    end
    if code then return code, nil, why end
    local slot
    slot, why = adviseCard(v, s)
    if can("E") then why = why .. " No cantes Envido: tenés " .. detail .. ", es poco." end
    return "P", slot, why
end
