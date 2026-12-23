-- Comunicación entre los dos jugadores por mensajes de addon (WHISPER).
-- El que invita es el anfitrión: baraja, valida y resuelve todo.
-- El invitado solo envía acciones y recibe el estado visible.
--
-- Mensajes:  INV:<version>[:<modo>]  ACC[:<modo>]  REJ  BUSY  BYE[:T]  PING  PONG
--            (modo: nada = Truco, R = Truco clasificatorio, P = póker,
--             PR = póker clasificatorio; BYE:T = se te dio por desconectado)
--            ACT:<codigo>:<arg>   (invitado -> anfitrión)
--            ST:<vista>           (anfitrión -> invitado)
--            LOG:<texto>          (anfitrión -> invitado)
--            CANCEL               (quien invitó se arrepintió o venció el plazo)
--
-- Contra la máquina la sesión es de anfitrión con bot = true y no se envía nada.
local T = Truco
local Comm = {}
T.Comm = Comm

local PREFIX = "TRUCO"
local INVITE_TIMEOUT = 60
local PING_INTERVAL = 15
local CONNECTION_TIMEOUT = 75
local NEXT_ROUND_DELAY = 3
local BOT_NAME = "La Máquina"

-- Lo que cambia de un juego a otro. engine, bot y ui son nombres de módulos de T.
local GAMES = {
    truco = {
        engine = "Game", bot = "Bot", ui = "UI", mode = "",
        new = function(n1, n2, log, ranked)
            return T.Game.New(n1, n2, log, ranked and T.RANKED_POINTS or T.WIN_POINTS)
        end,
        describe = function(ranked)
            return ranked and "una |cffffcc00clasificatoria|r de Truco, a " .. T.RANKED_POINTS .. " puntos"
                or "al Truco, a " .. T.WIN_POINTS .. " puntos"
        end,
        missing = "sin clasificatoria",
    },
    poker = {
        engine = "PokerGame", bot = "PokerBot", ui = "PokerUI", mode = "P",
        new = function(n1, n2, log, ranked) return T.PokerGame.New(n1, n2, log, ranked) end,
        describe = function(ranked)
            return (ranked and "una |cffffcc00clasificatoria|r de" or "al") .. " póker (Texas Hold'em)"
        end,
        missing = "sin póker",
    },
}

local function modeOf(kind, ranked)
    return GAMES[kind].mode .. (ranked and "R" or "")
end

local function engineOf(s) return T[GAMES[s.kind].engine] end
local function uiOf(s) return T[GAMES[s.kind].ui] end

-- Ventana del juego (el de la partida en curso si no se indica).
function Comm.UI(kind)
    return uiOf(kind and { kind = kind } or Comm.session or { kind = "truco" })
end

-- Muestra la mesa de la partida nueva y oculta la del otro juego.
local function openTable(s)
    for _, g in pairs(GAMES) do
        local f = T[g.ui].frame
        if f and T[g.ui] ~= uiOf(s) then f:Hide() end
    end
    uiOf(s):StartSession(s.opp, s.ranked)
end

Comm.session = nil       -- { kind, role = "host"|"guest", opp, game, lastSeen, ... }
Comm.inviting = nil      -- { name, timer }
Comm.pendingInvite = nil -- nombre de quien nos invitó
Comm.pendingKind = "truco" -- a qué juego
Comm.pendingRanked = false -- y si es a una clasificatoria
Comm.timedOut = nil      -- último rival de clasificatoria dado por desconectado

local function norm(name)
    name = string.match(name or "", "^([^%-]+)") or ""
    return string.lower(name)
end

local function me()
    return UnitName("player")
end

function Comm.Send(target, msg)
    if string.len(msg) > 250 then msg = string.sub(msg, 1, 250) end
    SendAddonMessage(PREFIX, msg, "WHISPER", target)
end

---------------------------------------------------------------------------
-- Invitaciones
---------------------------------------------------------------------------
-- Retira la invitación que mandamos, si hay una, y le avisa al otro.
function Comm.CancelInviting()
    local inv = Comm.inviting
    if not inv then return false end
    T.Cancel(inv.timer)
    Comm.inviting = nil
    Comm.Send(inv.name, "CANCEL")
    return true
end

function Comm.Invite(name, ranked, kind)
    kind = kind or "truco"
    if Comm.session then
        T.Print("Ya estás en una partida. Usá /truco abandonar para salir.")
        return
    end
    if norm(name) == norm(me()) then
        T.Print("No podés jugar contra vos mismo.")
        return
    end
    Comm.CancelInviting()
    Comm.inviting = {
        name = name,
        kind = kind,
        ranked = ranked or false,
        timer = T.After(INVITE_TIMEOUT, function()
            if Comm.inviting then
                T.Print(Comm.inviting.name .. " no respondió (¿tiene el addon instalado?).")
                Comm.CancelInviting()
            end
        end),
    }
    local mode = modeOf(kind, ranked)
    Comm.Send(name, "INV:" .. T.VERSION .. (mode ~= "" and ":" .. mode or ""))
    T.Print("Invitación " .. (ranked and "a una clasificatoria " or "") .. (kind == "poker" and "de póker " or "") .. "enviada a " .. name .. ". Esperando respuesta...")
end

function Comm.AcceptInvite(name)
    if Comm.pendingInvite ~= name then return end
    Comm.pendingInvite = nil
    if Comm.session then
        Comm.Send(name, "BUSY")
        T.Print("Ya estás en una partida. Usá /truco abandonar para salir.")
        return
    end
    Comm.CancelInviting()
    local mode = modeOf(Comm.pendingKind, Comm.pendingRanked)
    Comm.Send(name, mode ~= "" and "ACC:" .. mode or "ACC")
    local s = {
        kind = Comm.pendingKind, role = "guest", opp = name,
        ranked = Comm.pendingRanked, lastSeen = GetTime(),
    }
    Comm.session = s
    openTable(s)
    uiOf(s):AddLog("Partida aceptada. Esperando el reparto...")
    Comm.StartHeartbeat()
end

function Comm.DeclineInvite(name)
    if Comm.pendingInvite ~= name then return end
    Comm.pendingInvite = nil
    Comm.Send(name, "REJ")
end

function Comm.StartHost(name, ranked, kind)
    local s = { kind = kind, role = "host", opp = name, ranked = ranked, lastSeen = GetTime() }
    s.game = GAMES[kind].new(me(), name, function(text)
        uiOf(s):AddLog(text)
        Comm.Send(name, "LOG:" .. text)
    end, ranked)
    Comm.session = s
    T.Print(name .. " aceptó. ¡A jugar!")
    openTable(s)
    Comm.OpenRanked(s)
    s.game:NewRound()
    Comm.Broadcast()
    Comm.StartHeartbeat()
end

function Comm.StartBot(kind)
    if Comm.session then
        T.Print("Ya estás en una partida. Usá /truco abandonar para salir.")
        return
    end
    Comm.CancelInviting()
    local s = { kind = kind or "truco", role = "host", bot = true, opp = BOT_NAME }
    s.game = GAMES[s.kind].new(me(), BOT_NAME, function(text) uiOf(s):AddLog(text) end)
    Comm.session = s
    openTable(s)
    s.game:NewRound()
    Comm.Broadcast()
end

---------------------------------------------------------------------------
-- Clasificatoria: cada partida empezada se anota una sola vez
---------------------------------------------------------------------------
-- La marca queda guardada: si se sale del juego, Core.lua anota la derrota.
function Comm.OpenRanked(s)
    if not s.ranked or s.started then return end
    s.started = true
    Comm.timedOut = nil
    TrucoDB.rankedOpen = s.opp
    TrucoDB.rankedOpenKind = s.kind
end

-- Devuelve true si la partida se anotó ahora.
function Comm.RecordRanked(s, won)
    if not s.started or s.recorded then return false end
    s.recorded = true
    TrucoDB.rankedOpen, TrucoDB.rankedOpenKind = nil, nil
    T.AddStat(s.kind, "ranked", won)
    return true
end

---------------------------------------------------------------------------
-- Partida
---------------------------------------------------------------------------
function Comm.Broadcast()
    local s = Comm.session
    if not s or s.role ~= "host" then return end
    local g = s.game
    local v = g:View(1)
    v.myName, v.oppName, v.ranked = me(), s.opp, s.ranked
    if not s.bot then Comm.Send(s.opp, "ST:" .. engineOf(s).SerializeView(g:View(2))) end
    uiOf(s):Render(v)
    if g.phase == "roundEnd" and not s.nextTimer then
        s.nextTimer = T.After(g.roundDelay or NEXT_ROUND_DELAY, function()
            s.nextTimer = nil
            if Comm.session == s then
                g:NewRound()
                Comm.Broadcast()
            end
        end)
    end
    if s.bot and g:ActivePlayer() == 2 and not s.botTimer then
        s.botTimer = T.After(1 + math.random(), function()
            s.botTimer = nil
            if Comm.session == s then Comm.HostAct(2, T[GAMES[s.kind].bot].Decide(g:View(2))) end
        end)
    end
    Comm.CheckGameOver(v)
end

function Comm.HostAct(p, code, arg)
    local s = Comm.session
    local ok, err = s.game:Act(p, code, arg)
    if ok then
        Comm.Broadcast()
    elseif p == 1 then
        T.Print(err)
    elseif not s.bot then
        -- El invitado bloqueó sus botones al actuar: se le reenvía el estado.
        Comm.Send(s.opp, "ST:" .. engineOf(s).SerializeView(s.game:View(2)))
    end
end

-- Acción del jugador local (botón o carta).
function Comm.DoAction(code, arg)
    local s = Comm.session
    if not s then return end
    if s.role == "host" then
        Comm.HostAct(1, code, arg)
    else
        Comm.Send(s.opp, "ACT:" .. code .. ":" .. tostring(arg or ""))
        uiOf(s):Lock()
    end
end

function Comm.CheckGameOver(v)
    local s = Comm.session
    if not s or v.phase ~= "gameOver" or s.over then return end
    s.over = true
    local win = v.winner == "me"
    if s.ranked then
        Comm.RecordRanked(s, win)
    else
        T.AddStat(s.kind, s.bot and "bot" or "", win)
    end
    if win then
        T.Print("|cff00ff00¡Ganaste la partida contra " .. s.opp .. "!|r")
    else
        T.Print("|cffff4444Perdiste la partida contra " .. s.opp .. ".|r")
    end
    Comm.EndSession(false)
end

function Comm.EndSession(sendBye)
    local s = Comm.session
    if not s then return end
    if sendBye and not s.bot then Comm.Send(s.opp, "BYE") end
    T.Cancel(s.nextTimer)
    T.Cancel(s.pingTimer)
    T.Cancel(s.botTimer)
    Comm.session = nil
    uiOf(s):EndSession()
end

function Comm.Leave()
    if Comm.session then
        T.Print("Abandonaste la partida.")
        if Comm.RecordRanked(Comm.session, false) then
            T.Print("La clasificatoria cuenta como perdida.")
        end
        Comm.EndSession(true)
    elseif Comm.CancelInviting() then
        T.Print("Invitación cancelada.")
    else
        T.Print("No estás en ninguna partida.")
    end
end

function Comm.StartHeartbeat()
    local s = Comm.session
    local function beat()
        if Comm.session ~= s then return end
        local now = GetTime()
        -- Si el que se congeló fue nuestro cliente (pantalla de carga), el
        -- silencio no es culpa del rival: se vuelve a esperar.
        if now - s.lastBeat > PING_INTERVAL * 2 then s.lastSeen = now end
        s.lastBeat = now
        if now - s.lastSeen > CONNECTION_TIMEOUT then
            T.Print("Se perdió la conexión con " .. s.opp .. ". Partida terminada.")
            if Comm.RecordRanked(s, true) then
                Comm.timedOut = norm(s.opp)
                T.Print("|cff00ff00La clasificatoria cuenta como ganada.|r")
            end
            Comm.EndSession(false)
            return
        end
        Comm.Send(s.opp, "PING")
        s.pingTimer = T.After(PING_INTERVAL, beat)
    end
    s.lastBeat = GetTime()
    s.pingTimer = T.After(PING_INTERVAL, beat)
end

---------------------------------------------------------------------------
-- Recepción
---------------------------------------------------------------------------
local function onMessage(prefix, msg, channel, sender)
    if prefix ~= PREFIX or channel ~= "WHISPER" then return end
    local cmd, rest = string.match(msg, "^(%u+):?(.*)$")
    if not cmd then return end

    if cmd == "INV" then
        local version, mode = string.match(rest, "^([^:]*):?(.*)$")
        local kind = string.sub(mode, 1, 1) == "P" and "poker" or "truco"
        local ranked = mode == modeOf(kind, true)
        if Comm.pendingInvite and norm(Comm.pendingInvite) == norm(sender) then
            -- La misma persona invita de nuevo: el cartel ya está en pantalla,
            -- salvo que haya cambiado el tipo de partida.
            if ranked == Comm.pendingRanked and kind == Comm.pendingKind then return end
            Comm.pendingInvite = nil
            StaticPopup_Hide("TRUCO_INVITE")
        end
        if Comm.session or Comm.pendingInvite then
            Comm.Send(sender, "BUSY")
            T.Print(sender .. " te invitó a jugar, pero estás ocupado.")
            return
        end
        if version ~= T.VERSION then
            T.Print(sender .. " usa otra versión del addon (" .. version .. "). Puede haber problemas.")
        end
        Comm.pendingInvite = sender
        Comm.pendingKind, Comm.pendingRanked = kind, ranked
        if not StaticPopup_Show("TRUCO_INVITE", sender, GAMES[kind].describe(ranked), sender) then
            Comm.pendingInvite = nil
            Comm.Send(sender, "BUSY")
        end
        return
    elseif cmd == "CANCEL" then
        if Comm.pendingInvite and norm(Comm.pendingInvite) == norm(sender) then
            Comm.pendingInvite = nil
            StaticPopup_Hide("TRUCO_INVITE")
            T.Print(sender .. " canceló la invitación.")
        end
        return
    elseif cmd == "ACC" or cmd == "REJ" or cmd == "BUSY" then
        local inv = Comm.inviting
        if not inv or norm(inv.name) ~= norm(sender) then
            -- Aceptó una invitación que ya no existe.
            if cmd == "ACC" then Comm.Send(sender, "BYE") end
            return
        end
        T.Cancel(inv.timer)
        Comm.inviting = nil
        if cmd == "ACC" then
            if Comm.session then Comm.Send(sender, "BYE") return end
            if rest ~= modeOf(inv.kind, inv.ranked) then
                -- Antes de la 1.3 no había clasificatoria; antes de la 1.4, póker.
                Comm.Send(sender, "BYE")
                T.Print(sender .. " tiene una versión del addon " .. GAMES[inv.kind].missing .. ". Tiene que actualizarlo.")
                return
            end
            Comm.StartHost(sender, inv.ranked, inv.kind)
        elseif cmd == "REJ" then
            T.Print(sender .. " rechazó la invitación.")
        else
            T.Print(sender .. " está ocupado en otra partida.")
        end
        return
    end

    local s = Comm.session
    if not s or s.bot or norm(sender) ~= norm(s.opp) then
        -- Cree que sigue en partida con nosotros (p. ej. hicimos /reload).
        -- Nunca se responde a un BYE, para no entrar en un bucle.
        if cmd == "PING" or cmd == "ACT" or cmd == "ST" then
            Comm.Send(sender, Comm.timedOut == norm(sender) and "BYE:T" or "BYE")
        end
        return
    end
    s.lastSeen = GetTime()

    if cmd == "BYE" then
        if rest == "T" then
            T.Print("Se cortó tu conexión y " .. s.opp .. " ya no está en la partida.")
            if Comm.RecordRanked(s, false) then T.Print("La clasificatoria cuenta como perdida.") end
        else
            T.Print(s.opp .. " abandonó la partida.")
            uiOf(s):AddLog(s.opp .. " abandonó la partida.")
            if Comm.RecordRanked(s, true) then
                T.Print("|cff00ff00La clasificatoria cuenta como ganada.|r")
            end
        end
        Comm.EndSession(false)
    elseif cmd == "PING" then
        Comm.Send(s.opp, "PONG")
    elseif cmd == "ST" and s.role == "guest" then
        local v = engineOf(s).DeserializeView(rest)
        if not v then return end
        v.myName, v.oppName, v.ranked = me(), s.opp, s.ranked
        Comm.OpenRanked(s)
        uiOf(s):Render(v)
        Comm.CheckGameOver(v)
    elseif cmd == "LOG" and s.role == "guest" then
        uiOf(s):AddLog(rest)
    elseif cmd == "ACT" and s.role == "host" then
        local code, arg = string.match(rest, "^(%u):?(.*)$")
        if code then Comm.HostAct(2, code, arg) end
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:SetScript("OnEvent", function(self, event, prefix, msg, channel, sender)
    onMessage(prefix, msg, channel, sender)
end)

StaticPopupDialogs["TRUCO_INVITE"] = {
    text = "%s te invita a jugar %s. ¿Aceptás?",
    button1 = "Aceptar",
    button2 = "Rechazar",
    OnAccept = function(self, data) Comm.AcceptInvite(data) end,
    OnCancel = function(self, data) Comm.DeclineInvite(data) end,
    timeout = INVITE_TIMEOUT - 5,
    whileDead = 1,
    hideOnEscape = 1,
}
