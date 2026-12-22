-- Comunicación entre los dos jugadores por mensajes de addon (WHISPER).
-- El que invita es el anfitrión: baraja, valida y resuelve todo.
-- El invitado solo envía acciones y recibe el estado visible.
--
-- Mensajes:  INV:<version>  ACC  REJ  BUSY  BYE  PING  PONG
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

Comm.session = nil       -- { role = "host"|"guest", opp, game, lastSeen, ... }
Comm.inviting = nil      -- { name, timer }
Comm.pendingInvite = nil -- nombre de quien nos invitó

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

function Comm.Invite(name)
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
        timer = T.After(INVITE_TIMEOUT, function()
            if Comm.inviting then
                T.Print(Comm.inviting.name .. " no respondió (¿tiene el addon instalado?).")
                Comm.CancelInviting()
            end
        end),
    }
    Comm.Send(name, "INV:" .. T.VERSION)
    T.Print("Invitación enviada a " .. name .. ". Esperando respuesta...")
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
    Comm.Send(name, "ACC")
    Comm.session = { role = "guest", opp = name, lastSeen = GetTime() }
    T.UI:StartSession(name)
    T.UI:AddLog("Partida aceptada. Esperando el reparto...")
    Comm.StartHeartbeat()
end

function Comm.DeclineInvite(name)
    if Comm.pendingInvite ~= name then return end
    Comm.pendingInvite = nil
    Comm.Send(name, "REJ")
end

function Comm.StartHost(name)
    local s = { role = "host", opp = name, lastSeen = GetTime() }
    s.game = T.Game.New(me(), name, function(text)
        T.UI:AddLog(text)
        Comm.Send(name, "LOG:" .. text)
    end)
    Comm.session = s
    T.Print(name .. " aceptó. ¡A jugar!")
    T.UI:StartSession(name)
    s.game:NewRound()
    Comm.Broadcast()
    Comm.StartHeartbeat()
end

function Comm.StartBot()
    if Comm.session then
        T.Print("Ya estás en una partida. Usá /truco abandonar para salir.")
        return
    end
    Comm.CancelInviting()
    local s = { role = "host", bot = true, opp = BOT_NAME }
    s.game = T.Game.New(me(), BOT_NAME, function(text) T.UI:AddLog(text) end)
    Comm.session = s
    T.UI:StartSession(BOT_NAME, true)
    s.game:NewRound()
    Comm.Broadcast()
end

---------------------------------------------------------------------------
-- Partida
---------------------------------------------------------------------------
function Comm.Broadcast()
    local s = Comm.session
    if not s or s.role ~= "host" then return end
    local g = s.game
    local v = g:View(1)
    v.myName, v.oppName = me(), s.opp
    if not s.bot then Comm.Send(s.opp, "ST:" .. T.Game.SerializeView(g:View(2))) end
    T.UI:Render(v)
    if g.phase == "roundEnd" and not s.nextTimer then
        s.nextTimer = T.After(NEXT_ROUND_DELAY, function()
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
            if Comm.session == s then Comm.HostAct(2, T.Bot.Decide(g:View(2))) end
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
        Comm.Send(s.opp, "ST:" .. T.Game.SerializeView(s.game:View(2)))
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
        T.UI:Lock()
    end
end

function Comm.CheckGameOver(v)
    local s = Comm.session
    if not s or v.phase ~= "gameOver" or s.over then return end
    s.over = true
    local won, lost = "wins", "losses"
    if s.bot then won, lost = "botWins", "botLosses" end
    if v.winner == "me" then
        TrucoDB[won] = TrucoDB[won] + 1
        T.Print("|cff00ff00¡Ganaste la partida contra " .. s.opp .. "!|r")
    else
        TrucoDB[lost] = TrucoDB[lost] + 1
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
    T.UI:EndSession()
end

function Comm.Leave()
    if Comm.session then
        T.Print("Abandonaste la partida.")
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
        if GetTime() - s.lastSeen > CONNECTION_TIMEOUT then
            T.Print("Se perdió la conexión con " .. s.opp .. ". Partida terminada.")
            Comm.EndSession(false)
            return
        end
        Comm.Send(s.opp, "PING")
        s.pingTimer = T.After(PING_INTERVAL, beat)
    end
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
        -- La misma persona invita de nuevo: el cartel ya está en pantalla.
        if Comm.pendingInvite and norm(Comm.pendingInvite) == norm(sender) then return end
        if Comm.session or Comm.pendingInvite then
            Comm.Send(sender, "BUSY")
            T.Print(sender .. " te invitó a jugar, pero estás ocupado.")
            return
        end
        if rest ~= T.VERSION then
            T.Print(sender .. " usa otra versión del addon (" .. rest .. "). Puede haber problemas.")
        end
        Comm.pendingInvite = sender
        if not StaticPopup_Show("TRUCO_INVITE", sender, nil, sender) then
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
            Comm.StartHost(sender)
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
        if cmd == "PING" or cmd == "ACT" or cmd == "ST" then Comm.Send(sender, "BYE") end
        return
    end
    s.lastSeen = GetTime()

    if cmd == "BYE" then
        T.Print(s.opp .. " abandonó la partida.")
        T.UI:AddLog(s.opp .. " abandonó la partida.")
        Comm.EndSession(false)
    elseif cmd == "PING" then
        Comm.Send(s.opp, "PONG")
    elseif cmd == "ST" and s.role == "guest" then
        local v = T.Game.DeserializeView(rest)
        if not v then return end
        v.myName, v.oppName = me(), s.opp
        T.UI:Render(v)
        Comm.CheckGameOver(v)
    elseif cmd == "LOG" and s.role == "guest" then
        T.UI:AddLog(rest)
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
    text = "%s te invita a jugar al Truco. ¿Aceptás?",
    button1 = "Aceptar",
    button2 = "Rechazar",
    OnAccept = function(self, data) Comm.AcceptInvite(data) end,
    OnCancel = function(self, data) Comm.DeclineInvite(data) end,
    timeout = INVITE_TIMEOUT - 5,
    whileDead = 1,
    hideOnEscape = 1,
}
