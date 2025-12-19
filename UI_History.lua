local WT = WowTrivia
WT.UI = WT.UI or {}
local UI = WT.UI

-- =========================
-- Historique UI
-- =========================

local function SafeSetText(fs, text)
    if fs and fs.SetText then
        fs:SetText(text or "")
    end
end

local function SortScores(scores, players)
    local list = {}
    players = players or {}
    scores = scores or {}

    for _, p in ipairs(players) do
        list[#list + 1] = { name = p, score = tonumber(scores[p] or 0) or 0 }
    end

    table.sort(list, function(a, b)
        if a.score == b.score then
            return a.name < b.name
        end
        return a.score > b.score
    end)

    return list
end

local function FormatTop3(scores, players)
    local list = SortScores(scores, players)
    local function fmt(i)
        local row = list[i]
        if not row then return "-" end
        return string.format("%s (%d)", WT:ShortName(row.name), row.score)
    end

    return string.format("1) %s  |  2) %s  |  3) %s", fmt(1), fmt(2), fmt(3))
end

local function FormatSettings(settings)
    settings = settings or {}
    local qc = tonumber(settings.questionsCount or 10) or 10
    local mode = settings.timeLimitMode or "TIMED"
    if mode == "UNTIMED" then
        return string.format("%d questions • temps illimité", qc)
    end
    local dur = tonumber(settings.duration or 15) or 15
    return string.format("%d questions • %ds", qc, dur)
end

local function BuildHistoryText()
    local h = WowTriviaDB and WowTriviaDB.history or {}
    if #h == 0 then
        return "Historique vide.\n\nJoue au moins une partie en tant que host pour enregistrer l’historique."
    end

    local lines = {}
    lines[#lines + 1] = "|cffffd200Dernières parties (max 10)|r"
    lines[#lines + 1] = ""

    for i = 1, math.min(#h, 10) do
        local e = h[i]
        local when = e.endedAtServer and date("%d/%m/%Y %H:%M", e.endedAtServer) or "?"
        local sid = e.sessionId or "-"
        local pcount = (e.players and #e.players) or 0

        lines[#lines + 1] = string.format("|cff00c8ff%d)|r %s  |  Session %s  |  %d joueurs", i, when, sid, pcount)
        lines[#lines + 1] = "   " .. FormatSettings(e.settings)
        lines[#lines + 1] = "   " .. FormatTop3(e.scores, e.players)
        lines[#lines + 1] = ""
    end

    return table.concat(lines, "\n")
end

local function CreateHistoryFrame()
    local f = CreateFrame("Frame", "WowTriviaHistoryFrame", UIParent, "BackdropTemplate")
    f:SetSize(560, 380)
    f:SetPoint("CENTER", 0, 120)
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
        insets = { left = 4, right = 4, top = 4, bottom = 4 }
    })
    f:SetBackdropColor(0, 0, 0, 0.92)
    f:Hide()

    f.closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.closeBtn:SetPoint("TOPRIGHT", -4, -4)
    f.closeBtn:SetScript("OnClick", function()
        f:Hide()
    end)

    _G.UISpecialFrames = _G.UISpecialFrames or {}
    table.insert(_G.UISpecialFrames, f:GetName())

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOP", 0, -12)
    f.title:SetText("WowTrivia - Historique")

    -- ScrollFrame (UIPanelScrollFrameTemplate)
    f.scroll = CreateFrame("ScrollFrame", "WowTriviaHistoryScrollFrame", f, "UIPanelScrollFrameTemplate")
    f.scroll:SetPoint("TOPLEFT", 18, -44)
    f.scroll:SetPoint("BOTTOMRIGHT", -34, 56)

    f.content = CreateFrame("Frame", nil, f.scroll)
    f.content:SetSize(1, 1)
    f.scroll:SetScrollChild(f.content)

    f.text = f.content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", 0, 0)
    f.text:SetJustifyH("LEFT")
    f.text:SetJustifyV("TOP")
    f.text:SetText("")

    -- Boutons bas
    f.btnRefresh = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.btnRefresh:SetSize(140, 26)
    f.btnRefresh:SetPoint("BOTTOMLEFT", 18, 18)
    f.btnRefresh:SetText("Rafraîchir")

    f.btnClose = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.btnClose:SetSize(140, 26)
    f.btnClose:SetPoint("BOTTOMRIGHT", -18, 18)
    f.btnClose:SetText("Fermer")
    f.btnClose:SetScript("OnClick", function()
        f:Hide()
    end)

    f.btnRefresh:SetScript("OnClick", function()
        if UI and UI.UpdateHistory then
            UI:UpdateHistory()
        end
    end)

    return f
end

function UI:InitHistory()
    if self.hf then return end
    self.hf = CreateHistoryFrame()
end

function UI:UpdateHistory()
    self:InitHistory()
    local txt = BuildHistoryText()
    SafeSetText(self.hf.text, txt)

    -- Ajuste la hauteur du scroll content selon la taille du texte
    local w = (self.hf.scroll:GetWidth() or 480) - 10
    self.hf.text:SetWidth(w)

    local h = (self.hf.text:GetStringHeight() or 0) + 10
    if h < 1 then h = 1 end
    self.hf.content:SetHeight(h)
end

function UI:ShowHistory()
    self:InitHistory()
    self:UpdateHistory()
    self.hf:Show()
end

function UI:ToggleHistory()
    self:InitHistory()
    if self.hf:IsShown() then
        self.hf:Hide()
    else
        self:ShowHistory()
    end
end
