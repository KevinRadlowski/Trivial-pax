local WT = WowTrivia
WT.UI = WT.UI or {}
local UI = WT.UI

UI.T = {
  -- Couleurs
  bg     = {0.06, 0.07, 0.09, 0.94},
  sep    = {1, 1, 1, 0.08},
  text   = {0.92, 0.92, 0.92, 1.00},
  muted  = {0.70, 0.70, 0.70, 1.00},
  good   = {0.20, 1.00, 0.20, 1.00},
  bad    = {1.00, 0.25, 0.25, 1.00},
  gold   = {1.00, 0.82, 0.00, 1.00},

  -- Fonts
  fontTitle = "GameFontNormalLarge",
  fontH1    = "GameFontNormal",
  fontBody  = "GameFontHighlight",
  fontSmall = "GameFontHighlightSmall",

  -- Textures natives
  statusbar = "Interface/TargetingFrame/UI-StatusBar",
  bgFile    = "Interface/Tooltips/UI-Tooltip-Background",
  edgeFile  = "Interface/Tooltips/UI-Tooltip-Border",

  pad = 16,
  gap = 10,
}
