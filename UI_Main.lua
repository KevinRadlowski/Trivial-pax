local WT = WowTrivia
WT.UI = WT.UI or {}
local UI = WT.UI

-- =========
-- Utils
-- =========
local function Short(n)
    return WT:ShortName(n)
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

local function TimeLabel(settings)
    if not settings then
        return "-"
    end
    if settings.timeLimitMode == "UNTIMED" then
        return "Temps : Illimité"
    end
    return ("Temps : %ss"):format(tonumber(settings.duration or 15) or 15)
end

local function QuestionsLabel(settings)
    local qc = tonumber(settings and settings.questionsCount or 10) or 10
    return ("Questions : %d"):format(qc)
end

local function StreakLabel(settings)
    local s = settings and settings.streak or nil
    if not s or not s.enabled then
        return "Streak : OFF"
    end
    return ("Streak : ON (+%d tous les %d)"):format(tonumber(s.bonus or 150) or 150, tonumber(s.every or 3) or 3)
end

-- =========
-- Core: Main Window
-- =========
function UI:InitMain()
    if self.main then
        return
    end

    self.main = self:CreateWindow("WowTriviaMainFrame", "WowTrivia", 640, 460)
    self.main:SetPoint("CENTER", 0, 120)

    self.main.closeBtn:SetScript("OnClick", function()
        UI:HideAll(true)
    end)

    -- Tabs row
    self.main.tabs = {}
    local x = UI.T.pad
    local function addTab(key, label)
        local b = UI:CreateTabButton(self.main, label, 120, function()
            UI:ShowPanel(key)
        end)
        b:SetPoint("TOPLEFT", x, -56)
        x = x + 126
        self.main.tabs[key] = b
    end

    addTab("LOBBY", "Lobby")
    addTab("HISTORY", "Historique")
    addTab("QUESTION", "Question")
    addTab("END", "Résultats")

    -- Panels
    self.pLobby = self:CreatePanel(self.main)
    self.pHistory = self:CreatePanel(self.main)
    self.pQuestion = self:CreatePanel(self.main)
    self.pEnd = self:CreatePanel(self.main)

    self:_BuildLobbyPanel()
    self:_BuildHistoryPanel()
    self:_BuildQuestionPanel()
    self:_BuildEndPanel()

    self:RefreshTabsVisibility()
    self.mode = "NONE"
end

function UI:ShowPanel(key)
    if key == "END" and WT and WT.state ~= "END" then
        -- Interdit d'ouvrir "Résultats" avant la fin
        return
    end

    self:InitMain()

    local panels = {
        LOBBY = self.pLobby,
        HISTORY = self.pHistory,
        QUESTION = self.pQuestion,
        END = self.pEnd
    }
    for k, p in pairs(panels) do
        if p then
            p:Hide()
        end
    end

    if panels[key] then
        panels[key]:Show()
    end

    self.mode = key

    -- Tab enable/disable (petit feedback)
    for k, btn in pairs(self.main.tabs or {}) do
        if k == key then
            btn:Disable()
        else
            btn:Enable()
        end
    end
end

function UI:RefreshTabsVisibility()
    if not self.main or not self.main.tabs then
        return
    end

    local isEnd = (WT and WT.state == "END")
    local endTab = self.main.tabs["END"]
    if endTab then
        if isEnd then
            endTab:Show()
            endTab:Enable()
        else
            endTab:Hide() -- ou endTab:Disable() si tu préfères le garder visible mais grisé
        end
    end
end

-- =========
-- Global hide (kill switch)
-- =========
function UI:HideAll(force)
    self:_CancelAllUiTimers()

    if self.main then
        self.main:Hide()
    end

    self.mode = "NONE"
    self._endScreenActive = false

    if force then
        WT._forceLobbyHidden = true
    end
end

-- =========
-- Compat layer (anciens appels Core.lua)
-- =========
function UI:HideLobby(force)
    -- Ancien Core.lua appelle HideLobby(true) au START
    -- On mappe vers ton kill switch unique.
    self:HideAll(force)
end

-- Optionnel : si tu as encore des appels legacy ailleurs
function UI:HideQuestion(force)
    -- Dans la nouvelle UI, la question est un panel du main frame,
    -- donc HideAll suffit.
    self:HideAll(force)
end

-- =========
-- Shared timers cancellation (reprise de ton UI_Common)
-- =========
function UI:_CancelTimer(key)
    if self[key] then
        self[key]:Cancel()
        self[key] = nil
    end
end

function UI:_CancelAllUiTimers()
    if self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
    self:_CancelTimer("_scoreAutoTimer")
end

-- =========
-- Build: LOBBY
-- =========
function UI:_BuildLobbyPanel()
    local p = self.pLobby

    -- Left: players list (scroll)
    p.leftTitle = p:CreateFontString(nil, "OVERLAY", UI.T.fontH1)
    p.leftTitle:SetPoint("TOPLEFT", 0, 0)
    p.leftTitle:SetText("Joueurs")

    p.playersBox = CreateFrame("Frame", nil, p, "BackdropTemplate")
    p.playersBox:SetPoint("TOPLEFT", 0, -22)
    p.playersBox:SetSize(300, 320)
    p.playersBox:SetBackdrop({
        bgFile = UI.T.bgFile
    })
    p.playersBox:SetBackdropColor(0, 0, 0, 0.25)

    p.playersScroll, p.playersContent = UI:CreateScrollArea(p.playersBox, "WowTriviaPlayersScroll", {
        x = 8,
        y = -8
    }, {
        x = -28,
        y = 8
    })
    p.playerLines = {}

    -- Right: settings (host) + status
    p.rightTitle = p:CreateFontString(nil, "OVERLAY", UI.T.fontH1)
    p.rightTitle:SetPoint("TOPLEFT", 320, 0)
    p.rightTitle:SetText("Partie")

    p.status = p:CreateFontString(nil, "OVERLAY", UI.T.fontBody)
    p.status:SetPoint("TOPLEFT", 320, -22)
    p.status:SetText("En attente...")

    p.info = p:CreateFontString(nil, "OVERLAY", UI.T.fontSmall)
    p.info:SetPoint("TOPLEFT", 320, -46)
    UI:SetTextColor(p.info, UI.T.muted)
    p.info:SetText("")

    p.sTime = p:CreateFontString(nil, "OVERLAY", UI.T.fontBody)
    p.sTime:SetPoint("TOPLEFT", 320, -78)

    p.sQuestions = p:CreateFontString(nil, "OVERLAY", UI.T.fontBody)
    p.sQuestions:SetPoint("TOPLEFT", 320, -102)

    p.sStreak = p:CreateFontString(nil, "OVERLAY", UI.T.fontBody)
    p.sStreak:SetPoint("TOPLEFT", 320, -126)

    -- Host quick controls (radio-like buttons)
    p.btnTime = UI:CreateButton(p, "Changer temps", 140, 24)
    p.btnTime:SetPoint("TOPLEFT", 320, -160)

    p.btnQuestions = UI:CreateButton(p, "Changer questions", 140, 24)
    p.btnQuestions:SetPoint("TOPLEFT", 470, -160)

    p.btnStreak = UI:CreateButton(p, "Streak ON/OFF", 140, 24)
    p.btnStreak:SetPoint("TOPLEFT", 320, -190)

    -- Bottom bar
    p.readyBtn = UI:CreateButton(p, "Je suis prêt", 190, 28)
    p.readyBtn:SetPoint("BOTTOMLEFT", 0, 0)

    p.startBtn = UI:CreateButton(p, "Lancer", 190, 28)
    p.startBtn:SetPoint("BOTTOMRIGHT", 0, 0)

    p.readyBtn:SetScript("OnClick", function()
        UI:ToggleReady()
    end)
    p.startBtn:SetScript("OnClick", function()
        WT:HostStartGame()
    end)

    -- Host control scripts (simple UX: cycle valeurs)
    local TIME_STEPS = {"UNTIMED", 10, 15, 20, 30} -- first = unlimited
    local Q_STEPS = {5, 10, 15, 20}

    p.btnTime:SetScript("OnClick", function()
        if not WT.isHost or WT.state ~= "LOBBY" then
            return
        end
        local curMode = WT.settings.timeLimitMode
        local curDur = tonumber(WT.settings.duration or 15) or 15

        local idx = 1
        if curMode ~= "UNTIMED" then
            for i = 2, #TIME_STEPS do
                if TIME_STEPS[i] == curDur then
                    idx = i
                    break
                end
            end
        end

        idx = idx + 1
        if idx > #TIME_STEPS then
            idx = 1
        end

        if TIME_STEPS[idx] == "UNTIMED" then
            WT.settings.timeLimitMode = "UNTIMED"
            WT.settings.duration = 15
        else
            WT.settings.timeLimitMode = "TIMED"
            WT.settings.duration = TIME_STEPS[idx]
        end

        WT:DebouncedLobbyBroadcast(0.25)
        UI:UpdateLobbyState(WT.game.players, WT.readyMap, WT.sessionId, WT.isHost, WT.countdown)
    end)

    p.btnQuestions:SetScript("OnClick", function()
        if not WT.isHost or WT.state ~= "LOBBY" then
            return
        end
        local cur = tonumber(WT.settings.questionsCount or 10) or 10
        local idx = 1
        for i, v in ipairs(Q_STEPS) do
            if v == cur then
                idx = i
                break
            end
        end
        idx = idx + 1;
        if idx > #Q_STEPS then
            idx = 1
        end
        WT.settings.questionsCount = Q_STEPS[idx]
        WT:DebouncedLobbyBroadcast(0.25)
        UI:UpdateLobbyState(WT.game.players, WT.readyMap, WT.sessionId, WT.isHost, WT.countdown)
    end)

    p.btnStreak:SetScript("OnClick", function()
        if not WT.isHost or WT.state ~= "LOBBY" then
            return
        end
        WT.settings.streak = WT.settings.streak or {
            enabled = false,
            every = 3,
            bonus = 150
        }
        WT.settings.streak.enabled = not WT.settings.streak.enabled
        WT:DebouncedLobbyBroadcast(0.25)
        UI:UpdateLobbyState(WT.game.players, WT.readyMap, WT.sessionId, WT.isHost, WT.countdown)
    end)
end

-- =========
-- Build: HISTORY
-- =========
function UI:_BuildHistoryPanel()
    local p = self.pHistory

    p.title = p:CreateFontString(nil, "OVERLAY", UI.T.fontH1)
    p.title:SetPoint("TOPLEFT", 0, 0)
    p.title:SetText("Historique (10 dernières parties)")

    p.box = CreateFrame("Frame", nil, p, "BackdropTemplate")
    p.box:SetPoint("TOPLEFT", 0, -22)
    p.box:SetPoint("BOTTOMRIGHT", 0, 36)
    p.box:SetBackdrop({
        bgFile = UI.T.bgFile
    })
    p.box:SetBackdropColor(0, 0, 0, 0.25)

    p.scroll, p.content = UI:CreateScrollArea(p.box, "WowTriviaHistoryScroll", {
        x = 8,
        y = -8
    }, {
        x = -28,
        y = 8
    })
    p.text = p.content:CreateFontString(nil, "OVERLAY", UI.T.fontBody)
    p.text:SetPoint("TOPLEFT", 0, 0)
    p.text:SetJustifyH("LEFT")
    p.text:SetJustifyV("TOP")
    p.text:SetText("")

    p.btnBack = UI:CreateButton(p, "Retour", 190, 28)
    p.btnBack:SetPoint("BOTTOMLEFT", 0, 0)
    p.btnBack:SetScript("OnClick", function()
        UI:ShowLobby()
    end)

    p.btnRefresh = UI:CreateButton(p, "Rafraîchir", 190, 28)
    p.btnRefresh:SetPoint("BOTTOMRIGHT", 0, 0)
    p.btnRefresh:SetScript("OnClick", function()
        UI:UpdateHistory()
    end)
end

function UI:UpdateHistory()
    self:InitMain()
    local p = self.pHistory
    local h = WowTriviaDB and WowTriviaDB.history or {}

    if #h == 0 then
        p.text:SetText("Historique vide.\n\nJoue au moins une partie en tant que host pour enregistrer l’historique.")
    else
        local lines = {}
        for i = 1, math.min(#h, 10) do
            local e = h[i]
            local when = e.endedAtServer and date("%d/%m/%Y %H:%M", e.endedAtServer) or "?"
            local sid = e.sessionId or "-"
            local pc = (e.players and #e.players) or 0
            local s = e.settings or {}
            local cfg = (s.timeLimitMode == "UNTIMED") and
                            (("%d questions • temps illimité"):format(tonumber(s.questionsCount or 10) or 10)) or
                            (("%d questions • %ds"):format(tonumber(s.questionsCount or 10) or 10,
                    tonumber(s.duration or 15) or 15))

            local top = SortScores(e.scores, e.players)
            local function fmt(k)
                local r = top[k];
                if not r then
                    return "-"
                end
                return ("%s (%d)"):format(Short(r.name), r.score)
            end

            lines[#lines + 1] = ("|cff00c8ff%d)|r %s  |  Session %s  |  %d joueurs"):format(i, when, sid, pc)
            lines[#lines + 1] = ("   %s"):format(cfg)
            lines[#lines + 1] = ("   Top3: %s / %s / %s"):format(fmt(1), fmt(2), fmt(3))
            lines[#lines + 1] = ""
        end
        p.text:SetText(table.concat(lines, "\n"))
    end

    p.text:SetWidth((p.box:GetWidth() or 580) - 40)
    local height = (p.text:GetStringHeight() or 0) + 10
    if height < 1 then
        height = 1
    end
    p.content:SetHeight(height)
end

-- =========
-- Build: QUESTION
-- =========
function UI:_BuildQuestionPanel()
    local p = self.pQuestion

    p.progress = p:CreateFontString(nil, "OVERLAY", UI.T.fontSmall)
    p.progress:SetPoint("TOPLEFT", 0, 0)
    UI:SetTextColor(p.progress, UI.T.muted)
    p.progress:SetText("Question -/-")

    p.timerText = p:CreateFontString(nil, "OVERLAY", UI.T.fontSmall)
    p.timerText:SetPoint("TOPRIGHT", 0, 0)
    UI:SetTextColor(p.timerText, UI.T.muted)
    p.timerText:SetText("")

    p.timerBar = CreateFrame("StatusBar", nil, p, "BackdropTemplate")
    p.timerBar:SetPoint("TOPLEFT", 0, -18)
    p.timerBar:SetPoint("TOPRIGHT", 0, -18)
    p.timerBar:SetHeight(10)
    p.timerBar:SetStatusBarTexture(UI.T.statusbar)
    p.timerBar:SetMinMaxValues(0, 1)
    p.timerBar:SetValue(1)
    p.timerBar:SetBackdrop({
        bgFile = UI.T.bgFile
    })
    p.timerBar:SetBackdropColor(0, 0, 0, 0.35)

    p.question = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    p.question:SetPoint("TOPLEFT", 0, -40)
    p.question:SetPoint("TOPRIGHT", 0, -40)
    p.question:SetJustifyH("LEFT")
    p.question:SetJustifyV("TOP")
    p.question:SetText("")

    p.answerBtns = {}
    for i = 1, 4 do
        local b = UI:CreateButton(p, "Réponse " .. i, 0, 30)
        b:SetPoint("TOPLEFT", 0, -110 - (i - 1) * 36)
        b:SetPoint("TOPRIGHT", 0, -110 - (i - 1) * 36)
        b.answerIndex = i
        b:SetScript("OnClick", function()
            UI:OnAnswerClicked(i)
        end)
        p.answerBtns[i] = b
    end

    p.feedback = p:CreateFontString(nil, "OVERLAY", UI.T.fontBody)
    p.feedback:SetPoint("BOTTOMLEFT", 0, 34)
    p.feedback:SetPoint("BOTTOMRIGHT", 0, 34)
    p.feedback:SetJustifyH("CENTER")
    p.feedback:SetText("")

    p.btnScores = UI:CreateButton(p, "Scores", 190, 28)
    p.btnScores:SetPoint("BOTTOMLEFT", 0, 0)
    p.btnScores:SetScript("OnClick", function()
        UI:ShowScoreboardInGame(WT.game.scores, WT.game.players, WT.sessionId, WT.isHost)
    end)

    p.btnReveal = UI:CreateButton(p, "Révéler (Host)", 190, 28)
    p.btnReveal:SetPoint("BOTTOMRIGHT", 0, 0)
    p.btnReveal:SetScript("OnClick", function()
        if not (WT.isHost and WT.state == "RUNNING") then
            return
        end
        if UI.current and UI.current.startAtServer and GetServerTime() < UI.current.startAtServer then
            p.feedback:SetText("Attends le départ…")
            return
        end
        WT:HostReveal()
    end)
end

-- =========
-- Build: END / Scores
-- =========
function UI:_BuildEndPanel()
    local p = self.pEnd

    p.title = p:CreateFontString(nil, "OVERLAY", UI.T.fontH1)
    p.title:SetPoint("TOPLEFT", 0, 0)
    p.title:SetText("Résultats")

    p.podium = p:CreateFontString(nil, "OVERLAY", UI.T.fontTitle)
    p.podium:SetPoint("TOPLEFT", 0, -26)
    p.podium:SetJustifyH("LEFT")
    p.podium:SetText("")

    p.box = CreateFrame("Frame", nil, p, "BackdropTemplate")
    p.box:SetPoint("TOPLEFT", 0, -86)
    p.box:SetPoint("BOTTOMRIGHT", 0, 36)
    p.box:SetBackdrop({
        bgFile = UI.T.bgFile
    })
    p.box:SetBackdropColor(0, 0, 0, 0.25)

    p.scroll, p.content = UI:CreateScrollArea(p.box, "WowTriviaEndScroll", {
        x = 8,
        y = -8
    }, {
        x = -28,
        y = 8
    })
    p.text = p.content:CreateFontString(nil, "OVERLAY", UI.T.fontBody)
    p.text:SetPoint("TOPLEFT", 0, 0)
    p.text:SetJustifyH("LEFT")
    p.text:SetJustifyV("TOP")
    p.text:SetText("")

    p.btnLobby = UI:CreateButton(p, "Retour lobby", 190, 28)
    p.btnLobby:SetPoint("BOTTOMLEFT", 0, 0)
    p.btnLobby:SetScript("OnClick", function()
        WT._forceLobbyHidden = nil
        UI:ShowLobby()
        UI:UpdateLobbyState(WT.game.players, WT.readyMap, WT.sessionId, WT.isHost, WT.countdown)
    end)

    p.btnReplay = UI:CreateButton(p, "Rejouer (Host)", 190, 28)
    p.btnReplay:SetPoint("BOTTOMRIGHT", 0, 0)
    p.btnReplay:SetScript("OnClick", function()
        WT:HostRematch()
    end)

    p.btnBackQuestion = UI:CreateButton(p, "Retour question", 190, 28)
    p.btnBackQuestion:SetPoint("BOTTOMLEFT", 0, 0)
    p.btnBackQuestion:SetScript("OnClick", function()
        UI:ShowPanel("QUESTION")
    end)
    p.btnBackQuestion:Hide()

end

-- =========
-- Public API (bridge): tes appels existants restent valides
-- =========
function UI:ShowLobby()
    UI:InitMain()
    if WT._forceLobbyHidden then
        return
    end
    UI.main:Show()
    UI:ShowPanel("LOBBY")
    UI:UpdateLobbyState(WT.game.players, WT.readyMap, WT.sessionId, WT.isHost, WT.countdown)
    UI:RefreshTabsVisibility()

end

function UI:ShowHistory()
    UI:InitMain()
    UI.main:Show()
    UI:ShowPanel("HISTORY")
    UI:UpdateHistory()
end

function UI:ShowQuestion(payload)
    UI:InitMain()
    UI.main:Show()
    UI:ShowPanel("QUESTION")
    UI:RefreshTabsVisibility()

    UI._endScreenActive = false
    UI:_CancelAllUiTimers()

    local p = UI.pQuestion

    local startAtServer = tonumber(payload.startAtServer) or GetServerTime()
    UI.current = {
        sessionId = payload.sessionId,
        qid = payload.q.id,
        startAtServer = startAtServer,
        timed = (payload.timed ~= false) and (payload.duration ~= nil),
        duration = payload.duration,
        round = payload.round,
        total = payload.total,
        answered = false,
        ended = false,
        myAnswer = nil,
        playerName = GetUnitName("player", true) or UnitName("player")
    }

    p.progress:SetText(("Question %d/%d"):format(payload.round or 1, payload.total or 10))
    p.question:SetText(payload.q.question or "")
    p.feedback:SetText("")

    for i = 1, 4 do
        local b = p.answerBtns[i]
        b:SetText(payload.q.answers[i] or ("Réponse " .. i))
        b:Enable()
        if b.GetFontString and b:GetFontString() then
            b:GetFontString():SetTextColor(1, 1, 1, 1)
        end
    end

    local isUntimed = (WT.settings and WT.settings.timeLimitMode == "UNTIMED") or (payload.timed == false)
    if UI.current.timed then
        p.timerBar:Show()
        p.timerBar:SetValue(1)
        p.timerText:SetText(("Temps : %.1fs"):format(tonumber(payload.duration or 15) or 15))
    else
        p.timerBar:Hide()
        p.timerText:SetText("Temps : illimité")
    end

    if WT.isHost and isUntimed then
        p.btnReveal:Show()
        p.btnReveal:Enable()
    else
        p.btnReveal:Hide()
    end

    UI.ticker = C_Timer.NewTicker(0.05, function()
        UI:Tick()
    end)
end

function UI:Tick()
    if not UI.current or UI.current.ended then
        return
    end
    local p = UI.pQuestion

    local nowS = GetServerTime()
    local startS = tonumber(UI.current.startAtServer) or nowS

    if not UI.current.timed then
        if nowS < startS then
            p.timerText:SetText(("Départ : %.1fs"):format(startS - nowS))
        else
            p.timerText:SetText("Temps : illimité")
        end
        return
    end

    local duration = tonumber(UI.current.duration or 15) or 15
    if nowS < startS then
        p.timerBar:SetValue(1)
        p.timerText:SetText(("Départ : %.1fs"):format(startS - nowS))
        return
    end

    local left = duration - (nowS - startS)
    if left < 0 then
        left = 0
    end

    local ratio = (duration > 0) and (left / duration) or 0
    p.timerBar:SetValue(ratio)
    p.timerText:SetText(("Temps : %.1fs"):format(left))

    if left <= 0 then
        UI.current.ended = true
        for i = 1, 4 do
            UI.pQuestion.answerBtns[i]:Disable()
        end
        if not UI.current.answered then
            p.feedback:SetText("Temps écoulé.")
        end
        UI:_CancelAllUiTimers()
    end
end

function UI:OnAnswerClicked(i)
    if not UI.current or UI.current.answered or UI.current.ended then
        return
    end
    local p = UI.pQuestion

    local nowS = GetServerTime()
    if UI.current.startAtServer and nowS < UI.current.startAtServer then
        p.feedback:SetText("Attends le départ…")
        return
    end

    UI.current.answered = true
    UI.current.myAnswer = i
    for k = 1, 4 do
        p.answerBtns[k]:Disable()
    end
    p.feedback:SetText("Réponse envoyée.")

    WT:SendAnswer(UI.current.qid, i)
end

function UI:Reveal(data)
    if not UI.pQuestion then
        return
    end
    if not UI.current then
        UI.current = {
            ended = true
        }
    end
    UI:_CancelAllUiTimers()

    local p = UI.pQuestion
    local correct = tonumber(data.correct)
    local deltas = data.deltas or {}
    local myName = UI.current.playerName or (GetUnitName("player", true) or UnitName("player"))
    local myDelta = tonumber(deltas[myName] or 0)
    local sb = data.streakBonus or {}
    local sc = data.streakCount or {}
    local myStreakBonus = tonumber(sb[myName] or 0) or 0
    local myStreakCount = tonumber(sc[myName] or 0) or 0

    local myAnswer = UI.current.myAnswer

    for i = 1, 4 do
        local b = p.answerBtns[i]
        if b.GetFontString and b:GetFontString() then
            b:GetFontString():SetTextColor(1, 1, 1, 1)
        end
    end

    local streakPart = ""
    if myStreakBonus > 0 then
        streakPart = (" (Streak x%d : %+d)"):format(myStreakCount, myStreakBonus)
    elseif myStreakCount > 0 and (myAnswer == correct) then
        streakPart = (" (Streak x%d)"):format(myStreakCount)
    end

    if correct and p.answerBtns[correct] and p.answerBtns[correct].GetFontString then
        p.answerBtns[correct]:GetFontString():SetTextColor(unpack(UI.T.good))
    end

    if myAnswer and p.answerBtns[myAnswer] and p.answerBtns[myAnswer].GetFontString then
        if myAnswer ~= correct then
            p.answerBtns[myAnswer]:GetFontString():SetTextColor(unpack(UI.T.bad))
        else
            p.answerBtns[myAnswer]:GetFontString():SetTextColor(unpack(UI.T.good))
        end
    end

    local msg
    if myAnswer == nil then
        msg = ("Pas de réponse. %+d points."):format(myDelta)
    elseif myAnswer == correct then
        msg = ("Bonne réponse ! %+d points."):format(myDelta)
    else
        msg = ("Mauvaise réponse. %+d points."):format(myDelta)
    end

    -- streakPart optionnel : tu peux l’injecter ici si tu veux
    if myStreakBonus > 0 then
        msg = msg .. (" (Streak x%d : %+d)"):format(myStreakCount, myStreakBonus)
    elseif myStreakCount > 0 and (myAnswer == correct) then
        msg = msg .. (" (Streak x%d)"):format(myStreakCount)
    end

    if data.explanation and data.explanation ~= "" then
        msg = msg .. "\n" .. data.explanation
    end

    p.feedback:SetText(msg)
end

function UI:ShowScoreboardInGame(scores, players, sessionId, isHost)
    UI:InitMain()
    UI.main:Show()

    -- Affiche le panel END comme "scoreboard", mais SANS stopper le ticker (chrono)
    if UI.pLobby then
        UI.pLobby:Hide()
    end
    if UI.pHistory then
        UI.pHistory:Hide()
    end
    if UI.pQuestion then
        UI.pQuestion:Hide()
    end
    if UI.pEnd then
        UI.pEnd:Show()
    end

    UI.mode = "END"

    -- Important: ne pas toucher à UI.ticker ici
    -- UI:_CancelAllUiTimers()  -- <-- surtout pas

    -- Rendu identique à ShowEnd
    local p = UI.pEnd
    local list = SortScores(scores, players)

    local function fmt(i)
        local r = list[i]
        if not r then
            return "-"
        end
        return ("%s (%d)"):format(Short(r.name), r.score)
    end

    p.podium:SetText(("|cffffd2001)|r %s\n|cffc0c0c02)|r %s\n|cffcd7f323)|r %s"):format(fmt(1), fmt(2), fmt(3)))

    local lines = {}
    for i, r in ipairs(list) do
        lines[#lines + 1] = ("%d) %s  -  %d"):format(i, Short(r.name), r.score)
    end
    if #lines == 0 then
        lines[1] = "(Aucun score)"
    end

    p.text:SetText(table.concat(lines, "\n"))
    p.text:SetWidth((p.box:GetWidth() or 580) - 40)
    local height = (p.text:GetStringHeight() or 0) + 10
    if height < 1 then
        height = 1
    end
    p.content:SetHeight(height)

    UI.main.sub:SetText("Session: " .. tostring(sessionId or "-"))

    -- UX: en RUNNING, on veut "Retour question" et on cache les actions de fin
    if WT and WT.state == "RUNNING" then
        if p.btnBackQuestion then
            p.btnBackQuestion:Show()
        end
        if p.btnLobby then
            p.btnLobby:Hide()
        end
        if p.btnReplay then
            p.btnReplay:Hide()
        end
    else
        if p.btnBackQuestion then
            p.btnBackQuestion:Hide()
        end
        if p.btnLobby then
            p.btnLobby:Show()
        end
        if isHost then
            p.btnReplay:Show()
            p.btnReplay:Enable()
        else
            p.btnReplay:Hide()
        end
    end
end

function UI:ShowEnd(scores, players, sessionId, isHost)
    if WT and WT.state ~= "END" then
        -- si quelqu'un appelle ShowEnd en plein jeu, on bascule vers la version safe
        return UI:ShowScoreboardInGame(scores, players, sessionId, isHost)
    end

    UI:InitMain()
    UI.main:Show()
    UI:ShowPanel("END")
    UI:_CancelAllUiTimers()
    UI._endScreenActive = true

    local p = UI.pEnd
    -- En écran de fin : on veut Retour lobby, pas Retour question
    if p.btnBackQuestion then
        p.btnBackQuestion:Hide()
    end
    if p.btnLobby then
        p.btnLobby:Show()
    end
    if isHost then
        p.btnReplay:Show();
        p.btnReplay:Enable()
    else
        p.btnReplay:Hide()
    end

    local list = SortScores(scores, players)

    local function fmt(i)
        local r = list[i]
        if not r then
            return "-"
        end
        return ("%s (%d)"):format(Short(r.name), r.score)
    end

    p.podium:SetText(("|cffffd2001)|r %s\n|cffc0c0c02)|r %s\n|cffcd7f323)|r %s"):format(fmt(1), fmt(2), fmt(3)))

    local lines = {}
    for i, r in ipairs(list) do
        lines[#lines + 1] = ("%d) %s  -  %d"):format(i, Short(r.name), r.score)
    end
    if #lines == 0 then
        lines[1] = "(Aucun score)"
    end

    p.text:SetText(table.concat(lines, "\n"))
    p.text:SetWidth((p.box:GetWidth() or 580) - 40)
    local height = (p.text:GetStringHeight() or 0) + 10
    if height < 1 then
        height = 1
    end
    p.content:SetHeight(height)

    if isHost then
        p.btnReplay:Show()
        p.btnReplay:Enable()
    else
        p.btnReplay:Hide()
    end

    UI.main.sub:SetText("Session: " .. tostring(sessionId or "-"))
end

function UI:HideEnd()
    UI._endScreenActive = false
    UI:_CancelAllUiTimers()
end

-- =========
-- Lobby state renderer (remplace ton UI_Lobby:UpdateLobbyState)
-- =========
function UI:UpdateLobbyState(players, readyMap, sessionId, isHost, countdown)
    UI:InitMain()
    local p = UI.pLobby

    UI.main.sub:SetText(("Session: %s • Host: %s"):format(tostring(sessionId or "-"), tostring(WT.hostName or "-")))

    -- Status
    local status = "En attente des joueurs..."
    if countdown and countdown.active then
        status = ("Départ dans %d..."):format(tonumber(countdown.left or 0) or 0)
    else
        local allReady = true
        players = players or {}
        readyMap = readyMap or {}
        for _, pl in ipairs(players) do
            if not readyMap[pl] then
                allReady = false
                break
            end
        end
        if allReady and #players > 0 then
            status = "Tout le monde est prêt."
        end
    end
    p.status:SetText(status)

    -- Settings readout
    p.info:SetText(isHost and "Vous êtes host. Configurez la partie puis lancez." or
                       "Mettez-vous prêt pour démarrer.")
    p.sTime:SetText(TimeLabel(WT.settings))
    p.sQuestions:SetText(QuestionsLabel(WT.settings))
    p.sStreak:SetText(StreakLabel(WT.settings))

    -- Host controls visibility
    if isHost and WT.state == "LOBBY" then
        p.btnTime:Show();
        p.btnQuestions:Show();
        p.btnStreak:Show()
        p.startBtn:Show()
    else
        p.btnTime:Hide();
        p.btnQuestions:Hide();
        p.btnStreak:Hide()
        p.startBtn:Hide()
    end

    -- Ready button label
    p.readyBtn:SetText(WT.ready and "Pas prêt" or "Je suis prêt")
    if countdown and countdown.active then
        p.readyBtn:Disable()
    else
        p.readyBtn:Enable()
    end

    -- Start enable
    if isHost then
        local canStart = (players and #players > 0)
        for _, pl in ipairs(players or {}) do
            if not (readyMap and readyMap[pl]) then
                canStart = false
                break
            end
        end
        if countdown and countdown.active then
            canStart = false
        end
        if canStart then
            p.startBtn:Enable()
        else
            p.startBtn:Disable()
        end
    end

    -- Render players list (scroll lines)
    for _, fs in ipairs(p.playerLines) do
        fs:Hide()
    end

    local y = -2
    local maxW = (p.playersBox:GetWidth() or 300) - 40

    players = players or {}
    readyMap = readyMap or {}

    if #players == 0 then
        if not p.playerLines[1] then
            p.playerLines[1] = p.playersContent:CreateFontString(nil, "OVERLAY", UI.T.fontBody)
            p.playerLines[1]:SetPoint("TOPLEFT", 0, 0)
            p.playerLines[1]:SetWidth(maxW)
        end
        p.playerLines[1]:SetText("(Aucun joueur)")
        p.playerLines[1]:Show()
        p.playersContent:SetHeight(24)
        return
    end

    for i, pl in ipairs(players) do
        local fs = p.playerLines[i]
        if not fs then
            fs = p.playersContent:CreateFontString(nil, "OVERLAY", UI.T.fontBody)
            p.playerLines[i] = fs
        end
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", 0, y)
        fs:SetWidth(maxW)

        local isReady = readyMap[pl] and true or false
        local badge = isReady and "|cff00ff00●|r" or "|cffff4444●|r"
        local hostTag = (WT.hostFull and pl == WT.hostFull) and " |cffffd200(HOST)|r" or ""

        fs:SetText(("%s %s%s"):format(badge, Short(pl), hostTag))
        fs:Show()
        y = y - 22
    end

    p.playersContent:SetHeight(math.max(1, (#players * 22) + 10))
end

-- =========
-- Ready toggle (conserve ton comportement)
-- =========
function UI:ToggleReady()
    WT.ready = not WT.ready
    local meFull = GetUnitName("player", true) or UnitName("player")
    WT.readyMap = WT.readyMap or {}
    WT.readyMap[meFull] = WT.ready
    WT:SendReady(WT.ready)
    UI:UpdateLobbyState(WT.game.players, WT.readyMap, WT.sessionId, WT.isHost, WT.countdown)
end

-- =========
-- InitUI entry point
-- =========
function WT:InitUI()
    UI:InitMain()
end
