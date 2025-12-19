local WT = WowTrivia
WT.UI = WT.UI or {}
local UI = WT.UI

local function CreateBaseFrame()
    local f = CreateFrame("Frame", "WowTriviaQuestionFrame", UIParent, "BackdropTemplate")
    f:SetSize(520, 320)
    f:SetPoint("CENTER")
    f:SetMovable(true)

    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetBackdrop({
        bgFile = "Interface/Tooltips/UI-Tooltip-Background",
        edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 16,
        insets = {
            left = 4,
            right = 4,
            top = 4,
            bottom = 4
        }
    })
    f:SetBackdropColor(0, 0, 0, 0.9)
    f:Hide()

    -- Bouton de fermeture (X)
    f.closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.closeBtn:SetPoint("TOPRIGHT", -4, -4)
    f.closeBtn:SetScript("OnClick", function()
        if UI.HideAll then
            UI:HideAll(true)
        else
            UI:HideLobby(true)
        end
    end)

    -- ESC
    _G.UISpecialFrames = _G.UISpecialFrames or {}
    table.insert(_G.UISpecialFrames, f:GetName())

    return f
end

local function StopTicker(self)
    if self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
end

local function CleanButtonLabel(text)
    if not text then
        return ""
    end
    -- retire suffixes du type " (Bonne)" / " (Ta réponse)" / "(Correct)"
    text = text:gsub("%s*%((.-)%)%s*$", "")
    return text
end

function UI:InitQuestionFrame()
    self.qf = CreateBaseFrame()

    self.qf.title = self.qf:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    self.qf.title:SetPoint("TOP", 0, -12)
    self.qf.title:SetText("WowTrivia")

    self.qf.progress = self.qf:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.qf.progress:SetPoint("TOP", 0, -40)
    self.qf.progress:SetText("Question 1/10")

    self.qf.question = self.qf:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    self.qf.question:SetPoint("TOPLEFT", 18, -70)
    self.qf.question:SetPoint("TOPRIGHT", -18, -70)
    self.qf.question:SetJustifyH("LEFT")
    self.qf.question:SetJustifyV("TOP")
    self.qf.question:SetText("...")

    -- Feedback (explication / message)
    self.qf.feedback = self.qf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self.qf.feedback:SetPoint("BOTTOM", 0, 64)
    self.qf.feedback:SetJustifyH("CENTER")
    self.qf.feedback:SetJustifyV("BOTTOM")
    self.qf.feedback:SetText("")

    -- Bouton Scores
    self.qf.scoreBtn = CreateFrame("Button", nil, self.qf, "UIPanelButtonTemplate")
    self.qf.scoreBtn:SetSize(120, 24)
    self.qf.scoreBtn:SetPoint("BOTTOMLEFT", 18, 14)
    self.qf.scoreBtn:SetText("Scores")
    self.qf.scoreBtn:SetScript("OnClick", function()
        UI:ToggleScoreboard()
    end)

    -- Bouton Révéler (HOST ONLY) - utile en mode illimité
    self.qf.revealBtn = CreateFrame("Button", nil, self.qf, "UIPanelButtonTemplate")
    self.qf.revealBtn:SetSize(120, 24)
    self.qf.revealBtn:SetPoint("BOTTOMRIGHT", -18, 14)
    self.qf.revealBtn:SetText("Révéler")
    self.qf.revealBtn:SetScript("OnClick", function()
        if not (WT.isHost and WT.state == "RUNNING") then
            return
        end
        -- évite de révéler avant le départ serveur
        if UI and UI.current and UI.current.startAtServer and GetServerTime() < UI.current.startAtServer then
            if UI.qf and UI.qf.feedback then
                UI.qf.feedback:SetText("Attends le départ…")
            end
            return
        end
        WT:HostReveal()
    end)

    self.qf.revealBtn:Hide()

    -- Barre de temps
    self.qf.timerBar = CreateFrame("StatusBar", nil, self.qf, "BackdropTemplate")
    self.qf.timerBar:SetSize(460, 14)
    self.qf.timerBar:SetPoint("BOTTOM", 0, 46)
    self.qf.timerBar:SetStatusBarTexture("Interface/TargetingFrame/UI-StatusBar")
    self.qf.timerBar:SetMinMaxValues(0, 1)
    self.qf.timerBar:SetValue(1)
    self.qf.timerBar:SetBackdrop({
        bgFile = "Interface/Tooltips/UI-Tooltip-Background"
    })
    self.qf.timerBar:SetBackdropColor(0, 0, 0, 0.6)

    self.qf.timerText = self.qf:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.qf.timerText:SetPoint("BOTTOM", 0, 28)
    self.qf.timerText:SetText("Temps: 15.0s")

    -- Réponses (remontées)
    self.qf.buttons = {}
    for i = 1, 4 do
        local b = CreateFrame("Button", nil, self.qf, "UIPanelButtonTemplate")
        b:SetSize(480, 28)
        b:SetPoint("TOP", 0, -130 - (i - 1) * 34)
        b:SetText("Réponse " .. i)
        b.answerIndex = i

        b:SetScript("OnClick", function(btn)
            UI:OnAnswerClicked(btn.answerIndex)
        end)

        self.qf.buttons[i] = b
    end
end

function UI:ShowQuestion(payload)
    -- Transition atomique vers QUESTION
    self:SetMode("QUESTION")
    self._endScreenActive = false

    -- stop tout ce qui pourrait ré-afficher des trucs
    self:_CancelAllUiTimers()

    -- ferme les autres écrans
    if self.ef then
        self.ef:Hide()
    end
    if self.lf then
        self.lf:Hide()
    end
    if self.sf then
        self.sf:Hide()
    end

    if not self.qf then
        self:InitQuestionFrame()
    end
    self._endScreenActive = false
    if not self.qf then
        self:InitQuestionFrame()
    end

    local function ServerToLocal(serverTs)
        return GetTime() + (serverTs - GetServerTime())
    end

    local startAtServer = tonumber(payload.startAtServer) or GetServerTime()

    self.current = {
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

    -- reset UI
    self.qf.progress:SetText(string.format("Question %d/%d", payload.round or 1, payload.total or 10))
    self.qf.question:SetText(payload.q.question or "")
    self.qf.feedback:SetText("")
    if self.current.timed then
        self.qf.timerBar:Show()
        self.qf.timerBar:SetValue(1)
        self.qf.timerText:SetText(string.format("Temps: %.1fs", payload.duration or 15))
    else
        self.qf.timerBar:Hide()
        self.qf.timerText:SetText("Temps: illimité")
    end

    for i = 1, 4 do
        local b = self.qf.buttons[i]
        b:SetText(payload.q.answers[i] or ("Réponse " .. i))
        b:Enable()
        if b.GetFontString and b:GetFontString() then
            b:GetFontString():SetTextColor(1, 1, 1, 1) -- reset color
        end
    end
    -- Révéler: uniquement si HOST + mode illimité (UNTIMED)
    local isUntimed = (WT.settings and WT.settings.timeLimitMode == "UNTIMED") or (payload.timed == false)
    if WT.isHost and isUntimed then
        self.qf.revealBtn:Show()
        self.qf.revealBtn:Enable()
    else
        self.qf.revealBtn:Hide()
    end

    self.qf:Show()

    StopTicker(self)
    self.ticker = C_Timer.NewTicker(0.05, function()
        UI:Tick()
    end)
end

function UI:Tick()
    if not self.current or self.current.ended then
        return
    end

    local nowS = GetServerTime()
    local startS = tonumber(self.current.startAtServer) or nowS

    -- Mode illimité
    if self.current and not self.current.timed then
        if nowS < startS then
            local untilStart = startS - nowS
            self.qf.timerText:SetText(string.format("Départ: %.1fs", untilStart))
        else
            self.qf.timerText:SetText("Temps: illimité")
        end
        return
    end

    local duration = tonumber(self.current.duration or 15) or 15

    -- Pas encore démarrée
    if nowS < startS then
        local untilStart = startS - nowS
        self.qf.timerBar:SetValue(1)
        self.qf.timerText:SetText(string.format("Départ: %.1fs", untilStart))
        return
    end

    local elapsed = nowS - startS
    local left = duration - elapsed
    if left < 0 then
        left = 0
    end

    local ratio = 0
    if duration > 0 then
        ratio = left / duration
    end

    self.qf.timerBar:SetValue(ratio)
    self.qf.timerText:SetText(string.format("Temps: %.1fs", left))

    if left <= 0 then
        self.current.ended = true
        for i = 1, 4 do
            self.qf.buttons[i]:Disable()
        end
        if not self.current.answered then
            self.qf.feedback:SetText("Temps écoulé.")
        end
        StopTicker(self)
    end
end

function UI:OnAnswerClicked(i)
    if not self.current or self.current.answered or self.current.ended then
        return
    end

    -- Interdit de répondre avant le top départ (lead time)
    local nowS = GetServerTime()
    if self.current.startAtServer and nowS < self.current.startAtServer then
        self.qf.feedback:SetText("Attends le départ…")
        return
    end
    self.current.answered = true
    self.current.myAnswer = i

    for k = 1, 4 do
        self.qf.buttons[k]:Disable()
    end
    self.qf.feedback:SetText("Réponse envoyée.")

    WT:SendAnswer(self.current.qid, i)
end

function UI:Reveal(data)
    if not self.qf then
        return
    end
    if not self.current then
        self.current = {
            ended = true
        }
    end

    StopTicker(self)

    local correct = tonumber(data.correct)
    local deltas = data.deltas or {}
    local myName = self.current.playerName or (GetUnitName("player", true) or UnitName("player"))
    local myDelta = tonumber(deltas[myName] or 0)
    local myAnswer = self.current.myAnswer

    -- reset labels + colors
    for i = 1, 4 do
        local b = self.qf.buttons[i]
        b:SetText(CleanButtonLabel(b:GetText()))
        if b.GetFontString and b:GetFontString() then
            b:GetFontString():SetTextColor(1, 1, 1, 1)
        end
    end

    -- highlight correct
    if correct and self.qf.buttons[correct] then
        local b = self.qf.buttons[correct]
        if b.GetFontString and b:GetFontString() then
            b:GetFontString():SetTextColor(0.2, 1, 0.2, 1)
        end
        b:SetText(CleanButtonLabel(b:GetText()) .. " (Bonne)")
    end

    -- highlight my answer
    if myAnswer and self.qf.buttons[myAnswer] then
        local b = self.qf.buttons[myAnswer]
        if myAnswer == correct then
            if b.GetFontString and b:GetFontString() then
                b:GetFontString():SetTextColor(0.2, 1, 0.2, 1)
            end
        else
            if b.GetFontString and b:GetFontString() then
                b:GetFontString():SetTextColor(1, 0.25, 0.25, 1)
            end
            b:SetText(CleanButtonLabel(b:GetText()) .. " (Ta réponse)")
        end
    end

    -- feedback message
    local msg
    if myAnswer == nil then
        msg = string.format("Pas de réponse. %+d points.", myDelta)
    elseif myAnswer == correct then
        msg = string.format("Bonne réponse ! %+d points.", myDelta)
    else
        msg = string.format("Mauvaise réponse. %+d points.", myDelta)
    end

    if data.explanation and data.explanation ~= "" then
        msg = msg .. "\n" .. data.explanation
    end

    self.qf.feedback:SetText(msg)

    -- Update scoreboard si déjà affiché (ou si tu veux l’afficher automatiquement, passe true)
    if UI.sf and UI.sf:IsShown() then
        UI:UpdateScoreboard(data.scores, data.players, false)
    end

    -- Auto scoreboard: uniquement si on est encore en mode QUESTION
    if data.scores and data.players and self:IsMode("QUESTION") and not self._endScreenActive then
        self:_CancelTimer("_scoreAutoTimer")

        local myModeAtSchedule = self.mode
        self._scoreAutoTimer = C_Timer.NewTimer(0.2, function()
            -- si le mode a changé entre-temps => on ignore
            if not UI or UI.mode ~= myModeAtSchedule then
                return
            end
            if UI._endScreenActive then
                return
            end
            UI:ShowScoreboard(data.scores, data.players)
        end)
    end

end

function WT:InitUI()
    -- rien à faire ici, UI s’auto-init
end
