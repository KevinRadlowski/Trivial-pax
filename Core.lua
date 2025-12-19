local ADDON = "WowTrivia"
WowTrivia = LibStub("AceAddon-3.0"):NewAddon(ADDON, "AceEvent-3.0", "AceComm-3.0")

local WT = WowTrivia

-- Debug helper (no-op par défaut)
local function D(...)
    if not WT or not WT.debugNet then
        return
    end
    local msg = ""
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        msg = msg .. (i > 1 and " " or "") .. tostring(v)
    end
    print("|cff00c8ff[WT-DBG]|r " .. msg)
end

WT.state = "IDLE"
WT.sessionId = nil
WT.isHost = false

WT.settings = {
    questionsCount = 10,

    timeLimitMode = "TIMED", -- NEW: "TIMED" | "UNTIMED"
    duration = 15, -- seconds, utilisé si TIMED
    revealDelay = 3,

    scoring = {
        enabled = true,
        base = 500,
        bonus = 500, -- speed bonus (déjà utilisé chez toi)
        wrong = 0,
        noAnswer = 0
    },

    streak = { -- NEW
        enabled = false,
        every = 3,
        bonus = 150
    },

    lives = { -- NEW
        enabled = false,
        count = 3
    },

    categories = { -- NEW (optionnel, tu peux mettre enabled=false au départ)
        enabled = false,
        selected = {}
    }
}

WT.game = {
    round = 0,
    currentQuestion = nil,
    answered = {},
    answers = {},
    scores = {},
    players = {},
    questionStart = 0,
    questionEnd = 0
}

WT.ready = false
WT.readyMap = {}
WT.countdown = {
    active = false,
    left = 0
}
WT.hostName = nil

WT.lastHostSeen = 0
WT.lastSnapshot = nil
WT._hbTicker = nil
WT._watchTicker = nil
WT._takeoverLock = false -- anti double takeover

WT.startAcks = {}
WT.awaitingStartAck = false
WT.startAckDeadline = 0
WT._startAckTicker = nil

WT.syncGraceUntil = 0
WT.lastSyncReqAt = 0

-- Réseau / synchro
WT.NET_LEAD_SECONDS = 0

WT.HB_INTERVAL = 3.5 -- heartbeat plus lent (évite le throttle)
WT.LOBBY_BROADCAST_COOLDOWN = 0.7 -- anti-spam lobby si besoin
WT._lastLobbyBroadcastAt = 0
-- Failsafe: en mode illimité, on ne veut pas rester bloqué si un joueur /reload ou AFK
WT.UNTIMED_FAILSAFE_SECONDS = 35 -- ajuste (30-45 recommandé)

WT._afterRevealTimer = nil
WT._revealLock = false

local function Now()
    return GetTime()
end

function WT:NormName(name)
    return Ambiguate(name or "", "short")
end

function WT:NormShort(name)
    return self:NormName(name) -- Ambiguate(..., "short")
end

function WT:NormalizePlayers(players)
    local out, seen = {}, {}
    players = players or {}
    for _, n in ipairs(players) do
        local full = self:FullName(n)
        if full and full ~= "" and not seen[full] then
            seen[full] = true
            out[#out + 1] = full
        end
    end
    table.sort(out)
    return out
end

function WT:OnPlayerLogout()
    WowTriviaDB = WowTriviaDB or {}
    WowTriviaDB.runtime = WowTriviaDB.runtime or {}

    -- On sauvegarde uniquement si on est host et en session active
    if self.isHost and self.sessionId and (self.state == "LOBBY" or self.state == "RUNNING") then
        WowTriviaDB.runtime.lastHost = GetUnitName("player", true) or UnitName("player")
        WowTriviaDB.runtime.savedAtServer = GetServerTime()
        WowTriviaDB.runtime.snapshot = self:BuildSyncState() -- FULL snapshot ici (OK, c'est local)
    else
        WowTriviaDB.runtime.snapshot = nil
        WowTriviaDB.runtime.savedAtServer = nil
        WowTriviaDB.runtime.lastHost = nil
    end
end

function WT:OnInitialize()
    self:RegisterEvent("PLAYER_LOGOUT", "OnPlayerLogout")

    WowTriviaDB = WowTriviaDB or {
        stats = {},
        settings = {},
        minimap = {
            hide = false
        },
        runtime = {}
    }

    -- Sécu : si la table existe mais minimap manque
    WowTriviaDB.minimap = WowTriviaDB.minimap or {
        hide = false
    }

    self:InitNetwork()
    self:InitUI()

    -- IMPORTANT: minimap icon
    self:InitMinimapIcon()

    self:StartHostWatchdog()

    -- Reprise host snapshot (si besoin)
    C_Timer.After(0.5, function()
        local rt = WowTriviaDB and WowTriviaDB.runtime
        if not rt or not rt.snapshot or not rt.savedAtServer then
            return
        end
        if (GetServerTime() - rt.savedAtServer) > 120 then
            rt.snapshot = nil
            return
        end

        local meFull = GetUnitName("player", true) or UnitName("player")
        if rt.lastHost and rt.lastHost == meFull then
            WT:BecomeHostTakeover(rt.snapshot)
            rt.snapshot = nil
            rt.savedAtServer = nil
            rt.lastHost = nil
        end
    end)

    -- Reclaim auto (optionnel)
    C_Timer.After(2.0, function()
        local rt = WowTriviaDB and WowTriviaDB.runtime
        local meFull = GetUnitName("player", true) or UnitName("player")
        if WT and not WT.isHost and WT.sessionId and rt and rt.lastHost == meFull then
            WT:RequestHostReclaim()
        end
    end)

    -- Auto-resync après /reload (si on n'est pas host)
    C_Timer.After(1.5, function()
        if WT and not WT.isHost and WT.sessionId and WT.state ~= "IDLE" then
            WT:RequestSync()
        end
    end)

    SLASH_WOWTRIVIA1 = "/wt"
    SlashCmdList["WOWTRIVIA"] = function(msg)
        WT:HandleSlash(msg)
    end

    print("|cffffd200WowTrivia|r chargé. /wt host | /wt join | /wt start | /wt lobby | /wt hide | /wt minimap")
end

function WT:StopClientCountdownTicker()
    if self._clientCountTicker then
        self._clientCountTicker:Cancel()
        self._clientCountTicker = nil
    end
end

function WT:FullName(name)
    -- name peut être déjà "Name-Realm". GetUnitName("player", true) renvoie souvent full.
    if not name or name == "" then
        return nil
    end
    -- Si le nom ne contient pas de realm, on laisse tel quel (solo / vieux cas)
    return name
end

function WT:ShortName(full)
    return Ambiguate(full or "", "short")
end

function WT:KeyName(name)
    -- Clé interne : fullName
    return self:FullName(name)
end

function WT:HandleSlash(msg)
    msg = (msg or ""):lower()

    if msg == "host" then
        WT._forceLobbyHidden = nil
        self:BecomeHost()

    elseif msg == "join" then
        self:Join()

    elseif msg == "start" then
        self:HostStartGame()

    elseif msg == "score" then
        self.UI:ShowScoreboard(self.game.scores, self.game.players)

    elseif msg == "stop" then
        self:HostStopGame()

    elseif msg == "lobby" or msg == "show" then
        WT._forceLobbyHidden = nil -- autorise réouverture manuelle
        self.UI:ShowLobby()

    elseif msg == "hide" or msg == "close" then
        -- IMPORTANT : kill switch unique
        if self.UI and self.UI.HideAll then
            self.UI:HideAll(true)
        else
            -- fallback si jamais
            self.UI:HideLobby(true)
            if self.UI and self.UI.HideQuestion then
                self.UI:HideQuestion()
            end
        end

    elseif msg == "sync" then
        self:RequestSync()

    elseif msg == "reset" then
        WT:HardReset()
        return

    elseif msg == "history" then
        local h = WowTriviaDB and WowTriviaDB.history or {}
        if #h == 0 then
            print("|cffffd200WowTrivia|r Historique vide.")
            return
        end

        local function SortScores(scores, players)
            local list = {}
            players = players or {}
            scores = scores or {}
            for _, p in ipairs(players) do
                list[#list + 1] = {
                    name = p,
                    score = tonumber(scores[p] or 0) or 0
                }
            end
            table.sort(list, function(a, b)
                if a.score == b.score then
                    return a.name < b.name
                end
                return a.score > b.score
            end)
            return list
        end

        print("|cffffd200WowTrivia|r Dernières parties (max 10) :")
        for i = 1, math.min(#h, 10) do
            local e = h[i]
            local when = e.endedAtServer and date("%d/%m %H:%M", e.endedAtServer) or "?"
            local sid = e.sessionId or "-"
            local pcount = e.players and #e.players or 0

            local list = SortScores(e.scores, e.players)
            local function fmt(k)
                local row = list[k]
                if not row then
                    return "-"
                end
                return string.format("%s (%d)", WT:ShortName(row.name), row.score)
            end

            print(string.format("  %d) %s | Session %s | %d joueurs | Top3: %s / %s / %s", i, when, sid, pcount, fmt(1),
                fmt(2), fmt(3)))
        end

    elseif msg == "minimap" then
        WowTriviaDB.minimap = WowTriviaDB.minimap or {
            hide = false
        }
        WowTriviaDB.minimap.hide = not WowTriviaDB.minimap.hide
        local icon = LibStub("LibDBIcon-1.0", true)
        if icon then
            if WowTriviaDB.minimap.hide then
                icon:Hide("WowTrivia")
            else
                icon:Show("WowTrivia")
            end
        end
        print("|cffffd200WowTrivia|r minimap icon: " .. (WowTriviaDB.minimap.hide and "OFF" or "ON"))

    elseif msg == "debug" then
        WT.debugNet = not WT.debugNet
        print("|cffffd200WowTrivia|r debugNet = " .. tostring(WT.debugNet))

    else
        print("|cffffd200WowTrivia|r commandes:")
        print("/wt host  - devenir host")
        print("/wt join  - rejoindre")
        print("/wt start - lancer (host)")
        print("/wt stop  - arrêter (host)")
        print("/wt score - scoreboard")
        print("/wt lobby - afficher lobby")
        print("/wt hide  - cacher TOUT (lobby + question + scores)")
        print("/wt sync  - resync depuis le host (si /reload)")
        print("/wt history - afficher l'historique (10 dernières)")
        print("/wt debug - toggle debug réseau")
    end
end

function WT:GetChannel()
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) or IsInRaid(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    end
    if IsInRaid() then
        return "RAID"
    end
    if IsInGroup() then
        return "PARTY"
    end
    return "WHISPER"
end

function WT:HardReset()
    print("|cffFF5555[WT]|r RESET COMPLET EN COURS...")
    self.isResetting = true
    -- 1) Stop timers / tickers
    if self._hbTicker then
        self._hbTicker:Cancel()
        self._hbTicker = nil
    end
    if self._lobbyTicker then
        self._lobbyTicker:Cancel()
        self._lobbyTicker = nil
    end
    if self._watchTicker then
        self._watchTicker:Cancel()
        self._watchTicker = nil
    end
    if self._countTicker then
        self._countTicker:Cancel()
        self._countTicker = nil
    end
    if self._endTimer then
        self._endTimer:Cancel()
        self._endTimer = nil
    end
    if self._helloTicker then
        self._helloTicker:Cancel()
        self._helloTicker = nil
    end
    if self._startAckTicker then
        self._startAckTicker:Cancel()
        self._startAckTicker = nil
    end
    -- 2) Quitte proprement la session
    if self.sessionId then
        if self.isHost then
            self:Broadcast("END", {
                sessionId = self.sessionId
            }, "ALERT")
        else
            self:SendComm("LEAVE", {
                sessionId = self.sessionId
            }, self:GetChannel())
        end
    end

    -- 3) Reset runtime
    self.sessionId = nil
    self.state = "IDLE"
    self.isHost = false
    self.hostName = nil
    self.hostFull = nil
    self.lastSnapshot = nil
    self.lastHB = nil
    self.countdown = {
        active = false,
        left = 0
    }

    self.game = {
        round = 0,
        players = {},
        scores = {},
        answers = {},
        currentQuestion = nil,
        questionStart = nil,
        questionEnd = nil,
        questionStartServer = nil,
        questionEndServer = nil
    }

    -- 4) Reset SavedVariables runtime (anti reload loop)
    if WowTriviaDB and WowTriviaDB.runtime then
        WowTriviaDB.runtime.snapshot = nil
        WowTriviaDB.runtime.savedAtServer = nil
        WowTriviaDB.runtime.lastHost = nil
    end

    -- 5) UI cleanup
    if self.UI then
        if self.UI.HideAll then
            self.UI:HideAll()
        end
        if self.UI.Reset then
            self.UI:Reset()
        end
    end

    print("|cff55FF55[WT]|r RESET TERMINÉ. WT est clean.")
    self.isResetting = false

    -- 6) Optionnel : proposer reload propre
    print("|cffAAAAAAAstuce:|r si un bug persiste côté UI, fais un |cffFFD700/reload|r (une seule fois).")
end

function WT:GetGroupPlayers()
    local tmp = {}

    local function addRaw(name)
        local full = self:FullName(name)
        if full and full ~= "" then
            tmp[#tmp + 1] = full
        end
    end

    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local name = GetRaidRosterInfo(i)
            if name then
                -- GetRaidRosterInfo renvoie souvent short, mais FullName() ne casse rien
                addRaw(name)
            end
        end
    elseif IsInGroup() then
        addRaw(GetUnitName("player", true) or UnitName("player"))
        for i = 1, GetNumSubgroupMembers() do
            addRaw(GetUnitName("party" .. i, true) or UnitName("party" .. i))
        end
    else
        addRaw(GetUnitName("player", true) or UnitName("player"))
    end

    return self:NormalizePlayers(tmp)
end

function WT:BecomeHost()
    self.isHost = true
    self.state = "LOBBY"
    self.sessionId = "S" .. math.floor(Now() * 1000) .. "-" .. math.random(1000, 9999)

    self.game.players = self:GetGroupPlayers()
    self.game.scores = {}
    for _, p in ipairs(self.game.players) do
        self.game.scores[p] = 0
    end

    self.hostFull = GetUnitName("player", true) or UnitName("player")
    self.hostName = self:ShortName(self.hostFull) -- display only

    self.ready = true
    self.readyMap = {}
    for _, p in ipairs(self.game.players) do
        self.readyMap[p] = false
    end
    self.readyMap[self.hostFull] = true

    self.countdown = {
        active = false,
        left = 0
    }

    print("|cffffd200WowTrivia|r Host activé. Session:", self.sessionId)

    -- Force l'UI lobby à s'ouvrir côté host (et reset les verrous UI)
    WT._forceLobbyHidden = nil
    WT.lobbyHidden = nil
    if self.UI and self.UI.HideAll then
        self.UI:HideAll(false) -- nettoie les autres écrans sans "force"
    end
    if self.UI and self.UI.ShowLobby then
        self.UI:ShowLobby()
    end

    self.UI:UpdateLobbyState(self.game.players, self.readyMap, self.sessionId, true, self.countdown)

    -- Streaks runtime (par joueur)
    self.game.streaks = {}
    for _, p in ipairs(self.game.players or {}) do
        self.game.streaks[p] = {
            count = 0
        }
    end

    self:BroadcastLobbyState("ALERT")

    if self._lobbyTicker then
        self._lobbyTicker:Cancel()
    end

    self:StartHostHeartbeat()

end

function WT:BroadcastLobbyState(priority)
    if not self.isHost or self.state ~= "LOBBY" then
        return
    end
    self:Broadcast("LOBBY_STATE", {
        sessionId = self.sessionId,
        settings = self.settings,
        host = self.hostName,
        hostFull = self.hostFull,
        players = self.game.players,
        readyMap = self.readyMap
    }, priority or "BULK")
end

function WT:BuildSyncState()
    local snapshot = {
        sessionId = self.sessionId,
        state = self.state,
        settings = self.settings,
        host = self.hostName,
        hostFull = self.hostFull,
        players = self.game.players or {},
        readyMap = self.readyMap or {},
        countdown = self.countdown or {
            active = false,
            left = 0
        },
        scores = self.game.scores or {},
        streaks = self.game.streaks or {}
    }
    -- Si RUNNING, on envoie la question courante en "public" (sans correct / explication)
    if self.state == "RUNNING" and self.game.currentQuestion then
        local q = self.game.currentQuestion
        snapshot.currentQ = {
            round = self.game.round,
            total = self.settings.questionsCount or 10,
            timed = (self.settings.timeLimitMode ~= "UNTIMED"),
            duration = (self.settings.timeLimitMode ~= "UNTIMED") and (self.settings.duration or 15) or nil,
            startAtServer = self.game.questionStartServer or GetServerTime(), -- AJOUT
            q = {
                id = q.id,
                question = q.question,
                answers = q.answers
            }

        }

    end

    return snapshot
end

function WT:RequestSync(force)
    local now = GetTime()
    if not force and (now - (self.lastSyncReqAt or 0)) < 6.0 then -- 6s, pas 2s
        return
    end
    self.lastSyncReqAt = now

    if self.isHost then
        return
    end
    if not self.sessionId then
        return
    end

    local target = self:GetHostWhisperTarget()
    local syncPayload = {
        v = 1,
        sessionId = self.sessionId
    }

    if target and target ~= "" then
        -- NORMAL au lieu de ALERT (SYNC n'est pas "urgent", c'est "rattrapage")
        self:SendComm("SYNC_REQ", syncPayload, "WHISPER", target, "NORMAL")
    else
        local ch = self:GetChannel()
        if ch ~= "WHISPER" then
            self:SendComm("SYNC_REQ", syncPayload, ch, nil, "NORMAL")
        else
            self:Broadcast("SYNC_REQ", syncPayload, "NORMAL")
        end
    end
end

function WT:DebouncedLobbyBroadcast(delay)
    if not self.isHost or self.state ~= "LOBBY" then
        return
    end
    delay = delay or 0.35

    if self._lobbyDebounce then
        self._lobbyDebounce:Cancel()
        self._lobbyDebounce = nil
    end

    self._lobbyDebounce = C_Timer.NewTimer(delay, function()
        if WT and WT.isHost and WT.state == "LOBBY" then
            WT:BroadcastLobbyState("BULK")
        end
    end)
end

function WT:Join()
    -- IMPORTANT: ne pas permettre join hors groupe, sinon état zombie + spam
    if not IsInGroup() and not IsInRaid() and
        not (IsInGroup(LE_PARTY_CATEGORY_INSTANCE) or IsInRaid(LE_PARTY_CATEGORY_INSTANCE)) then
        print("|cffff4444WowTrivia|r Tu dois être en groupe ou en raid pour rejoindre une session.")
        self:StopHelloTicker()
        self.state = "IDLE"
        self.sessionId = nil
        return
    end

    self.isHost = false
    self.ready = false
    self.state = "LOBBY"
    self.UI:ShowLobby()
    print("|cffffd200WowTrivia|r Recherche d'une session...")

    self.sessionId = nil
    self.hostName = nil
    self.game.players = {}
    self.readyMap = {}
    self.countdown = {
        active = false,
        left = 0
    }

    self:SendHello()

    if self._helloTicker then
        self._helloTicker:Cancel()
    end
    self._helloTicker = C_Timer.NewTicker(2.5, function()
        if WT.isHost then
            WT._helloTicker:Cancel();
            WT._helloTicker = nil
            return
        end
        if WT.sessionId then
            WT._helloTicker:Cancel();
            WT._helloTicker = nil
            return
        end
        WT:SendHello()
    end)
end

function WT:HostStartGame()
    if not self.isHost then
        print("|cffff4444WowTrivia|r Seul le host peut lancer la partie.")
        return
    end
    if self.state ~= "LOBBY" then
        return
    end

    local players = self.game.players or {}
    local readyMap = self.readyMap or {}

    if #players == 0 then
        print("|cffff4444WowTrivia|r Aucun joueur.")
        return
    end

    for _, p in ipairs(players) do
        if not readyMap[p] then
            print("|cffff4444WowTrivia|r Tous les joueurs ne sont pas prêts.")
            return
        end
    end

    self:HostBeginCountdown(3)
end

function WT:HostBeginCountdown(seconds)
    if not self.isHost then
        return
    end
    seconds = tonumber(seconds) or 3

    self.countdown = {
        active = true,
        left = seconds
    }

    self:Broadcast("COUNTDOWN", {
        sessionId = self.sessionId,
        seconds = seconds,
        startAtServer = GetServerTime()
    }, "ALERT")

    self.UI:UpdateLobbyState(self.game.players, self.readyMap, self.sessionId, true, self.countdown)

    if self._countTicker then
        self._countTicker:Cancel()
    end
    self._countTicker = C_Timer.NewTicker(1, function()
        if not WT.countdown.active then
            return
        end
        WT.countdown.left = WT.countdown.left - 1
        WT.UI:UpdateLobbyState(WT.game.players, WT.readyMap, WT.sessionId, true, WT.countdown)

        if WT.countdown.left <= 0 then
            WT.countdown.active = false
            if WT._countTicker then
                WT._countTicker:Cancel()
            end
            WT:HostStartGameNow()
        end
    end)
end

function WT:HostStartGameNow()
    if not self.isHost then
        return
    end

    self.state = "RUNNING"
    self.game.round = 0
    -- Reset streaks au lancement d'une partie
    self.game.streaks = {}
    for _, p in ipairs(self.game.players or {}) do
        self.game.streaks[p] = {
            count = 0
        }
    end

    -- On ne bloque PLUS le lancement de Q1 sur les ACK
    -- On garde les ACK uniquement pour debug/diagnostic éventuel
    self.awaitingStartAck = true
    self.startAcks = {}
    for _, p in ipairs(self.game.players or {}) do
        self.startAcks[p] = false
    end
    self.startAcks[self.hostFull] = true
    self.startAckDeadline = GetTime() + 2.0 -- réduit (optionnel)

    self:BroadcastCritical("START", {
        sessionId = self.sessionId,
        settings = self.settings,
        startAck = true,
        host = self.hostName,
        hostFull = self.hostFull
    })

    self.UI:HideLobby(true)

    if self._lobbyTicker then
        self._lobbyTicker:Cancel()
        self._lobbyTicker = nil
    end

    -- IMPORTANT : on lance Q1 tout de suite (plus d'attente)
    C_Timer.After(0.05, function()
        if WT and WT.isHost and WT.state == "RUNNING" then
            WT:HostNextQuestion()
        end
    end)

    -- (Optionnel) ticker ACK juste pour arrêter awaitingStartAck après deadline
    if self._startAckTicker then
        self._startAckTicker:Cancel()
        self._startAckTicker = nil
    end
    self._startAckTicker = C_Timer.NewTicker(0.2, function()
        if not WT.isHost or WT.state ~= "RUNNING" then
            return
        end
        if not WT.awaitingStartAck then
            return
        end
        if GetTime() >= (WT.startAckDeadline or 0) then
            WT.awaitingStartAck = false
            if WT._startAckTicker then
                WT._startAckTicker:Cancel()
                WT._startAckTicker = nil
            end
        end
    end)
end

function WT:HostStopGame()
    if not self.isHost then
        return
    end

    -- 1) Stop tous les timers liés à RUNNING / COUNTDOWN / ACK
    if self._afterRevealTimer then
        self._afterRevealTimer:Cancel();
        self._afterRevealTimer = nil
    end
    if self._endTimer then
        self._endTimer:Cancel();
        self._endTimer = nil
    end
    if self._untimedTimer then
        self._untimedTimer:Cancel();
        self._untimedTimer = nil
    end
    if self._countTicker then
        self._countTicker:Cancel();
        self._countTicker = nil
    end
    if self._startAckTicker then
        self._startAckTicker:Cancel();
        self._startAckTicker = nil
    end

    -- 2) Reset flags / locks
    self._revealLock = false
    self.awaitingStartAck = false

    -- 3) Reset countdown (sinon lobby bloqué)
    self.countdown = {
        active = false,
        left = 0
    }

    -- 4) Revenir en LOBBY (IMPORTANT : pas IDLE)
    self.state = "LOBBY"

    -- 5) Reset game runtime
    self.game.round = 0
    self.game.currentQuestion = nil
    self.game.answers = {}
    self.game.answered = {}

    -- Option: reset scores (pour un stop “abandon”)
    self.game.scores = self.game.scores or {}
    for _, p in ipairs(self.game.players or {}) do
        self.game.scores[p] = 0
    end

    -- 6) Reset ready
    self.ready = true
    self.readyMap = self.readyMap or {}
    for _, p in ipairs(self.game.players or {}) do
        self.readyMap[p] = false
    end
    if self.hostFull then
        self.readyMap[self.hostFull] = true
    end

    -- 7) UI host : retour lobby jouable
    WT._forceLobbyHidden = nil
    if self.UI then
        if self.UI.HideAll then
            self.UI:HideAll(false) -- surtout PAS true
        end
        if self.UI.UpdateLobbyState then
            self.UI:UpdateLobbyState(self.game.players, self.readyMap, self.sessionId, true, self.countdown)
        end
        if self.UI.ShowLobby then
            self.UI:ShowLobby()
        end
    end

    -- Reset streaks au stop
    self.game.streaks = {}
    for _, p in ipairs(self.game.players or {}) do
        self.game.streaks[p] = {
            count = 0
        }
    end

    -- 8) Réseau :
    -- On envoie END (pour fermer RUNNING chez les clients),
    -- puis juste après on renvoie un LOBBY_STATE pour les ramener au lobby.
    self:Broadcast("END", {
        sessionId = self.sessionId,
        scores = self.game.scores,
        players = self.game.players
    }, "ALERT")

    C_Timer.After(0.15, function()
        if WT and WT.isHost and WT.state == "LOBBY" then
            WT:BroadcastLobbyState("ALERT")
        end
    end)

    print("|cffffd200WowTrivia|r Partie arrêtée -> retour au lobby.")
end

function WT:HostRematch()
    if not self.isHost then
        print("|cffff4444WowTrivia|r Seul le host peut relancer.")
        return
    end

    -- repasse en lobby
    self.state = "LOBBY"
    self.game.round = 0
    self.game.currentQuestion = nil
    self.game.answers = {}
    self.game.answered = {}

    -- reset scores
    self.game.scores = self.game.scores or {}
    for _, p in ipairs(self.game.players or {}) do
        self.game.scores[p] = 0
    end

    -- reset ready
    self.readyMap = self.readyMap or {}
    for _, p in ipairs(self.game.players or {}) do
        self.readyMap[p] = false
    end
    self.ready = true
    self.readyMap[self.hostFull] = true
    -- reset countdown
    self.countdown = {
        active = false,
        left = 0
    }

    -- stop timers
    if self._endTimer then
        self._endTimer:Cancel();
        self._endTimer = nil
    end
    if self._countTicker then
        self._countTicker:Cancel();
        self._countTicker = nil
    end
    if self._startAckTicker then
        self._startAckTicker:Cancel();
        self._startAckTicker = nil
    end

    -- UI local
    -- UI local
    if self.UI then
        -- NE PAS utiliser force=true ici
        if self.UI.HideAll then
            self.UI:HideAll() -- au lieu de HideAll(true)
        end

        -- sécu : autorise l'affichage du lobby
        WT._forceLobbyHidden = nil

        self.UI:UpdateLobbyState(self.game.players, self.readyMap, self.sessionId, true, self.countdown)
        self.UI:ShowLobby()
    end

    -- Reset streaks au rematch
    self.game.streaks = {}
    for _, p in ipairs(self.game.players or {}) do
        self.game.streaks[p] = {
            count = 0
        }
    end

    -- broadcast lobby state
    self:Broadcast("LOBBY_STATE", {
        sessionId = self.sessionId,
        settings = self.settings,
        host = self.hostName,
        hostFull = self.hostFull,
        players = self.game.players,
        readyMap = self.readyMap
    }, "ALERT")

    print("|cffffd200WowTrivia|r Rematch prêt. Les joueurs doivent se remettre prêts.")
end

function WT:SaveMatchToHistory()
    WowTriviaDB = WowTriviaDB or {}
    WowTriviaDB.history = WowTriviaDB.history or {}

    local entry = {
        endedAtServer = GetServerTime(),
        sessionId = self.sessionId,
        players = self.game.players or {},
        scores = self.game.scores or {},
        settings = self.settings or {}
    }

    table.insert(WowTriviaDB.history, 1, entry)

    -- garde les 10 dernières
    local MAX = 10
    while #WowTriviaDB.history > MAX do
        table.remove(WowTriviaDB.history)
    end
end

function WT:HostNextQuestion()
    if not self.isHost then
        return
    end

    -- Ne jamais avancer si on n'est pas en RUNNING
    if self.state ~= "RUNNING" then
        return
    end

    self.game.round = self.game.round + 1
    if self.game.round > (self.settings.questionsCount or 10) then
        self.state = "END"

        -- RESET countdown (sécurité)
        self.countdown = {
            active = false,
            left = 0
        }

        -- NEW: sauvegarde historique (host only)
        self:SaveMatchToHistory()

        -- STOP tous les timers liés à l'enchaînement de questions
        if self._afterRevealTimer then
            self._afterRevealTimer:Cancel()
            self._afterRevealTimer = nil
        end
        if self._endTimer then
            self._endTimer:Cancel()
            self._endTimer = nil
        end
        if self._untimedTimer then
            self._untimedTimer:Cancel()
            self._untimedTimer = nil
        end

        self._revealLock = false

        self:Broadcast("END", {
            sessionId = self.sessionId,
            scores = self.game.scores,
            players = self.game.players
        }, "ALERT")

        if self.UI and self.UI.ShowEnd then
            self.UI:ShowEnd(self.game.scores, self.game.players, self.sessionId, true)
        else
            self.UI:ShowScoreboard(self.game.scores, self.game.players)
        end

        print("|cffffd200WowTrivia|r Partie terminée.")
        return

    end

    self.game.answered = {}
    self.game.answers = {}

    if not self.Questions then
        print("|cffff4444WowTrivia|r ERREUR: WT.Questions est nil. Questions.lua ne s'est probablement pas chargé.")
        self:HostStopGame()
        return
    end

    if type(self.Questions.GetRandom) ~= "function" then
        print("|cffff4444WowTrivia|r ERREUR: WT.Questions.GetRandom n'est pas une fonction (type=" ..
                  tostring(type(self.Questions.GetRandom)) ..
                  "). Questions.lua chargé mais méthode absente/écrasée.")
        self:HostStopGame()
        return
    end

    local q = self.Questions:GetRandom()

    self.game.currentQuestion = q

    D("Q PICKED id=" .. tostring(q.id) .. " correct=" .. tostring(q.correct))

    local lead = tonumber(self.NET_LEAD_SECONDS) or 2.0
    local timed = (self.settings.timeLimitMode ~= "UNTIMED")
    local dur = tonumber(self.settings.duration or 15)

    self.game.questionStartServer = GetServerTime() + lead
    self.game.questionStart = GetTime() + lead

    if timed then
        self.game.questionEndServer = self.game.questionStartServer + dur
        self.game.questionEnd = self.game.questionStart + dur
    else
        self.game.questionEndServer = nil
        self.game.questionEnd = nil
    end

    local payload = {
        sessionId = self.sessionId,
        round = self.game.round,
        total = self.settings.questionsCount,
        timed = timed,
        duration = timed and dur or nil,
        startAtServer = self.game.questionStartServer,
        q = {
            id = q.id,
            question = q.question, -- IMPORTANT: version shufflée affichée
            answers = q.answers -- IMPORTANT: ordre shufflé envoyé à tous
            -- explanation volontairement pas envoyée ici (réservée au REVEAL)
        }
    }

    self:BroadcastCritical("Q", payload)
    self.UI:ShowQuestion(payload) -- PAS de Hydrate ici

    -- Timer auto-reveal: TIMED => dur+lead, UNTIMED => failsafe pour éviter blocage (/reload, AFK, etc.)
    if self._endTimer then
        self._endTimer:Cancel()
        self._endTimer = nil
    end
    if self._untimedTimer then
        self._untimedTimer:Cancel()
        self._untimedTimer = nil
    end

    if timed then
        self._endTimer = C_Timer.NewTimer(dur + lead, function()
            if WT and WT.isHost and WT.state == "RUNNING" then
                WT:HostReveal()
            end
        end)
    else
        local fs = tonumber(self.UNTIMED_FAILSAFE_SECONDS) or 35
        self._untimedTimer = C_Timer.NewTimer(fs, function()
            if WT and WT.isHost and WT.state == "RUNNING" then
                -- en UNTIMED, si le host n’a pas révélé manuellement, on force Reveal pour continuer
                WT:HostReveal()
            end
        end)
    end

end

function WT:ComputeDeltaScore(isCorrect, receivedAt)
    local s = self.settings.scoring or {}
    if not s.enabled then
        return isCorrect and 1 or 0
    end
    if not isCorrect then
        return tonumber(s.wrong) or 0
    end

    local base = tonumber(s.base) or 500
    local bonus = tonumber(s.bonus) or 500
    local duration = (self.settings.duration or 15)
    if duration <= 0 then
        return base
    end

    local timeLeft = math.max(0, (self.game.questionEnd or (Now() + duration)) - (receivedAt or Now()))
    local ratio = math.max(0, math.min(1, timeLeft / duration))

    return base + math.floor(bonus * ratio)
end

function WT:_EnsureStreakEntry(player)
    self.game.streaks = self.game.streaks or {}
    if not self.game.streaks[player] then
        self.game.streaks[player] = {
            count = 0
        }
    end
    return self.game.streaks[player]
end

function WT:_ApplyStreak(player, isCorrect)
    local s = self.settings and self.settings.streak
    if not s or not s.enabled then
        -- si streak OFF, on garde quand même la table cohérente
        local st = self:_EnsureStreakEntry(player)
        if not isCorrect then
            st.count = 0
        end
        return 0, st.count
    end

    local every = tonumber(s.every or 3) or 3
    local bonus = tonumber(s.bonus or 150) or 150
    if every <= 0 then
        every = 3
    end

    local st = self:_EnsureStreakEntry(player)

    if not isCorrect then
        st.count = 0
        return 0, 0
    end

    st.count = (tonumber(st.count) or 0) + 1

    local b = 0
    if (st.count % every) == 0 then
        b = bonus
    end

    return b, st.count
end

function WT:StopHelloTicker()
    if self._helloTicker then
        self._helloTicker:Cancel()
        self._helloTicker = nil
    end
end

function WT:HostReveal()

    if not self.isHost then
        return
    end

    -- Empêche double REVEAL (timer + allAnswered, spam bouton, etc.)
    if self._revealLock then
        return
    end
    self._revealLock = true

    -- Annule l'enchaînement post-reveal s'il existe déjà
    if self._afterRevealTimer then
        self._afterRevealTimer:Cancel()
        self._afterRevealTimer = nil
    end

    -- Ne révèle pas si la partie n'est plus RUNNING
    if self.state ~= "RUNNING" then
        self._revealLock = false
        return
    end

    -- stop timers de fin de question
    if self._endTimer then
        self._endTimer:Cancel()
        self._endTimer = nil
    end
    if self._untimedTimer then
        self._untimedTimer:Cancel()
        self._untimedTimer = nil
    end

    local q = self.game.currentQuestion

    local correctIndex = tonumber(q.correct)

    D("REVEAL qid=" .. tostring(q.id) .. " correct=" .. tostring(correctIndex))
    if not q then
        return
    end

    local deltas = {}
    local streakBonus = {}
    local streakCount = {}

    for _, p in ipairs(self.game.players) do
        local ans = self.game.answers[p]
        local isCorrect = false
        local baseDelta = 0

        if ans and ans.answerIndex then
            isCorrect = (tonumber(ans.answerIndex) == correctIndex)
            baseDelta = self:ComputeDeltaScore(isCorrect, ans.receivedAt)
        else
            baseDelta = (self.settings.scoring and self.settings.scoring.noAnswer) or 0
            isCorrect = false
        end

        local b, cnt = self:_ApplyStreak(p, isCorrect)
        streakBonus[p] = b or 0
        streakCount[p] = cnt or 0

        deltas[p] = (baseDelta or 0) + (b or 0)
    end

    for p, d in pairs(deltas) do
        self.game.scores[p] = (self.game.scores[p] or 0) + (d or 0)
    end

    self:Broadcast("REVEAL", {
        sessionId = self.sessionId,
        round = self.game.round,
        qid = q.id,
        correct = q.correct,
        explanation = q.explanation,
        scores = self.game.scores,
        players = self.game.players,
        deltas = deltas,
        streakBonus = streakBonus,
        streakCount = streakCount
    }, "ALERT")

    self.UI:Reveal({
        correct = q.correct,
        explanation = q.explanation,
        scores = self.game.scores,
        players = self.game.players,
        deltas = deltas,
        streakBonus = streakBonus,
        streakCount = streakCount
    })

    local delay = tonumber(self.settings.revealDelay or 3) or 3
    self._afterRevealTimer = C_Timer.NewTimer(delay, function()
        if not WT then
            return
        end
        -- si on a quitté RUNNING entre-temps (END, rematch, stop), on ignore
        if not WT.isHost or WT.state ~= "RUNNING" then
            WT._revealLock = false
            return
        end
        WT._revealLock = false
        WT:HostNextQuestion()
    end)

end

function WT:HostRegisterAnswer(player, qid, answerIndex, receivedAt)
    if not self.isHost then
        return
    end
    if not self.sessionId then
        return
    end
    if not self.game.currentQuestion then
        return
    end

    -- IMPORTANT: évite mismatch number/string après sérialisation/hydrate
    local curId = self.game.currentQuestion.id
    if curId == nil or tostring(qid) ~= tostring(curId) then
        if self.debugNet then
            print("|cff00c8ff[WT-NET]|r ANSWER REJECT qid mismatch got=" .. tostring(qid) .. " expected=" ..
                      tostring(curId))
        end
        return
    end

    player = self:KeyName(player) -- clé full
    self.game.players = self:NormalizePlayers(self.game.players)
    if not player or player == "" then
        return
    end

    if self.game.scores[player] == nil then
        self.game.scores[player] = 0
    end

    local exists = false
    for _, p in ipairs(self.game.players) do
        if p == player then
            exists = true
            break
        end
    end
    if not exists then
        table.insert(self.game.players, player)
        self.game.players = self:NormalizePlayers(self.game.players)

    end

    self.game.answered[player] = self.game.answered[player] or false
    if self.game.answered[player] then
        return
    end

    local now = receivedAt or GetTime()
    if self.game.questionEnd and now > self.game.questionEnd then
        return
    end

    self.game.answered[player] = true
    self.game.answers[player] = {
        answerIndex = tonumber(answerIndex),
        receivedAt = now
    }

    D("ANSWER stored player=" .. tostring(player) .. " qid=" .. tostring(qid) .. " ans=" .. tostring(answerIndex))

    local allAnswered = true
    for _, p in ipairs(self.game.players) do
        if not self.game.answered[p] then
            allAnswered = false
            break
        end
    end
    if allAnswered then
        if self._endTimer then
            self._endTimer:Cancel()
            self._endTimer = nil
        end
        if self._untimedTimer then
            self._untimedTimer:Cancel()
            self._untimedTimer = nil
        end
        self:HostReveal()
    end

end

function WT:StartHostHeartbeat()
    if self._hbTicker then
        self._hbTicker:Cancel()
        self._hbTicker = nil
    end

    self._hbTicker = C_Timer.NewTicker(self.HB_INTERVAL or 3.5, function()
        if not WT.isHost or not WT.sessionId then
            return
        end
        if WT.state ~= "RUNNING" and WT.state ~= "LOBBY" then
            return
        end
        WT:Broadcast("HB", WT:BuildHbState(), "BULK")
    end)
end

function WT:BuildHbState()
    local hb = {
        sessionId = self.sessionId,
        state = self.state,
        host = self.hostName,
        hostFull = self.hostFull
    }

    if self.state == "RUNNING" and self.game.currentQuestion then
        hb.currentQ = {
            round = self.game.round,
            total = self.settings.questionsCount or 10,
            timed = (self.settings.timeLimitMode ~= "UNTIMED"),
            duration = (self.settings.timeLimitMode ~= "UNTIMED") and (self.settings.duration or 15) or nil,
            startAtServer = self.game.questionStartServer or GetServerTime(),
            q = {
                id = self.game.currentQuestion.id
            } -- ID ONLY
        }
    end

    return hb
end

function WT:StartHostWatchdog()
    if self._watchTicker then
        self._watchTicker:Cancel()
        self._watchTicker = nil
    end

    self._watchTicker = C_Timer.NewTicker(1.5, function()
        -- si IDLE, on ne fait rien, mais on garde le ticker actif
        if WT.state == "IDLE" then
            return
        end

        -- pas de watchdog sur END
        if WT.state == "END" then
            return
        end

        -- pas de watchdog hors groupe
        if not IsInGroup() and not IsInRaid() and
            not (IsInGroup(LE_PARTY_CATEGORY_INSTANCE) or IsInRaid(LE_PARTY_CATEGORY_INSTANCE)) then
            return
        end

        if WT.isHost then
            return
        end
        if not WT.sessionId then
            return
        end

        local since = (GetTime() - (WT.lastHostSeen or 0))
        if since < 6 then
            return
        end

        WT:MaybeElectHost()
    end)
end

function WT:GetElectedHostFull()
    local players = self.game.players or {}
    if #players == 0 then
        return nil
    end
    local copy = {}
    for i = 1, #players do
        copy[i] = players[i]
    end
    table.sort(copy) -- full names
    return copy[1]
end

function WT:MaybeElectHost()
    if self._takeoverLock then
        return
    end
    if self.isHost then
        return
    end

    -- AJOUT: pas de takeover sur écran de fin
    if self.state == "END" then
        return
    end

    local elected = self:GetElectedHostFull()
    if not elected or elected == "" then
        return
    end

    local meFull = GetUnitName("player", true) or UnitName("player")
    if meFull ~= elected then
        -- pas moi : j’attends que l’élu prenne la main
        return
    end

    self._takeoverLock = true
    C_Timer.After(0.3, function()
        WT._takeoverLock = false
    end)

    if not self.lastSnapshot then
        self:RequestSync()
        if self.debugNet then
            print("|cff00c8ff[WT-NET]|r Takeover elected but no snapshot -> RequestSync() first")
        end
        return
    end
    self:BecomeHostTakeover(self.lastSnapshot)
end

function WT:ServerToLocal(serverTs)
    return GetTime() + (serverTs - GetServerTime())
end

function WT:BecomeHostTakeover(snapshot)
    -- Reprend la session EXISTANTE (ne change pas sessionId)
    snapshot = snapshot or self.lastSnapshot
    self.game.streaks = snapshot.streaks or self.game.streaks or {}
    self.isHost = true
    self.hostFull = GetUnitName("player", true) or UnitName("player")
    self.hostName = self:ShortName(self.hostFull) -- display only
    self.state = (snapshot and snapshot.state) or (self.state ~= "IDLE" and self.state or "LOBBY")

    -- Applique snapshot si dispo
    if snapshot then
        self.sessionId = snapshot.sessionId or self.sessionId
        self.settings = snapshot.settings or self.settings
        self.game.players = snapshot.players or self.game.players or {}
        self.readyMap = snapshot.readyMap or self.readyMap or {}
        self.countdown = snapshot.countdown or self.countdown or {
            active = false,
            left = 0
        }
        self.game.scores = snapshot.scores or self.game.scores or {}
        self.game.round = snapshot.round or self.game.round or 0

        -- RUNNING: on peut relancer la question en cours à partir de l’id
        if snapshot.state == "RUNNING" and snapshot.currentQ then
            local qid = snapshot.currentQ.q and snapshot.currentQ.q.id
            if qid and self.Questions and self.Questions.GetById then
                local real = self.Questions:GetById(qid)
                if real then
                    self.game.currentQuestion = real

                    local startServer = snapshot.currentQ.startAtServer or GetServerTime()
                    self.game.questionStartServer = startServer
                    self.game.questionStart = self:ServerToLocal(startServer)
                    local timed = (snapshot.currentQ.timed ~= false) and (snapshot.currentQ.duration ~= nil)
                    if timed then
                        local d = snapshot.currentQ.duration or self.settings.duration or 15
                        self.game.questionEndServer = startServer + d
                        self.game.questionEnd = self.game.questionStart + d
                    else
                        self.game.questionEndServer = nil
                        self.game.questionEnd = nil
                    end

                    self.game.round = snapshot.currentQ.round or self.game.round or 0
                    self.game.players = snapshot.players or self.game.players or {}
                    self.game.scores = snapshot.scores or self.game.scores or {}

                    local payload = {
                        sessionId = self.sessionId,
                        round = snapshot.currentQ.round or self.game.round,
                        total = snapshot.currentQ.total or self.settings.questionsCount,
                        timed = timed,
                        duration = timed and (snapshot.currentQ.duration or self.settings.duration) or nil,
                        startAtServer = startServer,
                        q = {
                            id = real.id,
                            question = real.question,
                            answers = real.answers
                        }
                    }

                    self:Broadcast("Q", payload, "ALERT")

                    if self.UI and self.UI.ShowQuestion then
                        self.UI:ShowQuestion(self:HydrateQuestionInPayload(payload))
                    end
                end
            end
        end

    end

    -- annonce le nouveau host
    self:Broadcast("HOST_CHANGED", {
        sessionId = self.sessionId,
        host = self.hostName,
        hostFull = self.hostFull
    }, "ALERT")

    -- relance heartbeat + tickers host
    self:StartHostHeartbeat()

    -- relance lobby ticker si lobby
    if self.state == "LOBBY" then
        self:BroadcastLobbyState("ALERT")
        if self.UI and self.UI.UpdateLobbyState then
            self.UI:UpdateLobbyState(self.game.players, self.readyMap, self.sessionId, true, self.countdown)
        end
    end

    print("|cffffd200WowTrivia|r Takeover: je deviens host pour la session " .. tostring(self.sessionId))
end

function WT:RequestHostReclaim()
    if not self.sessionId then
        return
    end
    self:Broadcast("RECLAIM", {
        sessionId = self.sessionId,
        from = UnitName("player")
    })
end

function WT:BroadcastCritical(op, data)
    -- en RUNNING : privilégier le canal de groupe (fiable, cross-realm)
    local ch = self:GetChannel()
    if ch ~= "WHISPER" then
        self:SendComm(op, data, ch, nil, "ALERT")
        return
    end

    -- fallback si solo : whisper sur le host target si tu en as un (sinon Broadcast normal)
    self:Broadcast(op, data, "ALERT")
end

function WT:ToggleMainUI()
    -- comportement simple : si lobby visible -> hide all, sinon show lobby
    if self.UI and self.UI.lf and self.UI.lf:IsShown() then
        self.UI:HideAll(true)
    else
        WT._forceLobbyHidden = nil
        if self.UI and self.UI.ShowLobby then
            self.UI:ShowLobby()
        end
    end
end

function WT:InitMinimapIcon()
    local ldb = LibStub("LibDataBroker-1.1", true)
    local icon = LibStub("LibDBIcon-1.0", true)
    if not ldb or not icon then
        -- pas fatal : juste pas d’icône
        return
    end

    self._ldb = ldb:NewDataObject("WowTrivia", {
        type = "data source",
        text = "WowTrivia",
        icon = "Interface\\Icons\\INV_Misc_Book_09", -- change si tu veux
        OnClick = function(_, button)
            if button == "LeftButton" then
                WT:ToggleMainUI()
            elseif button == "RightButton" then
                -- menu minimal (optionnel)
                if WT.ShowMinimapMenu then
                    WT:ShowMinimapMenu()
                else
                    -- fallback: hide/show minimap icon
                    WowTriviaDB.minimap.hide = not WowTriviaDB.minimap.hide
                    if WowTriviaDB.minimap.hide then
                        icon:Hide("WowTrivia")
                    else
                        icon:Show("WowTrivia")
                    end
                end
            end
        end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("WowTrivia")
            tooltip:AddLine("Clic gauche : ouvrir/fermer", 1, 1, 1)
            tooltip:AddLine("Clic droit : options", 1, 1, 1)
        end
    })

    icon:Register("WowTrivia", self._ldb, WowTriviaDB.minimap)
end

function WT:ShowMinimapMenu()
    if not self._mmMenu then
        local menu = CreateFrame("Frame", "WowTriviaMinimapMenu", UIParent, "UIDropDownMenuTemplate")
        self._mmMenu = menu
    end

    local menu = self._mmMenu

    local function add(text, func, isTitle)
        local info = UIDropDownMenu_CreateInfo()
        info.text = text
        info.notCheckable = true
        if isTitle then
            info.isTitle = true
            info.notCheckable = true
        else
            info.func = func
        end
        UIDropDownMenu_AddButton(info)
    end

    UIDropDownMenu_Initialize(menu, function(self, level)
        add("WowTrivia", nil, true)
        add("Ouvrir/Fermer", function()
            WT:ToggleMainUI()
        end)
        add("Host", function()
            WT:HandleSlash("host")
        end)
        add("Join", function()
            WT:HandleSlash("join")
        end)
        add("Hide UI", function()
            WT:HandleSlash("hide")
        end)
        add("Minimap icon", function()
            WT:HandleSlash("minimap")
        end)
        add("Close", function()
            CloseDropDownMenus()
        end)
    end, "MENU")

    ToggleDropDownMenu(1, nil, menu, "cursor", 0, 0)
end

