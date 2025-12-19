local WT = WowTrivia
WT.UI = WT.UI or {}
local UI = WT.UI

-- =========================
-- Constantes Lobby
-- =========================
local TIME_STEPS = {0, 10, 15, 20, 30} -- 0 = illimité
local Q_STEPS = {5, 10, 15, 20} -- nombre de questions

local function StepIndex(steps, value)
    for i, v in ipairs(steps) do
        if v == value then
            return i
        end
    end
    return 1
end

local function SafeSetText(fs, text)
    if fs and fs.SetText then
        fs:SetText(text or "")
    end
end

local function SetupSliderLabels(slider, low, high, text)
    local name = slider and slider.GetName and slider:GetName()
    if not name then
        return
    end

    local lowFS = _G[name .. "Low"]
    local highFS = _G[name .. "High"]
    local textFS = _G[name .. "Text"]

    if lowFS then
        lowFS:SetText(low or "")
    end
    if highFS then
        highFS:SetText(high or "")
    end
    if textFS then
        textFS:SetText(text or "")
    end
end

local function CreateLobbyFrame()
    local f = CreateFrame("Frame", "WowTriviaLobbyFrame", UIParent, "BackdropTemplate")
    f:SetSize(460, 380)
    f:SetPoint("CENTER", 0, 140)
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

    -- Titre
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOP", 0, -12)
    f.title:SetText("WowTrivia - Lobby")

    -- Close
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

    -- Session + Status
    f.session = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.session:SetPoint("TOP", 0, -36)
    f.session:SetText("Session: -")

    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.status:SetPoint("TOP", 0, -58)
    f.status:SetText("En attente...")

    -- =========================
    -- Panneau paramètres Host
    -- =========================
    f.settingsTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.settingsTitle:SetPoint("TOPLEFT", 18, -84)
    f.settingsTitle:SetText("Paramètres (Host)")

    -- Ligne 1 : Temps
    f.timeLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.timeLabel:SetPoint("TOPLEFT", 18, -104)
    f.timeLabel:SetText("Temps: -")

    f.timeSlider = CreateFrame("Slider", "WowTriviaTimeSlider", f, "OptionsSliderTemplate")
    f.timeSlider:SetPoint("TOPLEFT", 18, -124)
    f.timeSlider:SetWidth(320)
    f.timeSlider:SetMinMaxValues(1, #TIME_STEPS)
    f.timeSlider:SetValueStep(1)
    f.timeSlider:SetObeyStepOnDrag(true)
    SetupSliderLabels(f.timeSlider, "Illimité", "30s", "")

    -- Ligne 2 : Questions
    f.qCountLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.qCountLabel:SetPoint("TOPLEFT", 18, -160)
    f.qCountLabel:SetText("Questions: -")

    f.qCountSlider = CreateFrame("Slider", "WowTriviaQCountSlider", f, "OptionsSliderTemplate")
    f.qCountSlider:SetPoint("TOPLEFT", 18, -180)
    f.qCountSlider:SetWidth(320)
    f.qCountSlider:SetMinMaxValues(1, #Q_STEPS)
    f.qCountSlider:SetValueStep(1)
    f.qCountSlider:SetObeyStepOnDrag(true)
    SetupSliderLabels(f.qCountSlider, tostring(Q_STEPS[1]), tostring(Q_STEPS[#Q_STEPS]), "")

    -- Ligne 3 : Streak
    f.streakLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.streakLabel:SetPoint("TOPLEFT", 18, -216)
    f.streakLabel:SetText("Streak: -")

    f.streakBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.streakBtn:SetSize(160, 22)
    f.streakBtn:SetPoint("TOPLEFT", 18, -234)
    f.streakBtn:SetText("Activer / Désactiver")

    -- =========================
    -- Liste joueurs
    -- =========================
    f.playersText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.playersText:SetPoint("TOPLEFT", 18, -268)
    f.playersText:SetPoint("BOTTOMRIGHT", -18, 80)
    f.playersText:SetJustifyH("LEFT")
    f.playersText:SetJustifyV("TOP")
    f.playersText:SetText("")

    -- =========================
    -- Boutons bas
    -- =========================
    f.readyBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.readyBtn:SetSize(200, 28)
    f.readyBtn:SetPoint("BOTTOMLEFT", 18, 18)
    f.readyBtn:SetText("Je suis prêt")

    f.startBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.startBtn:SetSize(200, 28)
    f.startBtn:SetPoint("BOTTOMRIGHT", -18, 18)
    f.startBtn:SetText("Lancer")

    f.historyBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.historyBtn:SetSize(120, 28)
    f.historyBtn:SetPoint("BOTTOM", 0, 18)
    f.historyBtn:SetText("Historique")
    f.historyBtn:SetScript("OnClick", function()
        if UI and UI.ToggleHistory then
            UI:ToggleHistory()
        else
            print("|cffffd200WowTrivia|r UI_History non chargé.")
        end
    end)

    -- =========================
    -- Events / Scripts
    -- =========================
    f.readyBtn:SetScript("OnClick", function()
        UI:ToggleReady()
    end)

    f.startBtn:SetScript("OnClick", function()
        WT:HostStartGame()
    end)

    f.streakBtn:SetScript("OnClick", function()
        if not WT.isHost or WT.state ~= "LOBBY" then
            return
        end
        WT.settings.streak = WT.settings.streak or {
            enabled = false,
            every = 3,
            bonus = 150
        }
        WT.settings.streak.enabled = not WT.settings.streak.enabled

        WT:DebouncedLobbyBroadcast(0.35)
        UI:UpdateLobbyState(WT.game.players, WT.readyMap, WT.sessionId, WT.isHost, WT.countdown)
    end)

    f.timeSlider:SetScript("OnValueChanged", function(slider, idx)
        if slider._lock then
            return
        end
        if not WT.isHost or WT.state ~= "LOBBY" then
            return
        end

        idx = math.floor((idx or 1) + 0.5)
        local v = TIME_STEPS[idx] or 15

        if v == 0 then
            WT.settings.timeLimitMode = "UNTIMED"
            WT.settings.duration = 15
        else
            WT.settings.timeLimitMode = "TIMED"
            WT.settings.duration = v
        end

        WT:DebouncedLobbyBroadcast(0.35)
        UI:UpdateLobbyState(WT.game.players, WT.readyMap, WT.sessionId, WT.isHost, WT.countdown)
    end)

    f.qCountSlider:SetScript("OnValueChanged", function(slider, idx)
        if slider._lock then
            return
        end
        if not WT.isHost or WT.state ~= "LOBBY" then
            return
        end

        idx = math.floor((idx or 1) + 0.5)
        local v = Q_STEPS[idx] or 10

        WT.settings.questionsCount = v

        WT:DebouncedLobbyBroadcast(0.35)
        UI:UpdateLobbyState(WT.game.players, WT.readyMap, WT.sessionId, WT.isHost, WT.countdown)
    end)

    return f
end

function UI:InitLobby()
    if self.lf then
        return
    end
    self.lf = CreateLobbyFrame()
end

function UI:HideLobby(force)
    if self.lf then
        self.lf:Hide()
    end
    if force then
        WT._forceLobbyHidden = true
    end
end

function UI:ShowLobby()
    self:InitLobby()

    -- Transition atomique vers LOBBY
    self:SetMode("LOBBY")
    self._endScreenActive = false

    -- stop timers UI
    self:_CancelAllUiTimers()

    -- ferme les autres frames
    if self.qf then
        self.qf:Hide()
    end
    if self.sf then
        self.sf:Hide()
    end
    if self.ef then
        self.ef:Hide()
    end

    if WT._forceLobbyHidden then
        return
    end
    self.lf:Show()
end

function UI:HideQuestion()
    if self.qf then
        self.qf:Hide()
    end
    if self.StopTicker then
        self:StopTicker()
    end
end

function UI:ToggleReady()
    WT.ready = not WT.ready

    local meFull = GetUnitName("player", true) or UnitName("player")
    WT.readyMap = WT.readyMap or {}
    WT.readyMap[meFull] = WT.ready

    WT:SendReady(WT.ready)
    self:UpdateLobbyState(WT.game.players, WT.readyMap, WT.sessionId, WT.isHost, WT.countdown)
end

local function ReadyLabel(isReady)
    return isReady and "|cff00ff00[PRÊT]|r" or "|cffff4444[PAS PRÊT]|r"
end

function UI:UpdateLobbyState(players, readyMap, sessionId, isHost, countdown)
    self:InitLobby()

    -- Sécurisation anti nil concat / nil SetText
    SafeSetText(self.lf.session, "Session: " .. tostring(sessionId or "-"))

    local status = "En attente des joueurs..."
    if countdown and countdown.active then
        status = string.format("Départ dans %d...", tonumber(countdown.left or 0) or 0)
    else
        local allReady = true
        if players and readyMap then
            for _, p in ipairs(players) do
                if not readyMap[p] then
                    allReady = false
                    break
                end
            end
        else
            allReady = false
        end
        if allReady and (players and #players > 0) then
            status = "Tout le monde est prêt."
        end
    end
    SafeSetText(self.lf.status, status)

    -- Settings (host only)
    local s = WT.settings or {}
    if isHost and WT.state == "LOBBY" then
        self.lf.settingsTitle:Show()
        self.lf.timeLabel:Show();
        self.lf.timeSlider:Show()
        self.lf.qCountLabel:Show();
        self.lf.qCountSlider:Show()
        self.lf.streakLabel:Show();
        self.lf.streakBtn:Show()

        -- TIME
        if s.timeLimitMode == "UNTIMED" then
            SafeSetText(self.lf.timeLabel, "Temps: illimité")
            self.lf.timeSlider._lock = true
            self.lf.timeSlider:SetValue(StepIndex(TIME_STEPS, 0))
            self.lf.timeSlider._lock = false
        else
            local d = tonumber(s.duration or 15) or 15
            SafeSetText(self.lf.timeLabel, "Temps: " .. d .. "s")
            self.lf.timeSlider._lock = true
            self.lf.timeSlider:SetValue(StepIndex(TIME_STEPS, d))
            self.lf.timeSlider._lock = false
        end

        -- QUESTIONS
        local qc = tonumber(s.questionsCount or 10) or 10
        SafeSetText(self.lf.qCountLabel, "Questions: " .. qc)
        self.lf.qCountSlider._lock = true
        self.lf.qCountSlider:SetValue(StepIndex(Q_STEPS, qc))
        self.lf.qCountSlider._lock = false

        -- STREAK label
        local streakOn = (s.streak and s.streak.enabled) and true or false
        if streakOn then
            local every = tonumber(s.streak.every or 3) or 3
            local bonus = tonumber(s.streak.bonus or 150) or 150
            SafeSetText(self.lf.streakLabel, string.format("Streak: ON (+%d tous les %d)", bonus, every))
        else
            SafeSetText(self.lf.streakLabel, "Streak: OFF")
        end
    else
        self.lf.settingsTitle:Hide()
        self.lf.timeLabel:Hide();
        if self.lf.timeSlider then
            self.lf.timeSlider:Hide()
        end
        self.lf.qCountLabel:Hide();
        if self.lf.qCountSlider then
            self.lf.qCountSlider:Hide()
        end
        self.lf.streakLabel:Hide();
        self.lf.streakBtn:Hide()
    end

    -- Liste joueurs
    local lines = {}
    players = players or {}
    readyMap = readyMap or {}

    for _, pFull in ipairs(players) do
        local pShort = WT:ShortName(pFull)
        lines[#lines + 1] = string.format("%s  %s", ReadyLabel(readyMap[pFull]), tostring(pShort))
    end

    if #lines == 0 then
        lines[#lines + 1] = "(Aucun joueur)"
    end

    SafeSetText(self.lf.playersText, table.concat(lines, "\n"))

    -- Bouton start (host)
    if isHost then
        self.lf.startBtn:Show()

        local canStart = (#players > 0)
        for _, p in ipairs(players) do
            if not readyMap[p] then
                canStart = false
                break
            end
        end
        if countdown and countdown.active then
            canStart = false
        end

        if canStart then
            self.lf.startBtn:Enable()
        else
            self.lf.startBtn:Disable()
        end
    else
        self.lf.startBtn:Hide()
    end

    -- Ready label
    if WT.ready then
        self.lf.readyBtn:SetText("Pas prêt")
    else
        self.lf.readyBtn:SetText("Je suis prêt")
    end

    if countdown and countdown.active then
        self.lf.readyBtn:Disable()
    else
        self.lf.readyBtn:Enable()
    end

    -- Affiche le lobby seulement si on n'est pas déjà dans l'écran lobby
    if not (self.lf and self.lf:IsShown()) then
        self:ShowLobby()
    end

end
