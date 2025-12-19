local WT = WowTrivia
WT.UI = WT.UI or {}
local UI = WT.UI

local function ApplyBackdrop(frame)
  local T = UI.T
  frame:SetBackdrop({
    bgFile = T.bgFile,
    edgeFile = T.edgeFile,
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 }
  })
  frame:SetBackdropColor(T.bg[1], T.bg[2], T.bg[3], T.bg[4])
end

function UI:SetTextColor(fs, c)
  if not fs then return end
  fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
end

function UI:CreateWindow(globalName, title, w, h)
  local f = CreateFrame("Frame", globalName, UIParent, "BackdropTemplate")
  f:SetSize(w, h)
  f:SetPoint("CENTER")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)

  ApplyBackdrop(f)

  f.closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  f.closeBtn:SetPoint("TOPRIGHT", -4, -4)

  _G.UISpecialFrames = _G.UISpecialFrames or {}
  table.insert(_G.UISpecialFrames, f:GetName())

  f.title = f:CreateFontString(nil, "OVERLAY", UI.T.fontTitle)
  f.title:SetPoint("TOPLEFT", UI.T.pad, -12)
  f.title:SetText(title or "WowTrivia")

  f.sub = f:CreateFontString(nil, "OVERLAY", UI.T.fontSmall)
  f.sub:SetPoint("TOPLEFT", UI.T.pad, -34)
  f.sub:SetText("")

  f.sep = f:CreateTexture(nil, "BORDER")
  f.sep:SetTexture(UI.T.statusbar)
  f.sep:SetPoint("TOPLEFT", UI.T.pad, -52)
  f.sep:SetPoint("TOPRIGHT", -UI.T.pad, -52)
  f.sep:SetHeight(1)
  f.sep:SetVertexColor(unpack(UI.T.sep))

  f:Hide()
  return f
end

function UI:CreateTabButton(parent, text, w, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w or 110, 24)
  b:SetText(text or "Tab")
  b:SetScript("OnClick", onClick)

  -- Empêche le texte de déborder sur les autres tabs
  local fs = b:GetFontString()
  if fs then
    fs:SetWidth((w or 110) - 12)
    fs:SetJustifyH("CENTER")
    fs:SetWordWrap(false)
  end

  return b
end


function UI:CreatePanel(parent)
  local p = CreateFrame("Frame", nil, parent)
  p:SetPoint("TOPLEFT", UI.T.pad, -88)
  p:SetPoint("BOTTOMRIGHT", -UI.T.pad, UI.T.pad)
  p:Hide()
  return p
end

function UI:CreateScrollArea(parent, name, topLeft, bottomRight)
  local sf = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", topLeft.x, topLeft.y)
  sf:SetPoint("BOTTOMRIGHT", bottomRight.x, bottomRight.y)

  local content = CreateFrame("Frame", nil, sf)
  content:SetSize(1, 1)
  sf:SetScrollChild(content)

  return sf, content
end


function UI:CreateButton(parent, text, w, h)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w or 140, h or 24)
  b:SetText(text or "Button")
  return b
end