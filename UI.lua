-- DuelBook UI.lua
-- Step 4: one movable window.
--   Tab "Public Ladder": top 50 by rating, plus the last 20 duels underneath
--   Tab "Rated": placeholder only
--
-- 1.12-style CreateFrame code. No C_Timer. No BackdropTemplate.
-- SetBackdrop is used only if the frame already has that method.

local addonName, ns = ...

local FRAME_NAME = "DuelBookMainFrame"
local LADDER_ROWS = 8
local RECENT_ROWS = 6
local ROW_HEIGHT = 18

local currentTab = "ladder"
local uiReady = false

local function CreateSafeFrame(frameType, name, parent, template)
  if template then
    local ok, frame = pcall(CreateFrame, frameType, name, parent, template)
    if ok and frame then
      return frame
    end
  end
  return CreateFrame(frameType, name, parent)
end

local function PaintFrame(frame)
  local painted = false
  if frame.SetBackdrop then
    local ok = pcall(frame.SetBackdrop, frame, {
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true,
      tileSize = 32,
      edgeSize = 32,
      insets = { left = 8, right = 8, top = 8, bottom = 8 },
    })
    painted = ok and true or false
  end
  if not painted and frame.CreateTexture then
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(frame)
    bg:SetTexture(0, 0, 0, 0.85)
  end
end

local function MakeLabel(parent, fontObject, size)
  local label = parent:CreateFontString(nil, "OVERLAY")
  if fontObject and label.SetFontObject then
    label:SetFontObject(fontObject)
  elseif label.SetFont then
    label:SetFont("Fonts\\FRIZQT__.TTF", size or 12)
  end
  if label.SetJustifyH then
    label:SetJustifyH("LEFT")
  end
  return label
end

local function MakeButton(parent, text, width, height)
  local button
  local ok, created = pcall(CreateFrame, "Button", nil, parent, "UIPanelButtonTemplate")
  if ok and created then
    button = created
  else
    button = CreateFrame("Button", nil, parent)
  end
  button:SetWidth(width)
  button:SetHeight(height)
  if button.SetText then
    button:SetText(text)
  end
  return button
end

-- "3m ago" style text. Falls back to the clock time if needed.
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
    return "no rating change"
  end
  if duel.winnerDelta == nil then
    return ""
  end
  local win = duel.winnerDelta
  local lose = duel.loserDelta or 0
  local winText = (win >= 0 and "+" or "") .. tostring(win)
  local loseText = (lose >= 0 and "+" or "") .. tostring(lose)
  return winText .. " / " .. loseText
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

local function ClearLadderRow(row)
  row.col1:SetText("")
  row.col2:SetText("")
  row.col3:SetText("")
  row.col4:SetText("")
  row.col5:SetText("")
  row:Hide()
end

local function ShowPublicLadder(frame)
  frame.ladderTitle:Show()
  frame.recentTitle:Show()
  frame.ratedText:Hide()
  frame.scroll:Show()

  local list = ns.GetPublicLadder and ns.GetPublicLadder() or {}
  local offset = 0
  if FauxScrollFrame_GetOffset and frame.scroll then
    offset = FauxScrollFrame_GetOffset(frame.scroll) or 0
  end
  if FauxScrollFrame_Update and frame.scroll then
    FauxScrollFrame_Update(frame.scroll, #list, LADDER_ROWS, ROW_HEIGHT)
  end

  if #list == 0 then
    frame.emptyText:SetText("No rated players yet.")
    frame.emptyText:Show()
  else
    frame.emptyText:Hide()
  end

  for i = 1, LADDER_ROWS do
    local row = frame.ladderRows[i]
    local data = list[offset + i]
    if data then
      row.col1:SetText(tostring(data.rank))
      row.col2:SetText(tostring(data.name))
      row.col3:SetText(tostring(data.wins))
      row.col4:SetText(tostring(data.losses))
      row.col5:SetText(tostring(data.rating))
      row:Show()
    else
      ClearLadderRow(row)
    end
  end

  local recent = ns.GetRecentDuels and ns.GetRecentDuels(20) or {}
  local recentOffset = 0
  if FauxScrollFrame_GetOffset and frame.recentScroll then
    recentOffset = FauxScrollFrame_GetOffset(frame.recentScroll) or 0
  end
  if FauxScrollFrame_Update and frame.recentScroll then
    FauxScrollFrame_Update(frame.recentScroll, #recent, RECENT_ROWS, ROW_HEIGHT)
  end
  for i = 1, RECENT_ROWS do
    local row = frame.recentRows[i]
    local duel = recent[recentOffset + i]
    if duel then
      local winner = tostring(duel.winner or "")
      if duel.isTest then
        winner = winner .. " [fake]"
      elseif duel.test then
        winner = winner .. " [test]"
      end
      row.col1:SetText(winner)
      row.col2:SetText(tostring(duel.loser or ""))
      row.col3:SetText(ns.FormatTimeAgo(duel.serverTime))
      row.col4:SetText(DeltaText(duel))
      row:Show()
    else
      row.col1:SetText("")
      row.col2:SetText("")
      row.col3:SetText("")
      row.col4:SetText("")
      row:Hide()
    end
  end
end

local function ShowRatedPlaceholder(frame)
  frame.ladderTitle:Hide()
  frame.recentTitle:Hide()
  frame.scroll:Hide()
  if frame.recentScroll then
    frame.recentScroll:Hide()
  end
  frame.emptyText:Hide()
  for i = 1, LADDER_ROWS do
    ClearLadderRow(frame.ladderRows[i])
  end
  for i = 1, RECENT_ROWS do
    frame.recentRows[i]:Hide()
  end
  frame.ratedText:SetText("Coming in a later step")
  frame.ratedText:Show()
end

function ns.RefreshUI()
  local frame = ns.mainFrame
  if not frame then
    return
  end

  if ns.TEST_SEASON then
    frame.seasonText:SetText("Test season: ratings will reset at release")
    frame.seasonText:Show()
  else
    frame.seasonText:SetText("")
    frame.seasonText:Hide()
  end

  if currentTab == "rated" then
    ShowRatedPlaceholder(frame)
  else
    if frame.recentScroll then
      frame.recentScroll:Show()
    end
    ShowPublicLadder(frame)
  end
end

local function SelectTab(tabName)
  currentTab = tabName
  ns.RefreshUI()
end

-- Place the minimap button on a circle around the minimap.
local function PlaceMinimapButton(button, angle)
  local rad = math.rad(angle or 45)
  local x = math.cos(rad) * 80
  local y = math.sin(rad) * 80
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function InitMinimapButton()
  if ns.minimapButton or not Minimap then
    return
  end

  local button = CreateFrame("Button", "DuelBookMinimapButton", Minimap)
  button:SetWidth(32)
  button:SetHeight(32)
  button:SetFrameStrata("MEDIUM")
  button:EnableMouse(true)
  button:RegisterForDrag("LeftButton")
  button:SetMovable(true)

  local icon = button:CreateTexture(nil, "BACKGROUND")
  icon:SetWidth(20)
  icon:SetHeight(20)
  icon:SetPoint("CENTER", button, "CENTER", 0, 0)
  icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")

  local border = button:CreateTexture(nil, "OVERLAY")
  border:SetWidth(52)
  border:SetHeight(52)
  border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

  button:SetScript("OnClick", function()
    if ns.RunQueuedWhoFromClick then
      ns.RunQueuedWhoFromClick()
    end
    ns.ToggleMainWindow()
  end)

  button:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      px = px / scale
      py = py / scale
      local angle = math.deg(math.atan2(py - my, px - mx))
      if ns.db and ns.db.settings then
        ns.db.settings.minimapAngle = angle
      end
      PlaceMinimapButton(self, angle)
    end)
  end)
  button:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
  end)

  local angle = 45
  if ns.db and ns.db.settings and ns.db.settings.minimapAngle then
    angle = ns.db.settings.minimapAngle
  end
  PlaceMinimapButton(button, angle)
  ns.minimapButton = button
end

function ns.InitUI()
  if uiReady and ns.mainFrame then
    InitMinimapButton()
    return ns.mainFrame
  end

  local frame = CreateSafeFrame("Frame", FRAME_NAME, UIParent)
  frame:SetWidth(480)
  frame:SetHeight(520)
  RestoreWindowPosition(frame)
  frame:SetFrameStrata("DIALOG")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self)
    self:StartMoving()
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SaveWindowPosition(self)
  end)
  frame:SetScript("OnMouseDown", function()
    if ns.RunQueuedWhoFromClick then
      ns.RunQueuedWhoFromClick()
    end
  end)
  frame:Hide()
  PaintFrame(frame)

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

  frame.title = MakeLabel(frame, GameFontNormalLarge or GameFontNormal, 14)
  frame.title:SetPoint("TOP", frame, "TOP", 0, -16)
  frame.title:SetText("DuelBook")

  frame.seasonText = MakeLabel(frame, GameFontHighlightSmall or GameFontNormalSmall or GameFontNormal, 11)
  frame.seasonText:SetPoint("TOP", frame.title, "BOTTOM", 0, -6)
  frame.seasonText:SetText("Test season: ratings will reset at release")

  local close = MakeButton(frame, "X", 24, 24)
  close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -12)
  close:SetScript("OnClick", function()
    frame:Hide()
  end)

  frame.tabLadder = MakeButton(frame, "Public Ladder", 130, 22)
  frame.tabLadder:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -58)
  frame.tabLadder:SetScript("OnClick", function()
    SelectTab("ladder")
  end)

  frame.tabRated = MakeButton(frame, "Rated", 90, 22)
  frame.tabRated:SetPoint("LEFT", frame.tabLadder, "RIGHT", 8, 0)
  frame.tabRated:SetScript("OnClick", function()
    SelectTab("rated")
  end)

  frame.ladderTitle = MakeLabel(frame, GameFontNormalSmall or GameFontNormal, 11)
  frame.ladderTitle:SetPoint("TOPLEFT", frame, "TOPLEFT", 22, -88)
  frame.ladderTitle:SetText("Rank   Name                         W    L    Rating")

  -- Faux scroll frame is the 1.12 way to show more rows than fit.
  local scroll = CreateSafeFrame("ScrollFrame", "DuelBookLadderScroll", frame, "FauxScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -108)
  scroll:SetWidth(420)
  scroll:SetHeight(LADDER_ROWS * ROW_HEIGHT)
  scroll:SetScript("OnVerticalScroll", function(self, offset)
    if FauxScrollFrame_OnVerticalScroll then
      FauxScrollFrame_OnVerticalScroll(self, offset, ROW_HEIGHT, function()
        ns.RefreshUI()
      end)
    end
  end)
  frame.scroll = scroll

  frame.ladderRows = {}
  for i = 1, LADDER_ROWS do
    local row = CreateFrame("Frame", nil, frame)
    row:SetWidth(420)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", 22, -108 - ((i - 1) * ROW_HEIGHT))
    row.col1 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col1:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.col1:SetWidth(40)
    row.col2 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col2:SetPoint("LEFT", row, "LEFT", 44, 0)
    row.col2:SetWidth(180)
    row.col3 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col3:SetPoint("LEFT", row, "LEFT", 230, 0)
    row.col3:SetWidth(30)
    row.col4 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col4:SetPoint("LEFT", row, "LEFT", 262, 0)
    row.col4:SetWidth(30)
    row.col5 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col5:SetPoint("LEFT", row, "LEFT", 300, 0)
    row.col5:SetWidth(70)
    frame.ladderRows[i] = row
  end

  frame.recentTitle = MakeLabel(frame, GameFontNormal or GameFontNormalSmall, 12)
  frame.recentTitle:SetPoint("TOPLEFT", frame, "TOPLEFT", 22, -270)
  frame.recentTitle:SetText("Recent Duels (last 20)")

  local recentScroll = CreateSafeFrame("ScrollFrame", "DuelBookRecentScroll", frame, "FauxScrollFrameTemplate")
  recentScroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -292)
  recentScroll:SetWidth(420)
  recentScroll:SetHeight(RECENT_ROWS * ROW_HEIGHT)
  recentScroll:SetScript("OnVerticalScroll", function(self, offset)
    if FauxScrollFrame_OnVerticalScroll then
      FauxScrollFrame_OnVerticalScroll(self, offset, ROW_HEIGHT, function()
        ns.RefreshUI()
      end)
    end
  end)
  frame.recentScroll = recentScroll

  frame.recentRows = {}
  for i = 1, RECENT_ROWS do
    local row = CreateFrame("Frame", nil, frame)
    row:SetWidth(440)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", 22, -292 - ((i - 1) * ROW_HEIGHT))
    row.col1 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 11)
    row.col1:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.col1:SetWidth(130)
    row.col2 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 11)
    row.col2:SetPoint("LEFT", row, "LEFT", 132, 0)
    row.col2:SetWidth(120)
    row.col3 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 11)
    row.col3:SetPoint("LEFT", row, "LEFT", 254, 0)
    row.col3:SetWidth(70)
    row.col4 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 11)
    row.col4:SetPoint("LEFT", row, "LEFT", 326, 0)
    row.col4:SetWidth(110)
    frame.recentRows[i] = row
  end

  frame.emptyText = MakeLabel(frame, GameFontHighlight or GameFontNormal, 12)
  frame.emptyText:SetPoint("TOPLEFT", frame, "TOPLEFT", 22, -130)
  frame.emptyText:Hide()

  frame.ratedText = MakeLabel(frame, GameFontNormal or GameFontHighlight, 13)
  frame.ratedText:SetPoint("CENTER", frame, "CENTER", 0, 10)
  frame.ratedText:SetText("Coming in a later step")
  frame.ratedText:Hide()

  ns.mainFrame = frame
  uiReady = true
  InitMinimapButton()
  ns.RefreshUI()
  return frame
end

function ns.ToggleMainWindow()
  local frame = ns.InitUI()
  if frame:IsShown() then
    frame:Hide()
  else
    RestoreWindowPosition(frame)
    ns.RefreshUI()
    frame:Show()
  end
end

ns._uiAddonName = addonName
