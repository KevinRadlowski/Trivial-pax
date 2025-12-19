local WT = WowTrivia
WT.UI = WT.UI or {}
local UI = WT.UI

local function CreateEndFrame()
    local f = CreateFrame("Frame", "WowTriviaEndFrame", UIParent, "BackdropTemplate")
    f:SetSize(520, 360)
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
        insets = {
            left = 4,
            right = 4,
            top = 4,
            bottom = 4
        }
    })
    f:SetBackdropColor(0, 0, 0, 0.92)
    f:Hide()

    f.closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.closeBtn:SetPoint("TOPRIGHT", -4, -4)
    f.closeBtn:SetScript("OnClick", function()
        if UI.HideAll then
            UI:HideAll(true)
        else
            f:Hide()
        end
    end)

    _G.UISpecialFrames = _G.UISpecialFrames or {}
    table.insert(_G.UISpecialFrames, f:GetName())

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOP", 0, -12)
    f.title:SetText("WowTrivia - Résultats")

    f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.sub:SetPoint("TOP", 0, -40)
    f.sub:SetText("Partie terminée.")

    f.podium = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.podium:SetPoint("TOP", 0, -72)
    f.podium:SetJustifyH("CENTER")
    f.podium:SetText("")

    f.body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.body:SetPoint("TOPLEFT", 18, -130)
    f.body:SetPoint("BOTTOMRIGHT", -18, 68)
    f.body:SetJustifyH("LEFT")
    f.body:SetJustifyV("TOP")
    f.body:SetText("")

    f.btnLobby = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.btnLobby:SetSize(150, 28)
    f.btnLobby:SetPoint("BOTTOMLEFT", 18, 18)
    f.btnLobby:SetText("Retour lobby")
    f.btnLobby:SetScript("OnClick", function()
        -- ferme l'end screen
        UI:HideEnd()
        UI:HideQuestion()

        -- IMPORTANT: réautorise l'UI
        WT._forceLobbyHidden = nil

        -- IMPORTANT: reset countdown (sinon boutons grisés)
        WT.countdown = WT.countdown or {
            active = false,
            left = 0
        }
        WT.countdown.active = false
        WT.countdown.left = 0

        -- IMPORTANT: si je suis host, je force un retour en lobby cohérent
        if WT.isHost then
            WT.state = "LOBBY"

            -- optionnel mais recommandé: reset ready pour une nouvelle partie
            WT.ready = true
            WT.readyMap = WT.readyMap or {}
            for _, p in ipairs(WT.game.players or {}) do
                WT.readyMap[p] = false
            end
            if WT.hostFull then
                WT.readyMap[WT.hostFull] = true
            end

            -- broadcast pour resynchroniser tous les clients au lobby proprement
            WT:BroadcastLobbyState("ALERT")
        end

        -- affiche le lobby + refresh UI
        UI:ShowLobby()
        UI:UpdateLobbyState(WT.game.players, WT.readyMap, WT.sessionId, WT.isHost, WT.countdown)
    end)

    f.btnReplay = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.btnReplay:SetSize(150, 28)
    f.btnReplay:SetPoint("BOTTOM", 0, 18)
    f.btnReplay:SetText("Rejouer")
    f.btnReplay:SetScript("OnClick", function()
        WT:HostRematch()
    end)

    f.btnClose = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.btnClose:SetSize(150, 28)
    f.btnClose:SetPoint("BOTTOMRIGHT", -18, 18)
    f.btnClose:SetText("Fermer")
    f.btnClose:SetScript("OnClick", function()
        if UI.HideAll then
            UI:HideAll(true)
        else
            f:Hide()
        end
    end)

    return f
end

local function SortScores(scores, players)
    local list = {}
    players = players or {}
    scores = scores or {}

    for _, p in ipairs(players) do
        list[#list + 1] = {
            name = p,
            score = tonumber(scores[p] or 0)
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

function UI:InitEnd()
    if self.ef then
        return
    end
    self.ef = CreateEndFrame()
end

function UI:HideEnd()

    if self.ef then
        self.ef:Hide()
    end

    self._endScreenActive = false

    -- Important: quand on quitte l'end screen, on annule aussi les timers UI
    self:_CancelAllUiTimers()

    -- mode inconnu tant qu'on n’a pas explicitement affiché lobby ou question
    self:SetMode("NONE")
    self._endScreenActive = false
end

function UI:ShowEnd(scores, players, sessionId, isHost)
    self:InitEnd()

    -- Transition atomique vers END
    self:SetMode("END")
    self._endScreenActive = true

    -- stop tout ce qui pourrait se relancer (ex: auto-scoreboard)
    self:_CancelAllUiTimers()

    -- ferme tout le reste
    if self.lf then
        self.lf:Hide()
    end
    if self.qf then
        self.qf:Hide()
    end
    if self.sf then
        self.sf:Hide()
    end

    -- IMPORTANT: verrouille l'UI de fin (empêche Reveal de rouvrir Scores)
    self._endScreenActive = true

    -- IMPORTANT: s'assure que Question + Scoreboard sont cachés
    if self.HideQuestion then
        self:HideQuestion()
    end
    if self.sf then
        self.sf:Hide()
    end

    -- Host only
    if isHost then
        self.ef.btnReplay:Show()
        self.ef.btnReplay:Enable()
    else
        self.ef.btnReplay:Hide()
    end

    self.ef.sub:SetText("Session: " .. tostring(sessionId or "-"))

    local list = SortScores(scores, players)

    local function fmt(i)
        local row = list[i]
        if not row then
            return "-"
        end
        return string.format("%s (%d)", WT:ShortName(row.name), row.score)
    end

    self.ef.podium:SetText(string.format("|cffffd2001)|r %s\n|cffc0c0c02)|r %s\n|cffcd7f323)|r %s", fmt(1), fmt(2),
        fmt(3)))

    local lines = {}
    for i, row in ipairs(list) do
        lines[#lines + 1] = string.format("%d) %s  -  %d", i, WT:ShortName(row.name), row.score)
    end
    if #lines == 0 then
        lines[1] = "(Aucun score)"
    end
    self.ef.body:SetText(table.concat(lines, "\n"))

    self.ef:Show()
end
