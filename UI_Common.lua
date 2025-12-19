local WT = WowTrivia
WT.UI = WT.UI or {}
local UI = WT.UI

-- =========================
-- Gestion centralisée timers / mode
-- =========================

function UI:_CancelTimer(key)
    if self[key] then
        self[key]:Cancel()
        self[key] = nil
    end
end

function UI:_CancelAllUiTimers()
    -- ticker question
    if self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end

    -- auto scoreboard
    self:_CancelTimer("_scoreAutoTimer")

    -- tu peux ajouter d'autres timers UI ici si tu en ajoutes plus tard
end

function UI:SetMode(mode)
    -- mode ∈ "LOBBY" | "QUESTION" | "END" | "NONE"
    self.mode = mode
end

function UI:IsMode(mode)
    return self.mode == mode
end

-- Kill switch global UI
function UI:HideAll(force)
    -- annule tout ce qui peut se relancer
    self:_CancelAllUiTimers()

    if self.lf then self.lf:Hide() end
    if self.qf then self.qf:Hide() end
    if self.sf then self.sf:Hide() end
    if self.ef then self.ef:Hide() end

    self._endScreenActive = false
    self:SetMode("NONE")

    if force then
        WT._forceLobbyHidden = true
    end
end
