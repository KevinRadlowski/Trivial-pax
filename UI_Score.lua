local WT = WowTrivia
WT.UI = WT.UI or {}
local UI = WT.UI

local function CreateScoreFrame()
    local f = CreateFrame("Frame", "WowTriviaScoreFrame", UIParent, "BackdropTemplate")
    f:SetSize(360, 280)
    f:SetPoint("CENTER", 0, -220)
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

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOP", 0, -12)
    f.title:SetText("Scoreboard")

    f.body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.body:SetPoint("TOPLEFT", 16, -44)
    f.body:SetPoint("BOTTOMRIGHT", -16, 16)
    f.body:SetJustifyH("LEFT")
    f.body:SetJustifyV("TOP")
    f.body:SetText("")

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

function UI:UpdateScoreboard(scores, players, forceShow)
    if not self.sf then
        self.sf = CreateScoreFrame()
    end
    if not scores or not players then
        return
    end

    local list = {}
    for _, p in ipairs(players) do
        list[#list + 1] = {
            name = p,
            score = (scores[p] or 0)
        }
    end
    table.sort(list, function(a, b)
        if a.score == b.score then
            return a.name < b.name
        end
        return a.score > b.score
    end)

    local lines = {}
    for i, row in ipairs(list) do
        lines[#lines + 1] = string.format("%d) %s  -  %d", i, WT:ShortName(row.name), row.score)
    end

    self.sf.body:SetText(table.concat(lines, "\n"))

    if forceShow then
        self.sf:Show()
    end
end

function UI:ShowScoreboard(scores, players)
    self:UpdateScoreboard(scores, players, true)
end

function UI:ToggleScoreboard()
    if not self.sf then
        self.sf = CreateScoreFrame()
    end
    if self.sf:IsShown() then
        self.sf:Hide()
    else
        self:UpdateScoreboard(WT.game.scores, WT.game.players, true)
    end
end

