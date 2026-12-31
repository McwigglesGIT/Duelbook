-- DuelBook UI.lua
-- 0.7.7 window: ornate frame layout fixes for the ticker, tabs, title, and crest.
--
-- One outer frame, spacing and thin dividers, and flat rows.
-- Panels use CreateTexture solid fills. Chamfered corners use small alpha TGAs.
-- SetBackdrop is not called on plain frames. BackdropTemplate is not used.
--
-- Scroll bars are custom gutters outside the rows. FauxScrollFrameTemplate
-- is not used: its default bar sat on top of the first, second, and last
-- visible rows.

local addonName, ns = ...

-- Layout constants. Tweak these first when the window needs a nudge.
local WINDOW_W = 560
local WINDOW_H = 640
local WINDOW_MIN_H = 640
local WINDOW_MAX_H = 640
local PAD = 36
local NAV_H = 40
local NAV_BOTTOM = 36
local TICKER_BOTTOM = 82
local PRIMARY_H = 36
local INFO_H = 20
local ROW_H = 26
local CARD_H = 34
local SECTION_H = 16
local GUTTER_W = 8
local TOP_H = 28
local TITLE_H = 24
local SUB_H = 16
local PILL_H = 20
local CONTENT_X = PAD
local CONTENT_W = WINDOW_W - (PAD * 2) - GUTTER_W - 4
local LADDER_MAX_ROWS = 10
local RECENT_MAX_ROWS = 10
local SIGNUP_ROWS = 4
local RATED_LADDER_ROWS = 3
local RATED_RECENT_ROWS = 2
local LIVE_INTERVAL = 0.5
-- Header band holds the ornate banner, the DuelBook title, and the cog/close buttons.
local HEADER_BAND = 132
local ZONE_H = 0
local ARMOUR_TOP = 0
local CHAMFER = 12
local BUTTON_CUT = 6
local NOTIFY_ROWS = 12

-- Ladder columns, measured from the left of the content area.
local COL_RANK_X, COL_RANK_W = 4, 28
local COL_EMBLEM_X = 34
local COL_NAME_X, COL_NAME_W = 56, 248
local COL_W_X, COL_W_W = 308, 36
local COL_L_X, COL_L_W = 346, 36
local COL_RATING_X, COL_RATING_W = 386, 72
local ROW_GAP = 2

-- Recent columns.
local COL_STATUS_X, COL_STATUS_W = 4, 16
local COL_WIN_X, COL_WIN_W = 22, 120
local COL_VS_X, COL_VS_W = 144, 22
local COL_LOSE_X, COL_LOSE_W = 168, 112
local COL_TIME_X, COL_TIME_W = 282, 52
local COL_DELTA_X, COL_DELTA_W = 336, 72

-- Charcoal PvP palette. Accent and border tint follow the faction theme.
local C_PANEL = { 0.078, 0.067, 0.055 }
local C_CARD = { 0.125, 0.106, 0.082 }
local C_CARD_HOVER = { 0.180, 0.145, 0.090 }
local C_CARD_SEL = { 0.240, 0.180, 0.070 }
local C_LINE = { 0.380, 0.300, 0.160 }
local C_MUTED = { 0.700, 0.640, 0.520 }
local C_TEXT = { 0.960, 0.930, 0.860 }
local C_ACCENT = { 0.961, 0.773, 0.259 }
local C_ACCENT_DIM = { 0.420, 0.340, 0.140 }
local C_NAV = { 0.050, 0.042, 0.034 }

-- Horde blood red, Alliance royal blue (#2F6FD6), Neutral gold/bronze.
local THEME_COLORS = {
  horde = {
    accent = { 0.722, 0.145, 0.125 },
    dim = { 0.380, 0.090, 0.075 },
    line = { 0.560, 0.160, 0.120 },
  },
  alliance = {
    accent = { 0.184, 0.435, 0.839 },
    dim = { 0.120, 0.240, 0.460 },
    line = { 0.280, 0.420, 0.640 },
  },
  neutral = {
    accent = { 0.780, 0.620, 0.320 },
    dim = { 0.420, 0.340, 0.160 },
    line = { 0.460, 0.360, 0.180 },
  },
}

-- Rating bands map to the vanilla PvP insignia files PvPRank01..PvPRank14.
-- Names are DuelBook's own and stay faction-neutral.
-- Forever 1.60.1 ships Interface\PvPRankBadges\PvPRank01.blp through PvPRank14.blp.
local RANK_BANDS = {
  { min = 0,    max = 1449, badge = 1,  name = "Squire",     r = 0.55, g = 0.50, b = 0.42 },
  { min = 1450, max = 1499, badge = 2,  name = "Recruit",    r = 0.62, g = 0.58, b = 0.48 },
  { min = 1500, max = 1549, badge = 3,  name = "Duelist",    r = 0.72, g = 0.62, b = 0.38 },
  { min = 1550, max = 1599, badge = 4,  name = "Veteran",    r = 0.78, g = 0.64, b = 0.32 },
  { min = 1600, max = 1649, badge = 5,  name = "Blade",      r = 0.82, g = 0.66, b = 0.28 },
  { min = 1650, max = 1699, badge = 6,  name = "Challenger", r = 0.86, g = 0.68, b = 0.24 },
  { min = 1700, max = 1749, badge = 7,  name = "Contender",  r = 0.88, g = 0.70, b = 0.22 },
  { min = 1750, max = 1799, badge = 8,  name = "Blademaster",r = 0.90, g = 0.72, b = 0.20 },
  { min = 1800, max = 1849, badge = 9,  name = "Highblade",  r = 0.92, g = 0.74, b = 0.20 },
  { min = 1850, max = 1899, badge = 10, name = "Banneret",   r = 0.94, g = 0.76, b = 0.22 },
  { min = 1900, max = 1949, badge = 11, name = "Warmaster",  r = 0.95, g = 0.78, b = 0.24 },
  { min = 1950, max = 1999, badge = 12, name = "Legend",     r = 0.96, g = 0.80, b = 0.26 },
  { min = 2000, max = 2199, badge = 13, name = "Paragon",    r = 0.97, g = 0.82, b = 0.28 },
  { min = 2200, max = 9999, badge = 14, name = "Sovereign",  r = 1.00, g = 0.84, b = 0.30 },
}

-- One table keeps InitUI under Lua 5.1's limit of 60 upvalues.
local L = {
  WINDOW_W = WINDOW_W, WINDOW_H = WINDOW_H, PAD = PAD, NAV_H = NAV_H,
  PRIMARY_H = PRIMARY_H, INFO_H = INFO_H, ROW_H = ROW_H, CARD_H = CARD_H,
  SECTION_H = SECTION_H, GUTTER_W = GUTTER_W, TOP_H = TOP_H, TITLE_H = TITLE_H,
  ROW_GAP = ROW_GAP,
  SUB_H = SUB_H, PILL_H = PILL_H, CONTENT_X = CONTENT_X, CONTENT_W = CONTENT_W,
  LADDER_MAX_ROWS = LADDER_MAX_ROWS, RECENT_MAX_ROWS = RECENT_MAX_ROWS,
  SIGNUP_ROWS = SIGNUP_ROWS, RATED_LADDER_ROWS = RATED_LADDER_ROWS,
  RATED_RECENT_ROWS = RATED_RECENT_ROWS, LIVE_INTERVAL = LIVE_INTERVAL,
  COL_RANK_X = COL_RANK_X, COL_NAME_X = COL_NAME_X, COL_W_X = COL_W_X,
  COL_L_X = COL_L_X, COL_RATING_X = COL_RATING_X,
  COL_STATUS_X = COL_STATUS_X, COL_WIN_X = COL_WIN_X, COL_VS_X = COL_VS_X,
  COL_LOSE_X = COL_LOSE_X, COL_TIME_X = COL_TIME_X, COL_DELTA_X = COL_DELTA_X,
  C_PANEL = C_PANEL, C_CARD = C_CARD, C_MUTED = C_MUTED, C_TEXT = C_TEXT,
  C_ACCENT = C_ACCENT, C_NAV = C_NAV, ARMOUR_TOP = ARMOUR_TOP,
  HEADER_BAND = HEADER_BAND, ZONE_H = ZONE_H, NAV_BOTTOM = NAV_BOTTOM, TICKER_BOTTOM = TICKER_BOTTOM,
  CHAMFER = CHAMFER, BUTTON_CUT = BUTTON_CUT, NOTIFY_ROWS = NOTIFY_ROWS,
}

local FRAME_NAME = "DuelBookMainFrame"
local POPUP_NAME = "DuelBookChallengePopup"

local currentTab = "ladder"
local uiReady = false
local pendingPopupId = nil
local InitChallengePopup
local InitMinimapButton
local CloseBracketMenu
local BuildBracketFilters
local RefreshBracketFilters
local PlaceRatedSections
local refreshing = false
local HideEmblem
local HideLadderWidgets
local BuildLeaguesPanel
local ShowLeaguesTabContents
local BuildPastSeasonsPanel
local ShowPastSeasonsContents
local showingPastSeasons = false
local leagueSubView = "list"
local selectedLeagueId = nil
local leagueListOffset = 0
local leagueRoundOffset = 0
local leagueMatchOffset = 0
local leagueCreatePlayers = {}
local leagueConfirmResetKey = nil
local leagueConfirmDeleteId = nil
local LEAGUE_EXPORT_NAME = "DuelBookLeagueExportFrame"
local LoadDecorTexture
local MediaPath

ns.backdropStatus = {
  path = "not built yet",
  nativeSetBackdrop = false,
  mixinPresent = false,
  textures = {},
}

local CLASS_COLORS = {
  WARRIOR = { 0.78, 0.61, 0.43 },
  MAGE = { 0.41, 0.80, 0.94 },
  ROGUE = { 1.00, 0.96, 0.41 },
  DRUID = { 1.00, 0.49, 0.04 },
  HUNTER = { 0.67, 0.83, 0.45 },
  SHAMAN = { 0.00, 0.44, 0.87 },
  PRIEST = { 1.00, 1.00, 1.00 },
  WARLOCK = { 0.58, 0.51, 0.79 },
  PALADIN = { 0.96, 0.55, 0.73 },
}

local CLASS_FROM_NAME = {
  Warrior = "WARRIOR", Mage = "MAGE", Rogue = "ROGUE", Druid = "DRUID",
  Hunter = "HUNTER", Shaman = "SHAMAN", Priest = "PRIEST", Warlock = "WARLOCK",
  Paladin = "PALADIN",
}

local RANK_COLORS = {
  { 1.00, 0.82, 0.20 },
  { 0.78, 0.80, 0.84 },
  { 0.80, 0.50, 0.20 },
}

local function CreateSafeFrame(frameType, name, parent, template)
  if template and template ~= "BackdropTemplate" then
    local ok, frame = pcall(CreateFrame, frameType, name, parent, template)
    if ok and frame then
      return frame
    end
  end
  return CreateFrame(frameType, name, parent)
end

local function NoteTexture(path, loaded)
  ns.backdropStatus.textures[path] = loaded and true or false
end

local function SetSolid(tex, r, g, b, a)
  if not tex then
    return
  end
  a = a or 1
  if tex.SetColorTexture then
    local ok = pcall(tex.SetColorTexture, tex, r, g, b, a)
    if ok then
      return
    end
  end
  if tex.SetTexture then
    local ok = pcall(tex.SetTexture, tex, r, g, b, a)
    if ok then
      return
    end
    pcall(tex.SetTexture, tex, "Interface\\Buttons\\WHITE8X8")
    if tex.SetVertexColor then
      pcall(tex.SetVertexColor, tex, r, g, b, a)
    end
  end
end

local function TextureLoaded(tex, path)
  if not tex or not path or not tex.SetTexture then
    return false
  end
  local ok, result = pcall(tex.SetTexture, tex, path)
  if not ok or result == false then
    NoteTexture(path, false)
    return false
  end
  if tex.GetTexture then
    local gotOk, got = pcall(tex.GetTexture, tex)
    if gotOk and (got == nil or got == "") then
      NoteTexture(path, false)
      return false
    end
  end
  NoteTexture(path, true)
  return true
end

local function PaintFirst(tex, paths, r, g, b, a)
  if not tex then
    return false
  end
  for i = 1, #paths do
    if TextureLoaded(tex, paths[i]) then
      return true
    end
  end
  SetSolid(tex, r or 0, g or 0, b or 0, a or 1)
  return false
end

local function Solid(parent, layer, r, g, b, a)
  local tex = parent:CreateTexture(nil, layer or "BACKGROUND")
  tex:SetAllPoints(parent)
  SetSolid(tex, r, g, b, a or 1)
  return tex
end

local function Font(kind)
  if kind == "title" then
    return GameFontNormalLarge or GameFontNormal
  end
  if kind == "header" then
    return GameFontNormal or GameFontHighlight
  end
  if kind == "small" then
    return GameFontNormalSmall or GameFontHighlightSmall or GameFontNormal
  end
  if kind == "muted" then
    return GameFontDisable or GameFontDisableSmall or GameFontHighlightSmall or GameFontNormal
  end
  return GameFontHighlightSmall or GameFontHighlight or GameFontNormal
end

local function MakeLabel(parent, fontObject, size)
  local label = parent:CreateFontString(nil, "OVERLAY")
  if label.SetFont then
    label:SetFont("Fonts\\FRIZQT__.TTF", size or 12, "")
  elseif fontObject and label.SetFontObject then
    label:SetFontObject(fontObject)
  end
  if label.SetJustifyH then
    label:SetJustifyH("LEFT")
  end
  return label
end

-- Keep a label on one line inside a fixed width.
function ns.BoundUILabel(label, width, height)
  if not label then
    return
  end
  if label.SetWidth then
    label:SetWidth(width)
  end
  if label.SetHeight then
    label:SetHeight(height or 16)
  end
  if label.SetWordWrap then
    label:SetWordWrap(false)
  end
end

local function ColorLabel(label, r, g, b)
  if label and label.SetTextColor then
    label:SetTextColor(r, g, b)
  end
end

local function Justify(label, how)
  if label and label.SetJustifyH then
    label:SetJustifyH(how)
  end
end

local function SetTextIf(label, text)
  if not label then
    return
  end
  text = text or ""
  if label.GetText and label:GetText() == text then
    return
  end
  label:SetText(text)
end

local function ClassRGB(classFile)
  if not classFile then
    return C_TEXT[1], C_TEXT[2], C_TEXT[3]
  end
  local file = CLASS_FROM_NAME[classFile] or string.upper(tostring(classFile))
  if RAID_CLASS_COLORS and RAID_CLASS_COLORS[file] then
    local c = RAID_CLASS_COLORS[file]
    return c.r or 1, c.g or 0.82, c.b or 0
  end
  local built = CLASS_COLORS[file]
  if built then
    return built[1], built[2], built[3]
  end
  return C_TEXT[1], C_TEXT[2], C_TEXT[3]
end

local function ShowTip(owner, text, body)
  if not text or text == "" then
    return
  end
  if GameTooltip and GameTooltip.SetOwner then
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if GameTooltip.SetText then
      GameTooltip:SetText(text, 1, 0.82, 0.28)
    end
    if body and GameTooltip.AddLine then
      GameTooltip:AddLine(body, 0.90, 0.86, 0.78, true)
    end
    if GameTooltip.Show then
      GameTooltip:Show()
    end
  end
end

local function HideTip()
  if GameTooltip and GameTooltip.Hide then
    GameTooltip:Hide()
  end
end

local function FrameSize(frame, fallbackW, fallbackH)
  local w, h = fallbackW, fallbackH
  if frame then
    if frame._layoutW then
      w = frame._layoutW
    elseif frame.GetWidth then
      w = frame:GetWidth() or w
    end
    if frame._layoutH then
      h = frame._layoutH
    elseif frame.GetHeight then
      h = frame:GetHeight() or h
    end
  end
  return w, h
end

-- Reusable chrome ---------------------------------------------------------

local function MakePanel(parent, r, g, b, a)
  local panel = CreateFrame("Frame", nil, parent)
  if panel.CreateTexture then
    panel.bg = Solid(panel, "BACKGROUND", r or C_CARD[1], g or C_CARD[2], b or C_CARD[3], a or 1)
  end
  return panel
end

local function MediaPaths(name)
  return {
    "Interface\\AddOns\\DuelBook\\Media\\" .. name,
    "Interface\\AddOns\\Duelbook\\Media\\" .. name,
  }
end

local function FlipCorner(tex, corner)
  if not tex or not tex.SetTexCoord then
    return
  end
  local left, right, top, bottom = 0, 1, 0, 1
  if corner == "TR" or corner == "BR" then
    left, right = 1, 0
  end
  if corner == "BL" or corner == "BR" then
    top, bottom = 1, 0
  end
  local ok = pcall(tex.SetTexCoord, tex, left, right, top, bottom)
  if not ok then
    pcall(tex.SetTexCoord, tex, left, top, left, bottom, right, top, right, bottom)
  end
end

local function CornerPoint(corner)
  if corner == "TR" then
    return "TOPRIGHT"
  end
  if corner == "BL" then
    return "BOTTOMLEFT"
  end
  if corner == "BR" then
    return "BOTTOMRIGHT"
  end
  return "TOPLEFT"
end

-- Chamfered chrome: inset fills plus alpha corner pieces, then 1px edges.
local function ApplyChamfer(frame, cut, fill, edge, fillTex, edgeTex)
  if not frame or not frame.CreateTexture then
    return
  end
  cut = cut or CHAMFER
  fill = fill or C_PANEL
  edge = edge or C_LINE
  local width, height = FrameSize(frame, WINDOW_W, WINDOW_H)
  if not frame.chamfer then
    frame.chamfer = { fills = {}, edges = {}, corners = {}, cuts = {} }
    local host = frame
    local function Fill(point, rel, x, y, w, h)
      local tex = host:CreateTexture(nil, "BACKGROUND")
      tex:SetPoint(point, host, rel, x, y)
      if w then tex:SetWidth(w) end
      if h then tex:SetHeight(h) end
      frame.chamfer.fills[#frame.chamfer.fills + 1] = tex
      return tex
    end
    Fill("TOPLEFT", "TOPLEFT", cut, -cut, width - cut * 2, height - cut * 2)
    local top = Fill("TOPLEFT", "TOPLEFT", cut, 0, width - cut * 2, nil)
    top:SetPoint("TOPRIGHT", host, "TOPRIGHT", -cut, 0)
    top:SetHeight(cut)
    local bottom = Fill("BOTTOMLEFT", "BOTTOMLEFT", cut, 0, width - cut * 2, nil)
    bottom:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -cut, 0)
    bottom:SetHeight(cut)
    local left = Fill("TOPLEFT", "TOPLEFT", 0, -cut, nil, height - cut * 2)
    left:SetWidth(cut)
    local right = Fill("TOPRIGHT", "TOPRIGHT", 0, -cut, nil, height - cut * 2)
    right:SetWidth(cut)

    local corners = { "TL", "TR", "BL", "BR" }
    for i = 1, #corners do
      local corner = corners[i]
      local piece = host:CreateTexture(nil, "BACKGROUND")
      piece:SetWidth(cut)
      piece:SetHeight(cut)
      piece:SetPoint(CornerPoint(corner), host, CornerPoint(corner), 0, 0)
      FlipCorner(piece, corner)
      frame.chamfer.corners[#frame.chamfer.corners + 1] = piece

      local trim = host:CreateTexture(nil, "OVERLAY")
      trim:SetWidth(cut)
      trim:SetHeight(cut)
      trim:SetPoint(CornerPoint(corner), host, CornerPoint(corner), 0, 0)
      FlipCorner(trim, corner)
      frame.chamfer.cuts[#frame.chamfer.cuts + 1] = trim
    end

    local function Edge(point, rel, x, y, w, h)
      local tex = host:CreateTexture(nil, "OVERLAY")
      tex:SetPoint(point, host, rel, x, y)
      if w then tex:SetWidth(w) end
      if h then tex:SetHeight(h) end
      frame.chamfer.edges[#frame.chamfer.edges + 1] = tex
    end
    Edge("TOPLEFT", "TOPLEFT", cut, 0, width - cut * 2, 1)
    Edge("BOTTOMLEFT", "BOTTOMLEFT", cut, 0, width - cut * 2, 1)
    Edge("TOPLEFT", "TOPLEFT", 0, -cut, 1, height - cut * 2)
    Edge("TOPRIGHT", "TOPRIGHT", 0, -cut, 1, height - cut * 2)
  end

  for i = 1, #frame.chamfer.fills do
    SetSolid(frame.chamfer.fills[i], fill[1], fill[2], fill[3], fill[4] or 0.98)
  end
  for i = 1, #frame.chamfer.corners do
    local piece = frame.chamfer.corners[i]
    local loaded = false
    for p = 1, #MediaPaths(fillTex or "Corner-Fill") do
      if TextureLoaded(piece, MediaPaths(fillTex or "Corner-Fill")[p]) then
        loaded = true
        break
      end
    end
    if loaded and piece.SetVertexColor then
      pcall(piece.SetVertexColor, piece, fill[1], fill[2], fill[3], fill[4] or 0.98)
    elseif not loaded then
      SetSolid(piece, fill[1], fill[2], fill[3], fill[4] or 0.98)
    end
  end
  for i = 1, #frame.chamfer.edges do
    SetSolid(frame.chamfer.edges[i], edge[1], edge[2], edge[3], 1)
  end
  for i = 1, #frame.chamfer.cuts do
    local trim = frame.chamfer.cuts[i]
    local loaded = false
    local paths = MediaPaths(edgeTex or "Corner-Edge")
    for p = 1, #paths do
      if TextureLoaded(trim, paths[p]) then
        loaded = true
        break
      end
    end
    if loaded and trim.SetVertexColor then
      pcall(trim.SetVertexColor, trim, edge[1], edge[2], edge[3], 1)
    elseif not loaded then
      trim:Hide()
    end
  end
  frame.fallbackBg = frame.chamfer.fills[1]
end


local function PaintFrame(frame, r, g, b, a)
  r = r or C_PANEL[1]
  g = g or C_PANEL[2]
  b = b or C_PANEL[3]
  a = a or 0.98
  ns.backdropStatus.nativeSetBackdrop = frame and frame.SetBackdrop and true or false
  ns.backdropStatus.mixinPresent = BackdropTemplateMixin and true or false
  ns.backdropStatus.path = "manual textures"
  ApplyChamfer(frame, frame and frame._chamfer or CHAMFER, { r, g, b, a }, C_LINE, "Corner-Fill", "Corner-Edge")
end

function ns.PrintBackdropDebug()
  ns.Print("Backdrop check:")
  ns.Print("  path used: " .. tostring(ns.backdropStatus.path))
  ns.Print("  native SetBackdrop on frame: " .. tostring(ns.backdropStatus.nativeSetBackdrop))
  ns.Print("  BackdropTemplateMixin exists: " .. tostring(ns.backdropStatus.mixinPresent))
  ns.Print("  SetColorTexture exists: " .. tostring(ns.mainFrame and ns.mainFrame.fallbackBg and ns.mainFrame.fallbackBg.SetColorTexture and true or false))
  for path, loaded in pairs(ns.backdropStatus.textures) do
    ns.Print("  texture " .. tostring(path) .. ": " .. (loaded and "loaded" or "fallback colour"))
  end
  if ns.rankBadgeLoaded then
    for i = 1, 14 do
      ns.Print("  rank badge " .. string.format("%02d", i) .. ": " .. (ns.rankBadgeLoaded[i] and "loaded" or "fallback emblem"))
    end
  end
end

do
  local previousWhoDebug = ns.PrintWhoDebug
  function ns.PrintWhoDebug()
    if previousWhoDebug then
      previousWhoDebug()
    end
    ns.PrintBackdropDebug()
  end
end

local function MakeButton(parent, text, width, height, primary)
  local button = CreateFrame("Button", nil, parent)
  button:SetWidth(width)
  button:SetHeight(height)
  button._layoutW = width
  button._layoutH = height
  button.primary = primary and true or false
  if button.CreateTexture then
    button._chamfer = BUTTON_CUT
    local fill = primary and { C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1 } or { C_CARD[1], C_CARD[2], C_CARD[3], 1 }
    ApplyChamfer(button, BUTTON_CUT, fill, primary and C_ACCENT or C_LINE, "Button-Fill", "Button-Edge")
    button.bg = button.fallbackBg
  end
  button.label = MakeLabel(button, Font("small"), 12)
  button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
  Justify(button.label, "CENTER")
  button.label:SetText(text or "")
  if primary then
    ColorLabel(button.label, C_PANEL[1], C_PANEL[2], C_PANEL[3])
  else
    ColorLabel(button.label, C_TEXT[1], C_TEXT[2], C_TEXT[3])
  end
  function button:SetText(value)
    self.label:SetText(value or "")
  end
  function button:GetText()
    return self.label:GetText()
  end
  button:SetScript("OnEnter", function(self)
    if not self.bg then
      return
    end
    if self.primary then
      SetSolid(self.bg, 1.00, 0.84, 0.38, 1)
    else
      SetSolid(self.bg, C_CARD_HOVER[1], C_CARD_HOVER[2], C_CARD_HOVER[3], 1)
    end
    if self.tipText then
      ShowTip(self, self.tipText)
    end
  end)
  button:SetScript("OnLeave", function(self)
    HideTip()
    self.pressed = false
    if self.label and self.label.SetPoint then
      self.label:SetPoint("CENTER", self, "CENTER", 0, 0)
    end
    if not self.bg then
      return
    end
    if self.primary then
      SetSolid(self.bg, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
    else
      SetSolid(self.bg, C_CARD[1], C_CARD[2], C_CARD[3], 1)
    end
  end)
  button:SetScript("OnMouseDown", function(self)
    self.pressed = true
    if self.label and self.label.SetPoint then
      self.label:SetPoint("CENTER", self, "CENTER", 0, -1)
    end
    if self.bg then
      if self.primary then
        SetSolid(self.bg, C_ACCENT[1] * 0.78, C_ACCENT[2] * 0.78, C_ACCENT[3] * 0.78, 1)
      else
        SetSolid(self.bg, C_CARD[1] * 0.72, C_CARD[2] * 0.72, C_CARD[3] * 0.72, 1)
      end
    end
  end)
  button:SetScript("OnMouseUp", function(self)
    self.pressed = false
    if self.label and self.label.SetPoint then
      self.label:SetPoint("CENTER", self, "CENTER", 0, 0)
    end
    if not self.bg then
      return
    end
    if self.primary then
      SetSolid(self.bg, 1.00, 0.84, 0.38, 1)
    else
      SetSolid(self.bg, C_CARD_HOVER[1], C_CARD_HOVER[2], C_CARD_HOVER[3], 1)
    end
  end)
  return button
end

local function MakeIconButton(parent, paths, tip)
  local button = CreateFrame("Button", nil, parent)
  button:SetWidth(20)
  button:SetHeight(20)
  button.tipText = tip
  if button.CreateTexture then
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetWidth(14)
    button.icon:SetHeight(14)
    button.icon:SetPoint("CENTER", button, "CENTER", 0, 0)
    PaintFirst(button.icon, paths, C_MUTED[1], C_MUTED[2], C_MUTED[3], 1)
  end
  button:SetScript("OnEnter", function(self)
    if self.icon and self.icon.SetVertexColor then
      pcall(self.icon.SetVertexColor, self.icon, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
    end
    if self.xLabel then
      ColorLabel(self.xLabel, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3])
    end
    ShowTip(self, self.tipText)
  end)
  button:SetScript("OnLeave", function(self)
    HideTip()
    if self.icon and self.icon.SetVertexColor then
      pcall(self.icon.SetVertexColor, self.icon, C_MUTED[1], C_MUTED[2], C_MUTED[3], 1)
    end
    if self.xLabel then
      ColorLabel(self.xLabel, C_MUTED[1], C_MUTED[2], C_MUTED[3])
    end
  end)
  return button
end

local function MakeHeader(parent)
  local header = CreateFrame("Frame", nil, parent)
  -- Content starts below the header band. Pauldrons do not reach this area.
  header:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, -(HEADER_BAND + 4))
  header:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -PAD, -(HEADER_BAND + 4))
  header:SetHeight(ZONE_H + 8 + TITLE_H + 4 + SUB_H)

  header.pill = MakePanel(header, C_CARD[1], C_CARD[2], C_CARD[3], 0)
  header.pill:SetPoint("TOP", header, "TOP", 0, 0)
  header.pill:SetWidth(WINDOW_W - (PAD * 2))
  header.pill:SetHeight(ZONE_H)
  header.pill:Hide()
  header.pill._layoutW = WINDOW_W - (PAD * 2)
  header.pill._layoutH = ZONE_H
  header.pill.label = MakeLabel(header.pill, Font("small"), 11)
  header.pill.label:SetPoint("CENTER", header.pill, "CENTER", 0, 0)
  if header.pill.label.SetWidth then
    header.pill.label:SetWidth(WINDOW_W - (PAD * 2))
  end
  Justify(header.pill.label, "CENTER")
  header.pill.label:SetText("Test season")
  ColorLabel(header.pill.label, C_MUTED[1], C_MUTED[2], C_MUTED[3])

  header.title = MakeLabel(header, Font("header"), 15)
  header.title:SetPoint("TOPLEFT", header, "TOPLEFT", 0, -(ZONE_H + 8))
  header.title:SetText("Public Ladder")
  ColorLabel(header.title, C_TEXT[1], C_TEXT[2], C_TEXT[3])

  header.sub = MakeLabel(header, Font("muted"), 10)
  header.sub:SetPoint("TOPLEFT", header, "TOPLEFT", 0, -(ZONE_H + 8 + TITLE_H + 4))
  if header.sub.SetWidth then
    header.sub:SetWidth(WINDOW_W - (PAD * 2))
  end
  header.sub:SetText("")
  ColorLabel(header.sub, C_MUTED[1], C_MUTED[2], C_MUTED[3])

  -- Old chip row stays created but hidden, so one status line is the only repeat.
  header.pillA = MakePanel(header, C_CARD[1], C_CARD[2], C_CARD[3], 1)
  header.pillA:SetWidth(1)
  header.pillA:SetHeight(1)
  header.pillA:Hide()
  header.pillA.label = MakeLabel(header.pillA, Font("small"), 11)
  header.pillB = MakePanel(header, C_CARD[1], C_CARD[2], C_CARD[3], 1)
  header.pillB:SetWidth(1)
  header.pillB:SetHeight(1)
  header.pillB:Hide()
  header.pillB.label = MakeLabel(header.pillB, Font("small"), 11)

  return header
end

local function MakeColumnHeaders(parent, columns)
  local header = CreateFrame("Frame", nil, parent)
  header:SetWidth(CONTENT_W)
  header:SetHeight(SECTION_H)
  header.labels = {}
  for i = 1, #columns do
    local col = columns[i]
    local label = MakeLabel(header, Font("small"), 11)
    label:SetPoint("LEFT", header, "LEFT", col.x, 0)
    if label.SetWidth then
      label:SetWidth(col.w)
    end
    Justify(label, col.align or "LEFT")
    label:SetText(col.text or "")
    ColorLabel(label, C_MUTED[1], C_MUTED[2], C_MUTED[3])
    header.labels[i] = label
  end
  if header.CreateTexture then
    header.rule = header:CreateTexture(nil, "ARTWORK")
    header.rule:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
    header.rule:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
    header.rule:SetHeight(1)
    SetSolid(header.rule, C_LINE[1], C_LINE[2], C_LINE[3], 1)
  end
  return header
end

local function PaintRow(row, selected)
  if not row or not row.stripe then
    return
  end
  if selected then
    SetSolid(row.stripe, C_CARD_SEL[1], C_CARD_SEL[2], C_CARD_SEL[3], 0.35)
  elseif row.hovered then
    SetSolid(row.stripe, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 0.16)
  elseif row.medalRank == 1 then
    SetSolid(row.stripe, 0.55, 0.42, 0.12, 0.16)
  elseif row.medalRank == 2 then
    SetSolid(row.stripe, 0.55, 0.57, 0.62, 0.12)
  elseif row.medalRank == 3 then
    SetSolid(row.stripe, 0.48, 0.28, 0.12, 0.14)
  elseif row.alt then
    SetSolid(row.stripe, 1, 1, 1, 0.045)
  else
    SetSolid(row.stripe, 0, 0, 0, 0.10)
  end
  if row.accentBar then
    if row.medal or row.mine then
      row.accentBar:Show()
    else
      row.accentBar:Hide()
    end
  end
  if row.outline then
    row.outline:Hide()
  end
end

local function MakeRow(parent, width, height)
  local row = CreateFrame("Frame", nil, parent)
  row:SetWidth(width or CONTENT_W)
  row:SetHeight(height or ROW_H)
  row:EnableMouse(true)
  if row.CreateTexture then
    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints(row)
    SetSolid(row.stripe, 0, 0, 0, 0)
    row.outline = row:CreateTexture(nil, "BORDER")
    row.outline:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.outline:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
    row.outline:SetHeight(1)
    SetSolid(row.outline, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
    row.outline:Hide()
    row.accentBar = row:CreateTexture(nil, "ARTWORK")
    row.accentBar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.accentBar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.accentBar:SetWidth(2)
    SetSolid(row.accentBar, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 0.85)
    row.accentBar:Hide()
  end
  row:SetScript("OnEnter", function(self)
    self.hovered = true
    self.hoverTarget = 1
    PaintRow(self, self.selected)
    if self.tipText then
      ShowTip(self, self.tipText)
    end
  end)
  row:SetScript("OnLeave", function(self)
    self.hovered = false
    self.hoverTarget = 0
    PaintRow(self, self.selected)
    HideTip()
  end)
  row:SetScript("OnUpdate", function(self, elapsed)
    local target = self.hoverTarget or 0
    local current = self.hoverAlpha or 0
    if current == target then
      return
    end
    local step = (elapsed or 0) / 0.1
    if current < target then
      current = math.min(target, current + step)
    else
      current = math.max(target, current - step)
    end
    self.hoverAlpha = current
    if self.stripe and current > 0 and not self.selected then
      SetSolid(self.stripe, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 0.04 + (0.12 * current))
    end
  end)
  return row
end

local function MakeTab(parent, text, iconPaths, width)
  -- Text-only tabs. iconPaths stays in the call so older layout notes still match.
  local _ = iconPaths
  local tab = CreateFrame("Button", nil, parent)
  tab:SetWidth(width)
  tab:SetHeight(NAV_H - 4)
  tab.isTab = true
  tab.baseLabel = text or ""
  if tab.CreateTexture then
    tab.fill = tab:CreateTexture(nil, "BACKGROUND")
    tab.fill:SetAllPoints(tab)
    SetSolid(tab.fill, 0, 0, 0, 0)
    tab.fill:Hide()
    tab.edgeTop = tab:CreateTexture(nil, "BORDER")
    tab.edgeTop:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, 0)
    tab.edgeTop:SetPoint("TOPRIGHT", tab, "TOPRIGHT", 0, 0)
    tab.edgeTop:SetHeight(1)
    tab.edgeTop:Hide()
    tab.edgeBot = tab:CreateTexture(nil, "BORDER")
    tab.edgeBot:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 0, 0)
    tab.edgeBot:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
    tab.edgeBot:SetHeight(1)
    tab.edgeBot:Hide()
    tab.edgeLeft = tab:CreateTexture(nil, "BORDER")
    tab.edgeLeft:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, 0)
    tab.edgeLeft:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 0, 0)
    tab.edgeLeft:SetWidth(1)
    tab.edgeLeft:Hide()
    tab.edgeRight = tab:CreateTexture(nil, "BORDER")
    tab.edgeRight:SetPoint("TOPRIGHT", tab, "TOPRIGHT", 0, 0)
    tab.edgeRight:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
    tab.edgeRight:SetWidth(1)
    tab.edgeRight:Hide()
    tab.underline = tab:CreateTexture(nil, "ARTWORK")
    tab.underline:SetPoint("BOTTOM", tab, "BOTTOM", 0, 3)
    tab.underline:SetWidth(28)
    tab.underline:SetHeight(2)
    SetSolid(tab.underline, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
    tab.underline:Hide()
    -- Small padlock: shackle over a body. Shown only while the tab is locked.
    tab.lockShackle = tab:CreateTexture(nil, "OVERLAY")
    tab.lockShackle:SetWidth(1)
    tab.lockShackle:SetHeight(1)
    tab.lockShackle:Hide()
    tab.lockBody = tab:CreateTexture(nil, "OVERLAY")
    tab.lockBody:SetWidth(12)
    tab.lockBody:SetHeight(12)
    if not LoadDecorTexture(tab.lockBody, MediaPath("Lock")) then
      SetSolid(tab.lockBody, C_MUTED[1], C_MUTED[2], C_MUTED[3], 0.50)
    end
    tab.lockBody:Hide()
    tab.icon = tab:CreateTexture(nil, "OVERLAY")
    tab.icon:SetWidth(16)
    tab.icon:SetHeight(16)
    tab.icon:Hide()
  end
  tab.label = MakeLabel(tab, Font("small"), 12)
  tab.label:SetPoint("CENTER", tab, "CENTER", 0, 1)
  if tab.label.SetWidth then
    tab.label:SetWidth(width - 8)
  end
  Justify(tab.label, "CENTER")
  tab.label:SetText(text or "")
  ColorLabel(tab.label, C_MUTED[1], C_MUTED[2], C_MUTED[3])
  function tab:SetText(value)
    self.baseLabel = value or ""
    self.label:SetText(self.baseLabel)
  end
  function tab:GetText()
    return self.baseLabel or self.label:GetText()
  end
  -- soon stays as the lock body so older checks can still see the locked state.
  tab.lock = tab.lockBody
  tab.soon = tab.lockBody
  tab:SetScript("OnEnter", function(self)
    if self.locked then
      ShowTip(self, self.tipTitle or self.baseLabel, self.tipBody)
      return
    end
    ColorLabel(self.label, C_TEXT[1], C_TEXT[2], C_TEXT[3])
    if self.tipText then
      ShowTip(self, self.tipText)
    end
  end)
  tab:SetScript("OnLeave", function(self)
    HideTip()
    if self.locked then
      return
    end
    if ns.RefreshUI then
      ns.RefreshUI()
    end
  end)
  return tab
end

local function MakeScrollGutter(parent, name)
  local gutter = CreateFrame("Frame", name, parent)
  gutter:SetWidth(GUTTER_W)
  if gutter.CreateTexture then
    gutter.track = gutter:CreateTexture(nil, "BACKGROUND")
    gutter.track:SetAllPoints(gutter)
    SetSolid(gutter.track, C_NAV[1], C_NAV[2], C_NAV[3], 1)
    gutter.thumb = gutter:CreateTexture(nil, "ARTWORK")
    gutter.thumb:SetWidth(GUTTER_W - 4)
    gutter.thumb:SetHeight(24)
    gutter.thumb:SetPoint("TOP", gutter, "TOP", 0, -2)
    SetSolid(gutter.thumb, C_ACCENT_DIM[1], C_ACCENT_DIM[2], C_ACCENT_DIM[3], 1)
  end
  gutter:Hide()
  return gutter
end

local function UpdateGutter(gutter, offset, total, visible)
  if not gutter then
    return
  end
  if not total or total <= visible then
    gutter:Hide()
    return
  end
  gutter:Show()
  if not gutter.thumb then
    return
  end
  local trackH = 80
  if gutter.GetHeight then
    trackH = gutter:GetHeight() or trackH
  elseif gutter._layoutH then
    trackH = gutter._layoutH
  end
  local thumbH = math.max(16, math.floor(trackH * (visible / total)))
  if gutter.thumb.SetHeight then
    gutter.thumb:SetHeight(thumbH)
  end
  local maxOff = total - visible
  local travel = math.max(0, trackH - thumbH - 4)
  local y = -2
  if maxOff > 0 then
    y = -2 - math.floor(travel * (offset / maxOff))
  end
  if gutter.thumb.ClearAllPoints then
    gutter.thumb:ClearAllPoints()
  end
  gutter.thumb:SetPoint("TOP", gutter, "TOP", 0, y)
end

function ns.FormatTimeAgo(stamp)
  if type(stamp) ~= "number" or stamp <= 0 then
    return ""
  end
  local now = ns.Now()
  local diff = now - stamp
  if diff < 0 then
    diff = 0
  end
  if diff < 60 then
    return tostring(diff) .. "s ago"
  end
  if diff < 3600 then
    return tostring(math.floor(diff / 60)) .. "m ago"
  end
  if diff < 86400 then
    return tostring(math.floor(diff / 3600)) .. "h ago"
  end
  return ns.FormatTime(stamp)
end

local function DeltaText(duel)
  if not duel or duel.isTest then
    return "—", C_MUTED[1], C_MUTED[2], C_MUTED[3]
  end
  if duel.winnerDelta == nil then
    return "", 1, 1, 1
  end
  local win = duel.winnerDelta
  local lose = duel.loserDelta or 0
  local winText = (win >= 0 and "+" or "") .. tostring(win)
  local loseText = (lose >= 0 and "+" or "") .. tostring(lose)
  return winText .. " / " .. loseText, 0.35, 0.86, 0.45
end

local function SaveWindowPosition(frame)
  if not ns.db or not frame.GetPoint then
    return
  end
  local point, _, _, x, y = frame:GetPoint(1)
  if not point then
    return
  end
  if type(ns.db.settings) ~= "table" then
    ns.db.settings = {}
  end
  ns.db.settings.window = { point = point, x = x or 0, y = y or 0 }
end

local function RestoreWindowPosition(frame)
  local saved = ns.db and ns.db.settings and ns.db.settings.window
  frame:ClearAllPoints()
  if saved and saved.point then
    frame:SetPoint(saved.point, UIParent, saved.point, saved.x or 0, saved.y or 0)
  else
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  end
end

function ns.SetWindowScale(value, silent)
  local scale = tonumber(value)
  if not scale or scale < 0.7 or scale > 1.3 then
    ns.Tell("Usage: /duelbook scale 0.7 to 1.3", "warn")
    return false
  end
  if not ns.db then
    ns.InitDB()
  end
  ns.db.settings.windowScale = scale
  local frame = ns.mainFrame or ns.InitUI()
  if frame.SetScale then
    frame:SetScale(scale)
  end
  if ns.optionsFrame and ns.optionsFrame.SetScale then
    ns.optionsFrame:SetScale(scale)
  end
  if not silent then
    ns.Tell("Window scale set to " .. tostring(scale) .. ".", "info")
  end
  return true
end

local function ApplySavedScale(frame)
  local scale = ns.db and ns.db.settings and ns.db.settings.windowScale or 1
  if type(scale) ~= "number" then
    scale = 1
  end
  if scale < 0.7 then
    scale = 0.7
  end
  if scale > 1.3 then
    scale = 1.3
  end
  if frame.SetScale then
    frame:SetScale(scale)
  end
end

local function WindowOpacity()
  local opacity = ns.db and ns.db.settings and ns.db.settings.windowOpacity or 0.98
  if type(opacity) ~= "number" then
    opacity = 0.98
  end
  if opacity < 0.4 then
    opacity = 0.4
  end
  if opacity > 1 then
    opacity = 1
  end
  return opacity
end

function ns.ResetWindowPosition()
  if not ns.db then
    ns.InitDB()
  end
  ns.db.settings.window = {}
  local frame = ns.mainFrame or ns.InitUI()
  RestoreWindowPosition(frame)
  ns.Notify("Window position reset.", "info")
end

function ns.RefreshBugIndicator()
  local frame = ns.mainFrame
  if not frame or not frame.settingsButton then
    return
  end
  local count = 0
  if ns.SessionBugCount then
    count = ns.SessionBugCount()
  end
  local unread = ns.UnreadNotifications and ns.UnreadNotifications() or 0
  if frame.bugDot then
    if count > 0 or unread > 0 then
      frame.bugDot:Show()
    else
      frame.bugDot:Hide()
    end
  end
  if count > 0 then
    frame.settingsButton.tipText = tostring(count) .. " issues captured — open Options > Bugs"
  else
    frame.settingsButton.tipText = "Options"
  end
end

-- Faction theme: auto follows the player's faction when UnitFactionGroup exists.
function ns.ResolveFactionTheme()
  local choice = ns.db and ns.db.settings and ns.db.settings.factionTheme or "auto"
  if choice == "horde" or choice == "alliance" or choice == "neutral" then
    return choice
  end
  if type(UnitFactionGroup) == "function" then
    local ok, faction = pcall(UnitFactionGroup, "player")
    if ok and faction == "Horde" then
      return "horde"
    end
    if ok and faction == "Alliance" then
      return "alliance"
    end
  end
  return "neutral"
end

local function CopyColor(dest, src)
  dest[1], dest[2], dest[3] = src[1], src[2], src[3]
end

-- Mutate the shared accent tables so later paints use the active theme.
function ns.ApplyFactionColors()
  local theme = ns.ResolveFactionTheme()
  local colors = THEME_COLORS[theme] or THEME_COLORS.neutral
  CopyColor(C_ACCENT, colors.accent)
  CopyColor(C_ACCENT_DIM, colors.dim)
  CopyColor(C_LINE, colors.line)
  if theme == "alliance" then
    C_PANEL[1], C_PANEL[2], C_PANEL[3] = 0.035, 0.055, 0.110
    C_NAV[1], C_NAV[2], C_NAV[3] = 0.025, 0.040, 0.080
  elseif theme == "horde" then
    C_PANEL[1], C_PANEL[2], C_PANEL[3] = 0.110, 0.028, 0.024
    C_NAV[1], C_NAV[2], C_NAV[3] = 0.070, 0.016, 0.014
  else
    C_PANEL[1], C_PANEL[2], C_PANEL[3] = 0.078, 0.067, 0.055
    C_NAV[1], C_NAV[2], C_NAV[3] = 0.050, 0.042, 0.034
  end
  ns.activeTheme = theme
  return theme
end

local PAULDON_SIZE = 58
-- Shoulders sit on the outer top corners, mostly outside the frame.
-- A small inner edge tucks under the chamfered border and never covers content.
local PAULDON_OUT_X = 30
local PAULDON_OUT_Y = 16

local function RaiseFrame(frame, level)
  if frame and frame.SetFrameLevel then
    pcall(frame.SetFrameLevel, frame, level)
  end
end

local function MakeDecorFrame(parent, name)
  local decor = CreateFrame("Frame", name, parent)
  if decor.EnableMouse then
    decor:EnableMouse(false)
  end
  if decor.SetFrameStrata then
    decor:SetFrameStrata("DIALOG")
  end
  local base = 1
  if parent.GetFrameLevel then
    base = parent:GetFrameLevel() or 1
  end
  -- Keep shoulders under the frame border so the edge overlaps them.
  RaiseFrame(decor, math.max(0, base - 1))
  return decor
end

LoadDecorTexture = function(tex, paths)
  if not tex then
    return false
  end
  for i = 1, #paths do
    if TextureLoaded(tex, paths[i]) then
      if tex.Show then
        tex:Show()
      end
      return true
    end
  end
  if tex.Hide then
    tex:Hide()
  end
  return false
end

local function FramePiecePaths(theme, piece)
  local faction = theme == "alliance" and "Alliance" or "Horde"
  return {
    "Interface\\AddOns\\DuelBook\\Media\\" .. faction .. "-" .. piece,
    "Interface\\AddOns\\Duelbook\\Media\\" .. faction .. "-" .. piece,
  }
end

MediaPath = function(name)
  return {
    "Interface\\AddOns\\DuelBook\\Media\\" .. name,
    "Interface\\AddOns\\Duelbook\\Media\\" .. name,
  }
end

local function SetCoord(tex, left, right, top, bottom)
  if tex and tex.SetTexCoord then
    pcall(tex.SetTexCoord, tex, left, right, top, bottom)
  end
end

-- Texcoords match the padded slices written by tools/slice_frame_076.py.
local FRAME_COORD = {
  alliance = {
    banner = { 0, 1, 0, 0.8046875 },
    edgeL = { 0.3125, 0.6875, 0, 1 },
    edgeR = { 0.3125, 0.6875, 0, 1 },
    bottom = { 0, 1, 0.25, 1 },
  },
  horde = {
    banner = { 0, 1, 0, 0.92578125 },
    edgeL = { 0.21875, 0.765625, 0, 1 },
    edgeR = { 0.21875, 0.765625, 0, 1 },
    bottom = { 0, 1, 0.296875, 1 },
  },
}

local function PaintHeaderBand(frame, theme)
  local _ = theme
  if not frame.headerBand then
    return
  end
  -- The ornate banner replaces the old header rule and lift line.
  frame.headerBand:Hide()
  if frame.headerRule then
    frame.headerRule:Hide()
  end
  if frame.headerLift then
    frame.headerLift:Hide()
  end
end

local function HideMainChrome(frame)
  if not frame or frame ~= ns.mainFrame or not frame.chamfer then
    return
  end
  local theme = ns.ResolveFactionTheme and ns.ResolveFactionTheme() or "neutral"
  local hide = theme ~= "neutral"
  if ns.db and ns.db.settings and ns.db.settings.showArmour == false then
    hide = false
  end
  local function Mark(list)
    for i = 1, #list do
      if hide then
        list[i]:Hide()
      else
        list[i]:Show()
      end
    end
  end
  Mark(frame.chamfer.edges)
  Mark(frame.chamfer.cuts)
end

local function PaintAccentBits(frame)
  if not frame then
    return
  end
  if frame.brandTitle then
    ColorLabel(frame.brandTitle, 0.910, 0.765, 0.416)
  end
  if frame.champTitle then
    ColorLabel(frame.champTitle, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3])
  end
  if frame.infoTitle then
    ColorLabel(frame.infoTitle, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3])
  end
  if frame.updateBanner then
    ColorLabel(frame.updateBanner, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3])
  end
  if frame.matchTitle then
    ColorLabel(frame.matchTitle, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3])
  end
  local tabs = { frame.tabLadder, frame.tabRated, frame.tabLeagues, frame.tabRecent, frame.tabNotify }
  for i = 1, #tabs do
    local tab = tabs[i]
    if tab and tab.underline then
      SetSolid(tab.underline, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
    end
  end
  local primaries = { frame.ladderPrimary, frame.primaryButton }
  for i = 1, #primaries do
    local button = primaries[i]
    if button and button.primary and button.CreateTexture then
      ApplyChamfer(button, BUTTON_CUT, { C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1 }, C_ACCENT, "Button-Fill", "Button-Edge")
      button.bg = button.fallbackBg
    end
  end
  if frame.ladderHeader and frame.ladderHeader.rule then
    SetSolid(frame.ladderHeader.rule, C_LINE[1], C_LINE[2], C_LINE[3], 1)
  end
  if frame.recentHeader and frame.recentHeader.rule then
    SetSolid(frame.recentHeader.rule, C_LINE[1], C_LINE[2], C_LINE[3], 1)
  end
  if frame.champRule then
    SetSolid(frame.champRule, C_LINE[1], C_LINE[2], C_LINE[3], 1)
  end
  if frame.header and frame.header.rule then
    SetSolid(frame.header.rule, C_LINE[1], C_LINE[2], C_LINE[3], 1)
  end
end

function ns.ApplyFactionTheme()
  local frame = ns.mainFrame
  local theme = ns.ApplyFactionColors()
  if not frame then
    return theme
  end
  PaintFrame(frame, C_PANEL[1], C_PANEL[2], C_PANEL[3], (ns.db and ns.db.settings and ns.db.settings.windowOpacity) or 0.98)
  PaintAccentBits(frame)
  PaintHeaderBand(frame, theme)
  HideMainChrome(frame)
  return theme
end

function ns.ApplyDecorations()
  local frame = ns.mainFrame
  if not frame then
    return
  end
  local show = true
  if ns.db and ns.db.settings and ns.db.settings.showArmour == false then
    show = false
  end
  local theme = ns.ResolveFactionTheme()
  PaintHeaderBand(frame, theme)

  -- Neutral has no pauldrons. Shoulder armor still hides Horde and Alliance art.
  local wear = show and theme ~= "neutral"
  local coord = FRAME_COORD[theme]
  if frame.ornateBanner then
    local loaded = wear and LoadDecorTexture(frame.ornateBanner, FramePiecePaths(theme, "Banner"))
    if loaded and coord then
      SetCoord(frame.ornateBanner, coord.banner[1], coord.banner[2], coord.banner[3], coord.banner[4])
      frame.ornateBanner:Show()
    else
      frame.ornateBanner:Hide()
    end
  end
  if frame.ornateEdgeLeft then
    local loaded = wear and LoadDecorTexture(frame.ornateEdgeLeft, FramePiecePaths(theme, "Edge-Left"))
    if loaded and coord then
      SetCoord(frame.ornateEdgeLeft, coord.edgeL[1], coord.edgeL[2], coord.edgeL[3], coord.edgeL[4])
      frame.ornateEdgeLeft:Show()
    else
      frame.ornateEdgeLeft:Hide()
    end
  end
  if frame.ornateEdgeRight then
    local loaded = wear and LoadDecorTexture(frame.ornateEdgeRight, FramePiecePaths(theme, "Edge-Right"))
    if loaded and coord then
      SetCoord(frame.ornateEdgeRight, coord.edgeR[1], coord.edgeR[2], coord.edgeR[3], coord.edgeR[4])
      frame.ornateEdgeRight:Show()
    else
      frame.ornateEdgeRight:Hide()
    end
  end
  if frame.ornateBottom then
    local loaded = wear and LoadDecorTexture(frame.ornateBottom, FramePiecePaths(theme, "Bottom"))
    if loaded and coord then
      SetCoord(frame.ornateBottom, coord.bottom[1], coord.bottom[2], coord.bottom[3], coord.bottom[4])
      frame.ornateBottom:Show()
    else
      frame.ornateBottom:Hide()
    end
  end
  if frame.ornateCornerBL then
    local loaded = wear and LoadDecorTexture(frame.ornateCornerBL, FramePiecePaths(theme, "Corner-BL"))
    if loaded then frame.ornateCornerBL:Show() else frame.ornateCornerBL:Hide() end
  end
  if frame.ornateCornerBR then
    local loaded = wear and LoadDecorTexture(frame.ornateCornerBR, FramePiecePaths(theme, "Corner-BR"))
    if loaded then frame.ornateCornerBR:Show() else frame.ornateCornerBR:Hide() end
  end
  if frame.crestEmblem then
    -- 0.9.2: the Horde banner shield is empty, and the old built-in overlay
    -- did not appear in game. Use the addon's own Horde emblem texture.
    if wear and theme == "horde" then
      local loaded = LoadDecorTexture(frame.crestEmblem, MediaPath("Horde-Emblem"))
      if loaded then
        frame.crestEmblem:SetWidth(82)
        frame.crestEmblem:SetHeight(82)
        if frame.crestEmblem.ClearAllPoints then
          frame.crestEmblem:ClearAllPoints()
        end
        frame.crestEmblem:SetPoint("CENTER", frame, "TOP", 0, -1)
        if frame.crestEmblem.SetTexCoord then
          pcall(frame.crestEmblem.SetTexCoord, frame.crestEmblem, 0, 1, 0, 1)
        end
        if frame.crestEmblem.SetDrawLayer then
          pcall(frame.crestEmblem.SetDrawLayer, frame.crestEmblem, "OVERLAY", 2)
        end
        if frame.crestEmblem.SetVertexColor then
          pcall(frame.crestEmblem.SetVertexColor, frame.crestEmblem, 1, 1, 1, 1)
        end
        frame.crestEmblem:Show()
      else
        frame.crestEmblem:Hide()
      end
    else
      frame.crestEmblem:Hide()
    end
  end
  -- Old shoulder frames stay for the armour toggle and the mouse checks.
  if frame.pauldronLeft then
    if frame.pauldronLeft.art then
      frame.pauldronLeft.art:Hide()
    end
    if wear then
      frame.pauldronLeft:Show()
    else
      frame.pauldronLeft:Hide()
    end
  end
  if frame.pauldronRight then
    if frame.pauldronRight.art then
      frame.pauldronRight.art:Hide()
    end
    if wear then
      frame.pauldronRight:Show()
    else
      frame.pauldronRight:Hide()
    end
  end
  if frame.rivetHost then
    if show then
      frame.rivetHost:Show()
    else
      frame.rivetHost:Hide()
    end
  end
  if frame.watermark then
    frame.watermark:Hide()
  end
  HideMainChrome(frame)
end

function ns.ApplyWindowSettings()
  local frame = ns.mainFrame
  if not frame then
    return
  end
  ApplySavedScale(frame)
  ns.ApplyFactionColors()
  PaintFrame(frame, C_PANEL[1], C_PANEL[2], C_PANEL[3], WindowOpacity())
  HideMainChrome(frame)
  PaintAccentBits(frame)
  if ns.RefreshMinimapButton then
    ns.RefreshMinimapButton()
  elseif ns.db and ns.db.settings and ns.db.settings.minimapShown == false then
    if ns.minimapButton then
      ns.minimapButton:Hide()
    end
  else
    InitMinimapButton()
    if ns.minimapButton then
      ns.minimapButton:Show()
    end
  end
  ns.ApplyDecorations()
  ns.RefreshBugIndicator()
end

local function BuildDecorations(frame)
  if frame.decorReady then
    ns.ApplyDecorations()
    return
  end

  if frame.CreateTexture then
    frame.headerBand = frame:CreateTexture(nil, "BORDER")
    frame.headerBand:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    frame.headerBand:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    frame.headerBand:SetHeight(HEADER_BAND)
    frame.headerBand:Hide()

    frame.headerRule = frame:CreateTexture(nil, "ARTWORK")
    frame.headerRule:SetPoint("TOP", frame, "TOP", 0, -(HEADER_BAND + 2))
    frame.headerRule:SetWidth(72)
    frame.headerRule:SetHeight(1)
    SetSolid(frame.headerRule, C_LINE[1], C_LINE[2], C_LINE[3], 0.85)
    frame.headerRule:Hide()

    frame.headerLift = frame:CreateTexture(nil, "BORDER")
    frame.headerLift:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -HEADER_BAND)
    frame.headerLift:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -HEADER_BAND)
    frame.headerLift:SetHeight(1)
    SetSolid(frame.headerLift, 1, 1, 1, 0.10)
    frame.headerLift:Hide()

    frame.bodyWash = frame:CreateTexture(nil, "BACKGROUND")
    frame.bodyWash:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
    frame.bodyWash:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
    if frame.bodyWash.SetGradientAlpha then
      pcall(frame.bodyWash.SetGradientAlpha, frame.bodyWash, "VERTICAL", 0.04, 0.03, 0.02, 0.0, 0.18, 0.14, 0.10, 0.10)
    else
      frame.bodyWash:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -2, -140)
      SetSolid(frame.bodyWash, 1, 1, 1, 0.03)
    end

    frame.shadow = frame:CreateTexture(nil, "BACKGROUND")
    frame.shadow:SetPoint("TOPLEFT", frame, "TOPLEFT", -4, 4)
    frame.shadow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 4, -4)
    SetSolid(frame.shadow, 0, 0, 0, 0.35)

    frame.watermark = frame:CreateTexture(nil, "BACKGROUND")
    frame.watermark:SetWidth(128)
    frame.watermark:SetHeight(128)
    frame.watermark:SetPoint("CENTER", frame, "CENTER", 0, -8)
    frame.watermark:Hide()

    frame.ornateBanner = frame:CreateTexture(nil, "OVERLAY")
    frame.ornateBanner:SetWidth(WINDOW_W + 16)
    frame.ornateBanner:SetHeight(210)
    frame.ornateBanner:SetPoint("TOP", frame, "TOP", 0, 52)
    frame.ornateBanner:Hide()

    frame.crestEmblem = frame:CreateTexture(nil, "OVERLAY")
    frame.crestEmblem:SetWidth(84)
    frame.crestEmblem:SetHeight(84)
    frame.crestEmblem:SetPoint("CENTER", frame, "TOP", 0, -2)
    frame.crestEmblem:Hide()

    frame.ornateEdgeLeft = frame:CreateTexture(nil, "OVERLAY")
    frame.ornateEdgeLeft:SetWidth(22)
    frame.ornateEdgeLeft:SetPoint("TOPLEFT", frame, "TOPLEFT", -4, -150)
    frame.ornateEdgeLeft:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -4, 28)
    frame.ornateEdgeLeft:Hide()

    frame.ornateEdgeRight = frame:CreateTexture(nil, "OVERLAY")
    frame.ornateEdgeRight:SetWidth(22)
    frame.ornateEdgeRight:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 4, -150)
    frame.ornateEdgeRight:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 4, 28)
    frame.ornateEdgeRight:Hide()

    frame.ornateBottom = frame:CreateTexture(nil, "OVERLAY")
    frame.ornateBottom:SetWidth(WINDOW_W + 8)
    frame.ornateBottom:SetHeight(56)
    frame.ornateBottom:SetPoint("BOTTOM", frame, "BOTTOM", 0, -16)
    frame.ornateBottom:Hide()

    frame.ornateCornerBL = frame:CreateTexture(nil, "OVERLAY")
    frame.ornateCornerBL:SetWidth(52)
    frame.ornateCornerBL:SetHeight(52)
    frame.ornateCornerBL:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -8, -10)
    frame.ornateCornerBL:Hide()

    frame.ornateCornerBR = frame:CreateTexture(nil, "OVERLAY")
    frame.ornateCornerBR:SetWidth(52)
    frame.ornateCornerBR:SetHeight(52)
    frame.ornateCornerBR:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 8, -10)
    frame.ornateCornerBR:Hide()
  end

  local left = MakeDecorFrame(frame, "DuelBookPauldronLeft")
  left:SetWidth(PAULDON_SIZE)
  left:SetHeight(PAULDON_SIZE)
  left:SetPoint("TOPLEFT", frame, "TOPLEFT", -PAULDON_OUT_X, PAULDON_OUT_Y)
  if left.CreateTexture then
    left.art = left:CreateTexture(nil, "OVERLAY")
    left.art:SetAllPoints(left)
    left.art:Hide()
    left.loaded = false
  end
  if not left.loaded then
    left:Hide()
  end
  frame.pauldronLeft = left

  local right = MakeDecorFrame(frame, "DuelBookPauldronRight")
  right:SetWidth(PAULDON_SIZE)
  right:SetHeight(PAULDON_SIZE)
  right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", PAULDON_OUT_X, PAULDON_OUT_Y)
  if right.CreateTexture then
    right.art = right:CreateTexture(nil, "OVERLAY")
    right.art:SetAllPoints(right)
    right.art:Hide()
    right.loaded = false
  end
  if not right.loaded then
    right:Hide()
  end
  frame.pauldronRight = right

  -- Rivets were uneven dots on the header. The band stays clean.
  frame.rivetHost = nil
  frame.decorReady = true
  ns.ApplyDecorations()
end

local function HighlightTabs(frame)
  local function PaintTab(tab, active)
    if not tab then
      return
    end
    if tab.bg then
      SetSolid(tab.bg, 0, 0, 0, 0)
    end
    if tab.underline then
      tab.underline:Hide()
    end
    local function PaintTabChrome(on)
      local edges = { tab.edgeTop, tab.edgeBot, tab.edgeLeft, tab.edgeRight }
      if tab.fill then
        if on then
          SetSolid(tab.fill, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 0.92)
          tab.fill:Show()
        else
          SetSolid(tab.fill, 0, 0, 0, 0)
          tab.fill:Hide()
        end
      end
      for i = 1, #edges do
        if edges[i] then
          if on then
            SetSolid(edges[i], 0.910, 0.765, 0.416, 1)
            edges[i]:Show()
          else
            edges[i]:Hide()
          end
        end
      end
    end
    if tab.locked then
      ColorLabel(tab.label, 0.42, 0.40, 0.36)
      if tab.label.SetAlpha then
        tab.label:SetAlpha(0.35)
      end
      PaintTabChrome(false)
      if tab.label.ClearAllPoints then
        tab.label:ClearAllPoints()
      end
      tab.label:SetPoint("CENTER", tab, "CENTER", -8, 1)
      if tab.lockBody then
        tab.lockBody:Show()
        if tab.lockBody.ClearAllPoints then
          tab.lockBody:ClearAllPoints()
        end
        tab.lockBody:SetPoint("LEFT", tab, "CENTER", 22, 0)
      end
      if tab.lockShackle then
        tab.lockShackle:Hide()
      end
      if tab.icon then
        tab.icon:Hide()
      end
      if tab.underline then
        tab.underline:Hide()
      end
    elseif active then
      if tab.label.SetAlpha then
        tab.label:SetAlpha(1)
      end
      if tab.lockBody then
        tab.lockBody:Hide()
      end
      if tab.lockShackle then
        tab.lockShackle:Hide()
      end
      PaintTabChrome(true)
      if tab.label.ClearAllPoints then
        tab.label:ClearAllPoints()
      end
      tab.label:SetPoint("CENTER", tab, "CENTER", 8, 1)
      ColorLabel(tab.label, 0.910, 0.765, 0.416)
      if tab.icon then
        tab.icon:Show()
      end
      if tab.underline then
        tab.underline:Show()
      end
      if tab.soon then
        tab.soon:Hide()
      end
      if tab.icon and tab.icon.SetVertexColor then
        pcall(tab.icon.SetVertexColor, tab.icon, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
      end
    else
      PaintTabChrome(false)
      if tab.label.ClearAllPoints then
        tab.label:ClearAllPoints()
      end
      tab.label:SetPoint("CENTER", tab, "CENTER", 0, 1)
      ColorLabel(tab.label, C_MUTED[1], C_MUTED[2], C_MUTED[3])
      if tab.label.SetAlpha then
        tab.label:SetAlpha(1)
      end
      if tab.lockBody then
        tab.lockBody:Hide()
      end
      if tab.lockShackle then
        tab.lockShackle:Hide()
      end
      if tab.icon and tab.icon.SetVertexColor then
        pcall(tab.icon.SetVertexColor, tab.icon, C_MUTED[1], C_MUTED[2], C_MUTED[3], 1)
      end
    end
  end
  if frame.tabRated then
    frame.tabRated.locked = not (ns.RankedEnabled and ns.RankedEnabled())
    frame.tabRated.tipTitle = "Ranked Weekly"
    frame.tabRated.tipBody = "Season 1 coming soon"
    frame.tabRated.tipText = nil
  end
  if frame.tabLeagues then
    frame.tabLeagues.locked = not (ns.LeaguesEnabled and ns.LeaguesEnabled())
    frame.tabLeagues.tipTitle = "Leagues"
    frame.tabLeagues.tipBody = frame.tabLeagues.locked and "Season 1 coming soon" or "Custom single-elimination brackets"
    frame.tabLeagues.tipText = nil
  end
  if frame.tabLadder and frame.tabLadder.icon then
    local theme = ns.ResolveFactionTheme and ns.ResolveFactionTheme() or "neutral"
    local paths = {
      "Interface\\TargetingFrame\\UI-PVP-Horde",
      "Interface\\Icons\\INV_BannerPVP_01",
    }
    if theme == "alliance" then
      paths = {
        "Interface\\TargetingFrame\\UI-PVP-Alliance",
        "Interface\\Icons\\INV_BannerPVP_02",
      }
    end
    if LoadDecorTexture(frame.tabLadder.icon, paths) then
      if frame.tabLadder.icon.SetTexCoord then
        pcall(frame.tabLadder.icon.SetTexCoord, frame.tabLadder.icon, 0, 0.65625, 0, 0.65625)
      end
      if frame.tabLadder.icon.ClearAllPoints then
        frame.tabLadder.icon:ClearAllPoints()
      end
      frame.tabLadder.icon:SetPoint("RIGHT", frame.tabLadder.label, "LEFT", -2, 0)
      frame.tabLadder.icon:Show()
    end
  end
  PaintTab(frame.tabLadder, currentTab == "ladder")
  PaintTab(frame.tabRated, currentTab == "rated")
  PaintTab(frame.tabLeagues, currentTab == "leagues")
  PaintTab(frame.tabRecent, currentTab == "recent")
  PaintTab(frame.tabNotify, currentTab == "notifications")
  if frame.navUnderline then
    frame.navUnderline:Hide()
  end
end

local function ClearRow(row, cols)
  for i = 1, cols do
    if row["col" .. i] then
      row["col" .. i]:SetText("")
    end
  end
  if row.prov then
    row.prov:SetText("")
  end
  row.medal = false
  row.medalRank = nil
  row.mine = false
  if row.laurel then
    row.laurel:Hide()
  end
  row.hovered = false
  row.hoverTarget = 0
  row.hoverAlpha = 0
  if row.accentBar then
    row.accentBar:Hide()
  end
  if row.witnessTick then
    row.witnessTick:Hide()
  end
  row.tipText = nil
  row.selected = false
  row.playerName = nil
  HideEmblem(row)
  row:Hide()
end

local function SameDay(a, b)
  if type(date) == "function" then
    return date("%Y%m%d", a) == date("%Y%m%d", b)
  end
  return math.floor(a / 86400) == math.floor(b / 86400)
end

local function DuelsToday()
  local duels = ns.db and ns.db.duels or {}
  local now = ns.Now()
  local n = 0
  for i = 1, #duels do
    local duel = duels[i]
    if duel and duel.serverTime and SameDay(duel.serverTime, now) then
      n = n + 1
    end
  end
  return n
end

local function NextRoundText()
  local left = 0
  if ns.SecondsToNextMatchRound then
    left = ns.SecondsToNextMatchRound() or 0
  end
  if left < 0 then
    left = 0
  end
  local mins = math.floor(left / 60)
  local secs = left % 60
  return "Next round " .. string.format("%d:%02d", mins, secs)
end

local function ZoneOrSeason()
  if type(GetZoneText) == "function" then
    local ok, zone = pcall(GetZoneText)
    if ok and type(zone) == "string" and zone ~= "" then
      return zone
    end
  end
  if ns.TEST_SEASON then
    return "Test season"
  end
  return "DuelBook"
end

local function StatusBadge(duel)
  if not duel then
    return "", C_MUTED[1], C_MUTED[2], C_MUTED[3], ""
  end
  if duel.isTest then
    return "F", C_MUTED[1], C_MUTED[2], C_MUTED[3], "Fake test duel. No rating change."
  end
  local ratedStatus = nil
  if ns.GetRatedRecent then
    local ratedRows = ns.GetRatedRecent(50)
    for r = 1, #ratedRows do
      local rated = ratedRows[r]
      if rated and rated.winner == duel.winner and rated.loser == duel.loser then
        ratedStatus = rated.status
        break
      end
    end
  end
  if ratedStatus == "disputed" then
    return "D", 0.95, 0.40, 0.28, "Rated result disputed. Ratings were not changed."
  end
  if ratedStatus == "capped" then
    return "C", 0.90, 0.75, 0.25, "Rated pair cap reached for today."
  end
  if ratedStatus == "unconfirmed" or duel.confirm == "unconfirmed" then
    return "?", 0.90, 0.80, 0.35, "Waiting for the other duelist's report."
  end
  if duel.confirm == "confirmed" or ratedStatus == "confirmed" then
    return "•", 0.35, 0.86, 0.45, "Both duelists reported the same result."
  end
  if duel.test then
    return "T", C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], "Test season duel. Ratings reset at release."
  end
  return "•", C_MUTED[1], C_MUTED[2], C_MUTED[3], "Local capture."
end

local function BandForRating(rating)
  rating = tonumber(rating) or (ns.RATING_START or 1500)
  local chosen = RANK_BANDS[1]
  for i = 1, #RANK_BANDS do
    local band = RANK_BANDS[i]
    if rating >= band.min then
      chosen = band
    end
  end
  return chosen
end

function ns.GetRankBand(rating)
  local band = BandForRating(rating)
  return band.name, band.badge, band.min, band.max
end

local function BadgePath(badge)
  return string.format("Interface\\PvPRankBadges\\PvPRank%02d", badge)
end

local function ProbeRankBadges(parent)
  ns.rankBadgeLoaded = {}
  if not parent or not parent.CreateTexture then
    return
  end
  local probe = parent:CreateTexture(nil, "BACKGROUND")
  for i = 1, 14 do
    local path = BadgePath(i)
    ns.rankBadgeLoaded[i] = TextureLoaded(probe, path) and true or false
  end
  if probe.Hide then
    probe:Hide()
  end
end

HideEmblem = function(host)
  if not host then
    return
  end
  if host.emblem then
    host.emblem:Hide()
  end
  if host.glow then
    host.glow:Hide()
  end
  if host.fallback then
    host.fallback:Hide()
  end
  if host.fallbackInner then
    host.fallbackInner:Hide()
  end
end

local function ApplyEmblem(host, rating, place)
  if not host then
    return nil
  end
  local band = BandForRating(rating)
  local loaded = false
  if host.emblem then
    host.emblem:Show()
    loaded = TextureLoaded(host.emblem, BadgePath(band.badge))
    if loaded and host.emblem.SetVertexColor then
      pcall(host.emblem.SetVertexColor, host.emblem, 1, 1, 1, 1)
    end
  end
  if loaded then
    if host.fallback then
      host.fallback:Hide()
    end
    if host.fallbackInner then
      host.fallbackInner:Hide()
    end
  else
    if host.emblem then
      host.emblem:Hide()
    end
    if host.fallback then
      host.fallback:Show()
      SetSolid(host.fallback, band.r, band.g, band.b, 1)
      if host.fallback.SetRotation then
        pcall(host.fallback.SetRotation, host.fallback, 0.785398)
      end
    end
    if host.fallbackInner then
      host.fallbackInner:Show()
      SetSolid(host.fallbackInner, 0.08, 0.06, 0.04, 1)
    end
  end
  if host.glow then
    if place and place <= 3 then
      local c = RANK_COLORS[place]
      host.glow:Show()
      SetSolid(host.glow, c[1], c[2], c[3], 0.28)
    else
      host.glow:Hide()
    end
  end
  return band
end

local function PlaceRank(row, rank, rating)
  SetTextIf(row.col1, tostring(rank))
  if rank <= 3 then
    local c = RANK_COLORS[rank]
    ColorLabel(row.col1, c[1], c[2], c[3])
    if row.laurel then
      local metal = (rank == 1 and "Gold") or (rank == 2 and "Silver") or "Bronze"
      if LoadDecorTexture(row.laurel, MediaPath("Laurel-" .. metal)) then
        row.laurel:Show()
      end
    end
  else
    ColorLabel(row.col1, C_MUTED[1], C_MUTED[2], C_MUTED[3])
    if row.laurel then
      row.laurel:Hide()
    end
  end
  local band = ApplyEmblem(row, rating, rank)
  if rank <= 3 and row.emblem then
    local metal = (rank == 1 and "Gold") or (rank == 2 and "Silver") or "Bronze"
    if LoadDecorTexture(row.emblem, MediaPath("Crown-" .. metal)) then
      row.emblem:Show()
    end
  end
  return band
end

local function ClampOffset(offset, total, visible)
  local maxOff = total - visible
  if maxOff < 0 then
    maxOff = 0
  end
  if offset < 0 then
    offset = 0
  end
  if offset > maxOff then
    offset = maxOff
  end
  return offset
end

local function LatestDuelLine()
  local recent = ns.GetRecentDuels and ns.GetRecentDuels(1) or {}
  local duel = recent[1]
  if not duel then
    return "No duel recorded yet."
  end
  local ago = ns.FormatTimeAgo and ns.FormatTimeAgo(duel.serverTime) or ""
  return tostring(duel.winner or "?") .. " defeated " .. tostring(duel.loser or "?") .. "  ·  " .. ago
end

local function FillLadderRows(rows, list, offset, visible)
  for i = 1, #rows do
    local row = rows[i]
    local data = list[offset + i]
    if data and i <= visible then
      row.alt = ((offset + i) % 2) == 0
      row.selected = false
      local rank = data.rank or (offset + i)
      row.medal = rank <= 3
      row.medalRank = row.medal and rank or nil
      local me = ns.FullUnitName and ns.FullUnitName("player")
      row.mine = me and data.name == me
      if row.accentBar and row.medal then
        local c = RANK_COLORS[rank]
        SetSolid(row.accentBar, c[1], c[2], c[3], 0.9)
      elseif row.accentBar and row.mine then
        SetSolid(row.accentBar, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 0.95)
      end
      PaintRow(row, false)
      local rating = data.rating or (ns.RATING_START or 1500)
      local band = PlaceRank(row, rank, rating)
      local r, g, b = ClassRGB(data.classFile)
      if row.mine then
        ColorLabel(row.col2, math.min(1, r + 0.08), math.min(1, g + 0.08), math.min(1, b + 0.08))
      else
        ColorLabel(row.col2, r, g, b)
      end
      SetTextIf(row.col2, tostring(data.name))
      SetTextIf(row.col3, tostring(data.wins or 0))
      SetTextIf(row.col4, tostring(data.losses or 0))
      local shown = tostring(rating)
      SetTextIf(row.col5, shown)
      if row.prov then
        row.prov:SetText(data.provisional and "?" or "")
      end
      ColorLabel(row.col5, C_TEXT[1], C_TEXT[2], C_TEXT[3])
      row.tipText = tostring(data.name) .. "  " .. tostring(band and band.name or "") .. "  " .. tostring(data.wins or 0) .. "-" .. tostring(data.losses or 0) .. "  " .. shown
      if data.provisional then
        row.tipText = row.tipText .. "  provisional"
      end
      row:Show()
    else
      ClearRow(row, 5)
    end
  end
end

local function PinOwnLadderRow(frame, list, offset, visible)
  if not frame or not frame.ladderPin then
    return
  end
  local me = ns.FullUnitName and ns.FullUnitName("player")
  local index
  local mine
  for i = 1, #list do
    if list[i] and list[i].name == me then
      mine = list[i]
      index = i
      break
    end
  end
  if not mine or (index > offset and index <= offset + visible) then
    ClearRow(frame.ladderPin, 5)
    return
  end
  FillLadderRows({ frame.ladderPin }, { mine }, 0, 1)
  frame.ladderPin.mine = true
  if frame.ladderPin.accentBar then
    SetSolid(frame.ladderPin.accentBar, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 0.95)
    frame.ladderPin.accentBar:Show()
  end
  frame.ladderPin:Show()
end

local function FillRecentRows(rows, recent, offset, visible)
  for i = 1, #rows do
    local row = rows[i]
    local duel = recent[offset + i]
    if duel and i <= visible then
      row.alt = ((offset + i) % 2) == 0
      row.selected = false
      PaintRow(row, false)
      local mark, sr, sg, sb, tip = StatusBadge(duel)
      SetTextIf(row.col1, mark)
      ColorLabel(row.col1, sr, sg, sb)
      local wr, wg, wb = ClassRGB(ns.GetClass and ns.GetClass(duel.winner))
      local lr, lg, lb = ClassRGB(ns.GetClass and ns.GetClass(duel.loser))
      ColorLabel(row.col2, wr, wg, wb)
      ColorLabel(row.col4, lr, lg, lb)
      SetTextIf(row.col2, tostring(duel.winner or ""))
      SetTextIf(row.col3, "vs")
      ColorLabel(row.col3, C_MUTED[1], C_MUTED[2], C_MUTED[3])
      SetTextIf(row.col4, tostring(duel.loser or ""))
      SetTextIf(row.col5, ns.FormatTimeAgo(duel.serverTime))
      local text, r, g, b = DeltaText(duel)
      SetTextIf(row.col6, text)
      ColorLabel(row.col6, r, g, b)
      row.tipText = tip
      if row.witnessTick then
        if duel.witnessed then
          row.witnessTick:Show()
        else
          row.witnessTick:Hide()
        end
      end
      row:Show()
    else
      ClearRow(row, 6)
    end
  end
end

local function ShowPublicLadder(frame)
  if frame.notifyPanel then
    frame.notifyPanel:Hide()
  end
  if frame.notifyClear then
    frame.notifyClear:Hide()
  end
  if frame.leaguesPanel then
    frame.leaguesPanel:Hide()
  end
  if frame.pastSeasonsBtn then
    frame.pastSeasonsBtn:Show()
    frame.pastSeasonsBtn:SetText(showingPastSeasons and "Back to Ladder" or "Past Seasons")
  end
  if showingPastSeasons and frame.pastSeasonsPanel then
    frame.ladderPanel:Hide()
    frame.recentPanel:Hide()
    frame.ladderTitle:Hide()
    frame.recentTitle:Hide()
    if frame.ladderHeader then frame.ladderHeader:Hide() end
    frame.ratedText:Hide()
    frame.infoCard:Hide()
    frame.ladderPrimary:Hide()
    frame.pastSeasonsPanel:Show()
    if ShowPastSeasonsContents then
      ShowPastSeasonsContents(frame)
    end
    return
  end
  if frame.pastSeasonsPanel then
    frame.pastSeasonsPanel:Hide()
  end
  frame.ladderPanel:Show()
  frame.recentPanel:Hide()
  frame.ladderTitle:Show()
  frame.ladderTitle:SetText("")
  frame.recentTitle:Hide()
  if frame.ladderHeader then
    frame.ladderHeader:Show()
  end
  frame.ratedText:Hide()

  local bracket = ns.GetLadderBracket and ns.GetLadderBracket() or 60
  local list = ns.GetPublicLadder and ns.GetPublicLadder(bracket) or {}
  if frame.ladderHeader and frame.ladderHeader.labels and frame.ladderHeader.labels[5] then
    frame.ladderHeader.labels[5]:SetText("Rating")
  end
  local visible = LADDER_MAX_ROWS
  frame.ladderOffset = ClampOffset(frame.ladderOffset or 0, #list, visible)
  UpdateGutter(frame.ladderGutter, frame.ladderOffset, #list, visible)

  if #list == 0 then
    if frame.ladderHeader then
      frame.ladderHeader:Hide()
    end
    SetTextIf(frame.emptyText, "No duels in this bracket yet. Challenge someone!")
    frame.emptyText:Show()
    if frame.emptyEmblem then
      local painted = PaintFirst(frame.emptyEmblem, {
        "Interface\\Icons\\INV_Misc_Trophy_01",
        "Interface\\Icons\\Ability_DualWield",
        "Interface\\TargetingFrame\\UI-PVP-Horde",
      }, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 0.85)
      if not painted then
        SetSolid(frame.emptyEmblem, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 0.35)
      end
      frame.emptyEmblem:Show()
    end
  else
    frame.emptyText:Hide()
    if frame.emptyEmblem then
      frame.emptyEmblem:Hide()
    end
    if frame.ladderHeader then
      frame.ladderHeader:Show()
    end
  end
  FillLadderRows(frame.ladderRows, list, frame.ladderOffset or 0, visible)
  PinOwnLadderRow(frame, list, frame.ladderOffset or 0, visible)

  SetTextIf(frame.infoTitle, "LATEST")
  SetTextIf(frame.infoBody, LatestDuelLine())
  frame.infoCard:Show()
  if ns.RankedEnabled and ns.RankedEnabled() then
    frame.ladderPrimary:Show()
    frame.ladderPrimary:SetText("Open Ranked")
  else
    frame.ladderPrimary:Hide()
  end
end

local function KindColor(kind)
  if kind == "warn" then
    return 0.95, 0.45, 0.28
  end
  if kind == "duel" then
    return 0.45, 0.82, 0.48
  end
  if kind == "system" then
    return C_ACCENT[1], C_ACCENT[2], C_ACCENT[3]
  end
  return C_MUTED[1], C_MUTED[2], C_MUTED[3]
end

local function ShowNotifyTab(frame)
  HideLadderWidgets(frame)
  frame.ratedText:Hide()
  frame.infoCard:Hide()
  frame.ladderPrimary:Hide()
  if frame.notifyPanel then
    frame.notifyPanel:Show()
  end
  if frame.notifyClear then
    frame.notifyClear:Show()
  end
  if ns.newerVersion and frame.updateBox then
    frame.updateBox:Show()
    if frame.updateBox.SetText then
      frame.updateBox:SetText("https://github.com/McwigglesGIT/Duelbook")
    end
    if frame.updateBanner then
      frame.updateBanner:SetText("A newer DuelBook (" .. tostring(ns.newerVersion) .. ") is available.")
      frame.updateBanner:Show()
    end
  elseif frame.updateBox then
    frame.updateBox:Hide()
    if frame.updateBanner then
      frame.updateBanner:Hide()
    end
  end
  local notes = ns.db and ns.db.notifications or {}
  if #notes == 0 then
    if frame.notifyEmpty then
      frame.notifyEmpty:Show()
    end
  elseif frame.notifyEmpty then
    frame.notifyEmpty:Hide()
  end
  for i = 1, NOTIFY_ROWS do
    local row = frame.notifyRows and frame.notifyRows[i]
    local note = notes[#notes - i + 1]
    local limit = 11
    if ns.newerVersion then
      limit = 10
    end
    if row and note and i <= limit then
      row.alt = (i % 2) == 0
      PaintRow(row, false)
      local r, g, b = KindColor(note.kind)
      if row.mark then
        SetSolid(row.mark, r, g, b, 1)
      end
      SetTextIf(row.when, ns.FormatTime(note.time))
      SetTextIf(row.body, tostring(note.text or ""))
      row:Show()
    elseif row then
      if row.when then row.when:SetText("") end
      if row.body then row.body:SetText("") end
      row:Hide()
    end
  end
end

function ns.RefreshNotifyBadge()
  local unread = ns.UnreadNotifications and ns.UnreadNotifications() or 0
  local frame = ns.mainFrame
  if frame and frame.notifyBadge then
    if unread > 0 then
      frame.notifyBadge:Show()
      if frame.notifyCount then
        frame.notifyCount:SetText(unread > 9 and "9+" or tostring(unread))
        frame.notifyCount:Show()
      end
    else
      frame.notifyBadge:Hide()
      if frame.notifyCount then
        frame.notifyCount:SetText("")
      end
    end
  end
  if ns.minimapButton and ns.minimapButton.noteDot then
    if unread > 0 then
      ns.minimapButton.noteDot:Show()
      if ns.minimapButton.noteCount and ns.minimapButton.noteCount.SetText then
        ns.minimapButton.noteCount:SetText(unread > 9 and "9+" or tostring(unread))
      end
    else
      ns.minimapButton.noteDot:Hide()
      if ns.minimapButton.noteCount and ns.minimapButton.noteCount.SetText then
        ns.minimapButton.noteCount:SetText("")
      end
    end
  end
  if frame and frame.bugDot then
    local bugs = 0
    if ns.SessionBugCount then
      bugs = ns.SessionBugCount()
    end
    if bugs > 0 or unread > 0 then
      frame.bugDot:Show()
    else
      frame.bugDot:Hide()
    end
  end
end

local function ShowRecentTab(frame)
  if frame.notifyPanel then
    frame.notifyPanel:Hide()
  end
  if frame.notifyClear then
    frame.notifyClear:Hide()
  end
  frame.ladderPanel:Hide()
  frame.recentPanel:Show()
  frame.ladderTitle:Hide()
  frame.recentTitle:Hide()
  if frame.recentHeader then
    frame.recentHeader:Show()
  end
  frame.ratedText:Hide()
  frame.ladderPrimary:Hide()

  local recent = ns.GetRecentDuels and ns.GetRecentDuels(20, ns.GetRecentBracket and ns.GetRecentBracket() or "all") or {}
  local visible = RECENT_MAX_ROWS
  frame.recentOffset = ClampOffset(frame.recentOffset or 0, #recent, visible)
  UpdateGutter(frame.recentGutter, frame.recentOffset, #recent, visible)

  if #recent == 0 then
    SetTextIf(frame.recentEmpty, "No recent duels yet.")
    frame.recentEmpty:Show()
  else
    frame.recentEmpty:Hide()
  end
  FillRecentRows(frame.recentRows, recent, frame.recentOffset or 0, visible)

  SetTextIf(frame.infoTitle, "LATEST")
  SetTextIf(frame.infoBody, LatestDuelLine())
  frame.infoCard:Show()
end

HideLadderWidgets = function(frame)
  if frame.ladderPanel then
    frame.ladderPanel:Hide()
  end
  if frame.recentPanel then
    frame.recentPanel:Hide()
  end
  if frame.notifyPanel then
    frame.notifyPanel:Hide()
  end
  if frame.notifyClear then
    frame.notifyClear:Hide()
  end
  frame.ladderTitle:Hide()
  frame.recentTitle:Hide()
  if frame.ladderGutter then
    frame.ladderGutter:Hide()
  end
  if frame.recentGutter then
    frame.recentGutter:Hide()
  end
  frame.emptyText:Hide()
  if frame.recentEmpty then
    frame.recentEmpty:Hide()
  end
  if frame.ladderPrimary then
    frame.ladderPrimary:Hide()
  end
  if frame.ladderPin then
    frame.ladderPin:Hide()
  end
  if frame.emptyEmblem then
    frame.emptyEmblem:Hide()
  end
  if frame.ladderBracketButton then
    frame.ladderBracketButton:Hide()
  end
  if frame.recentBracketButton then
    frame.recentBracketButton:Hide()
  end
  CloseBracketMenu(frame)
  for i = 1, LADDER_MAX_ROWS do
    ClearRow(frame.ladderRows[i], 5)
  end
  for i = 1, RECENT_MAX_ROWS do
    ClearRow(frame.recentRows[i], 6)
  end
end

local function HideRatedWidgets(frame)
  if frame.ratedPanel then
    frame.ratedPanel:Hide()
  end
end

local function RatedStatusText(duel)
  local status = duel and duel.status or "unconfirmed"
  if status == "confirmed" then
    return "ok", 0.35, 0.86, 0.45
  end
  if status == "disputed" then
    return "disputed", 0.95, 0.40, 0.28
  end
  if status == "capped" then
    return "capped", 0.90, 0.75, 0.25
  end
  return "open", 0.90, 0.80, 0.40
end

local function StatusDotColor(name)
  if ns.GetActiveMatchFor and ns.GetActiveMatchFor(name) then
    return C_ACCENT[1], C_ACCENT[2], C_ACCENT[3]
  end
  if ns.IsOnRatedList and ns.IsOnRatedList(name) then
    return 0.35, 0.86, 0.45
  end
  return 0.45, 0.45, 0.50
end

local function ShowRatedTabContents(frame)
  HideLadderWidgets(frame)
  if frame.ratedText then
    frame.ratedText:Hide()
  end
  if not frame.ratedPanel then
    return
  end
  frame.ratedPanel:Show()
  frame.infoCard:Hide()

  local openQueue = ns.RatedOpenQueue and ns.RatedOpenQueue()
  if frame.champCard then
    if openQueue then
      frame.champCard:Hide()
    else
      frame.champCard:Show()
    end
  end
  local queueWidgets = {
    frame.statusStrip, frame.primaryButton, frame.withdrawButton, frame.challengeButton,
    frame.cancelMatchButton, frame.matchPanel, frame.signupHeader, frame.ratedEmpty,
  }
  for i = 1, #queueWidgets do
    if queueWidgets[i] then
      if openQueue then
        queueWidgets[i]:Show()
      else
        queueWidgets[i]:Hide()
      end
    end
  end
  if not openQueue and frame.signupRows then
    for i = 1, SIGNUP_ROWS do
      if frame.signupRows[i] then
        frame.signupRows[i]:Hide()
      end
    end
  end

  if frame.statusStrip and openQueue then
    SetTextIf(frame.statusStrip, ns.GetRatedStatusStrip and ns.GetRatedStatusStrip() or "Rated list")
  end

  local label = "Sign up"
  if ns.GetRatedUiState then
    label = select(2, ns.GetRatedUiState()) or label
  end
  if frame.primaryButton then
    frame.primaryButton:SetText(label or "Sign up")
  end

  local me = ns.FullUnitName and ns.FullUnitName("player")
  local match = ns.GetMyMatch and ns.GetMyMatch() or nil
  if frame.matchPanel then
    if match then
      local opponent = match.a
      if opponent == me then
        opponent = match.b
      end
      local rating = ns.GetRatedRating and ns.GetRatedRating(opponent) or 1000
      local signup = ns.GetRatedSignup and ns.GetRatedSignup(opponent)
      if signup and signup.ratedRating then
        rating = signup.ratedRating
      end
      local live = match.status or "pending"
      if match.reportStatus then
        live = live .. " / " .. match.reportStatus
      end
      local band = ApplyEmblem(frame.matchPanel, rating, nil)
      SetTextIf(frame.matchTitle, "MY MATCH")
      SetTextIf(frame.matchBody, tostring(opponent) .. "   " .. tostring(band and band.name or "") .. "   rated " .. tostring(rating) .. "   " .. tostring(live))
      SetTextIf(frame.matchHint, "Find them and duel")
      frame.matchPanel.tipText = tostring(opponent) .. "  " .. tostring(band and band.name or "") .. "  rated " .. tostring(rating)
    else
      HideEmblem(frame.matchPanel)
      SetTextIf(frame.matchTitle, "MY MATCH")
      SetTextIf(frame.matchBody, "No opponent yet.")
      SetTextIf(frame.matchHint, "")
      frame.matchPanel.tipText = nil
    end
    frame.matchPanel:Show()
  end

  local selected = ns.GetRatedSelection and ns.GetRatedSelection() or nil
  if frame.challengeButton then
    local canChallenge = selected ~= nil
    if frame.challengeButton.EnableMouse then
      frame.challengeButton:EnableMouse(canChallenge)
    end
    if frame.challengeHint then
      if openQueue and not canChallenge then
        frame.challengeHint:Show()
      else
        frame.challengeHint:Hide()
      end
    end
  end
  local list = ns.GetRatedSignupList and ns.GetRatedSignupList() or {}
  if #list == 0 then
    SetTextIf(frame.ratedEmpty, "No rated sign-ups yet.")
    frame.ratedEmpty:Show()
  else
    frame.ratedEmpty:Hide()
  end
  for i = 1, SIGNUP_ROWS do
    local row = frame.signupRows[i]
    local data = list[i]
    if data then
      row.alt = (i % 2) == 0
      row.selected = selected and data.name == selected
      PaintRow(row, row.selected)
      if row.dot then
        local dr, dg, db = StatusDotColor(data.name)
        SetSolid(row.dot, dr, dg, db, 1)
      end
      local r, g, b = ClassRGB(data.classFile)
      ColorLabel(row.col1, r, g, b)
      SetTextIf(row.col1, tostring(data.name))
      SetTextIf(row.col2, "Lv " .. tostring(data.level or 60) .. "   rated " .. tostring(data.ratedRating or ns.RATED_START or 1500) .. "   " .. ns.FormatTimeAgo(data.signedAt))
      row.playerName = data.name
      row.tipText = tostring(data.name) .. "  rated " .. tostring(data.ratedRating or ns.RATED_START or 1500)
      row:Show()
    else
      ClearRow(row, 2)
    end
  end

  local ladder = ns.GetRatedLadder and ns.GetRatedLadder() or {}
  if #ladder == 0 and frame.ratedLadderEmpty then
    SetTextIf(frame.ratedLadderEmpty, "No rated results yet.")
    frame.ratedLadderEmpty:Show()
  elseif frame.ratedLadderEmpty then
    frame.ratedLadderEmpty:Hide()
  end
  FillLadderRows(frame.ratedLadderRows, ladder, 0, RATED_LADDER_ROWS)

  local recent = ns.GetRatedRecent and ns.GetRatedRecent(20) or {}
  if #recent == 0 and frame.ratedRecentEmpty then
    SetTextIf(frame.ratedRecentEmpty, "No rated results yet.")
    frame.ratedRecentEmpty:Show()
  elseif frame.ratedRecentEmpty then
    frame.ratedRecentEmpty:Hide()
  end
  for i = 1, RATED_RECENT_ROWS do
    local row = frame.ratedRecentRows[i]
    local duel = recent[i]
    if duel then
      row.alt = (i % 2) == 0
      PaintRow(row, false)
      local wr, wg, wb = ClassRGB(ns.GetClass and ns.GetClass(duel.winner))
      local lr, lg, lb = ClassRGB(ns.GetClass and ns.GetClass(duel.loser))
      ColorLabel(row.col1, wr, wg, wb)
      ColorLabel(row.col3, lr, lg, lb)
      SetTextIf(row.col1, tostring(duel.winner or ""))
      SetTextIf(row.col2, "vs")
      SetTextIf(row.col3, tostring(duel.loser or ""))
      local text, r, g, b = RatedStatusText(duel)
      SetTextIf(row.col4, text)
      ColorLabel(row.col4, r, g, b)
      row:Show()
    else
      ClearRow(row, 4)
    end
  end

  if not openQueue then
    for i = 1, #queueWidgets do
      if queueWidgets[i] then
        queueWidgets[i]:Hide()
      end
    end
    if frame.signupRows then
      for i = 1, SIGNUP_ROWS do
        if frame.signupRows[i] then
          frame.signupRows[i]:Hide()
        end
      end
    end
    PlaceRatedSections(frame, -118)
  else
    PlaceRatedSections(frame, frame.ratedLadderTop or -160)
  end
end

local function Repoint(widget, parent, x, y)
  if not widget then
    return
  end
  if widget.ClearAllPoints then
    widget:ClearAllPoints()
  end
  widget:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
end

PlaceRatedSections = function(frame, ladderTop)
  if not frame or not frame.ratedLadderTitle then
    return
  end
  Repoint(frame.ratedLadderTitle, frame.ratedPanel, 0, ladderTop)
  Repoint(frame.ratedLadderHeader, frame.ratedPanel, 0, ladderTop - 16)
  Repoint(frame.ratedLadderEmpty, frame.ratedPanel, 4, ladderTop - 36)
  for i = 1, RATED_LADDER_ROWS do
    local row = frame.ratedLadderRows and frame.ratedLadderRows[i]
    Repoint(row, frame.ratedPanel, 0, ladderTop - 34 - ((i - 1) * (ROW_H + 2)))
  end
  local recentTop = ladderTop - 34 - (RATED_LADDER_ROWS * (ROW_H + 2)) - 12
  Repoint(frame.ratedRecentTitle, frame.ratedPanel, 0, recentTop)
  Repoint(frame.ratedRecentEmpty, frame.ratedPanel, 4, recentTop - 20)
  for i = 1, RATED_RECENT_ROWS do
    local row = frame.ratedRecentRows and frame.ratedRecentRows[i]
    Repoint(row, frame.ratedPanel, 0, recentTop - 18 - ((i - 1) * (ROW_H + 2)))
  end
end

local function PlayerPublicRank()
  local me = ns.FullUnitName and ns.FullUnitName("player")
  if not me or not ns.GetPublicLadder then
    return nil
  end
  local list = ns.GetPublicLadder() or {}
  for i = 1, #list do
    if list[i] and list[i].name == me then
      return i
    end
  end
  return nil
end

local function RefreshHeader(frame)
  local header = frame.header
  if not header then
    return
  end
  if frame.zoneSubtitle then
    SetTextIf(frame.zoneSubtitle, ZoneOrSeason())
  end
  if header.pill then
    if header.pill.label then
      SetTextIf(header.pill.label, ZoneOrSeason())
    end
    header.pill:Hide()
  end
  if header.pillA then
    header.pillA:Hide()
  end
  if header.pillB then
    header.pillB:Hide()
  end
  local status
  if currentTab == "rated" then
    SetTextIf(header.title, "Rated")
    if ns.RatedOpenQueue and ns.RatedOpenQueue() then
      local list = ns.GetRatedSignupList and ns.GetRatedSignupList() or {}
      status = tostring(#list) .. " signed up today  ·  " .. NextRoundText()
    else
      status = "Championship events are run by moderators"
    end
  elseif currentTab == "recent" then
    SetTextIf(header.title, "Recent")
    local recent = ns.GetRecentDuels and ns.GetRecentDuels(20, ns.GetRecentBracket and ns.GetRecentBracket() or "all") or {}
    status = tostring(#recent) .. " recent duels  ·  " .. tostring(DuelsToday()) .. " duels today"
  elseif currentTab == "leagues" then
    SetTextIf(header.title, "Leagues")
    local all = ns.GetLeaguesList and ns.GetLeaguesList() or {}
    local active = 0
    for i = 1, #all do
      if all[i].status == "active" then active = active + 1 end
    end
    status = tostring(#all) .. " leagues  ·  " .. tostring(active) .. " active"
  elseif currentTab == "notifications" then
    SetTextIf(header.title, "Notifications")
    local notes = ns.db and ns.db.notifications or {}
    status = tostring(#notes) .. " saved  ·  newest first"
  else
    SetTextIf(header.title, "Public Ladder")
    local list = ns.GetPublicLadder and ns.GetPublicLadder(ns.GetLadderBracket and ns.GetLadderBracket() or 60) or {}
    local seasonLabel = ns.GetSeasonLabel and ns.GetSeasonLabel() or "Season 1"
    status = seasonLabel .. "  ·  " .. tostring(#list) .. " duelists  ·  " .. tostring(DuelsToday()) .. " duels today"
    local rank = PlayerPublicRank()
    if rank then
      status = status .. "  ·  your rank " .. tostring(rank)
    end
  end
  if ns.TEST_SEASON then
    SetTextIf(frame.seasonText, "Test season: ratings will reset at release")
    frame.seasonText:Hide()
    status = status .. "  ·  ratings reset at release"
  else
    SetTextIf(frame.seasonText, "")
    frame.seasonText:Hide()
  end
  local fullWidth = WINDOW_W - (PAD * 2)
  if currentTab == "ladder" and frame.pastSeasonsBtn then
    local width = fullWidth - 104 - 10
    local label = header.sub
    ns.BoundUILabel(label, width, 14)
    local function measure(text)
      -- Measure before truncating, using the whole label width.
      label:SetText(text)
      local fn = label.GetUnboundedStringWidth or label.GetStringWidth
      if type(fn) == "function" then
        local ok, measured = pcall(fn, label)
        if ok and not (ns.IsSecret and ns.IsSecret(measured)) and type(measured) == "number" and measured > 0 then
          return measured
        end
      end
      local chars = 0
      for i = 1, string.len(text) do
        local b = string.byte(text, i)
        if b < 128 or b >= 192 then
          chars = chars + 1
        end
      end
      return chars * 5.5
    end
    if measure(status) > width then
      status = string.gsub(status, "  ·  ", " · ")
    end
    if measure(status) > width then
      status = string.gsub(status, "ratings reset at release", "test ratings")
    end
    if measure(status) > width then
      status = string.gsub(status, " duels today", " today")
      status = string.gsub(status, "your rank ", "rank ")
    end
    while measure(status) > width and string.len(status) > 3 do
      local base = status
      if string.sub(base, -3) == "..." then
        base = string.sub(base, 1, -4)
      end
      local cut = string.len(base) - 1
      while cut > 0 do
        local b = string.byte(base, cut + 1)
        if not b or b < 128 or b >= 192 then
          break
        end
        cut = cut - 1
      end
      status = string.sub(base, 1, cut) .. "..."
    end
    label:SetText(status)
  else
    if header.sub.SetWidth then
      header.sub:SetWidth(fullWidth)
    end
    if header.sub.SetWordWrap then
      header.sub:SetWordWrap(false)
    end
    SetTextIf(header.sub, status)
  end
end

local function FitWindowHeight(frame, rows)
  if not frame or not frame.SetHeight then
    return
  end
  local shown = rows or 0
  if shown < 1 then
    shown = 6
  end
  if shown > LADDER_MAX_ROWS then
    shown = LADDER_MAX_ROWS
  end
  local top = HEADER_BAND + 4 + ZONE_H + 8 + TITLE_H + 4 + SUB_H + 8
  local bottom = TICKER_BOTTOM + INFO_H + 6
  local list = SECTION_H + 8 + shown * (ROW_H + ROW_GAP) + 12
  local height = top + list + bottom
  if height < WINDOW_MIN_H then
    height = WINDOW_MIN_H
  end
  if height > WINDOW_MAX_H then
    height = WINDOW_MAX_H
  end
  frame:SetHeight(height)
  frame._layoutH = height
end

function ns.RefreshUI()
  local frame = ns.mainFrame
  if not frame or refreshing then
    return
  end
  refreshing = true

  HighlightTabs(frame)
  RefreshHeader(frame)
  RefreshBracketFilters(frame)

  if currentTab ~= "ladder" then
    if frame.pastSeasonsPanel then frame.pastSeasonsPanel:Hide() end
    if frame.pastSeasonsBtn then frame.pastSeasonsBtn:Hide() end
  end
  if currentTab ~= "leagues" and frame.leaguesPanel then
    frame.leaguesPanel:Hide()
  end

  if currentTab == "rated" then
    if frame.notifyPanel then frame.notifyPanel:Hide() end
    if frame.notifyClear then frame.notifyClear:Hide() end
    ShowRatedTabContents(frame)
  elseif currentTab == "leagues" then
    HideRatedWidgets(frame)
    if frame.notifyPanel then frame.notifyPanel:Hide() end
    if frame.notifyClear then frame.notifyClear:Hide() end
    if ShowLeaguesTabContents then
      ShowLeaguesTabContents(frame)
    end
  elseif currentTab == "recent" then
    HideRatedWidgets(frame)
    ShowRecentTab(frame)
  elseif currentTab == "notifications" then
    HideRatedWidgets(frame)
    ShowNotifyTab(frame)
  else
    HideRatedWidgets(frame)
    ShowPublicLadder(frame)
  end
  if ns.newerVersion and frame.updateBanner and currentTab ~= "notifications" then
    if frame.updateBanner.ClearAllPoints then
      frame.updateBanner:ClearAllPoints()
      if currentTab == "leagues" then
        frame.updateBanner:SetPoint("TOPRIGHT", frame.header, "TOPRIGHT", 0, -10)
      else
        frame.updateBanner:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD, TICKER_BOTTOM + INFO_H + 4)
      end
    end
    frame.updateBanner:SetText("A newer DuelBook (" .. tostring(ns.newerVersion) .. ") is available.")
    frame.updateBanner:Show()
  elseif frame.updateBanner and currentTab ~= "notifications" then
    frame.updateBanner:Hide()
  end
  if frame.updateBox and currentTab ~= "notifications" then
    frame.updateBox:Hide()
  end
  ns.RefreshNotifyBadge()

  local fitRows = LADDER_MAX_ROWS
  if currentTab == "recent" then
    local recent = ns.GetRecentDuels and ns.GetRecentDuels(20, ns.GetRecentBracket and ns.GetRecentBracket() or "all") or {}
    fitRows = #recent
  elseif currentTab == "notifications" then
    fitRows = #(ns.db and ns.db.notifications or {})
  elseif currentTab ~= "rated" then
    local list = ns.GetPublicLadder and ns.GetPublicLadder(ns.GetLadderBracket and ns.GetLadderBracket() or 60) or {}
    fitRows = #list
  end
  if currentTab == "leagues" then
    FitWindowHeight(frame, LADDER_MAX_ROWS)
  elseif currentTab ~= "rated" then
    FitWindowHeight(frame, fitRows)
  end

  refreshing = false
end

function ns.ShowRatedTab()
  if not (ns.RankedEnabled and ns.RankedEnabled()) then
    ns.Print(ns.RankedComingSoonMessage and ns.RankedComingSoonMessage() or "Ranked Weekly is coming soon.")
    return
  end
  local frame = ns.InitUI()
  currentTab = "rated"
  ns.ApplyWindowSettings()
  RestoreWindowPosition(frame)
  ns.RefreshUI()
  frame:Show()
end

local function SelectTab(tabName)
  if tabName == "rated" and not (ns.RankedEnabled and ns.RankedEnabled()) then
    return
  end
  if tabName == "leagues" and not (ns.LeaguesEnabled and ns.LeaguesEnabled()) then
    return
  end
  local changed = currentTab ~= tabName
  currentTab = tabName
  if tabName == "notifications" and ns.MarkNotificationsRead then
    ns.MarkNotificationsRead()
  end
  ns.RefreshUI()
  if changed and ns.FadeInUI and ns.mainFrame then
    local panels = {
      ladder = ns.mainFrame.ladderPanel,
      recent = ns.mainFrame.recentPanel,
      notifications = ns.mainFrame.notifyPanel,
      rated = ns.mainFrame.ratedPanel,
      leagues = ns.mainFrame.leaguesPanel,
    }
    local panel = panels[tabName]
    if tabName == "ladder" and ns.mainFrame.pastSeasonsPanel and ns.mainFrame.pastSeasonsPanel.IsShown and ns.mainFrame.pastSeasonsPanel:IsShown() then
      panel = ns.mainFrame.pastSeasonsPanel
    end
    if panel and panel.IsShown and panel:IsShown() then
      ns.FadeInUI(panel)
    end
  end
end

function ns.GetCurrentTab()
  return currentTab
end

function ns.SelectMainTab(tabName)
  SelectTab(tabName or "ladder")
end

function ns.ShowLadderWindow()
  local frame = ns.InitUI()
  currentTab = "ladder"
  ns.ApplyWindowSettings()
  RestoreWindowPosition(frame)
  ns.RefreshUI()
  frame:Show()
end

function ns.ShowNotificationsTab()
  local frame = ns.InitUI()
  currentTab = "notifications"
  if ns.MarkNotificationsRead then
    ns.MarkNotificationsRead()
  end
  ns.ApplyWindowSettings()
  RestoreWindowPosition(frame)
  ns.RefreshUI()
  frame:Show()
end

function ns.ShowLeaguesTab()
  if not (ns.LeaguesEnabled and ns.LeaguesEnabled()) then
    ns.Print("Leagues is not enabled.")
    return
  end
  local frame = ns.InitUI()
  currentTab = "leagues"
  leagueSubView = "list"
  ns.ApplyWindowSettings()
  RestoreWindowPosition(frame)
  ns.RefreshUI()
  frame:Show()
end

InitMinimapButton = function()
  if ns.InitMinimapButton then
    return ns.InitMinimapButton()
  end
end

local function BindWheel(target, frame, which)
  if not target or not target.EnableMouseWheel then
    return
  end
  target:EnableMouseWheel(true)
  target:SetScript("OnMouseWheel", function(_, delta)
    local lane = which
    if lane == "auto" then
      lane = currentTab == "recent" and "recent" or "ladder"
    end
    if lane == "ladder" then
      frame.ladderOffset = (frame.ladderOffset or 0) - delta
    elseif lane == "recent" then
      frame.recentOffset = (frame.recentOffset or 0) - delta
    end
    ns.RefreshUI()
  end)
end

local function AttachEmblem(host, x)
  if not host or not host.CreateTexture then
    return
  end
  host.glow = host:CreateTexture(nil, "BACKGROUND")
  host.glow:SetWidth(16)
  host.glow:SetHeight(16)
  host.glow:SetPoint("LEFT", host, "LEFT", x - 1, 0)
  SetSolid(host.glow, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 0.28)
  host.glow:Hide()
  host.fallback = host:CreateTexture(nil, "ARTWORK")
  host.fallback:SetWidth(12)
  host.fallback:SetHeight(12)
  host.fallback:SetPoint("LEFT", host, "LEFT", x + 2, 0)
  SetSolid(host.fallback, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
  host.fallback:Hide()
  host.fallbackInner = host:CreateTexture(nil, "OVERLAY")
  host.fallbackInner:SetWidth(6)
  host.fallbackInner:SetHeight(6)
  host.fallbackInner:SetPoint("CENTER", host.fallback, "CENTER", 0, 0)
  SetSolid(host.fallbackInner, 0.08, 0.06, 0.04, 1)
  host.fallbackInner:Hide()
  host.emblem = host:CreateTexture(nil, "OVERLAY")
  host.emblem:SetWidth(14)
  host.emblem:SetHeight(14)
  host.emblem:SetPoint("LEFT", host, "LEFT", x, 0)
  host.emblem:Hide()
end

local function MakeLadderRow(parent)
  local row = MakeRow(parent, CONTENT_W, ROW_H)
  AttachEmblem(row, COL_EMBLEM_X)
  if row.CreateTexture then
    row.laurel = row:CreateTexture(nil, "ARTWORK")
    row.laurel:SetWidth(22)
    row.laurel:SetHeight(22)
    row.laurel:SetPoint("LEFT", row, "LEFT", COL_RANK_X - 2, 0)
    row.laurel:Hide()
  end
  row.col1 = MakeLabel(row, Font("cell"), 12)
  row.col1:SetPoint("LEFT", row, "LEFT", COL_RANK_X, 0)
  if row.col1.SetWidth then
    row.col1:SetWidth(COL_RANK_W)
  end
  row.col2 = MakeLabel(row, Font("cell"), 12)
  row.col2:SetPoint("LEFT", row, "LEFT", COL_NAME_X, 0)
  if row.col2.SetWidth then
    row.col2:SetWidth(COL_NAME_W)
  end
  row.col3 = MakeLabel(row, Font("cell"), 12)
  row.col3:SetPoint("LEFT", row, "LEFT", COL_W_X, 0)
  if row.col3.SetWidth then
    row.col3:SetWidth(COL_W_W)
  end
  Justify(row.col3, "CENTER")
  row.col4 = MakeLabel(row, Font("cell"), 12)
  row.col4:SetPoint("LEFT", row, "LEFT", COL_L_X, 0)
  if row.col4.SetWidth then
    row.col4:SetWidth(COL_L_W)
  end
  Justify(row.col4, "CENTER")
  row.col5 = MakeLabel(row, Font("cell"), 12)
  row.col5:SetPoint("LEFT", row, "LEFT", COL_RATING_X, 0)
  if row.col5.SetWidth then
    row.col5:SetWidth(COL_RATING_W)
  end
  Justify(row.col5, "RIGHT")
  ColorLabel(row.col3, C_TEXT[1], C_TEXT[2], C_TEXT[3])
  ColorLabel(row.col4, C_TEXT[1], C_TEXT[2], C_TEXT[3])
  ColorLabel(row.col5, C_TEXT[1], C_TEXT[2], C_TEXT[3])
  if row.col5.SetWidth then
    row.col5:SetWidth(COL_RATING_W - 8)
  end
  row.prov = MakeLabel(row, Font("muted"), 10)
  row.prov:SetPoint("LEFT", row.col5, "RIGHT", 1, 3)
  row.prov:SetText("")
  ColorLabel(row.prov, C_MUTED[1], C_MUTED[2], C_MUTED[3])
  return row
end

local function MakeRecentRow(parent)
  local row = MakeRow(parent, CONTENT_W, ROW_H)
  row.col1 = MakeLabel(row, Font("small"), 11)
  row.col1:SetPoint("LEFT", row, "LEFT", COL_STATUS_X, 0)
  if row.col1.SetWidth then
    row.col1:SetWidth(COL_STATUS_W)
  end
  Justify(row.col1, "CENTER")
  row.col2 = MakeLabel(row, Font("cell"), 12)
  row.col2:SetPoint("LEFT", row, "LEFT", COL_WIN_X, 0)
  if row.col2.SetWidth then
    row.col2:SetWidth(COL_WIN_W)
  end
  row.col3 = MakeLabel(row, Font("muted"), 11)
  row.col3:SetPoint("LEFT", row, "LEFT", COL_VS_X, 0)
  if row.col3.SetWidth then
    row.col3:SetWidth(COL_VS_W)
  end
  Justify(row.col3, "CENTER")
  row.col4 = MakeLabel(row, Font("cell"), 12)
  row.col4:SetPoint("LEFT", row, "LEFT", COL_LOSE_X, 0)
  if row.col4.SetWidth then
    row.col4:SetWidth(COL_LOSE_W)
  end
  row.col5 = MakeLabel(row, Font("muted"), 11)
  row.col5:SetPoint("LEFT", row, "LEFT", COL_TIME_X, 0)
  if row.col5.SetWidth then
    row.col5:SetWidth(COL_TIME_W)
  end
  Justify(row.col5, "RIGHT")
  row.col6 = MakeLabel(row, Font("cell"), 12)
  row.col6:SetPoint("LEFT", row, "LEFT", COL_DELTA_X, 0)
  if row.col6.SetWidth then
    row.col6:SetWidth(COL_DELTA_W)
  end
  Justify(row.col6, "RIGHT")
  if row.CreateTexture then
    row.witnessTick = row:CreateTexture(nil, "OVERLAY")
    row.witnessTick:SetWidth(6)
    row.witnessTick:SetHeight(6)
    row.witnessTick:SetPoint("LEFT", row, "LEFT", 0, 0)
    SetSolid(row.witnessTick, 0.45, 0.82, 0.48, 1)
    row.witnessTick:Hide()
  end
  return row
end

CloseBracketMenu = function(frame)
  if frame and frame.bracketMenu then
    frame.bracketMenu:Hide()
  end
end

local function BracketChoices(which)
  if which == "recent" then
    return { "all", 10, 20, 30, 40, 50, 60 }
  end
  return { 10, 20, 30, 40, 50, 60 }
end

local function CurrentBracketChoice(which)
  if which == "recent" then
    return ns.GetRecentBracket and ns.GetRecentBracket() or "all"
  end
  return ns.GetLadderBracket and ns.GetLadderBracket() or 60
end

local function ApplyBracketChoice(which, value)
  if not ns.db then
    ns.InitDB()
  end
  if which == "recent" then
    ns.db.settings.recentBracket = value
  else
    ns.db.settings.ladderBracket = value
  end
  CloseBracketMenu(ns.mainFrame)
  if ns.RefreshUI then
    ns.RefreshUI()
  end
end

local function OpenBracketMenu(frame, which)
  if not frame or not frame.bracketMenu then
    return
  end
  local menu = frame.bracketMenu
  local choices = BracketChoices(which)
  local anchor = which == "recent" and frame.recentBracketButton or frame.ladderBracketButton
  menu.which = which
  if anchor and menu.ClearAllPoints then
    menu:ClearAllPoints()
    menu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
  end
  menu:SetHeight(8 + (#choices * 24))
  for i = 1, #menu.buttons do
    local button = menu.buttons[i]
    local value = choices[i]
    if value ~= nil then
      button.choice = value
      button:SetText(ns.BracketMenuLabel and ns.BracketMenuLabel(value) or tostring(value))
      button:Show()
      local selected = CurrentBracketChoice(which) == value
      if button.label then
        if selected then
          ColorLabel(button.label, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3])
        else
          ColorLabel(button.label, C_TEXT[1], C_TEXT[2], C_TEXT[3])
        end
      end
    else
      button:Hide()
    end
  end
  menu:Show()
end

local function ToggleBracketMenu(frame, which)
  if frame and frame.bracketMenu and frame.bracketMenu:IsShown() and frame.bracketMenu.which == which then
    CloseBracketMenu(frame)
    return
  end
  OpenBracketMenu(frame, which)
end

local function MakeBracketControl(parent)
  local button = CreateFrame("Button", nil, parent)
  button:SetWidth(132)
  button:SetHeight(20)
  if button.CreateTexture then
    button.plate = button:CreateTexture(nil, "BACKGROUND")
    button.plate:SetAllPoints(button)
    SetSolid(button.plate, C_CARD[1], C_CARD[2], C_CARD[3], 1)
    button.edgeTop = button:CreateTexture(nil, "BORDER")
    button.edgeTop:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    button.edgeTop:SetPoint("TOPRIGHT", button, "TOPRIGHT", 0, 0)
    button.edgeTop:SetHeight(1)
    SetSolid(button.edgeTop, 0.910, 0.765, 0.416, 0.85)
    button.edgeBot = button:CreateTexture(nil, "BORDER")
    button.edgeBot:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
    button.edgeBot:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 0)
    button.edgeBot:SetHeight(1)
    SetSolid(button.edgeBot, 0.910, 0.765, 0.416, 0.85)
    button.edgeLeft = button:CreateTexture(nil, "BORDER")
    button.edgeLeft:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    button.edgeLeft:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
    button.edgeLeft:SetWidth(1)
    SetSolid(button.edgeLeft, 0.910, 0.765, 0.416, 0.85)
    button.edgeRight = button:CreateTexture(nil, "BORDER")
    button.edgeRight:SetPoint("TOPRIGHT", button, "TOPRIGHT", 0, 0)
    button.edgeRight:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 0)
    button.edgeRight:SetWidth(1)
    SetSolid(button.edgeRight, 0.910, 0.765, 0.416, 0.85)
  end
  button.label = MakeLabel(button, Font("small"), 12)
  button.label:SetPoint("RIGHT", button, "RIGHT", -14, 0)
  if button.CreateTexture then
    button.chevron = button:CreateTexture(nil, "OVERLAY")
    button.chevron:SetWidth(12)
    button.chevron:SetHeight(12)
    button.chevron:SetPoint("RIGHT", button, "RIGHT", 0, 0)
    if not LoadDecorTexture(button.chevron, MediaPath("Chevron")) then
      SetSolid(button.chevron, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
    end
  end
  Justify(button.label, "RIGHT")
  ColorLabel(button.label, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3])
  if button.CreateTexture then
    button.underline = button:CreateTexture(nil, "ARTWORK")
    button.underline:SetPoint("BOTTOMLEFT", button.label, "BOTTOMLEFT", 0, -1)
    button.underline:SetPoint("BOTTOMRIGHT", button.label, "BOTTOMRIGHT", 0, -1)
    button.underline:SetHeight(1)
    SetSolid(button.underline, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
    button.underline:Hide()
  end
  function button:SetText(value)
    self.label:SetText(tostring(value or ""))
  end
  function button:GetText()
    local text = self.label:GetText() or ""
    return string.gsub(text or "", " v$", "")
  end
  button:SetScript("OnEnter", function(self)
    if self.plate then
      SetSolid(self.plate, C_CARD_HOVER[1], C_CARD_HOVER[2], C_CARD_HOVER[3], 1)
    end
    if self.underline then
      self.underline:Show()
    end
  end)
  button:SetScript("OnLeave", function(self)
    if self.plate then
      SetSolid(self.plate, C_CARD[1], C_CARD[2], C_CARD[3], 1)
    end
    if self.underline then
      self.underline:Hide()
    end
  end)
  button:SetScript("OnMouseDown", function(self)
    if self.plate then
      SetSolid(self.plate, C_CARD[1] * 0.72, C_CARD[2] * 0.72, C_CARD[3] * 0.72, 1)
    end
  end)
  button:SetScript("OnMouseUp", function(self)
    if self.plate then
      SetSolid(self.plate, C_CARD_HOVER[1], C_CARD_HOVER[2], C_CARD_HOVER[3], 1)
    end
  end)
  return button
end

BuildBracketFilters = function(frame)
  if frame.ladderBracketButton then
    return
  end
  frame.ladderBracketButton = MakeBracketControl(frame)
  frame.ladderBracketButton:SetPoint("RIGHT", frame.header, "RIGHT", 0, 0)
  frame.ladderBracketButton:SetPoint("TOP", frame.header.title, "TOP", 0, 1)
  frame.ladderBracketButton:SetScript("OnClick", function()
    ToggleBracketMenu(frame, "ladder")
  end)
  frame.ladderBracketButton:Hide()

  frame.recentBracketButton = MakeBracketControl(frame)
  frame.recentBracketButton:SetPoint("RIGHT", frame.header, "RIGHT", 0, 0)
  frame.recentBracketButton:SetPoint("TOP", frame.header.title, "TOP", 0, 1)
  frame.recentBracketButton:SetScript("OnClick", function()
    ToggleBracketMenu(frame, "recent")
  end)
  frame.recentBracketButton:Hide()

  function ns.SelfTestBracketMenu(which, bracket)
    local host = ns.mainFrame or frame
    if bracket == nil then
      CloseBracketMenu(host)
      return
    end
    OpenBracketMenu(host, which or "ladder")
    if which == "recent" then
      ns.db.settings.recentBracket = bracket
    else
      ns.db.settings.ladderBracket = bracket
    end
    CloseBracketMenu(host)
    if ns.RefreshUI then
      ns.RefreshUI()
    end
  end

  local menu = CreateFrame("Frame", "DuelBookBracketMenu", frame)
  menu:SetWidth(140)
  menu:SetHeight(152)
  menu:SetFrameStrata("DIALOG")
  if menu.SetFrameLevel and frame.GetFrameLevel then
    menu:SetFrameLevel((frame:GetFrameLevel() or 1) + 20)
  end
  if menu.CreateTexture then
    menu._chamfer = BUTTON_CUT
    ApplyChamfer(menu, BUTTON_CUT, { C_CARD[1], C_CARD[2], C_CARD[3], 0.98 }, C_LINE, "Button-Fill", "Button-Edge")
  end
  menu.buttons = {}
  for i = 1, 7 do
    local button = MakeButton(menu, "", 128, 20, false)
    button:SetPoint("TOP", menu, "TOP", 0, -4 - ((i - 1) * 24))
    button:SetScript("OnClick", function(self)
      ApplyBracketChoice(menu.which or "ladder", self.choice)
    end)
    button:Hide()
    menu.buttons[i] = button
  end
  menu:Hide()
  frame.bracketMenu = menu
end

RefreshBracketFilters = function(frame)
  if not frame then
    return
  end
  if frame.ladderBracketButton then
    if currentTab == "ladder" then
      frame.ladderBracketButton:SetText(ns.BracketMenuLabel(ns.GetLadderBracket()))
      frame.ladderBracketButton:Show()
    else
      frame.ladderBracketButton:Hide()
    end
  end
  if frame.recentBracketButton then
    if currentTab == "recent" then
      frame.recentBracketButton:SetText(ns.BracketMenuLabel(ns.GetRecentBracket()))
      frame.recentBracketButton:Show()
    else
      frame.recentBracketButton:Hide()
    end
  end
  if frame.bracketMenu and frame.bracketMenu:IsShown() then
    local which = frame.bracketMenu.which
    if (which == "ladder" and currentTab ~= "ladder") or (which == "recent" and currentTab ~= "recent") then
      CloseBracketMenu(frame)
    end
  end
end

function ns.InitUI()
  if uiReady and ns.mainFrame then
    InitMinimapButton()
    ns.ApplyWindowSettings()
    return ns.mainFrame
  end

  local frame = CreateSafeFrame("Frame", FRAME_NAME, UIParent, nil)
  frame:SetWidth(L.WINDOW_W)
  frame:SetHeight(L.WINDOW_H)
  frame._layoutW = L.WINDOW_W
  frame._layoutH = L.WINDOW_H
  RestoreWindowPosition(frame)
  frame:SetFrameStrata("DIALOG")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self)
    if ns.db and ns.db.settings and ns.db.settings.windowLocked then
      return
    end
    self:StartMoving()
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SaveWindowPosition(self)
  end)
  frame:SetScript("OnHide", function()
    if ns.HideOptions then
      ns.HideOptions()
    end
  end)
  frame:SetScript("OnShow", function()
    if ns.FadeInUI then
      ns.FadeInUI(frame)
    end
  end)
  frame:SetScript("OnMouseDown", function()
    if ns.RunQueuedWhoFromClick then
      ns.RunQueuedWhoFromClick()
    end
  end)
  frame:Hide()
  PaintFrame(frame)
  ApplySavedScale(frame)

  if type(UISpecialFrames) ~= "table" then
    UISpecialFrames = {}
  end
  local alreadyListed = false
  for i = 1, #UISpecialFrames do
    if UISpecialFrames[i] == FRAME_NAME then
      alreadyListed = true
    end
  end
  if not alreadyListed then
    table.insert(UISpecialFrames, FRAME_NAME)
  end

  frame.header = MakeHeader(frame)
  frame.title = frame.header.title
  frame.banner = frame.header

  frame.brandTitle = MakeLabel(frame, Font("title"), 30)
  frame.brandTitle:SetPoint("CENTER", frame, "TOP", 0, -76)
  frame.brandTitle:SetText("DuelBook")
  if frame.brandTitle.SetFont then
    local ok = pcall(frame.brandTitle.SetFont, frame.brandTitle, "Fonts\\MORPHEUS.TTF", 30, "")
    if not ok then
      pcall(frame.brandTitle.SetFont, frame.brandTitle, "Fonts\\FRIZQT__.TTF", 28, "")
    end
  end
  if frame.brandTitle.SetShadowOffset then
    pcall(frame.brandTitle.SetShadowOffset, frame.brandTitle, 1, -1)
  end
  if frame.brandTitle.SetShadowColor then
    pcall(frame.brandTitle.SetShadowColor, frame.brandTitle, 0, 0, 0, 0.85)
  end
  ColorLabel(frame.brandTitle, 0.910, 0.765, 0.416)
  if frame.brandTitle.SetWidth then
    frame.brandTitle:SetWidth(240)
  end
  Justify(frame.brandTitle, "CENTER")

  frame.zoneSubtitle = MakeLabel(frame, Font("muted"), 11)
  frame.zoneSubtitle:SetPoint("TOP", frame.brandTitle, "BOTTOM", 0, -2)
  if frame.zoneSubtitle.SetWidth then
    frame.zoneSubtitle:SetWidth(220)
  end
  Justify(frame.zoneSubtitle, "CENTER")
  frame.zoneSubtitle:SetText("")
  ColorLabel(frame.zoneSubtitle, 0.62, 0.56, 0.46)

  -- seasonText stays on the frame so older checks can still read the test-season line.
  frame.seasonText = MakeLabel(frame, Font("muted"), 11)
  frame.seasonText:SetPoint("TOPLEFT", frame.header.sub, "BOTTOMLEFT", 0, -2)
  frame.seasonText:SetText("Test season: ratings will reset at release")
  frame.seasonText:Hide()

  frame.settingsButton = MakeIconButton(frame, {
    "Interface\\Buttons\\UI-OptionsButton",
    "Interface\\Icons\\INV_Misc_Gear_01",
    "Interface\\GossipFrame\\BinderGossipIcon",
  }, "Options")
  -- Buttons sit inside the header band, clear of the right pauldron.
  frame.settingsButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -72, -108)
  if frame.settingsButton.icon and frame.settingsButton.icon.SetVertexColor then
    pcall(frame.settingsButton.icon.SetVertexColor, frame.settingsButton.icon, 0.910, 0.765, 0.416, 1)
  end
  frame.settingsButton:SetScript("OnClick", function()
    if ns.ToggleOptions then
      ns.ToggleOptions()
    elseif ns.ShowOptions then
      ns.ShowOptions()
    end
  end)
  if frame.settingsButton.CreateTexture then
    frame.bugDot = frame.settingsButton:CreateTexture(nil, "OVERLAY")
    frame.bugDot:SetWidth(8)
    frame.bugDot:SetHeight(8)
    frame.bugDot:SetPoint("TOPRIGHT", frame.settingsButton, "TOPRIGHT", 2, 2)
    SetSolid(frame.bugDot, 0.86, 0.16, 0.14, 1)
    frame.bugDot:Hide()
  end

  frame.closeButton = MakeIconButton(frame, {}, "Close")
  if frame.closeButton.icon then
    frame.closeButton.icon:Hide()
  end
  frame.closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -46, -108)
  frame.closeButton:SetScript("OnClick", function()
    if ns.FadeUI then
      ns.FadeUI(frame, 0, 0.15, true)
    else
      frame:Hide()
    end
  end)
  if frame.closeButton.label then
    frame.closeButton.label:SetText("X")
  else
    frame.closeButton.xLabel = MakeLabel(frame.closeButton, Font("title"), 16)
    frame.closeButton.xLabel:SetPoint("CENTER", frame.closeButton, "CENTER", 0, 1)
    frame.closeButton.xLabel:SetText("X")
    if frame.closeButton.xLabel.SetFont then
      pcall(frame.closeButton.xLabel.SetFont, frame.closeButton.xLabel, "Fonts\\FRIZQT__.TTF", 16, "")
    end
    ColorLabel(frame.closeButton.xLabel, 0.910, 0.765, 0.416)
  end
  frame.closeButton:SetScript("OnLeave", function(self)
    HideTip()
    if self.xLabel then
      ColorLabel(self.xLabel, 0.910, 0.765, 0.416)
    end
  end)
  frame.closeButton:SetScript("OnEnter", function(self)
    if self.xLabel then
      ColorLabel(self.xLabel, 1, 0.92, 0.62)
    end
    ShowTip(self, self.tipText)
  end)

  local contentTop = -(L.HEADER_BAND + 4 + L.ZONE_H + 8 + L.TITLE_H + 4 + L.SUB_H + 8)
  local bottomStack = L.TICKER_BOTTOM + L.INFO_H + 6

  frame.ladderPanel = CreateFrame("Frame", nil, frame)
  frame.ladderPanel:SetPoint("TOPLEFT", frame, "TOPLEFT", L.CONTENT_X, contentTop)
  frame.ladderPanel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(L.PAD + L.GUTTER_W + 4), bottomStack)

  frame.ladderTitle = MakeLabel(frame, Font("header"), 12)
  frame.ladderTitle:SetPoint("TOPLEFT", frame.ladderPanel, "TOPLEFT", 0, 0)
  frame.ladderTitle:SetText("Public Ladder")
  frame.ladderTitle:Hide()

  frame.ladderHeader = MakeColumnHeaders(frame.ladderPanel, {
    { text = "#", x = L.COL_RANK_X, w = COL_RANK_W, align = "LEFT" },
    { text = "Name", x = L.COL_NAME_X, w = COL_NAME_W, align = "LEFT" },
    { text = "W", x = L.COL_W_X, w = COL_W_W, align = "CENTER" },
    { text = "L", x = L.COL_L_X, w = COL_L_W, align = "CENTER" },
    { text = "Rating", x = L.COL_RATING_X, w = COL_RATING_W, align = "RIGHT" },
  })
  frame.ladderHeader:SetPoint("TOPLEFT", frame.ladderPanel, "TOPLEFT", 0, 0)
  if frame.ladderHeader.CreateTexture then
    local marks = { L.COL_W_X - 4, L.COL_L_X - 4, L.COL_RATING_X - 4 }
    frame.ladderHeader.dividers = {}
    for i = 1, #marks do
      local line = frame.ladderHeader:CreateTexture(nil, "ARTWORK")
      line:SetWidth(1)
      line:SetPoint("TOPLEFT", frame.ladderHeader, "TOPLEFT", marks[i], 0)
      line:SetPoint("BOTTOMLEFT", frame.ladderHeader, "BOTTOMLEFT", marks[i], 0)
      SetSolid(line, C_LINE[1], C_LINE[2], C_LINE[3], 0.7)
      frame.ladderHeader.dividers[i] = line
    end
  end

  frame.ladderRows = {}
  for i = 1, L.LADDER_MAX_ROWS do
    local row = MakeLadderRow(frame.ladderPanel)
    row:SetPoint("TOPLEFT", frame.ladderPanel, "TOPLEFT", 0, -(L.SECTION_H + 4) - ((i - 1) * (L.ROW_H + L.ROW_GAP)))
    frame.ladderRows[i] = row
  end
  frame.ladderPin = MakeLadderRow(frame.ladderPanel)
  frame.ladderPin:SetPoint("BOTTOMLEFT", frame.ladderPanel, "BOTTOMLEFT", 0, 0)
  frame.ladderPin:Hide()

  frame.ladderGutter = MakeScrollGutter(frame, "DuelBookLadderGutter")
  frame.ladderGutter:SetPoint("TOPLEFT", frame, "TOPLEFT", L.CONTENT_X + L.CONTENT_W + 4, contentTop - L.SECTION_H - 4)
  frame.ladderGutter:SetHeight(L.LADDER_MAX_ROWS * (L.ROW_H + L.ROW_GAP))
  frame.ladderGutter._layoutH = L.LADDER_MAX_ROWS * (L.ROW_H + L.ROW_GAP)
  frame.scroll = frame.ladderGutter
  BindWheel(frame.ladderPanel, frame, "ladder")
  BindWheel(frame, frame, "auto")

  if frame.ladderPanel.CreateTexture then
    frame.emptyEmblem = frame.ladderPanel:CreateTexture(nil, "ARTWORK")
    frame.emptyEmblem:SetWidth(28)
    frame.emptyEmblem:SetHeight(28)
    frame.emptyEmblem:SetPoint("CENTER", frame.ladderPanel, "CENTER", 0, 16)
    frame.emptyEmblem:Hide()
  end
  frame.emptyText = MakeLabel(frame.ladderPanel, Font("muted"), 12)
  frame.emptyText:SetPoint("TOP", frame.ladderPanel, "CENTER", 0, -8)
  if frame.emptyText.SetWidth then
    frame.emptyText:SetWidth(L.CONTENT_W - 24)
  end
  Justify(frame.emptyText, "CENTER")
  frame.emptyText:Hide()

  frame.recentPanel = CreateFrame("Frame", nil, frame)
  frame.recentPanel:SetPoint("TOPLEFT", frame, "TOPLEFT", L.CONTENT_X, contentTop)
  frame.recentPanel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(L.PAD + L.GUTTER_W + 4), bottomStack)
  frame.recentPanel:Hide()

  frame.recentTitle = MakeLabel(frame, Font("header"), 12)
  frame.recentTitle:SetPoint("TOPLEFT", frame.recentPanel, "TOPLEFT", 0, 0)
  frame.recentTitle:SetText("Recent Duels")
  frame.recentTitle:Hide()

  frame.recentHeader = MakeColumnHeaders(frame.recentPanel, {
    { text = "", x = L.COL_STATUS_X, w = COL_STATUS_W, align = "LEFT" },
    { text = "Winner", x = L.COL_WIN_X, w = COL_WIN_W, align = "LEFT" },
    { text = "", x = L.COL_VS_X, w = COL_VS_W, align = "CENTER" },
    { text = "Loser", x = L.COL_LOSE_X, w = COL_LOSE_W, align = "LEFT" },
    { text = "When", x = L.COL_TIME_X, w = COL_TIME_W, align = "RIGHT" },
    { text = "+/-", x = L.COL_DELTA_X, w = COL_DELTA_W, align = "RIGHT" },
  })
  frame.recentHeader:SetPoint("TOPLEFT", frame.recentPanel, "TOPLEFT", 0, 0)

  frame.recentRows = {}
  for i = 1, L.RECENT_MAX_ROWS do
    local row = MakeRecentRow(frame.recentPanel)
    row:SetPoint("TOPLEFT", frame.recentPanel, "TOPLEFT", 0, -(L.SECTION_H + 4) - ((i - 1) * (L.ROW_H + L.ROW_GAP)))
    frame.recentRows[i] = row
  end

  frame.recentGutter = MakeScrollGutter(frame, "DuelBookRecentGutter")
  frame.recentGutter:SetPoint("TOPLEFT", frame, "TOPLEFT", L.CONTENT_X + L.CONTENT_W + 4, contentTop - L.SECTION_H - 4)
  frame.recentGutter:SetHeight(L.RECENT_MAX_ROWS * (L.ROW_H + L.ROW_GAP))
  frame.recentGutter._layoutH = L.RECENT_MAX_ROWS * (L.ROW_H + L.ROW_GAP)
  frame.recentScroll = frame.recentGutter
  BindWheel(frame.recentPanel, frame, "recent")

  frame.recentEmpty = MakeLabel(frame.recentPanel, Font("muted"), 12)
  frame.recentEmpty:SetPoint("TOPLEFT", frame.recentPanel, "TOPLEFT", 4, -(L.SECTION_H + 8))
  frame.recentEmpty:Hide()

  frame.notifyPanel = CreateFrame("Frame", nil, frame)
  frame.notifyPanel:SetPoint("TOPLEFT", frame, "TOPLEFT", L.CONTENT_X, contentTop)
  frame.notifyPanel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(L.PAD + L.GUTTER_W + 4), L.TICKER_BOTTOM + 24)
  frame.notifyPanel:Hide()

  if BuildPastSeasonsPanel then
    BuildPastSeasonsPanel(frame, contentTop)
  end
  if BuildLeaguesPanel then
    BuildLeaguesPanel(frame, contentTop)
  end
  frame.notifyEmpty = MakeLabel(frame.notifyPanel, Font("muted"), 12)
  frame.notifyEmpty:SetPoint("TOPLEFT", frame.notifyPanel, "TOPLEFT", 4, -8)
  frame.notifyEmpty:SetText("No notifications yet.")
  frame.notifyEmpty:Hide()
  frame.notifyRows = {}
  for i = 1, L.NOTIFY_ROWS do
    local row = MakeRow(frame.notifyPanel, L.CONTENT_W, 28)
    row:SetPoint("TOPLEFT", frame.notifyPanel, "TOPLEFT", 0, -((i - 1) * 30))
    if row.CreateTexture then
      row.mark = row:CreateTexture(nil, "ARTWORK")
      row.mark:SetWidth(6)
      row.mark:SetHeight(6)
      row.mark:SetPoint("LEFT", row, "LEFT", 4, 0)
      SetSolid(row.mark, L.C_ACCENT[1], L.C_ACCENT[2], L.C_ACCENT[3], 1)
    end
    row.when = MakeLabel(row, Font("muted"), 11)
    row.when:SetPoint("LEFT", row, "LEFT", 16, 0)
    if row.when.SetWidth then
      row.when:SetWidth(108)
    end
    ColorLabel(row.when, L.C_MUTED[1], L.C_MUTED[2], L.C_MUTED[3])
    row.body = MakeLabel(row, Font("cell"), 12)
    row.body:SetPoint("LEFT", row, "LEFT", 126, 0)
    if row.body.SetWidth then
      row.body:SetWidth(L.CONTENT_W - 132)
    end
    ColorLabel(row.body, L.C_TEXT[1], L.C_TEXT[2], L.C_TEXT[3])
    frame.notifyRows[i] = row
  end
  frame.notifyClear = MakeButton(frame, "Clear", 72, 22, false)
  frame.notifyClear:SetPoint("TOPRIGHT", frame.header, "TOPRIGHT", 0, -6)
  frame.notifyClear:SetScript("OnClick", function()
    if ns.ClearNotifications then
      ns.ClearNotifications()
    end
  end)
  frame.notifyClear:Hide()

  frame.updateBanner = MakeLabel(frame, Font("muted"), 11)
  frame.updateBanner:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", L.PAD, L.TICKER_BOTTOM + L.INFO_H + 4)
  frame.updateBanner:SetText("")
  ColorLabel(frame.updateBanner, L.C_ACCENT[1], L.C_ACCENT[2], L.C_ACCENT[3])
  frame.updateBanner:Hide()

  frame.updateBox = CreateFrame("EditBox", nil, frame)
  frame.updateBox:SetWidth(L.WINDOW_W - (L.PAD * 2))
  frame.updateBox:SetHeight(20)
  frame.updateBox:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", L.PAD, L.TICKER_BOTTOM + L.INFO_H + 18)
  if frame.updateBox.SetAutoFocus then
    frame.updateBox:SetAutoFocus(false)
  end
  if frame.updateBox.SetFont then
    frame.updateBox:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
  end
  if frame.updateBox.SetText then
    frame.updateBox:SetText("https://github.com/McwigglesGIT/Duelbook")
  end
  frame.updateBox:SetScript("OnEscapePressed", function(self)
    if self.ClearFocus then
      self:ClearFocus()
    end
  end)
  frame.updateBox:Hide()

  frame.infoCard = MakePanel(frame, L.C_CARD[1], L.C_CARD[2], L.C_CARD[3], 1)
  frame.infoCard:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", L.PAD, L.TICKER_BOTTOM)
  frame.infoCard:SetWidth(L.WINDOW_W - (L.PAD * 2))
  frame.infoCard:SetHeight(L.INFO_H)
  frame.infoCard._layoutW = L.WINDOW_W - (L.PAD * 2)
  frame.infoCard._layoutH = L.INFO_H
  if frame.infoCard.bg then
    SetSolid(frame.infoCard.bg, 0, 0, 0, 0)
  end
  frame.infoTitle = MakeLabel(frame.infoCard, Font("small"), 10)
  frame.infoTitle:SetPoint("LEFT", frame.infoCard, "LEFT", 0, 0)
  frame.infoTitle:SetText("")
  frame.infoTitle:Hide()
  if frame.infoCard.CreateTexture then
    frame.latestIcon = frame.infoCard:CreateTexture(nil, "ARTWORK")
    frame.latestIcon:SetWidth(12)
    frame.latestIcon:SetHeight(12)
    frame.latestIcon:SetPoint("LEFT", frame.infoCard, "LEFT", 0, 0)
    if not PaintFirst(frame.latestIcon, {
      "Interface\\Icons\\Ability_DualWield",
      "Interface\\Icons\\INV_Sword_04",
    }, L.C_MUTED[1], L.C_MUTED[2], L.C_MUTED[3], 0.8) then
      SetSolid(frame.latestIcon, L.C_MUTED[1], L.C_MUTED[2], L.C_MUTED[3], 0.7)
    end
  end
  frame.infoBody = MakeLabel(frame.infoCard, Font("muted"), 10)
  frame.infoBody:SetPoint("LEFT", frame.infoCard, "LEFT", 18, 0)
  if frame.infoBody.SetWidth then
    frame.infoBody:SetWidth(L.WINDOW_W - (L.PAD * 2) - 22)
  end
  frame.infoBody:SetText("No duel recorded yet.")
  ColorLabel(frame.infoBody, L.C_MUTED[1], L.C_MUTED[2], L.C_MUTED[3])

  frame.ladderPrimary = MakeButton(frame, "Open Ranked", L.WINDOW_W - (L.PAD * 2), L.PRIMARY_H, true)
  frame.ladderPrimary:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", L.PAD, L.TICKER_BOTTOM + L.INFO_H + 4)
  frame.ladderPrimary:SetScript("OnClick", function()
    SelectTab("rated")
  end)
  frame.ladderPrimary:Hide()

  frame.ratedText = MakeLabel(frame, Font("header"), 13)
  frame.ratedText:SetPoint("CENTER", frame, "CENTER", 0, 10)
  frame.ratedText:SetText("")
  frame.ratedText:Hide()

  frame.ratedPanel = MakePanel(frame, L.C_PANEL[1], L.C_PANEL[2], L.C_PANEL[3], 0)
  frame.ratedPanel:SetPoint("TOPLEFT", frame, "TOPLEFT", L.PAD, contentTop)
  frame.ratedPanel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -L.PAD, L.TICKER_BOTTOM)
  frame.ratedPanel:Hide()

  frame.champCard = MakePanel(frame.ratedPanel, L.C_CARD[1], L.C_CARD[2], L.C_CARD[3], 1)
  frame.champCard:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 0, 0)
  frame.champCard:SetWidth(L.WINDOW_W - (L.PAD * 2))
  frame.champCard:SetHeight(106)
  frame.champCard._layoutW = L.WINDOW_W - (L.PAD * 2)
  frame.champCard._layoutH = 106
  if frame.champCard.CreateTexture then
    frame.champRule = frame.champCard:CreateTexture(nil, "ARTWORK")
    frame.champRule:SetPoint("BOTTOMLEFT", frame.champCard, "BOTTOMLEFT", 0, 0)
    frame.champRule:SetPoint("BOTTOMRIGHT", frame.champCard, "BOTTOMRIGHT", 0, 0)
    frame.champRule:SetHeight(1)
    SetSolid(frame.champRule, L.C_LINE and L.C_LINE[1] or 0.38, 0.30, 0.16, 1)
  end
  frame.champTitle = MakeLabel(frame.champCard, Font("header"), 13)
  frame.champTitle:SetPoint("TOPLEFT", frame.champCard, "TOPLEFT", 12, -12)
  frame.champTitle:SetText("Ranked Weekly")
  ColorLabel(frame.champTitle, L.C_ACCENT[1], L.C_ACCENT[2], L.C_ACCENT[3])
  frame.champBody = MakeLabel(frame.champCard, Font("cell"), 12)
  frame.champBody:SetPoint("TOPLEFT", frame.champCard, "TOPLEFT", 12, -34)
  if frame.champBody.SetWidth then
    frame.champBody:SetWidth(L.WINDOW_W - (L.PAD * 2) - 24)
  end
  if frame.champBody.SetWordWrap then
    frame.champBody:SetWordWrap(true)
  end
  frame.champBody:SetText("Ranked Weekly — Season 1 coming soon. Moderated weekly battles for the top spot.")
  ColorLabel(frame.champBody, L.C_TEXT[1], L.C_TEXT[2], L.C_TEXT[3])
  frame.champNote = MakeLabel(frame.champCard, Font("muted"), 11)
  frame.champNote:SetPoint("TOPLEFT", frame.champCard, "TOPLEFT", 12, -70)
  if frame.champNote.SetWidth then
    frame.champNote:SetWidth(L.WINDOW_W - (L.PAD * 2) - 24)
  end
  frame.champNote:SetText("Level 60 only. The rated ladder is below.")
  ColorLabel(frame.champNote, L.C_MUTED[1], L.C_MUTED[2], L.C_MUTED[3])
  frame.champCard:Hide()

  frame.statusStrip = MakeLabel(frame.ratedPanel, Font("muted"), 11)
  frame.statusStrip:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 0, 0)
  if frame.statusStrip.SetWidth then
    frame.statusStrip:SetWidth(L.CONTENT_W + L.GUTTER_W)
  end
  frame.statusStrip:SetText("Not signed up")
  ColorLabel(frame.statusStrip, L.C_MUTED[1], L.C_MUTED[2], L.C_MUTED[3])
  frame.ratedStatus = frame.statusStrip

  frame.primaryButton = MakeButton(frame.ratedPanel, "Sign up", L.WINDOW_W - (L.PAD * 2), L.PRIMARY_H, true)
  frame.primaryButton:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 0, -18)
  frame.primaryButton:SetScript("OnClick", function()
    if ns.RatedPrimaryAction then
      ns.SafeHandler("rated primary", ns.RatedPrimaryAction)
    elseif ns.RatedSignup then
      ns.SafeHandler("signup click", ns.RatedSignup)
    end
  end)
  frame.signupButton = frame.primaryButton

  frame.withdrawButton = MakeButton(frame.ratedPanel, "Withdraw", 88, 22)
  frame.withdrawButton:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 0, -60)
  frame.withdrawButton:SetScript("OnClick", function()
    if ns.RatedWithdraw then
      ns.SafeHandler("withdraw click", ns.RatedWithdraw)
    end
  end)

  frame.challengeButton = MakeButton(frame.ratedPanel, "Challenge", 88, 22)
  frame.challengeButton:SetPoint("LEFT", frame.withdrawButton, "RIGHT", 8, 0)
  frame.challengeButton:SetScript("OnClick", function()
    if ns.RatedChallengeSelected then
      ns.SafeHandler("challenge click", ns.RatedChallengeSelected)
    end
  end)
  frame.challengeHint = MakeLabel(frame.ratedPanel, Font("muted"), 11)
  frame.challengeHint:SetPoint("TOPLEFT", frame.challengeButton, "BOTTOMLEFT", 0, -4)
  frame.challengeHint:SetText("Select a name first.")
  ColorLabel(frame.challengeHint, L.C_MUTED[1], L.C_MUTED[2], L.C_MUTED[3])
  frame.challengeHint:Hide()

  frame.cancelMatchButton = MakeButton(frame.ratedPanel, "No duel happened", 130, 22)
  frame.cancelMatchButton:SetPoint("LEFT", frame.challengeButton, "RIGHT", 8, 0)
  frame.cancelMatchButton:SetScript("OnClick", function()
    if ns.CancelMyMatch then
      ns.SafeHandler("match cancel", ns.CancelMyMatch)
    end
  end)

  frame.matchPanel = MakePanel(frame.ratedPanel, L.C_CARD[1], L.C_CARD[2], L.C_CARD[3], 1)
  frame.matchPanel:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 0, -90)
  frame.matchPanel:SetWidth(L.WINDOW_W - (L.PAD * 2))
  frame.matchPanel:SetHeight(44)
  frame.matchPanel._layoutW = L.WINDOW_W - (L.PAD * 2)
  frame.matchPanel._layoutH = 44
  frame.matchTitle = MakeLabel(frame.matchPanel, Font("small"), 11)
  frame.matchTitle:SetPoint("TOPLEFT", frame.matchPanel, "TOPLEFT", 10, -6)
  frame.matchTitle:SetText("MY MATCH")
  ColorLabel(frame.matchTitle, L.C_ACCENT[1], L.C_ACCENT[2], L.C_ACCENT[3])
  frame.matchBody = MakeLabel(frame.matchPanel, Font("cell"), 12)
  frame.matchBody:SetPoint("TOPLEFT", frame.matchPanel, "TOPLEFT", 10, -22)
  frame.matchBody:SetText("No opponent yet.")
  ColorLabel(frame.matchBody, L.C_TEXT[1], L.C_TEXT[2], L.C_TEXT[3])
  frame.matchHint = MakeLabel(frame.matchPanel, Font("muted"), 11)
  frame.matchHint:SetPoint("TOPRIGHT", frame.matchPanel, "TOPRIGHT", -10, -6)
  frame.matchHint:SetText("")
  ColorLabel(frame.matchHint, L.C_MUTED[1], L.C_MUTED[2], L.C_MUTED[3])
  AttachEmblem(frame.matchPanel, 10)
  if frame.matchPanel.glow then
    frame.matchPanel.glow:SetPoint("LEFT", frame.matchPanel, "LEFT", 8, -6)
  end
  if frame.matchPanel.emblem then
    frame.matchPanel.emblem:SetPoint("LEFT", frame.matchPanel, "LEFT", 10, -6)
  end
  frame.matchTitle:SetPoint("TOPLEFT", frame.matchPanel, "TOPLEFT", 32, -6)
  frame.matchBody:SetPoint("TOPLEFT", frame.matchPanel, "TOPLEFT", 32, -22)
  frame.matchPanel:EnableMouse(true)
  frame.matchPanel:SetScript("OnEnter", function(self)
    if self.tipText then
      ShowTip(self, self.tipText)
    end
  end)
  frame.matchPanel:SetScript("OnLeave", HideTip)

  frame.signupHeader = MakeColumnHeaders(frame.ratedPanel, {
    { text = "Sign-up list", x = 4, w = 200, align = "LEFT" },
  })
  frame.signupHeader:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 0, -142)
  frame.signupTitle = frame.signupHeader.labels[1]

  frame.ratedEmpty = MakeLabel(frame.ratedPanel, Font("muted"), 12)
  frame.ratedEmpty:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 4, -162)
  frame.ratedEmpty:Hide()

  frame.signupRows = {}
  for i = 1, L.SIGNUP_ROWS do
    local row = MakeRow(frame.ratedPanel, L.WINDOW_W - (L.PAD * 2), L.CARD_H)
    row:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 0, -160 - ((i - 1) * (L.CARD_H + 4)))
    if row.CreateTexture then
      row.dot = row:CreateTexture(nil, "ARTWORK")
      row.dot:SetWidth(8)
      row.dot:SetHeight(8)
      row.dot:SetPoint("LEFT", row, "LEFT", 8, 6)
      SetSolid(row.dot, 0.35, 0.86, 0.45, 1)
    end
    row.col1 = MakeLabel(row, Font("header"), 12)
    row.col1:SetPoint("TOPLEFT", row, "TOPLEFT", 22, -4)
    if row.col1.SetWidth then
      row.col1:SetWidth(280)
    end
    ColorLabel(row.col1, L.C_TEXT[1], L.C_TEXT[2], L.C_TEXT[3])
    row.col2 = MakeLabel(row, Font("muted"), 11)
    row.col2:SetPoint("TOPLEFT", row, "TOPLEFT", 22, -18)
    if row.col2.SetWidth then
      row.col2:SetWidth(300)
    end
    ColorLabel(row.col2, L.C_MUTED[1], L.C_MUTED[2], L.C_MUTED[3])
    row:SetScript("OnMouseDown", function(self)
      if self.playerName and ns.SetRatedSelection then
        ns.SetRatedSelection(self.playerName)
        ns.RefreshUI()
      end
    end)
    frame.signupRows[i] = row
  end

  local ratedLadderTop = -160 - (L.SIGNUP_ROWS * (L.CARD_H + 4)) - 8
  frame.ratedLadderTop = ratedLadderTop
  frame.ratedLadderTitle = MakeLabel(frame.ratedPanel, Font("header"), 12)
  frame.ratedLadderTitle:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 0, ratedLadderTop)
  frame.ratedLadderTitle:SetText("Rated leaderboard")
  ColorLabel(frame.ratedLadderTitle, L.C_TEXT[1], L.C_TEXT[2], L.C_TEXT[3])

  frame.ratedLadderHeader = MakeColumnHeaders(frame.ratedPanel, {
    { text = "#", x = L.COL_RANK_X, w = COL_RANK_W, align = "LEFT" },
    { text = "Name", x = L.COL_NAME_X, w = COL_NAME_W, align = "LEFT" },
    { text = "W", x = L.COL_W_X, w = COL_W_W, align = "CENTER" },
    { text = "L", x = L.COL_L_X, w = COL_L_W, align = "CENTER" },
    { text = "Rating", x = L.COL_RATING_X, w = COL_RATING_W, align = "RIGHT" },
  })
  frame.ratedLadderHeader:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 0, ratedLadderTop - 16)

  frame.ratedLadderEmpty = MakeLabel(frame.ratedPanel, Font("muted"), 12)
  frame.ratedLadderEmpty:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 4, ratedLadderTop - 36)
  frame.ratedLadderEmpty:Hide()

  frame.ratedLadderRows = {}
  for i = 1, L.RATED_LADDER_ROWS do
    local row = MakeLadderRow(frame.ratedPanel)
    row:SetWidth(L.WINDOW_W - (L.PAD * 2))
    row:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 0, ratedLadderTop - 34 - ((i - 1) * (L.ROW_H + 2)))
    frame.ratedLadderRows[i] = row
  end

  local ratedRecentTop = ratedLadderTop - 34 - (L.RATED_LADDER_ROWS * (L.ROW_H + 2)) - 8
  frame.ratedRecentTitle = MakeLabel(frame.ratedPanel, Font("header"), 12)
  frame.ratedRecentTitle:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 0, ratedRecentTop)
  frame.ratedRecentTitle:SetText("Rated recent")
  ColorLabel(frame.ratedRecentTitle, L.C_TEXT[1], L.C_TEXT[2], L.C_TEXT[3])

  frame.ratedRecentEmpty = MakeLabel(frame.ratedPanel, Font("muted"), 12)
  frame.ratedRecentEmpty:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 4, ratedRecentTop - 20)
  frame.ratedRecentEmpty:Hide()

  frame.ratedRecentRows = {}
  for i = 1, L.RATED_RECENT_ROWS do
    local row = MakeRow(frame.ratedPanel, L.WINDOW_W - (L.PAD * 2), L.ROW_H)
    row:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 0, ratedRecentTop - 18 - ((i - 1) * (L.ROW_H + 2)))
    row.col1 = MakeLabel(row, Font("cell"), 12)
    row.col1:SetPoint("LEFT", row, "LEFT", 6, 0)
    if row.col1.SetWidth then
      row.col1:SetWidth(150)
    end
    row.col2 = MakeLabel(row, Font("muted"), 11)
    row.col2:SetPoint("LEFT", row, "LEFT", 158, 0)
    if row.col2.SetWidth then
      row.col2:SetWidth(22)
    end
    row.col3 = MakeLabel(row, Font("cell"), 12)
    row.col3:SetPoint("LEFT", row, "LEFT", 184, 0)
    if row.col3.SetWidth then
      row.col3:SetWidth(150)
    end
    row.col4 = MakeLabel(row, Font("small"), 11)
    row.col4:SetPoint("LEFT", row, "LEFT", 340, 0)
    if row.col4.SetWidth then
      row.col4:SetWidth(80)
    end
    Justify(row.col4, "RIGHT")
    frame.ratedRecentRows[i] = row
  end

  frame.navBar = MakePanel(frame, L.C_NAV[1], L.C_NAV[2], L.C_NAV[3], 1)
  frame.navBar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 20, L.NAV_BOTTOM)
  frame.navBar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -20, L.NAV_BOTTOM)
  frame.navBar:SetHeight(L.NAV_H)
  frame.navBar._layoutH = L.NAV_H
  if frame.navBar.CreateTexture then
    frame.navUnderline = frame.navBar:CreateTexture(nil, "OVERLAY")
    frame.navUnderline:SetWidth(28)
    frame.navUnderline:SetHeight(2)
    SetSolid(frame.navUnderline, L.C_ACCENT[1], L.C_ACCENT[2], L.C_ACCENT[3], 1)
    frame.navUnderline:Hide()
  end

  local tabW = math.floor((L.WINDOW_W - 40 - 4) / 5)
  frame.tabLadder = MakeTab(frame.navBar, "Ladder", {
    "Interface\\Icons\\Achievement_Arena_2v2_7",
    "Interface\\Icons\\Ability_DualWield",
    "Interface\\Icons\\INV_Sword_04",
  }, tabW)
  frame.tabLadder:SetPoint("BOTTOMLEFT", frame.navBar, "BOTTOMLEFT", 2, 4)
  frame.tabLadder:SetScript("OnClick", function()
    SelectTab("ladder")
  end)

  frame.tabRated = MakeTab(frame.navBar, "Ranked", {
    "Interface\\Icons\\Achievement_Arena_3v3_5",
    "Interface\\Icons\\INV_Misc_Trophy_01",
    "Interface\\Icons\\INV_Jewelry_Talisman_06",
  }, tabW)
  frame.tabRated:SetPoint("LEFT", frame.tabLadder, "RIGHT", 0, 0)
  frame.tabRated:SetScript("OnClick", function()
    if frame.tabRated.locked then
      return
    end
    SelectTab("rated")
  end)

  frame.tabLeagues = MakeTab(frame.navBar, "Leagues", {
    "Interface\\Icons\\INV_Misc_Note_05",
    "Interface\\Icons\\INV_Scroll_03",
    "Interface\\Icons\\INV_Misc_Book_09",
  }, tabW)
  frame.tabLeagues:SetPoint("LEFT", frame.tabRated, "RIGHT", 0, 0)
  frame.tabLeagues:SetScript("OnClick", function()
    if frame.tabLeagues.locked then
      return
    end
    SelectTab("leagues")
  end)

  frame.tabRecent = MakeTab(frame.navBar, "Recent", {
    "Interface\\Icons\\INV_Misc_Note_01",
    "Interface\\Icons\\INV_Scroll_03",
    "Interface\\Icons\\INV_Misc_Book_09",
  }, tabW)
  frame.tabRecent:SetPoint("LEFT", frame.tabLeagues, "RIGHT", 0, 0)
  frame.tabRecent:SetScript("OnClick", function()
    SelectTab("recent")
  end)

  frame.tabNotify = MakeTab(frame.navBar, "Notifications", {
    "Interface\\Icons\\INV_Letter_15",
    "Interface\\Icons\\INV_Misc_Note_02",
    "Interface\\Icons\\INV_Scroll_03",
  }, tabW)
  frame.tabNotify:SetPoint("LEFT", frame.tabRecent, "RIGHT", 0, 0)
  frame.tabNotify:SetScript("OnClick", function()
    SelectTab("notifications")
  end)
  if frame.tabNotify.CreateTexture then
    frame.notifyBadge = frame.tabNotify:CreateTexture(nil, "OVERLAY")
    frame.notifyBadge:SetWidth(12)
    frame.notifyBadge:SetHeight(12)
    frame.notifyBadge:SetPoint("TOPRIGHT", frame.tabNotify, "TOPRIGHT", -2, -2)
    SetSolid(frame.notifyBadge, 0.86, 0.16, 0.14, 1)
    frame.notifyBadge:Hide()
    frame.notifyCount = MakeLabel(frame.tabNotify, Font("small"), 10)
    frame.notifyCount:SetPoint("CENTER", frame.notifyBadge, "CENTER", 0, 0)
    frame.notifyCount:SetText("")
    ColorLabel(frame.notifyCount, 1, 1, 1)
  end

  ProbeRankBadges(frame)

  frame.liveElapsed = 0
  frame:SetScript("OnUpdate", function(self, elapsed)
    ns.SafeHandler("window update", function()
      if not self.IsShown or not self:IsShown() then
        return
      end
      if ns.StepFadeUI then
        ns.StepFadeUI(self, elapsed)
        if ns.optionsFrame then
          ns.StepFadeUI(ns.optionsFrame, elapsed)
        end
      end
      self.liveElapsed = (self.liveElapsed or 0) + (elapsed or 0)
      if self.liveElapsed < L.LIVE_INTERVAL then
        return
      end
      self.liveElapsed = 0
      ns.RefreshUI()
    end)
  end)

  ns.mainFrame = frame
  uiReady = true
  BuildBracketFilters(frame)
  BuildDecorations(frame)
  ns.ApplyFactionTheme()
  if frame.settingsButton and frame.settingsButton.SetFrameLevel and frame.GetFrameLevel then
    local base = frame:GetFrameLevel() or 1
    frame.settingsButton:SetFrameLevel(base + 10)
    if frame.closeButton then
      frame.closeButton:SetFrameLevel(base + 10)
    end
  end
  InitMinimapButton()
  InitChallengePopup()
  ns.ApplyWindowSettings()
  ns.RefreshUI()
  return frame
end

InitChallengePopup = function()
  if ns.challengePopup then
    return ns.challengePopup
  end
  local popup = CreateSafeFrame("Frame", POPUP_NAME, UIParent, nil)
  popup:SetWidth(300)
  popup:SetHeight(128)
  popup._layoutW = 300
  popup._layoutH = 128
  popup:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
  popup:SetFrameStrata("FULLSCREEN_DIALOG")
  popup:EnableMouse(true)
  popup:Hide()
  PaintFrame(popup)

  popup.title = MakeLabel(popup, Font("header"), 13)
  popup.title:SetPoint("TOP", popup, "TOP", 0, -16)
  Justify(popup.title, "CENTER")
  popup.title:SetText("Rated challenge")
  ColorLabel(popup.title, C_TEXT[1], C_TEXT[2], C_TEXT[3])

  popup.body = MakeLabel(popup, Font("cell"), 12)
  popup.body:SetPoint("TOP", popup.title, "BOTTOM", 0, -10)
  if popup.body.SetWidth then
    popup.body:SetWidth(260)
  end
  Justify(popup.body, "CENTER")
  popup.body:SetText("")

  popup.accept = MakeButton(popup, "Accept", 100, 26, true)
  popup.accept:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 28, 16)
  popup.accept:SetScript("OnClick", function()
    if ns.AcceptRatedChallenge then
      ns.SafeHandler("challenge accept", ns.AcceptRatedChallenge)
    end
  end)

  popup.decline = MakeButton(popup, "Decline", 100, 26)
  popup.decline:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -28, 16)
  popup.decline:SetScript("OnClick", function()
    if ns.DeclineRatedChallenge then
      ns.SafeHandler("challenge decline", ns.DeclineRatedChallenge)
    end
  end)

  ns.challengePopup = popup
  return popup
end

function ns.ShowChallengePopup(fromName, rating, challengeId)
  if not (ns.RatedOpenQueue and ns.RatedOpenQueue()) then
    return
  end
  local popup = ns.challengePopup or InitChallengePopup()
  pendingPopupId = challengeId
  popup.body:SetText(tostring(fromName) .. " (rated " .. tostring(rating or ns.RATED_START or 1500) .. ") challenged you.")
  popup:Show()
end

function ns.HideChallengePopup()
  pendingPopupId = nil
  if ns.challengePopup then
    ns.challengePopup:Hide()
  end
end

function ns.GetPendingChallengePopupId()
  return pendingPopupId
end

function ns.ShowRatedReady(opponent, rating)
  ns.Notify("Ready: " .. tostring(opponent) .. " rated " .. tostring(rating or ns.RATED_START or 1500) .. ". Start the in-game duel.", "info")
end

function ns.RatedPrimaryAction()
  local state = "signup"
  if ns.GetRatedUiState then
    state = ns.GetRatedUiState()
  end
  if state == "signup" then
    if ns.RatedSignup then
      return ns.RatedSignup()
    end
    return false
  end
  if state == "report" then
    if ns.ResendRatedReport then
      return ns.ResendRatedReport()
    end
    return false
  end
  if state == "found" then
    local match = ns.GetMyMatch and ns.GetMyMatch()
    if match then
      local me = ns.FullUnitName and ns.FullUnitName("player")
      local opponent = match.a
      if opponent == me then
        opponent = match.b
      end
      ns.Notify("Find " .. tostring(opponent) .. " and duel.", "info")
    end
    return true
  end
  ns.Notify("Waiting for the next matchmaking round.", "info")
  return true
end

if type(BINDING_HEADER_DUELBOOK) ~= "string" then
  BINDING_HEADER_DUELBOOK = "DuelBook"
end
if type(BINDING_NAME_DUELBOOK_TOGGLE) ~= "string" then
  BINDING_NAME_DUELBOOK_TOGGLE = "Toggle DuelBook window"
end
function DuelBook_Toggle()
  if ns.ToggleMainWindow then
    ns.ToggleMainWindow()
  end
end

function ns.ToggleMainWindow()
  local frame = ns.InitUI()
  ns.ApplyWindowSettings()
  if frame:IsShown() then
    frame:Hide()
  else
    if ns.ResetBracketFiltersToPlayer then
      ns.ResetBracketFiltersToPlayer()
    end
    RestoreWindowPosition(frame)
    ns.RefreshUI()
    frame:Show()
  end
end


-- Past Seasons Archive Panel (0.9.0) ---------------------------------------

BuildPastSeasonsPanel = function(frame, contentTop)
  -- The bracket dropdown owns the title row. This button uses the subtitle row.
  frame.pastSeasonsBtn = MakeButton(frame, "Past Seasons", 104, 18, false)
  frame.pastSeasonsBtn:SetPoint("TOPRIGHT", frame.header, "TOPRIGHT", 0, -32)
  if frame.pastSeasonsBtn.label then
    frame.pastSeasonsBtn.label:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
    ColorLabel(frame.pastSeasonsBtn.label, 0.910, 0.765, 0.416)
  end
  frame.pastSeasonsBtn:SetScript("OnClick", function()
    showingPastSeasons = not showingPastSeasons
    ns.RefreshUI()
  end)

  local panel = CreateFrame("Frame", nil, frame)
  panel:SetPoint("TOPLEFT", frame, "TOPLEFT", L.CONTENT_X, contentTop)
  panel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -L.PAD, L.TICKER_BOTTOM + 6)
  panel:Hide()

  panel.title = MakeLabel(panel, Font("header"), 13)
  panel.title:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, -4)
  ColorLabel(panel.title, 0.910, 0.765, 0.416)
  panel.title:SetText("Past Seasons Top 3")

  panel.empty = MakeLabel(panel, Font("muted"), 12)
  panel.empty:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -36)
  if panel.empty.SetWidth then
    panel.empty:SetWidth(460)
  end
  ColorLabel(panel.empty, C_MUTED[1], C_MUTED[2], C_MUTED[3])
  panel.empty:SetText("No past seasons archived yet. Top 3 finishers are saved here when a new WoW: Forever PvP season begins.")
  panel.empty:Hide()

  panel.cards = {}
  local cardW = 472
  local cardH = 98
  for i = 1, 3 do
    local card = MakePanel(panel, C_CARD[1], C_CARD[2], C_CARD[3], 0.92)
    card:SetWidth(cardW)
    card:SetHeight(cardH)
    card:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -26 - (i - 1) * (cardH + 4))
    card.heading = MakeLabel(card, Font("header"), 12)
    card.heading:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -8)
    ColorLabel(card.heading, 0.910, 0.765, 0.416)
    card.rows = {}
    for p = 1, 3 do
      local row = CreateFrame("Frame", nil, card)
      row:SetWidth(cardW - 20)
      row:SetHeight(22)
      row:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -26 - (p - 1) * 23)
      if row.CreateTexture then
        row.laurel = row:CreateTexture(nil, "ARTWORK")
        row.laurel:SetWidth(18)
        row.laurel:SetHeight(18)
        row.laurel:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.crown = row:CreateTexture(nil, "OVERLAY")
        row.crown:SetWidth(14)
        row.crown:SetHeight(14)
        row.crown:SetPoint("LEFT", row.laurel, "RIGHT", 2, 0)
      end
      row.text = MakeLabel(row, Font("cell"), 12)
      row.text:SetPoint("LEFT", row, "LEFT", 40, 0)
      ns.BoundUILabel(row.text, cardW - 68, 16)
      ColorLabel(row.text, C_TEXT[1], C_TEXT[2], C_TEXT[3])
      card.rows[p] = row
    end
    card:Hide()
    panel.cards[i] = card
  end

  frame.pastSeasonsPanel = panel
end

ShowPastSeasonsContents = function(frame)
  local panel = frame.pastSeasonsPanel
  if not panel then
    return
  end
  local bracket = ns.GetLadderBracket and ns.GetLadderBracket() or 60
  local bKey = tostring(bracket)
  local bLabel = ns.BracketLabel and ns.BracketLabel(bracket) or ("Level " .. bKey)
  panel.title:SetText("Past Seasons Top 3  ·  " .. bLabel)

  local seasons = ns.GetPastSeasons and ns.GetPastSeasons() or {}
  if #seasons == 0 then
    panel.empty:Show()
    for i = 1, #panel.cards do
      panel.cards[i]:Hide()
    end
    return
  end
  panel.empty:Hide()
  local medals = { "Gold", "Silver", "Bronze" }
  for i = 1, #panel.cards do
    local card = panel.cards[i]
    local entry = seasons[i]
    if entry then
      card:Show()
      card.heading:SetText(tostring(entry.label or ("Season " .. tostring(entry.id))))
      local top = entry.brackets and entry.brackets[bKey] or {}
      for p = 1, 3 do
        local row = card.rows[p]
        local player = top[p]
        if player then
          row:Show()
          local medal = medals[p]
          if row.laurel and row.laurel.SetTexture then
            pcall(row.laurel.SetTexture, row.laurel, MediaPath("Laurel-" .. medal))
          end
          if row.crown and row.crown.SetTexture then
            pcall(row.crown.SetTexture, row.crown, MediaPath("Crown-" .. medal))
          end
          row.text:SetText(string.format("#%d  %s  —  %d  (%dW-%dL)", p, tostring(player.name or ""), tonumber(player.rating) or 1500, tonumber(player.wins) or 0, tonumber(player.losses) or 0))
        else
          row:Hide()
        end
      end
    else
      card:Hide()
    end
  end
end

-- Leagues Tab UI & CSV Export Modal (0.9.0) --------------------------------

local function MakeLeagueEdit(parent, w, h)
  local edit = CreateFrame("EditBox", nil, parent)
  edit:SetWidth(w)
  edit:SetHeight(h)
  if edit.SetAutoFocus then edit:SetAutoFocus(false) end
  if edit.SetMultiLine then edit:SetMultiLine(h > 26) end
  if edit.SetFontObject and GameFontHighlightSmall then
    edit:SetFontObject(GameFontHighlightSmall)
  elseif edit.SetFont then
    edit:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
  end
  if edit.SetTextInsets then
    edit:SetTextInsets(6, 6, 3, 3)
  end
  if edit.CreateTexture then
    edit.bg = edit:CreateTexture(nil, "BACKGROUND")
    edit.bg:SetAllPoints(edit)
    SetSolid(edit.bg, C_CARD[1], C_CARD[2], C_CARD[3], 1)
    edit.border = edit:CreateTexture(nil, "BORDER")
    edit.border:SetPoint("BOTTOMLEFT", edit, "BOTTOMLEFT", 0, 0)
    edit.border:SetPoint("BOTTOMRIGHT", edit, "BOTTOMRIGHT", 0, 0)
    edit.border:SetHeight(1)
    SetSolid(edit.border, C_LINE[1], C_LINE[2], C_LINE[3], 0.9)
  end
  edit:SetScript("OnEscapePressed", function(self)
    if self.ClearFocus then self:ClearFocus() end
  end)
  return edit
end

function ns.ShowLeagueExportDialog(leagueName, csvText)
  if not ns.leagueExportFrame then
    local dlg = CreateSafeFrame("Frame", LEAGUE_EXPORT_NAME, UIParent, nil)
    dlg:SetWidth(520)
    dlg:SetHeight(380)
    dlg._layoutW = 520
    dlg._layoutH = 380
    dlg:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    dlg:SetFrameStrata("FULLSCREEN_DIALOG")
    dlg:EnableMouse(true)
    PaintFrame(dlg)

    dlg.title = MakeLabel(dlg, Font("header"), 14)
    dlg.title:SetPoint("TOPLEFT", dlg, "TOPLEFT", 16, -14)
    ns.BoundUILabel(dlg.title, 488, 17)
    ColorLabel(dlg.title, 0.910, 0.765, 0.416)

    dlg.hint = MakeLabel(dlg, Font("muted"), 11)
    dlg.hint:SetPoint("TOPLEFT", dlg, "TOPLEFT", 16, -34)
    ColorLabel(dlg.hint, C_MUTED[1], C_MUTED[2], C_MUTED[3])
    dlg.hint:SetText("Press Ctrl+A then Ctrl+C to copy into Excel or Google Sheets.")

    dlg.edit = MakeLeagueEdit(dlg, 488, 274)
    dlg.edit:SetPoint("TOPLEFT", dlg, "TOPLEFT", 16, -54)
    dlg.edit:SetScript("OnEditFocusGained", function(self)
      if self.HighlightText then self:HighlightText() end
    end)

    dlg.closeBtn = MakeButton(dlg, "Close", 96, 24, true)
    dlg.closeBtn:SetPoint("BOTTOMRIGHT", dlg, "BOTTOMRIGHT", -16, 14)
    dlg.closeBtn:SetScript("OnClick", function()
      dlg:Hide()
    end)

    dlg:Hide()
    ns.leagueExportFrame = dlg
  end
  local dlg = ns.leagueExportFrame
  dlg.title:SetText("Export League CSV — " .. tostring(leagueName or "League"))
  if dlg.edit.SetText then
    dlg.edit:SetText(csvText or "")
  end
  dlg:Show()
  if dlg.edit.SetFocus then
    pcall(dlg.edit.SetFocus, dlg.edit)
  end
  if dlg.edit.HighlightText then
    pcall(dlg.edit.HighlightText, dlg.edit)
  end
  return dlg
end

BuildLeaguesPanel = function(frame, contentTop)
  local panel = CreateFrame("Frame", nil, frame)
  panel:SetPoint("TOPLEFT", frame, "TOPLEFT", L.CONTENT_X, contentTop)
  panel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -L.PAD, L.TICKER_BOTTOM + 6)
  panel:Hide()

  -- 1) LIST SUB-VIEW
  local listView = CreateFrame("Frame", nil, panel)
  listView:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
  listView:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)

  listView.createBtn = MakeButton(listView, "+ Create League", 136, 24, true)
  listView.createBtn:SetPoint("TOPLEFT", listView, "TOPLEFT", 0, -2)
  listView.createBtn:SetScript("OnClick", function()
    leagueSubView = "create"
    leagueCreatePlayers = {}
    if panel.createView and panel.createView.nameEdit and panel.createView.nameEdit.SetText then
      panel.createView.nameEdit:SetText("")
    end
    if panel.createView and panel.createView.errText then
      panel.createView.errText:SetText("")
    end
    ns.RefreshUI()
  end)

  listView.countLabel = MakeLabel(listView, Font("muted"), 11)
  listView.countLabel:SetPoint("LEFT", listView.createBtn, "RIGHT", 12, 0)
  ColorLabel(listView.countLabel, C_MUTED[1], C_MUTED[2], C_MUTED[3])

  listView.empty = MakeLabel(listView, Font("muted"), 12)
  listView.empty:SetPoint("TOPLEFT", listView, "TOPLEFT", 4, -44)
  if listView.empty.SetWidth then listView.empty:SetWidth(460) end
  ColorLabel(listView.empty, C_MUTED[1], C_MUTED[2], C_MUTED[3])
  listView.empty:SetText("No leagues yet. Create one to run a custom single-elimination bracket with friends!")

  listView.rows = {}
  for i = 1, 7 do
    local row = CreateFrame("Button", nil, listView)
    row:SetWidth(472)
    row:SetHeight(42)
    row:SetPoint("TOPLEFT", listView, "TOPLEFT", 0, -34 - (i - 1) * 46)
    row:EnableMouse(true)
    if row.CreateTexture then
      row.bg = row:CreateTexture(nil, "BACKGROUND")
      row.bg:SetAllPoints(row)
      SetSolid(row.bg, C_CARD[1], C_CARD[2], C_CARD[3], 0.90)
      row.edge = row:CreateTexture(nil, "BORDER")
      row.edge:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
      row.edge:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
      row.edge:SetHeight(1)
      SetSolid(row.edge, C_LINE[1], C_LINE[2], C_LINE[3], 0.65)
    end
    row.nameText = MakeLabel(row, Font("header"), 12)
    row.nameText:SetPoint("TOPLEFT", row, "TOPLEFT", 10, -6)
    ns.BoundUILabel(row.nameText, 374, 16)
    ColorLabel(row.nameText, C_TEXT[1], C_TEXT[2], C_TEXT[3])

    row.metaText = MakeLabel(row, Font("muted"), 11)
    row.metaText:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 10, 6)
    ns.BoundUILabel(row.metaText, 374, 15)
    ColorLabel(row.metaText, C_MUTED[1], C_MUTED[2], C_MUTED[3])

    row.statusText = MakeLabel(row, Font("cell"), 11)
    row.statusText:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    ns.BoundUILabel(row.statusText, 196, 15)
    ns.BoundUILabel(row.nameText, 250, 16)
    ns.BoundUILabel(row.metaText, 250, 15)
    Justify(row.statusText, "RIGHT")
    ColorLabel(row.statusText, 0.910, 0.765, 0.416)

    row:SetScript("OnClick", function(self)
      if self.leagueId then
        selectedLeagueId = self.leagueId
        leagueSubView = "detail"
        leagueRoundOffset = 0
        leagueMatchOffset = 0
        leagueConfirmResetKey = nil
        leagueConfirmDeleteId = nil
        ns.RefreshUI()
      end
    end)
    row:Hide()
    listView.rows[i] = row
  end

  listView.prevBtn = MakeButton(listView, "< Prev", 64, 20, false)
  listView.prevBtn:SetPoint("BOTTOMLEFT", listView, "BOTTOMLEFT", 0, 2)
  listView.prevBtn:SetScript("OnClick", function()
    ns._lg = ns._lg or {}
    ns._lg.listOff = math.max(0, (ns._lg.listOff or 0) - 7)
    ns.RefreshUI()
  end)
  listView.nextBtn = MakeButton(listView, "Next >", 64, 20, false)
  listView.nextBtn:SetPoint("LEFT", listView.prevBtn, "RIGHT", 6, 0)
  listView.nextBtn:SetScript("OnClick", function()
    ns._lg = ns._lg or {}
    ns._lg.listOff = (ns._lg.listOff or 0) + 7
    ns.RefreshUI()
  end)
  listView.pageLabel = MakeLabel(listView, Font("muted"), 11)
  listView.pageLabel:SetPoint("LEFT", listView.nextBtn, "RIGHT", 8, 0)
  ColorLabel(listView.pageLabel, C_MUTED[1], C_MUTED[2], C_MUTED[3])

  -- 2) CREATE SUB-VIEW
  local createView = CreateFrame("Frame", nil, panel)
  createView:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
  createView:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
  createView:Hide()

  createView.backBtn = MakeButton(createView, "< Back", 68, 22, false)
  createView.backBtn:SetPoint("TOPLEFT", createView, "TOPLEFT", 0, -2)
  createView.backBtn:SetScript("OnClick", function()
    leagueSubView = "list"
    ns.RefreshUI()
  end)

  createView.heading = MakeLabel(createView, Font("header"), 13)
  createView.heading:SetPoint("LEFT", createView.backBtn, "RIGHT", 10, 0)
  ColorLabel(createView.heading, 0.910, 0.765, 0.416)
  createView.heading:SetText("Create New League")

  createView.nameLabel = MakeLabel(createView, Font("cell"), 11)
  createView.nameLabel:SetPoint("TOPLEFT", createView, "TOPLEFT", 0, -32)
  createView.nameLabel:SetText("League Name:")

  createView.nameEdit = MakeLeagueEdit(createView, 320, 22)
  createView.nameEdit:SetPoint("TOPLEFT", createView, "TOPLEFT", 0, -48)

  createView.playerLabel = MakeLabel(createView, Font("cell"), 11)
  createView.playerLabel:SetPoint("TOPLEFT", createView, "TOPLEFT", 0, -78)
  createView.playerLabel:SetText("Add Players (2 to 32, Name-Realm):")

  createView.playerEdit = MakeLeagueEdit(createView, 190, 22)
  createView.playerEdit:SetPoint("TOPLEFT", createView, "TOPLEFT", 0, -94)

  createView.addBtn = MakeButton(createView, "Add", 56, 22, false)
  createView.addBtn:SetPoint("LEFT", createView.playerEdit, "RIGHT", 6, 0)
  createView.addBtn:SetScript("OnClick", function()
    local txt = createView.playerEdit.GetText and createView.playerEdit:GetText() or ""
    txt = ns.NormalizeName and ns.NormalizeName(txt) or txt
    if txt and txt ~= "" and #leagueCreatePlayers < (ns.LEAGUE_MAX_PLAYERS or 32) then
      local dup = false
      for i = 1, #leagueCreatePlayers do
        if string.lower(leagueCreatePlayers[i]) == string.lower(txt) then dup = true end
      end
      if not dup then
        leagueCreatePlayers[#leagueCreatePlayers + 1] = txt
      end
      if createView.playerEdit.SetText then createView.playerEdit:SetText("") end
    end
    ns.RefreshUI()
  end)

  createView.addTargetBtn = MakeButton(createView, "Add Target", 84, 22, false)
  createView.addTargetBtn:SetPoint("LEFT", createView.addBtn, "RIGHT", 6, 0)
  createView.addTargetBtn:SetScript("OnClick", function()
    local target = ns.FullUnitName and ns.FullUnitName("target") or nil
    if target and #leagueCreatePlayers < (ns.LEAGUE_MAX_PLAYERS or 32) then
      local dup = false
      for i = 1, #leagueCreatePlayers do
        if string.lower(leagueCreatePlayers[i]) == string.lower(target) then dup = true end
      end
      if not dup then
        leagueCreatePlayers[#leagueCreatePlayers + 1] = target
      end
    end
    ns.RefreshUI()
  end)

  createView.addGroupBtn = MakeButton(createView, "Add Party", 78, 22, false)
  createView.addGroupBtn:SetPoint("LEFT", createView.addTargetBtn, "RIGHT", 6, 0)
  createView.addGroupBtn:SetScript("OnClick", function()
    local units = { "player", "party1", "party2", "party3", "party4" }
    for u = 1, #units do
      local n = ns.FullUnitName and ns.FullUnitName(units[u]) or nil
      if n and #leagueCreatePlayers < (ns.LEAGUE_MAX_PLAYERS or 32) then
        local dup = false
        for i = 1, #leagueCreatePlayers do
          if string.lower(leagueCreatePlayers[i]) == string.lower(n) then dup = true end
        end
        if not dup then
          leagueCreatePlayers[#leagueCreatePlayers + 1] = n
        end
      end
    end
    ns.RefreshUI()
  end)

  createView.rosterCount = MakeLabel(createView, Font("muted"), 11)
  createView.rosterCount:SetPoint("TOPLEFT", createView, "TOPLEFT", 0, -124)
  ColorLabel(createView.rosterCount, C_MUTED[1], C_MUTED[2], C_MUTED[3])

  createView.rosterRows = {}
  for i = 1, 7 do
    local r = CreateFrame("Frame", nil, createView)
    r:SetWidth(472)
    r:SetHeight(22)
    r:SetPoint("TOPLEFT", createView, "TOPLEFT", 0, -142 - (i - 1) * 24)
    r.label = MakeLabel(r, Font("cell"), 11)
    r.label:SetPoint("LEFT", r, "LEFT", 4, 0)
    ns.BoundUILabel(r.label, 396, 15)
    r.remBtn = MakeButton(r, "Remove", 62, 18, false)
    r.remBtn:SetPoint("RIGHT", r, "RIGHT", -2, 0)
    r.remBtn:SetScript("OnClick", function()
      if r.playerIdx and leagueCreatePlayers[r.playerIdx] then
        table.remove(leagueCreatePlayers, r.playerIdx)
        ns.RefreshUI()
      end
    end)
    r:Hide()
    createView.rosterRows[i] = r
  end

  createView.prevBtn = MakeButton(createView, "< Prev", 64, 20, false)
  createView.prevBtn:SetPoint("BOTTOMLEFT", createView, "BOTTOMLEFT", 150, 4)
  createView.prevBtn:SetScript("OnClick", function()
    ns._lg = ns._lg or {}
    ns._lg.createOff = math.max(0, (ns._lg.createOff or 0) - 7)
    ns.RefreshUI()
  end)
  createView.nextBtn = MakeButton(createView, "Next >", 64, 20, false)
  createView.nextBtn:SetPoint("LEFT", createView.prevBtn, "RIGHT", 6, 0)
  createView.nextBtn:SetScript("OnClick", function()
    ns._lg = ns._lg or {}
    ns._lg.createOff = (ns._lg.createOff or 0) + 7
    ns.RefreshUI()
  end)

  createView.errText = MakeLabel(createView, Font("cell"), 11)
  createView.errText:SetPoint("BOTTOMLEFT", createView, "BOTTOMLEFT", 0, 34)
  ColorLabel(createView.errText, 0.95, 0.45, 0.28)

  createView.saveBtn = MakeButton(createView, "Create League", 128, 26, true)
  createView.saveBtn:SetPoint("BOTTOMLEFT", createView, "BOTTOMLEFT", 0, 2)
  createView.saveBtn:SetScript("OnClick", function()
    local name = createView.nameEdit.GetText and createView.nameEdit:GetText() or ""
    local lg, err = ns.CreateLeague(name, leagueCreatePlayers)
    if not lg then
      createView.errText:SetText(err or "Could not create league.")
      return
    end
    selectedLeagueId = lg.id
    leagueSubView = "detail"
    ns.RefreshUI()
  end)

  -- 3) DETAIL / BRACKET SUB-VIEW
  local detailView = CreateFrame("Frame", nil, panel)
  detailView:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
  detailView:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
  detailView:Hide()

  detailView.backBtn = MakeButton(detailView, "< Back", 62, 22, false)
  detailView.backBtn:SetPoint("TOPLEFT", detailView, "TOPLEFT", 0, -2)
  detailView.backBtn:SetScript("OnClick", function()
    leagueSubView = "list"
    ns.RefreshUI()
  end)

  detailView.exportBtn = MakeButton(detailView, "Export CSV", 88, 22, false)
  detailView.exportBtn:SetPoint("TOPRIGHT", detailView, "TOPRIGHT", 0, -2)
  detailView.exportBtn:SetScript("OnClick", function()
    local lg = ns.GetLeague and ns.GetLeague(selectedLeagueId)
    if lg and ns.ExportLeagueCSV then
      ns.ShowLeagueExportDialog(lg.name, ns.ExportLeagueCSV(lg.id))
    end
  end)

  detailView.title = MakeLabel(detailView, Font("header"), 13)
  detailView.title:SetPoint("LEFT", detailView.backBtn, "RIGHT", 8, 0)
  ns.BoundUILabel(detailView.title, 314, 18)
  ColorLabel(detailView.title, 0.910, 0.765, 0.416)

  detailView.sub = MakeLabel(detailView, Font("muted"), 11)
  detailView.sub:SetPoint("TOPLEFT", detailView, "TOPLEFT", 0, -30)
  ns.BoundUILabel(detailView.sub, 484, 15)
  ColorLabel(detailView.sub, C_MUTED[1], C_MUTED[2], C_MUTED[3])

  -- Setup controls inside Detail
  local setupBox = CreateFrame("Frame", nil, detailView)
  setupBox:SetPoint("TOPLEFT", detailView, "TOPLEFT", 0, -48)
  setupBox:SetPoint("BOTTOMRIGHT", detailView, "BOTTOMRIGHT", 0, 34)
  setupBox:Hide()

  setupBox.addEdit = MakeLeagueEdit(setupBox, 180, 22)
  setupBox.addEdit:SetPoint("TOPLEFT", setupBox, "TOPLEFT", 0, 0)

  setupBox.addBtn = MakeButton(setupBox, "Add", 52, 22, false)
  setupBox.addBtn:SetPoint("LEFT", setupBox.addEdit, "RIGHT", 6, 0)
  setupBox.addBtn:SetScript("OnClick", function()
    local txt = setupBox.addEdit.GetText and setupBox.addEdit:GetText() or ""
    if selectedLeagueId and ns.AddLeaguePlayer then
      ns.AddLeaguePlayer(selectedLeagueId, txt)
      if setupBox.addEdit.SetText then setupBox.addEdit:SetText("") end
    end
  end)

  setupBox.targetBtn = MakeButton(setupBox, "+ Target", 70, 22, false)
  setupBox.targetBtn:SetPoint("LEFT", setupBox.addBtn, "RIGHT", 6, 0)
  setupBox.targetBtn:SetScript("OnClick", function()
    if selectedLeagueId and ns.AddTargetToLeague then
      ns.AddTargetToLeague(selectedLeagueId)
    end
  end)

  setupBox.groupBtn = MakeButton(setupBox, "+ Party", 64, 22, false)
  setupBox.groupBtn:SetPoint("LEFT", setupBox.targetBtn, "RIGHT", 6, 0)
  setupBox.groupBtn:SetScript("OnClick", function()
    if selectedLeagueId and ns.AddGroupToLeague then
      ns.AddGroupToLeague(selectedLeagueId)
    end
  end)

  setupBox.rows = {}
  for i = 1, 8 do
    local r = CreateFrame("Frame", nil, setupBox)
    r:SetWidth(472)
    r:SetHeight(22)
    r:SetPoint("TOPLEFT", setupBox, "TOPLEFT", 0, -32 - (i - 1) * 24)
    r.label = MakeLabel(r, Font("cell"), 11)
    r.label:SetPoint("LEFT", r, "LEFT", 4, 0)
    ns.BoundUILabel(r.label, 396, 15)
    r.remBtn = MakeButton(r, "Remove", 62, 18, false)
    r.remBtn:SetPoint("RIGHT", r, "RIGHT", -2, 0)
    r.remBtn:SetScript("OnClick", function()
      if selectedLeagueId and r.playerName and ns.RemoveLeaguePlayer then
        ns.RemoveLeaguePlayer(selectedLeagueId, r.playerName)
      end
    end)
    r:Hide()
    setupBox.rows[i] = r
  end

  setupBox.prevBtn = MakeButton(setupBox, "< Prev", 64, 20, false)
  setupBox.prevBtn:SetPoint("BOTTOMRIGHT", setupBox, "BOTTOMRIGHT", -70, 4)
  setupBox.prevBtn:SetScript("OnClick", function()
    ns._lg = ns._lg or {}
    ns._lg.setupOff = math.max(0, (ns._lg.setupOff or 0) - 8)
    ns.RefreshUI()
  end)
  setupBox.nextBtn = MakeButton(setupBox, "Next >", 64, 20, false)
  setupBox.nextBtn:SetPoint("LEFT", setupBox.prevBtn, "RIGHT", 6, 0)
  setupBox.nextBtn:SetScript("OnClick", function()
    ns._lg = ns._lg or {}
    ns._lg.setupOff = (ns._lg.setupOff or 0) + 8
    ns.RefreshUI()
  end)

  setupBox.shuffleBtn = MakeButton(setupBox, "Shuffle", 78, 24, false)
  setupBox.shuffleBtn:SetPoint("BOTTOMLEFT", setupBox, "BOTTOMLEFT", 0, 2)
  setupBox.shuffleBtn:SetScript("OnClick", function()
    if selectedLeagueId and ns.ShuffleLeaguePlayers then
      ns.ShuffleLeaguePlayers(selectedLeagueId)
    end
  end)

  setupBox.startBtn = MakeButton(setupBox, "Start League", 110, 24, true)
  setupBox.startBtn:SetPoint("LEFT", setupBox.shuffleBtn, "RIGHT", 8, 0)
  setupBox.startBtn:SetScript("OnClick", function()
    if selectedLeagueId and ns.StartLeague then
      ns.StartLeague(selectedLeagueId)
    end
  end)

  -- Bracket view inside Detail
  local bracketBox = CreateFrame("Frame", nil, detailView)
  bracketBox:SetPoint("TOPLEFT", detailView, "TOPLEFT", 0, -48)
  bracketBox:SetPoint("BOTTOMRIGHT", detailView, "BOTTOMRIGHT", 0, 34)
  bracketBox:Hide()

  -- Champion banner (Crown-Gold + Laurel-Gold)
  local champ = MakePanel(bracketBox, C_CARD[1], C_CARD[2], C_CARD[3], 0.96)
  champ:SetWidth(472)
  champ:SetHeight(34)
  champ:SetPoint("TOPLEFT", bracketBox, "TOPLEFT", 0, 0)
  if champ.CreateTexture then
    champ.laurel = champ:CreateTexture(nil, "ARTWORK")
    champ.laurel:SetWidth(24)
    champ.laurel:SetHeight(24)
    champ.laurel:SetPoint("LEFT", champ, "LEFT", 10, 0)
    pcall(champ.laurel.SetTexture, champ.laurel, MediaPath("Laurel-Gold"))
    champ.crown = champ:CreateTexture(nil, "OVERLAY")
    champ.crown:SetWidth(18)
    champ.crown:SetHeight(18)
    champ.crown:SetPoint("LEFT", champ.laurel, "RIGHT", 4, 0)
    pcall(champ.crown.SetTexture, champ.crown, MediaPath("Crown-Gold"))
  end
  champ.label = MakeLabel(champ, Font("header"), 13)
  champ.label:SetPoint("LEFT", champ, "LEFT", 62, 0)
  ns.BoundUILabel(champ.label, 400, 18)
  ColorLabel(champ.label, 0.910, 0.765, 0.416)
  champ:Hide()
  bracketBox.champBanner = champ

  -- Round navigation & scroll bar
  bracketBox.prevRound = MakeButton(bracketBox, "< Prev", 56, 20, false)
  bracketBox.prevRound:SetPoint("TOPLEFT", bracketBox, "TOPLEFT", 0, -40)
  bracketBox.prevRound:SetScript("OnClick", function()
    if leagueRoundOffset > 0 then
      leagueRoundOffset = leagueRoundOffset - 1
      leagueMatchOffset = 0
      ns.RefreshUI()
    end
  end)

  bracketBox.roundLabel = MakeLabel(bracketBox, Font("muted"), 11)
  bracketBox.roundLabel:SetPoint("LEFT", bracketBox.prevRound, "RIGHT", 8, 0)
  ns.BoundUILabel(bracketBox.roundLabel, 112, 15)
  Justify(bracketBox.roundLabel, "CENTER")
  ColorLabel(bracketBox.roundLabel, C_MUTED[1], C_MUTED[2], C_MUTED[3])

  bracketBox.nextRound = MakeButton(bracketBox, "Next >", 56, 20, false)
  bracketBox.nextRound:SetPoint("LEFT", bracketBox.roundLabel, "RIGHT", 8, 0)
  bracketBox.nextRound:SetScript("OnClick", function()
    leagueRoundOffset = leagueRoundOffset + 1
    leagueMatchOffset = 0
    ns.RefreshUI()
  end)

  bracketBox.scrollDown = MakeButton(bracketBox, "Down", 46, 20, false)
  bracketBox.scrollDown:SetPoint("TOPRIGHT", bracketBox, "TOPRIGHT", 0, -40)
  bracketBox.scrollDown:SetScript("OnClick", function()
    leagueMatchOffset = leagueMatchOffset + 4
    ns.RefreshUI()
  end)

  bracketBox.scrollUp = MakeButton(bracketBox, "Up", 38, 20, false)
  bracketBox.scrollUp:SetPoint("RIGHT", bracketBox.scrollDown, "LEFT", -4, 0)
  bracketBox.scrollUp:SetScript("OnClick", function()
    if leagueMatchOffset > 0 then
      leagueMatchOffset = math.max(0, leagueMatchOffset - 4)
      ns.RefreshUI()
    end
  end)

  -- 2 side-by-side round columns, 4 match cards per column
  bracketBox.cols = {}
  local colW = 230
  for c = 1, 2 do
    local col = CreateFrame("Frame", nil, bracketBox)
    col:SetWidth(colW)
    col:SetHeight(248)
    col:SetPoint("TOPLEFT", bracketBox, "TOPLEFT", (c - 1) * (colW + 12), -66)
    col.title = MakeLabel(col, Font("header"), 11)
    col.title:SetPoint("TOPLEFT", col, "TOPLEFT", 2, 0)
    ColorLabel(col.title, 0.910, 0.765, 0.416)
    col.cards = {}
    for m = 1, 4 do
      local card = MakePanel(col, C_CARD[1], C_CARD[2], C_CARD[3], 0.92)
      card:SetWidth(colW)
      card:SetHeight(50)
      card:SetPoint("TOPLEFT", col, "TOPLEFT", 0, -18 - (m - 1) * 56)
      if card.EnableMouse then card:EnableMouse(true) end
      card:SetScript("OnClick", function(self)
        if self.matchRound and self.matchIdx then
          ns._lg = ns._lg or {}
          ns._lg.popRound = self.matchRound
          ns._lg.popMatch = self.matchIdx
          ns._lg.detailMode = "bracket"
          ns.RefreshUI()
        end
      end)
      card.p1 = MakeLabel(card, Font("cell"), 11)
      card.tag = MakeLabel(card, Font("muted"), 10)
      card.tag:SetPoint("TOPRIGHT", card, "TOPRIGHT", -6, -6)
      ns.BoundUILabel(card.tag, 62, 13)
      Justify(card.tag, "RIGHT")
      if card.CreateTexture then
        card.check1 = card:CreateTexture(nil, "OVERLAY")
        card.check1:SetWidth(12)
        card.check1:SetHeight(12)
        card.check1:SetPoint("LEFT", card.p1, "RIGHT", 2, 0)
        pcall(card.check1.SetTexture, card.check1, MediaPath("Check"))
        card.check2 = card:CreateTexture(nil, "OVERLAY")
        card.check2:SetWidth(12)
        card.check2:SetHeight(12)
        card.check2:SetPoint("LEFT", card.p2, "RIGHT", 2, 0)
        pcall(card.check2.SetTexture, card.check2, MediaPath("Check"))
      end
      card.p1:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -7)
      ns.BoundUILabel(card.p1, colW - 68, 15)
      card.p2 = MakeLabel(card, Font("cell"), 11)
      card.p2:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 8, 7)
      ns.BoundUILabel(card.p2, colW - 68, 15)
      card.resetBtn = MakeButton(card, "Reset", 46, 18, false)
      card.resetBtn:SetPoint("RIGHT", card, "RIGHT", -6, 0)
      card.resetBtn:SetScript("OnClick", function()
        if not selectedLeagueId or not card.matchRound or not card.matchIdx then
          return
        end
        local key = selectedLeagueId .. ":" .. tostring(card.matchRound) .. ":" .. tostring(card.matchIdx)
        if leagueConfirmResetKey == key then
          leagueConfirmResetKey = nil
          if ns.ResetLeagueMatch then
            ns.ResetLeagueMatch(selectedLeagueId, card.matchRound, card.matchIdx)
          end
        else
          leagueConfirmResetKey = key
          ns.RefreshUI()
        end
      end)
      card.resetBtn:Hide()
      card:Hide()
      col.cards[m] = card
    end
    if c == 1 and col.CreateTexture then
      col.links = {}
      for k = 1, 6 do
        local line = col:CreateTexture(nil, "ARTWORK")
        SetSolid(line, C_LINE[1], C_LINE[2], C_LINE[3], 0.9)
        line:Hide()
        col.links[k] = line
      end
    end
    bracketBox.cols[c] = col
  end

  bracketBox.historyBtn = MakeButton(bracketBox, "Match history", 110, 20, false)
  bracketBox.historyBtn:SetPoint("RIGHT", bracketBox.scrollUp, "LEFT", -8, 0)
  bracketBox.historyBtn:SetScript("OnClick", function()
    ns._lg = ns._lg or {}
    ns._lg.detailMode = "history"
    ns._lg.histOff = 0
    ns._lg.popRound = nil
    ns.RefreshUI()
  end)

  local hist = CreateFrame("Frame", nil, detailView)
  hist:SetPoint("TOPLEFT", detailView, "TOPLEFT", 0, -48)
  hist:SetPoint("BOTTOMRIGHT", detailView, "BOTTOMRIGHT", 0, 34)
  hist:Hide()
  hist.backBtn = MakeButton(hist, "< Bracket", 84, 20, false)
  hist.backBtn:SetPoint("TOPLEFT", hist, "TOPLEFT", 0, 0)
  hist.backBtn:SetScript("OnClick", function()
    ns._lg = ns._lg or {}
    ns._lg.detailMode = "bracket"
    ns.RefreshUI()
  end)
  hist.filterBtn = MakeButton(hist, "All rounds", 110, 20, false)
  hist.filterBtn:SetPoint("LEFT", hist.backBtn, "RIGHT", 8, 0)
  hist.filterBtn:SetScript("OnClick", function()
    ns._lg = ns._lg or {}
    local lg = ns.GetLeague and ns.GetLeague(selectedLeagueId)
    local total = lg and (lg.totalRounds or 1) or 1
    ns._lg.histRound = ((ns._lg.histRound or 0) + 1) % (total + 1)
    ns._lg.histOff = 0
    ns.RefreshUI()
  end)
  hist.note = MakeLabel(hist, Font("muted"), 11)
  hist.note:SetPoint("LEFT", hist.filterBtn, "RIGHT", 8, 0)
  ColorLabel(hist.note, C_MUTED[1], C_MUTED[2], C_MUTED[3])
  hist.rows = {}
  for i = 1, 6 do
    local row = MakePanel(hist, C_CARD[1], C_CARD[2], C_CARD[3], 0.92)
    row:SetWidth(472)
    row:SetHeight(44)
    row:SetPoint("TOPLEFT", hist, "TOPLEFT", 0, -28 - (i - 1) * 48)
    row.line1 = MakeLabel(row, Font("cell"), 11)
    row.line1:SetPoint("TOPLEFT", row, "TOPLEFT", 8, -5)
    ns.BoundUILabel(row.line1, 456, 15)
    row.line2 = MakeLabel(row, Font("muted"), 10)
    row.line2:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 8, 5)
    ns.BoundUILabel(row.line2, 456, 14)
    row:Hide()
    hist.rows[i] = row
  end
  hist.prevBtn = MakeButton(hist, "< Prev", 64, 20, false)
  hist.prevBtn:SetPoint("BOTTOMLEFT", hist, "BOTTOMLEFT", 0, 2)
  hist.prevBtn:SetScript("OnClick", function()
    ns._lg = ns._lg or {}
    ns._lg.histOff = math.max(0, (ns._lg.histOff or 0) - 6)
    ns.RefreshUI()
  end)
  hist.nextBtn = MakeButton(hist, "Next >", 64, 20, false)
  hist.nextBtn:SetPoint("LEFT", hist.prevBtn, "RIGHT", 6, 0)
  hist.nextBtn:SetScript("OnClick", function()
    ns._lg = ns._lg or {}
    ns._lg.histOff = (ns._lg.histOff or 0) + 6
    ns.RefreshUI()
  end)
  hist.pageLabel = MakeLabel(hist, Font("muted"), 11)
  hist.pageLabel:SetPoint("LEFT", hist.nextBtn, "RIGHT", 8, 0)
  ColorLabel(hist.pageLabel, C_MUTED[1], C_MUTED[2], C_MUTED[3])
  detailView.historyBox = hist

  local pop = MakePanel(detailView, 0.05, 0.05, 0.06, 0.98)
  pop:SetWidth(300)
  pop:SetHeight(168)
  pop:SetPoint("CENTER", detailView, "CENTER", 0, 10)
  if pop.SetFrameLevel then
    pcall(pop.SetFrameLevel, pop, (detailView.GetFrameLevel and detailView:GetFrameLevel() or 1) + 20)
  end
  if pop.EnableMouse then pop:EnableMouse(true) end
  pop.title = MakeLabel(pop, Font("header"), 12)
  pop.title:SetPoint("TOPLEFT", pop, "TOPLEFT", 10, -8)
  ns.BoundUILabel(pop.title, 230, 16)
  ColorLabel(pop.title, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3])
  pop.closeBtn = MakeButton(pop, "Close", 52, 18, false)
  pop.closeBtn:SetPoint("TOPRIGHT", pop, "TOPRIGHT", -6, -6)
  pop.closeBtn:SetScript("OnClick", function()
    ns._lg = ns._lg or {}
    ns._lg.popRound = nil
    ns.RefreshUI()
  end)
  pop.lines = {}
  for i = 1, 6 do
    local lab = MakeLabel(pop, Font("cell"), 11)
    lab:SetPoint("TOPLEFT", pop, "TOPLEFT", 10, -28 - (i - 1) * 20)
    ns.BoundUILabel(lab, 280, 16)
    pop.lines[i] = lab
  end
  pop:Hide()
  detailView.matchPop = pop

  -- Bottom creator action bar on Detail view
  detailView.syncBtn = MakeButton(detailView, "Sync", 64, 22, false)
  detailView.syncBtn:SetPoint("BOTTOMLEFT", detailView, "BOTTOMLEFT", 0, 4)
  detailView.syncBtn:SetScript("OnClick", function()
    local lg = ns.GetLeague and ns.GetLeague(selectedLeagueId)
    if lg and ns.BroadcastLeagueSnapshot then
      ns.BroadcastLeagueSnapshot(lg)
    end
  end)

  detailView.cancelBtn = MakeButton(detailView, "Cancel League", 104, 22, false)
  detailView.cancelBtn:SetPoint("LEFT", detailView.syncBtn, "RIGHT", 6, 0)
  detailView.cancelBtn:SetScript("OnClick", function()
    if selectedLeagueId and ns.CancelLeague then
      ns.CancelLeague(selectedLeagueId)
    end
  end)

  detailView.deleteBtn = MakeButton(detailView, "Delete", 74, 22, false)
  detailView.deleteBtn:SetPoint("BOTTOMRIGHT", detailView, "BOTTOMRIGHT", 0, 4)
  detailView.deleteBtn:SetScript("OnClick", function()
    if not selectedLeagueId then return end
    if leagueConfirmDeleteId == selectedLeagueId then
      leagueConfirmDeleteId = nil
      if ns.DeleteLeague then
        ns.DeleteLeague(selectedLeagueId)
      end
      selectedLeagueId = nil
      leagueSubView = "list"
      ns.RefreshUI()
    else
      leagueConfirmDeleteId = selectedLeagueId
      ns.RefreshUI()
    end
  end)

  detailView.setupBox = setupBox
  detailView.bracketBox = bracketBox
  panel.listView = listView
  panel.createView = createView
  panel.detailView = detailView
  frame.leaguesPanel = panel
end


ns._lg = ns._lg or {}

local function LeagueUI()
  ns._lg = ns._lg or {}
  return ns._lg
end

local function ReportedByText(e)
  if not e then
    return ""
  end
  if e.source == "capture" then
    if e.reporter and e.reporter ~= "" then
      return "Own capture (" .. e.reporter .. ")"
    end
    return "Own capture"
  end
  if e.reporter and e.reporter ~= "" then
    return "Report by " .. e.reporter
  end
  return "Member report"
end

local function EndedText(outcome)
  if outcome == "fled" then
    return "Fled"
  end
  if outcome == "knockout" then
    return "Knockout"
  end
  return tostring(outcome or "")
end

local function ColorName(name, classFile)
  if not name or name == "" then
    return ""
  end
  if classFile and classFile ~= "" then
    local r, g, b = ClassRGB(classFile)
    return string.format("|cff%02x%02x%02x%s|r", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5), name)
  end
  return name
end

local function HistoryLines(league, e)
  local roundName = ns.LeagueRoundName and ns.LeagueRoundName(e.round, league.totalRounds or 0) or ("Round " .. tostring(e.round))
  local when = ns.FormatTime and ns.FormatTime(e.stamp) or tostring(e.stamp or "")
  local reset = e.reset and "Reset" or "Decided"
  local p1 = ColorName(e.p1 or "?", (e.winner == e.p1) and e.winnerClass or e.loserClass)
  local p2 = ColorName(e.p2 or "?", (e.winner == e.p2) and e.winnerClass or e.loserClass)
  local line1 = roundName .. "  ·  " .. p1 .. " vs " .. p2 .. "  ·  Winner: " .. tostring(e.winner or "")
  local line2 = EndedText(e.outcome) .. "  ·  " .. when .. "  ·  " .. ReportedByText(e) .. "  ·  " .. reset
  return line1, line2
end

local function PaintCheck(tex, shown)
  if not tex then
    return
  end
  if shown then
    tex:Show()
    if tex.SetVertexColor then
      tex:SetVertexColor(C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
    end
  else
    tex:Hide()
  end
end

local function PlaceLink(tex, x, y, w, h)
  if not tex then
    return
  end
  tex:ClearAllPoints()
  tex:SetPoint("TOPLEFT", tex:GetParent(), "TOPLEFT", x, y)
  tex:SetWidth(w)
  tex:SetHeight(h)
  tex:Show()
end

ShowLeaguesTabContents = function(frame)
  HideLadderWidgets(frame)
  frame.ratedText:Hide()
  frame.infoCard:Hide()
  frame.ladderPrimary:Hide()
  local panel = frame.leaguesPanel
  if not panel then
    return
  end
  panel:Show()

  if leagueSubView == "create" then
    panel.listView:Hide()
    panel.detailView:Hide()
    panel.createView:Show()
    local cv = panel.createView
    cv.rosterCount:SetText("Roster: " .. tostring(#leagueCreatePlayers) .. " / " .. tostring(ns.LEAGUE_MAX_PLAYERS or 32))
    local st = LeagueUI()
    local maxCreate = math.max(0, #leagueCreatePlayers - #cv.rosterRows)
    if (st.createOff or 0) > maxCreate then st.createOff = maxCreate end
    local createOff = st.createOff or 0
    if cv.prevBtn then
      if #leagueCreatePlayers > #cv.rosterRows then cv.prevBtn:Show(); cv.nextBtn:Show() else cv.prevBtn:Hide(); cv.nextBtn:Hide() end
    end
    for i = 1, #cv.rosterRows do
      local row = cv.rosterRows[i]
      local idx = createOff + i
      local p = leagueCreatePlayers[idx]
      if p then
        row.playerIdx = idx
        row.label:SetText(tostring(idx) .. ".  " .. p)
        row:Show()
      else
        row.playerIdx = nil
        row:Hide()
      end
    end
    return
  end

  if leagueSubView == "detail" then
    local lg = ns.GetLeague and ns.GetLeague(selectedLeagueId)
    if not lg then
      leagueSubView = "list"
    else
      panel.listView:Hide()
      panel.createView:Hide()
      panel.detailView:Show()
      local dv = panel.detailView
      local isCreator = ns.IsLeagueCreator and ns.IsLeagueCreator(lg) or false
      dv.title:SetText(lg.name or "League")
      local statusStr = ns.LeagueStatusText and ns.LeagueStatusText(lg) or tostring(lg.status)
      local syncStr = isCreator and "Creator" or ("Read-only  ·  Last synced: " .. (ns.FormatTimeAgo and ns.FormatTimeAgo(lg.syncedAt) or "never"))
      dv.sub:SetText(statusStr .. "  ·  " .. tostring(#(lg.players or {})) .. " players  ·  " .. syncStr)

      if isCreator then
        dv.syncBtn:Show()
        if lg.status == "active" then
          dv.cancelBtn:Show()
        else
          dv.cancelBtn:Hide()
        end
      else
        dv.syncBtn:Hide()
        dv.cancelBtn:Hide()
      end
      dv.deleteBtn:SetText(leagueConfirmDeleteId == lg.id and "Confirm?" or "Delete")

      if lg.status == "setup" then
        dv.setupBox:Show()
        dv.bracketBox:Hide()
        local sb = dv.setupBox
        if isCreator then
          sb.addEdit:Show()
          sb.addBtn:Show()
          sb.targetBtn:Show()
          sb.groupBtn:Show()
          sb.shuffleBtn:Show()
          sb.startBtn:Show()
        else
          sb.addEdit:Hide()
          sb.addBtn:Hide()
          sb.targetBtn:Hide()
          sb.groupBtn:Hide()
          sb.shuffleBtn:Hide()
          sb.startBtn:Hide()
        end
        local players = lg.players or {}
        local st = LeagueUI()
        local maxSetup = math.max(0, #players - #sb.rows)
        if (st.setupOff or 0) > maxSetup then st.setupOff = maxSetup end
        local setupOff = st.setupOff or 0
        if sb.prevBtn then
          if #players > #sb.rows then sb.prevBtn:Show(); sb.nextBtn:Show() else sb.prevBtn:Hide(); sb.nextBtn:Hide() end
        end
        for i = 1, #sb.rows do
          local row = sb.rows[i]
          local idx = setupOff + i
          local p = players[idx]
          if p then
            row.playerName = p
            row.label:SetText(tostring(idx) .. ".  " .. p)
            if isCreator then row.remBtn:Show() else row.remBtn:Hide() end
            row:Show()
          else
            row.playerName = nil
            row:Hide()
          end
        end
      else
        dv.setupBox:Hide()
        dv.bracketBox:Show()
        local bb = dv.bracketBox

        local st = LeagueUI()
        local hb = dv.historyBox
        local pop = dv.matchPop
        if st.detailMode == "history" and hb then
          dv.setupBox:Hide()
          bb:Hide()
          hb:Show()
          if pop then pop:Hide() end
          local isCreatorHist = isCreator
          hb.note:SetText(isCreatorHist and "Every decided match" or "Read-only  ·  synced history")
          local filter = st.histRound or 0
          if filter == 0 then
            hb.filterBtn:SetText("All rounds")
          else
            hb.filterBtn:SetText(ns.LeagueRoundName and ns.LeagueRoundName(filter, lg.totalRounds or 0) or ("Round " .. tostring(filter)))
          end
          local rows = ns.GetLeagueHistory and ns.GetLeagueHistory(lg, filter) or {}
          local maxOff = math.max(0, #rows - #hb.rows)
          if (st.histOff or 0) > maxOff then st.histOff = maxOff end
          local off = st.histOff or 0
          if #rows > #hb.rows then
            hb.prevBtn:Show(); hb.nextBtn:Show()
            hb.pageLabel:SetText(tostring(off + 1) .. "-" .. tostring(math.min(#rows, off + #hb.rows)) .. " of " .. tostring(#rows))
          else
            hb.prevBtn:Hide(); hb.nextBtn:Hide()
            hb.pageLabel:SetText(#rows == 0 and "No decided matches yet" or (tostring(#rows) .. " matches"))
          end
          for i = 1, #hb.rows do
            local row = hb.rows[i]
            local e = rows[off + i]
            if e then
              local a, b = HistoryLines(lg, e)
              row.line1:SetText(a)
              row.line2:SetText(b)
              if e.reset then
                ColorLabel(row.line2, 0.75, 0.55, 0.35)
              else
                ColorLabel(row.line2, C_MUTED[1], C_MUTED[2], C_MUTED[3])
              end
              row:Show()
            else
              row:Hide()
            end
          end
          return
        end
        if hb then hb:Hide() end

        if lg.status == "finished" and lg.champion then
          bb.champBanner.label:SetText("CHAMPION: " .. tostring(lg.champion))
          bb.champBanner:Show()
        else
          bb.champBanner:Hide()
        end
        local totalRounds = lg.totalRounds or #(lg.rounds or {})
        if leagueRoundOffset > math.max(0, totalRounds - 2) then
          leagueRoundOffset = math.max(0, totalRounds - 2)
        end
        local rStart = leagueRoundOffset + 1
        local rEnd = math.min(totalRounds, rStart + 1)
        bb.roundLabel:SetText((ns.LeagueRoundName and ns.LeagueRoundName(rStart, totalRounds) or ("Round " .. rStart)) .. "  ·  " .. tostring(rStart) .. "-" .. tostring(rEnd))

        local leftCount = 0
        if lg.rounds and lg.rounds[rStart] then
          leftCount = #lg.rounds[rStart]
        end
        local maxLeftOff = math.max(0, leftCount - 4)
        if leagueMatchOffset > maxLeftOff then
          leagueMatchOffset = maxLeftOff
        end
        leagueMatchOffset = leagueMatchOffset - (leagueMatchOffset % 4)
        if leagueMatchOffset < 0 then leagueMatchOffset = 0 end

        for c = 1, 2 do
          local col = bb.cols[c]
          local rIdx = rStart + (c - 1)
          local rm = lg.rounds and lg.rounds[rIdx]
          if col.links then
            for k = 1, #col.links do col.links[k]:Hide() end
          end
          if rm and rIdx <= totalRounds then
            col:Show()
            col.title:SetText(ns.LeagueRoundName and ns.LeagueRoundName(rIdx, totalRounds) or ("Round " .. tostring(rIdx)))
            local off = leagueMatchOffset
            if c == 2 then
              off = math.floor(leagueMatchOffset / 2)
            end
            for slot = 1, 4 do
              local card = col.cards[slot]
              local mIdx = off + slot
              local match = rm[mIdx]
              if c == 2 then
                if slot <= 2 then
                  card:ClearAllPoints()
                  card:SetPoint("TOPLEFT", col, "TOPLEFT", 0, slot == 1 and -46 or -158)
                end
                if slot > 2 then
                  match = nil
                end
              else
                card:ClearAllPoints()
                card:SetPoint("TOPLEFT", col, "TOPLEFT", 0, -18 - (slot - 1) * 56)
              end
              if match then
                card:Show()
                card.matchRound = rIdx
                card.matchIdx = mIdx
                local bye = match.resultType == "bye"
                local p1Text = match.p1 or (rIdx == 1 and "BYE" or "TBD")
                local p2Text = match.p2 or (rIdx == 1 and "BYE" or "TBD")
                card.p1:SetText(p1Text)
                card.p2:SetText(p2Text)
                local win1 = match.winner and match.p1 and match.winner == match.p1
                local win2 = match.winner and match.p2 and match.winner == match.p2
                if bye then
                  ColorLabel(card.p1, 0.62, 0.60, 0.55)
                  ColorLabel(card.p2, 0.62, 0.60, 0.55)
                  if card.tag then card.tag:SetText("Bye"); card.tag:Show(); ColorLabel(card.tag, 0.62, 0.60, 0.55) end
                elseif match.winner then
                  if win1 then
                    ColorLabel(card.p1, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3])
                    ColorLabel(card.p2, 0.45, 0.43, 0.40)
                  elseif win2 then
                    ColorLabel(card.p1, 0.45, 0.43, 0.40)
                    ColorLabel(card.p2, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3])
                  end
                  if card.tag then card.tag:SetText(""); card.tag:Hide() end
                else
                  ColorLabel(card.p1, match.p1 and C_TEXT[1] or C_MUTED[1], match.p1 and C_TEXT[2] or C_MUTED[2], match.p1 and C_TEXT[3] or C_MUTED[3])
                  ColorLabel(card.p2, match.p2 and C_TEXT[1] or C_MUTED[1], match.p2 and C_TEXT[2] or C_MUTED[2], match.p2 and C_TEXT[3] or C_MUTED[3])
                  if card.tag then
                    card.tag:SetText("Pending")
                    card.tag:Show()
                    ColorLabel(card.tag, 0.85, 0.72, 0.38)
                  end
                end
                PaintCheck(card.check1, win1 and not bye)
                PaintCheck(card.check2, win2 and not bye)
                if isCreator and match.winner and match.resultType ~= "bye" and (lg.status == "active" or lg.status == "finished") then
                  local key = lg.id .. ":" .. tostring(rIdx) .. ":" .. tostring(mIdx)
                  card.resetBtn:SetText(leagueConfirmResetKey == key and "Sure?" or "Reset")
                  card.resetBtn:Show()
                else
                  card.resetBtn:Hide()
                end
              else
                card.matchRound = nil
                card.matchIdx = nil
                card:Hide()
              end
            end
          else
            col:Hide()
          end
        end

        local left = bb.cols[1]
        local right = bb.cols[2]
        if left and left.links and right and right:IsShown() and left:IsShown() then
          local pairsAt = { {1, 2, 1}, {3, 4, 2} }
          local link = 1
          for pi = 1, #pairsAt do
            local a = left.cards[pairsAt[pi][1]]
            local b = left.cards[pairsAt[pi][2]]
            local dest = right.cards[pairsAt[pi][3]]
            if a and b and dest and a:IsShown() and b:IsShown() and dest:IsShown() then
              local y1 = -18 - (pairsAt[pi][1] - 1) * 56 - 25
              local y2 = -18 - (pairsAt[pi][2] - 1) * 56 - 25
              PlaceLink(left.links[link], 230, y1, 6, 1); link = link + 1
              PlaceLink(left.links[link], 230, y2, 6, 1); link = link + 1
              local top = math.min(y1, y2)
              PlaceLink(left.links[link], 236, top, 1, math.abs(y2 - y1)); link = link + 1
            end
          end
          -- horizontal from join to next column, drawn from left column origin
          link = 1
          for pi = 1, 2 do
            local dest = right.cards[pi]
            if dest and dest:IsShown() and left.cards[(pi - 1) * 2 + 1]:IsShown() then
              local yd = (pi == 1) and (-46 - 25) or (-158 - 25)
              -- find a hidden link
              while link <= #left.links and left.links[link]:IsShown() do
                link = link + 1
              end
              if link <= #left.links then
                PlaceLink(left.links[link], 236, yd, 6, 1)
                link = link + 1
              end
            end
          end
        end

        if pop then
          if st.popRound and st.popMatch then
            local rm = lg.rounds and lg.rounds[st.popRound]
            local match = rm and rm[st.popMatch]
            local entries = ns.GetLeagueMatchHistory and ns.GetLeagueMatchHistory(lg, st.popRound, st.popMatch) or {}
            local e = entries[#entries]
            local roundName = ns.LeagueRoundName and ns.LeagueRoundName(st.popRound, totalRounds) or ("Round " .. tostring(st.popRound))
            pop.title:SetText(roundName .. "  ·  Match " .. tostring(st.popMatch))
            local lines = {}
            if e then
              local c1 = (e.winner == e.p1) and e.winnerClass or e.loserClass
              local c2 = (e.winner == e.p2) and e.winnerClass or e.loserClass
              lines[1] = ColorName(e.p1 or "?", c1) .. "  vs  " .. ColorName(e.p2 or "?", c2)
              lines[2] = "Winner: " .. tostring(e.winner or "")
              lines[3] = "Ended: " .. EndedText(e.outcome)
              lines[4] = ns.FormatTime and ns.FormatTime(e.stamp) or tostring(e.stamp or "")
              lines[5] = ReportedByText(e)
              lines[6] = e.reset and "Reset by the creator" or "Decided"
              if #entries > 1 then
                lines[6] = lines[6] .. "  ·  " .. tostring(#entries) .. " results kept"
              end
            elseif match then
              lines[1] = tostring(match.p1 or (st.popRound == 1 and "BYE" or "TBD")) .. "  vs  " .. tostring(match.p2 or (st.popRound == 1 and "BYE" or "TBD"))
              if match.resultType == "bye" then
                lines[2] = "Bye"
              elseif match.winner then
                lines[2] = "Winner: " .. tostring(match.winner)
                lines[3] = "Ended: " .. EndedText(match.resultType)
              else
                lines[2] = "Pending"
              end
            else
              lines[1] = "No match"
            end
            for i = 1, #pop.lines do
              pop.lines[i]:SetText(lines[i] or "")
            end
            pop:Show()
          else
            pop:Hide()
          end
        end
      end
      return
    end
  end

  -- Default: LIST VIEW
  panel.createView:Hide()
  panel.detailView:Hide()
  panel.listView:Show()
  local lv = panel.listView
  local list = ns.GetLeaguesList and ns.GetLeaguesList() or {}
  lv.countLabel:SetText(tostring(#list) .. " / " .. tostring(ns.MAX_LEAGUES or 10) .. " saved")
  if #list == 0 then
    lv.empty:Show()
  else
    lv.empty:Hide()
  end
  local st = LeagueUI()
  local maxList = math.max(0, #list - #lv.rows)
  if (st.listOff or 0) > maxList then st.listOff = maxList end
  leagueListOffset = st.listOff or 0
  if lv.prevBtn then
    if #list > #lv.rows then
      lv.prevBtn:Show(); lv.nextBtn:Show()
      lv.pageLabel:SetText(tostring(leagueListOffset + 1) .. "-" .. tostring(math.min(#list, leagueListOffset + #lv.rows)) .. " of " .. tostring(#list))
    else
      lv.prevBtn:Hide(); lv.nextBtn:Hide()
      lv.pageLabel:SetText("")
    end
  end
  for i = 1, #lv.rows do
    local row = lv.rows[i]
    local lg = list[leagueListOffset + i]
    if lg then
      row.leagueId = lg.id
      row.nameText:SetText(lg.name or "League")
      local isCreator = ns.IsLeagueCreator and ns.IsLeagueCreator(lg) or false
      local meta = tostring(#(lg.players or {})) .. " players  ·  " .. (isCreator and "Creator" or ("Creator: " .. tostring(lg.creator)))
      if not isCreator and lg.syncedAt then
        meta = meta .. "  ·  Synced " .. (ns.FormatTimeAgo and ns.FormatTimeAgo(lg.syncedAt) or "")
      end
      row.metaText:SetText(meta)
      row.statusText:SetText(ns.LeagueStatusText and ns.LeagueStatusText(lg) or tostring(lg.status))
      row:Show()
    else
      row.leagueId = nil
      row:Hide()
    end
  end
end


-- 0.9.2 fades. Prefer AnimationGroup alpha, and fall back to a short OnUpdate fade.
-- Every animation call is wrapped in pcall so a missing API never blocks the window.
ns.FadeUI = function(frame, toAlpha, duration, hideAfter)
  if not frame then
    return
  end
  duration = duration or 0.15
  local animated = false
  pcall(function()
    if not (frame.CreateAnimationGroup and frame.SetAlpha) then
      return
    end
    if not frame._fadeGroup then
      frame._fadeGroup = frame:CreateAnimationGroup()
      frame._fadeAnim = frame._fadeGroup:CreateAnimation("Alpha")
    end
    if not frame._fadeGroup or not frame._fadeAnim then
      return
    end
    if frame._fadeGroup.Stop then
      frame._fadeGroup:Stop()
    end
    frame._fadeAnim:SetDuration(duration)
    local from = 1
    if frame.GetAlpha then
      from = frame:GetAlpha() or 1
    end
    if frame._fadeAnim.SetFromAlpha then
      frame._fadeAnim:SetFromAlpha(from)
      frame._fadeAnim:SetToAlpha(toAlpha)
    elseif frame._fadeAnim.SetChange then
      frame._fadeAnim:SetChange(toAlpha - from)
    end
    frame._fadeHideAfter = hideAfter and true or false
    frame._fadeGroup:SetScript("OnFinished", function()
      if frame.SetAlpha then
        frame:SetAlpha(toAlpha)
      end
      if frame._fadeHideAfter then
        frame._fadeHideAfter = false
        frame:Hide()
        if frame.SetAlpha then
          frame:SetAlpha(1)
        end
      end
    end)
    frame._fadeGroup:Play()
    animated = true
  end)
  if animated then
    return
  end
  pcall(function()
    if not frame.SetAlpha then
      if hideAfter then
        frame:Hide()
      end
      return
    end
    local from = 1
    if frame.GetAlpha then
      from = frame:GetAlpha() or 1
    end
    frame._fadeManual = {
      from = from,
      to = toAlpha,
      t = 0,
      dur = duration,
      hideAfter = hideAfter and true or false,
    }
  end)
end

ns.StepFadeUI = function(frame, elapsed)
  local fade = frame and frame._fadeManual
  if not fade or not frame.SetAlpha then
    return
  end
  fade.t = fade.t + (elapsed or 0)
  local pct = 1
  if fade.dur and fade.dur > 0 then
    pct = math.min(1, fade.t / fade.dur)
  end
  frame:SetAlpha(fade.from + (fade.to - fade.from) * pct)
  if pct >= 1 then
    frame._fadeManual = nil
    if fade.hideAfter then
      frame:Hide()
      frame:SetAlpha(1)
    end
  end
end

ns.FadeInUI = function(frame)
  if not frame or not frame.SetAlpha then
    return
  end
  pcall(frame.SetAlpha, frame, 0)
  ns.FadeUI(frame, 1, 0.15, false)
end

ns._uiAddonName = addonName
