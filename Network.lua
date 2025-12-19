local WT = WowTrivia
WT.commPrefix = "WOWTRIVIA"
WT.debugNet = false
WT.logLevel = WT.logLevel or 1

local function Log(level, msg)
    if (WT.logLevel or 1) >= level then
        print("|cffffd200[WowTrivia]|r " .. tostring(msg))
    end
end

local function D(msg)
    Log(3, "[NET] " .. tostring(msg))
end
local function I(msg)
    Log(2, tostring(msg))
end
local function E(msg)
    Log(1, "|cffff4444" .. tostring(msg) .. "|r")
end

function WT:HydrateQuestionInPayload(payload)
    if not payload then
        return payload
    end
    if not payload.q or not payload.q.id then
        return payload
    end
    if not self.Questions or not self.Questions.GetById then
        return payload
    end

    local full = self.Questions:GetById(payload.q.id)
    if not full then
        return payload
    end

    -- On complète ce qui manque (question/answers/explanation)
    payload.q.question = payload.q.question or full.question

    -- Ne jamais écraser une liste déjà fournie (sinon on casse l’ordre shufflé)
    if payload.q.answers == nil and full.answers then
        payload.q.answers = {}
        for i = 1, #full.answers do
            payload.q.answers[i] = full.answers[i]
        end
    end

    payload.q.explanation = payload.q.explanation or full.explanation

    return payload
end

local function SafeRegPrefix(prefix)
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        C_ChatInfo.RegisterAddonMessagePrefix(prefix)
    end
end

function WT:InitNetwork()
    self.ser = LibStub("AceSerializer-3.0")
    SafeRegPrefix(self.commPrefix)
    self:RegisterComm(self.commPrefix, "OnCommReceived")
    D("InitNetwork OK (prefix=" .. self.commPrefix .. ")")
end

function WT:GetCandidateChannels()
    local chans = {}
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) or IsInRaid(LE_PARTY_CATEGORY_INSTANCE) then
        chans[#chans + 1] = "INSTANCE_CHAT"
    end
    if IsInRaid() then
        chans[#chans + 1] = "RAID"
    elseif IsInGroup() then
        chans[#chans + 1] = "PARTY"
    end
    if #chans == 0 then
        chans[#chans + 1] = "WHISPER"
    end
    return chans
end

function WT:GetGroupLeaderFullName()
    -- En raid (prioritaire si on est en raid)
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local u = "raid" .. i
            if UnitExists(u) and UnitIsGroupLeader(u) then
                return GetUnitName(u, true) or UnitName(u)
            end
        end
    end

    -- En groupe (party)
    if IsInGroup() then
        if UnitIsGroupLeader("player") then
            return GetUnitName("player", true) or UnitName("player")
        end
        for i = 1, GetNumSubgroupMembers() do
            local u = "party" .. i
            if UnitExists(u) and UnitIsGroupLeader(u) then
                return GetUnitName(u, true) or UnitName(u)
            end
        end
    end

    return nil
end

function WT:EnsurePlayer(fullName)
    fullName = self:KeyName(fullName)
    if not fullName or fullName == "" then
        return
    end

    self.game.players = self.game.players or {}
    for _, p in ipairs(self.game.players) do
        if p == fullName then
            return
        end
    end

    table.insert(self.game.players, fullName)
    table.sort(self.game.players)

    self.game.scores = self.game.scores or {}
    if self.game.scores[fullName] == nil then
        self.game.scores[fullName] = 0
    end

    self.readyMap = self.readyMap or {}
    if self.readyMap[fullName] == nil then
        self.readyMap[fullName] = false
    end
end

function WT:SendComm(op, data, distribution, target, priority)
    local msg = self.ser:Serialize({
        op = op,
        data = data
    })
    if not msg then
        return
    end

    distribution = distribution or self:GetChannel()
    priority = priority or "NORMAL"

    if distribution == "WHISPER" then
        if not target or target == "" then
            return
        end
        self:SendCommMessage(self.commPrefix, msg, "WHISPER", target, priority)
    else
        self:SendCommMessage(self.commPrefix, msg, distribution, nil, priority)
    end
end

function WT:Broadcast(op, data, priority)
    local chan = self:GetChannel()
    if chan == "WHISPER" then
        self:SendComm(op, data, "WHISPER", GetUnitName("player", true) or UnitName("player"), priority)
    else
        self:SendComm(op, data, chan, nil, priority)
    end
end

function WT:SendHello()
    local meFull = GetUnitName("player", true) or UnitName("player")
    local payload = {
        v = 1,
        name = meFull
    }

    -- 1) canal de groupe principal
    local ch = self:GetChannel()
    if ch ~= "WHISPER" then
        self:SendComm("HELLO", payload, ch)
    end

    -- 2) whisper au leader/host si connu
    local leader = self:GetGroupLeaderFullName()
    if leader and leader ~= "" then
        self:SendComm("HELLO", payload, "WHISPER", leader, "ALERT")
    end
end

function WT:OnCommReceived(prefix, message, distribution, sender)
    if prefix ~= self.commPrefix then
        return
    end

    local ok, payload = self.ser:Deserialize(message)
    if not ok or type(payload) ~= "table" then
        D("RECV deserialize FAIL from=" .. tostring(sender))
        return
    end

    local op, data = payload.op, payload.data
    if not op or not data then
        return
    end

    local senderFull = sender
    local senderShort = self:ShortName(senderFull) -- debug only if you want

    local meFull = GetUnitName("player", true) or UnitName("player")

    -- Ignore l'echo de nos propres broadcasts (sinon le host écrase ses données)
    if senderFull == meFull then
        if op == "Q" or op == "START" or op == "REVEAL" or op == "END" or op == "COUNTDOWN" or op == "LOBBY_STATE" then
            return
        end
    end

    D("RECV op=" .. tostring(op) .. " from=" .. tostring(senderFull) .. " via=" .. tostring(distribution))

    -- HELLO (client -> host)
    -- HELLO (client -> host)
    if op == "HELLO" then
        if not self.isHost then
            return
        end
        if not senderShort or senderShort == "" then
            return
        end

        -- On accepte HELLO en LOBBY ET en RUNNING (late join)
        self:EnsurePlayer(senderFull)

        self.readyMap = self.readyMap or {}
        if self.readyMap[senderFull] == nil then
            self.readyMap[senderFull] = false
        end

        -- En lobby : on renvoie l'état lobby (comme avant)
        if self.state == "LOBBY" then
            self:SendComm("LOBBY_STATE", {
                sessionId = self.sessionId,
                settings = self.settings,
                host = self.hostName,
                hostFull = self.hostFull,
                players = self.game.players,
                readyMap = self.readyMap
            }, "WHISPER", senderFull)

            self.UI:UpdateLobbyState(self.game.players, self.readyMap, self.sessionId, true, self.countdown)
            return
        end

        -- En RUNNING (ou autre état non-lobby) : on renvoie un snapshot complet
        -- pour que le joueur puisse afficher immédiatement la question en cours.
        self:SendComm("SYNC_STATE", self:BuildSyncState(), "WHISPER", senderFull, "ALERT")

        if self.debugNet then
            print("|cff00c8ff[WT-NET]|r HELLO late-join from=" .. tostring(senderFull) .. " -> SYNC_STATE sent")
        end
        return
    end

    if op == "START_ACK" then
        if not self.isHost then
            return
        end
        if not data or data.sessionId ~= self.sessionId then
            return
        end

        local p = senderFull
        if p and p ~= "" then
            self:EnsurePlayer(p)
            self.startAcks = self.startAcks or {}
            self.startAcks[p] = true
            if self.debugNet then
                print("|cff00c8ff[WT-NET]|r START_ACK from=" .. tostring(p))
            end
        end
        return
    end

    if op == "HB" then
        if not data or not data.sessionId then
            return
        end

        -- si on n’a pas encore sessionId, on l’adopte
        if not self.sessionId then
            self.sessionId = data.sessionId
        end

        -- ignore si ce n'est pas notre session
        if self.sessionId ~= data.sessionId then
            return
        end

        -- signal de vie host
        self.lastHostSeen = GetTime()
        self.lastHB = data -- IMPORTANT: HB light, pas un snapshot

        -- met à jour la cible host si fourni
        self.hostFullTarget = data.hostFull or self.hostFullTarget
        self.hostName = data.host or self.hostName

        -- HB ne sert qu'à détecter un décalage -> on demande un SYNC_STATE
        if not self.isHost then
            local snapState = data.state
            if snapState == "RUNNING" and data.currentQ and data.currentQ.q then

                -- si moi je ne suis même pas en RUNNING, je demande un sync une fois, puis j'attends
                if self.state ~= "RUNNING" then
                    if GetTime() >= (self.syncGraceUntil or 0) then
                        self.syncGraceUntil = GetTime() + 6
                        self:RequestSync(true)
                    end
                    return
                end

                local snapRound = tonumber(data.currentQ.round) or 0
                local snapQid = data.currentQ.q.id

                local localRound = tonumber(self.game and self.game.round) or 0
                local localQid = self.game and self.game.currentQuestion and self.game.currentQuestion.id
                local uiQid = (self.UI and self.UI.current and self.UI.current.qid) or nil

                -- IMPORTANT: si uiQid est nil, on ne considère pas ça comme mismatch (sinon boucle au chargement UI)
                local haveUi = (uiQid ~= nil)

                local mismatch = false
                if snapRound > localRound then
                    mismatch = true
                end
                if haveUi and snapQid and uiQid and snapQid ~= uiQid then
                    mismatch = true
                end
                if snapQid and localQid and snapQid ~= localQid and snapRound >= localRound then
                    mismatch = true
                end

                if mismatch then
                    if GetTime() >= (self.syncGraceUntil or 0) then
                        self.syncGraceUntil = GetTime() + 6 -- fenêtre anti-spam
                        self:RequestSync(true)
                    end
                end
            end
        end

        return
    end

    if op == "HOST_CHANGED" then
        if not data or data.sessionId ~= self.sessionId then
            return
        end
        self.hostName = data.host or self.hostName
        self.hostFullTarget = data.hostFull or self.hostFullTarget
        self.lastHostSeen = GetTime()
        if self.debugNet then
            print("|cff00c8ff[WT-NET]|r HOST_CHANGED -> " .. tostring(self.hostFullTarget))
        end
        return
    end

    if op == "RECLAIM" then
        if not data or data.sessionId ~= self.sessionId then
            return
        end
        if not self.isHost then
            return
        end

        -- Transfert immédiat (simple). Option : uniquement en LOBBY / entre questions.
        local toFull = senderFull

        self:SendComm("HOST_TRANSFER", {
            sessionId = self.sessionId,
            snapshot = self:BuildSyncState(),
            host = self:NormName(toFull),
            hostFull = toFull
        }, "WHISPER", toFull)

        -- je me downgrade
        self.isHost = false
        self.hostFullTarget = toFull
        self.hostName = self:NormName(toFull)
        self.lastHostSeen = GetTime()

        -- stop tickers host
        if self._lobbyTicker then
            self._lobbyTicker:Cancel();
            self._lobbyTicker = nil
        end
        if self._countTicker then
            self._countTicker:Cancel();
            self._countTicker = nil
        end
        if self._endTimer then
            self._endTimer:Cancel();
            self._endTimer = nil
        end
        if self._hbTicker then
            self._hbTicker:Cancel();
            self._hbTicker = nil
        end

        print("|cffffd200WowTrivia|r Transfert du host vers " .. tostring(self.hostName))
        return
    end

    if op == "HOST_TRANSFER" then
        if not data or data.sessionId ~= self.sessionId then
            return
        end

        -- Je deviens host takeover
        self.lastSnapshot = data.snapshot or self.lastSnapshot
        self.lastHostSeen = GetTime()

        -- Important : takeover
        self:BecomeHostTakeover(self.lastSnapshot)
        return
    end

    -- LOBBY_STATE (host -> clients)
    if op == "LOBBY_STATE" then
        -- IMPORTANT: si on est déjà en RUNNING, on ignore les LOBBY_STATE “tardifs”
        -- (sinon le client repasse en lobby + reset pas prêt)
        if not self.isHost and self.state == "RUNNING" then
            if self.debugNet then
                print("|cff00c8ff[WT-NET]|r IGNORE LOBBY_STATE (already RUNNING)")
            end
            return
        end

        local incomingSid = data.sessionId
        local prevSid = self.sessionId

        -- Si on reçoit une nouvelle session, on ré-autorise l'UI lobby (sinon elle peut rester "forcée cachée")
        if incomingSid and incomingSid ~= prevSid then
            WT._forceLobbyHidden = nil
            WT.lobbyHidden = nil
        end

        self.sessionId = data.sessionId
        self:StopHelloTicker()
        self.settings = data.settings or self.settings
        self.hostName = data.host or self.hostName
        self.game.players = self:NormalizePlayers(data.players or self.game.players or {})
        self.readyMap = data.readyMap or self.readyMap or {}
        self.countdown = self.countdown or {
            active = false,
            left = 0
        }
        self.hostFullTarget = data.hostFull or self.hostFullTarget

        -- === FIX REMATCH UX ===
        -- Si on était sur l'écran de fin, on le ferme et on revient au lobby
        if self.UI then
            if self.UI.HideEnd then
                self.UI:HideEnd()
            end
            if self.UI.HideQuestion then
                self.UI:HideQuestion()
            end
            if self.UI.sf then
                self.UI.sf:Hide()
            end
            -- On ré-autorise l'affichage du lobby (au cas où un joueur avait "HideAll(true)")
            WT._forceLobbyHidden = nil
        end

        -- Reset ready local côté client (sinon label/bouton incohérents)
        if not self.isHost then
            WT.ready = false
            local meFull2 = GetUnitName("player", true) or UnitName("player")
            WT.readyMap = WT.readyMap or {}
            WT.readyMap[meFull2] = WT.readyMap[meFull2] or false
        end
        -- === /FIX ===

        if self.UI and self.UI.ShowLobby then
            self.UI:ShowLobby()
        end

        self.UI:UpdateLobbyState(self.game.players, self.readyMap, self.sessionId, self.isHost, self.countdown)
        D("LOBBY_STATE applied: sessionId=" .. tostring(self.sessionId) .. " host=" .. tostring(self.hostName))
        return
    end

    -- SYNC_REQ (client -> host) : demande un snapshot (lobby ou partie en cours)
    if op == "SYNC_REQ" then
        if not self.isHost then
            return
        end
        if not self.sessionId then
            return
        end
        if data and data.sessionId and self.sessionId ~= data.sessionId then
            return
        end

        self._syncReplyCd = self._syncReplyCd or {}
        local k = senderShort or senderFull or "?"
        local now = GetTime()
        if (now - (self._syncReplyCd[k] or 0)) < 4.0 then
            return
        end
        self._syncReplyCd[k] = now

        -- NORMAL (ou BULK) au lieu de ALERT
        self:SendComm("SYNC_STATE", self:BuildSyncState(), "WHISPER", senderFull, "NORMAL")
        return
    end

    -- SYNC_STATE (host -> client)
    if op == "SYNC_STATE" then
        -- Applique snapshot
        self.sessionId = data.sessionId or self.sessionId
        self.settings = data.settings or self.settings
        self.hostName = data.host or self.hostName
        self.hostFullTarget = data.hostFull or self.hostFullTarget

        self.state = data.state or self.state
        if not self.isHost and self.state == "RUNNING" and data.state == "LOBBY" then
            if self.debugNet then
                print("|cff00c8ff[WT-NET]|r IGNORE SYNC_STATE LOBBY (already RUNNING)")
            end
            return
        end

        self:StopHelloTicker()

        self.game.players = self:NormalizePlayers(data.players or self.game.players or {})
        self.readyMap = data.readyMap or self.readyMap or {}
        self.countdown = data.countdown or self.countdown or {
            active = false,
            left = 0
        }

        self.game.scores = data.scores or self.game.scores or {}
        -- snapshot complet reçu : on le garde pour takeover
        self.lastSnapshot = data

        -- Lobby UI si lobby
        if self.state == "LOBBY" then
            if self.UI and self.UI.UpdateLobbyState then

                -- === FIX: si on resync en lobby, on force l'affichage du lobby et on ferme l'end screen ===
                if self.UI then
                    if self.UI.HideEnd then
                        self.UI:HideEnd()
                    end
                    if self.UI.HideQuestion then
                        self.UI:HideQuestion()
                    end
                    if self.UI.sf then
                        self.UI.sf:Hide()
                    end
                    WT._forceLobbyHidden = nil
                end

                if not self.isHost then
                    WT.ready = false
                    local me = WT:NormName(GetUnitName("player", true) or UnitName("player"))
                    WT.readyMap = WT.readyMap or {}
                    WT.readyMap[me] = WT.readyMap[me] or false
                end
                -- === /FIX ===

                self.UI:UpdateLobbyState(self.game.players, self.readyMap, self.sessionId, self.isHost, self.countdown)
            end
            return
        end

        -- RUNNING: si on a une question courante, la ré-afficher
        if self.state == "RUNNING" and data.currentQ then
            -- Ajoute juste après self.state = data.state or self.state
            if data.currentQ and data.currentQ.round then
                self.game.round = data.currentQ.round
            end
            self.game.currentQuestion = data.currentQ.q

            if self.UI and self.UI.ShowQuestion then

                local hydrated = {
                    q = data.currentQ.q
                }
                hydrated = self:HydrateQuestionInPayload(hydrated)
                data.currentQ.q = hydrated.q

                self.UI:ShowQuestion({
                    sessionId = self.sessionId,
                    round = data.currentQ.round,
                    total = data.currentQ.total,
                    duration = data.currentQ.duration,
                    startAtServer = data.currentQ.startAtServer, -- FIX
                    q = data.currentQ.q
                })

            end

            -- Option : update scoreboard si déjà visible
            if self.UI and self.UI.UpdateScoreboard then
                self.UI:UpdateScoreboard(self.game.scores, self.game.players, false)
            end
        end

        if self.debugNet then
            print("|cff00c8ff[WT-NET]|r SYNC_STATE applied state=" .. tostring(self.state) .. " sessionId=" ..
                      tostring(self.sessionId))
        end
        return
    end

    -- READY (client -> host)
    if op == "READY" then
        if not self.isHost then
            return
        end

        -- IMPORTANT: une fois la partie lancée, on ignore READY
        -- (sinon ça peut rebroadcaster un LOBBY_STATE et “ramener” les clients au lobby)
        if self.state ~= "LOBBY" then
            return
        end

        if data.sessionId ~= self.sessionId then
            return
        end
        if not senderShort or senderShort == "" then
            return
        end

        self:EnsurePlayer(senderFull)
        self.readyMap = self.readyMap or {}
        self.readyMap[senderFull] = (data.ready and true or false)

        self.UI:UpdateLobbyState(self.game.players, self.readyMap, self.sessionId, true, self.countdown)

        local now = GetTime()
        if (now - (self._lastLobbyBroadcastAt or 0)) >= (self.LOBBY_BROADCAST_COOLDOWN or 0.7) then
            self._lastLobbyBroadcastAt = now
            self:BroadcastLobbyState("BULK")
        end
        return
    end

    -- COUNTDOWN (host -> clients)
    if op == "COUNTDOWN" then
        if not data.sessionId or data.sessionId ~= self.sessionId then
            return
        end

        local seconds = tonumber(data.seconds) or 3
        local startAtServer = tonumber(data.startAtServer) or GetServerTime()

        self.countdown = self.countdown or {
            active = false,
            left = 0
        }
        self.countdown.active = true
        self.countdown.seconds = seconds
        self.countdown.startAtServer = startAtServer

        -- Calcul initial
        local elapsed = GetServerTime() - startAtServer
        self.countdown.left = math.max(0, math.ceil(seconds - elapsed))

        -- UI update immédiat
        if self.UI and self.UI.UpdateLobbyState then
            self.UI:UpdateLobbyState(self.game.players, self.readyMap, self.sessionId, self.isHost, self.countdown)
        end

        -- IMPORTANT: ticker local côté client (pas host)
        if not self.isHost then
            self:StopClientCountdownTicker()

            self._clientCountTicker = C_Timer.NewTicker(0.2, function()
                if not WT or WT.isHost then
                    return
                end
                if not WT.countdown or not WT.countdown.active then
                    WT:StopClientCountdownTicker()
                    return
                end

                local secs = tonumber(WT.countdown.seconds) or 3
                local startS = tonumber(WT.countdown.startAtServer) or GetServerTime()
                local el = GetServerTime() - startS
                local left = math.max(0, math.ceil(secs - el))

                WT.countdown.left = left

                if WT.UI and WT.UI.UpdateLobbyState then
                    WT.UI:UpdateLobbyState(WT.game.players, WT.readyMap, WT.sessionId, WT.isHost, WT.countdown)
                end

                if left <= 0 then
                    WT.countdown.active = false
                    WT.countdown.left = 0
                    WT:StopClientCountdownTicker()
                end
            end)
        end

        return
    end

    -- START (host -> clients)
    if op == "START" then
        self.syncGraceUntil = GetTime() + 1

        self:StopClientCountdownTicker()
        self.countdown = {
            active = false,
            left = 0
        }

        if not self.sessionId and data.sessionId then
            self.sessionId = data.sessionId
        end

        if not data.sessionId or data.sessionId ~= self.sessionId then
            return
        end

        self:StopHelloTicker()

        self.settings = data.settings or self.settings

        -- verrouille la cible host dès START (évite d'ACK/SYNC vers le leader)
        self.hostName = data.host or self.hostName
        self.hostFullTarget = data.hostFull or self.hostFullTarget

        self.state = "RUNNING"

        if self.UI and self.UI.HideLobby then
            self.UI:HideLobby(true)
        end

        -- Resync immédiat et forcé : évite de rater Q1/Q2
        C_Timer.After(0.05, function()
            if WT and not WT.isHost and WT.state == "RUNNING" then
                WT:RequestSync(true)
            end
        end)

        -- ACK au host pour barrière de chargement
        local target = self:GetHostWhisperTarget()
        if target and target ~= "" then
            self:SendComm("START_ACK", {
                sessionId = self.sessionId
            }, "WHISPER", target, "ALERT")
        else
            -- fallback
            self:Broadcast("START_ACK", {
                sessionId = self.sessionId
            }, "ALERT")
        end

        return
    end

    -- Q (host -> clients)
    if op == "Q" then

        if not self.sessionId and data.sessionId then
            self.sessionId = data.sessionId
        end

        -- Si on est déjà en END, on ignore les Q tardifs
        if not self.isHost and self.state == "END" then
            return
        end

        if not data.sessionId or data.sessionId ~= self.sessionId then
            return
        end
        self.state = "RUNNING"
        self.game.round = data.round or self.game.round
        data = self:HydrateQuestionInPayload(data)
        self.game.currentQuestion = data.q
        self.UI:ShowQuestion(data)

        return
    end

    -- A (client -> host)
    if op == "A" then
        if not self.isHost then
            return
        end
        if not data.sessionId or data.sessionId ~= self.sessionId then
            return
        end
        if not data.qid or data.answer == nil then
            return
        end

        self:HostRegisterAnswer(senderFull, data.qid, tonumber(data.answer), GetTime())
        return
    end

    -- REVEAL (host -> clients)
    if op == "REVEAL" then
        if not data.sessionId or data.sessionId ~= self.sessionId then
            return
        end
        self.game.scores = data.scores or self.game.scores
        self.game.players = self:NormalizePlayers(data.players or self.game.players or {})
        self.UI:Reveal({
            correct = data.correct,
            explanation = data.explanation,
            scores = data.scores,
            players = data.players,
            deltas = data.deltas,
            streakBonus = data.streakBonus,
            streakCount = data.streakCount
        })
        return
    end

    -- END (host -> clients)
    if op == "END" then
        if not data.sessionId or data.sessionId ~= self.sessionId then
            return
        end

        self.state = "END"
        -- RESET countdown (sinon retour lobby bloqué sur "Départ dans 0...")
        self.countdown = {
            active = false,
            left = 0
        }

        -- AJOUT: empêcher un takeover basé sur un ancien snapshot RUNNING
        self.lastSnapshot = nil
        self.lastHB = nil
        self.lastHostSeen = GetTime()

        self.game.scores = data.scores or self.game.scores
        self.game.players = self:NormalizePlayers(data.players or self.game.players or {})

        -- UI: on ferme question + scoreboard et on affiche l'écran de fin
        if self.UI then
            -- Transition UI stricte
            if self.UI.HideAll then
                -- pas force=true ici, on veut juste nettoyer
                self.UI:HideAll(false)
            end
            if self.UI.ShowEnd then
                self.UI:ShowEnd(self.game.scores, self.game.players, self.sessionId, self.isHost)

            else

                self.UI:ShowScoreboard(self.game.scores, self.game.players)
            end
            if self.UI and self.UI.RefreshTabsVisibility then
                self.UI:RefreshTabsVisibility()
            end

        end

        return
    end

end

-- ========= API =========

function WT:GetHostWhisperTarget()
    -- Priorité au host WowTrivia (full), sinon fallback group leader
    if self.hostFullTarget and self.hostFullTarget ~= "" then
        return self.hostFullTarget
    end
    return self:GetGroupLeaderFullName()
end

function WT:SendReady(isReady)
    if not self.sessionId then
        if self.debugNet then
            print("|cff00c8ff[WT-NET]|r SendReady ignored (no sessionId)")
        end
        return
    end

    local target = self:GetHostWhisperTarget()
    if not target or target == "" then
        -- dernier recours
        self:Broadcast("READY", {
            sessionId = self.sessionId,
            ready = (isReady and true or false)
        })
        return
    end

    self:SendComm("READY", {
        sessionId = self.sessionId,
        ready = (isReady and true or false)
    }, "WHISPER", target)
end

function WT:SendAnswer(qid, answerIndex)
    if not self.sessionId then
        if self.debugNet then
            print("|cff00c8ff[WT-NET]|r SendAnswer ignored (no sessionId)")
        end
        return
    end

    -- HOST: enregistrement local immédiat
    if self.isHost then
        local meFull = GetUnitName("player", true) or UnitName("player")
        self:HostRegisterAnswer(meFull, qid, answerIndex, GetTime())
        return
    end

    local payload = {
        sessionId = self.sessionId,
        qid = qid,
        answer = answerIndex
    }

    -- 1) Priorité: canal de groupe (beaucoup plus fiable que whisper)
    local ch = self:GetChannel()
    if ch and ch ~= "WHISPER" then
        self:SendComm("A", payload, ch, nil, "BULK")
        return
    end

    -- 2) Fallback: WHISPER vers le host
    local target = self:GetHostWhisperTarget()
    if target and target ~= "" then
        self:SendComm("A", payload, "WHISPER", target, "NORMAL")
    else
        -- dernier recours
        self:Broadcast("A", payload, "NORMAL")
    end
end

