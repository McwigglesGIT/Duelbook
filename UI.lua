-- DuelBook UI.lua
-- Step 3: one movable window with two tabs.
--   Leaderboard: rank, name, wins, losses, rating, highest rating first
--   Recent Duels: last 20 saved duels, newest first
--
-- Built with CreateFrame and Blizzard fonts. No retail-only APIs.
-- BackdropTemplate and SetBackdrop are used only if the client has them.

local addonName, ns = ...

local FRAME_NAME = "DuelBookMainFrame"
local PAGE_SIZE = 8
local ROW_HEIGHT = 20

local currentTab = "leaderboard"
local currentPage = 1
local uiReady = false

-- Create a frame, and ask for BackdropTemplate only when that mixin exists.
local function CreateSafeFrame(frameType, name, parent)
  if BackdropTemplateMixin then
    local ok, frame = pcall(CreateFrame, frameType, name, parent, "BackdropTemplate")
    if ok and frame then
      return frame
    end
  end
  return CreateFrame(frameType, name, parent)
end

-- Paint a simple dialog-style background if the client allows it.
-- If neither SetBackdrop nor BackdropTemplate works, draw plain textures instead.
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
    frame.duelBookBg = bg
  end
end

-- Make a font string, using a Blizzard font object when it exists.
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

-- Make a button. UIPanelButtonTemplate is old and widely available; if it
-- fails, a plain Button is used instead.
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

-- How many pages are needed for `count` rows.
local function PageCount(count)
  if count <= 0 then
    return 1
  end
  return math.ceil(count / PAGE_SIZE)
end

-- Keep the current page inside the valid range.
local function ClampPage(count)
  local pages = PageCount(count)
  if currentPage < 1 then
    currentPage = 1
  end
  if currentPage > pages then
    currentPage = pages
  end
  return pages
end

-- Short time text for a saved duel.
local function DuelTimeText(duel)
  if duel and duel.serverTime then
    return ns.FormatTime(duel.serverTime)
  end
  return ""
end

-- Fill one unused row with empty text.
local function ClearRow(row)
  row.col1:SetText("")
  row.col2:SetText("")
  row.col3:SetText("")
  row.col4:SetText("")
  row.col5:SetText("")
  row:Hide()
end

-- Place the five columns for the leaderboard layout.
local function LayoutLeaderboardColumns(frame)
  frame.header1:SetWidth(50)
  frame.header2:SetWidth(170)
  frame.header3:SetWidth(30)
  frame.header4:SetWidth(30)
  frame.header5:SetWidth(80)
  frame.header2:SetPoint("TOPLEFT", frame, "TOPLEFT", 74, -90)
  frame.header3:SetPoint("TOPLEFT", frame, "TOPLEFT", 250, -90)
  frame.header4:SetPoint("TOPLEFT", frame, "TOPLEFT", 282, -90)
  frame.header5:SetPoint("TOPLEFT", frame, "TOPLEFT", 320, -90)
  for i = 1, PAGE_SIZE do
    local row = frame.rows[i]
    row.col1:SetWidth(50)
    row.col2:SetWidth(170)
    row.col3:SetWidth(30)
    row.col4:SetWidth(30)
    row.col5:SetWidth(80)
    row.col2:SetPoint("LEFT", row, "LEFT", 52, 0)
    row.col3:SetPoint("LEFT", row, "LEFT", 228, 0)
    row.col4:SetPoint("LEFT", row, "LEFT", 260, 0)
    row.col5:SetPoint("LEFT", row, "LEFT", 298, 0)
  end
end

-- Place the columns for the recent-duels layout: winner, loser, time.
local function LayoutRecentColumns(frame)
  frame.header1:SetWidth(150)
  frame.header2:SetWidth(150)
  frame.header3:SetWidth(1)
  frame.header4:SetWidth(1)
  frame.header5:SetWidth(120)
  frame.header2:SetPoint("TOPLEFT", frame, "TOPLEFT", 176, -90)
  frame.header5:SetPoint("TOPLEFT", frame, "TOPLEFT", 330, -90)
  for i = 1, PAGE_SIZE do
    local row = frame.rows[i]
    row.col1:SetWidth(150)
    row.col2:SetWidth(150)
    row.col3:SetWidth(1)
    row.col4:SetWidth(1)
    row.col5:SetWidth(120)
    row.col2:SetPoint("LEFT", row, "LEFT", 154, 0)
    row.col5:SetPoint("LEFT", row, "LEFT", 308, 0)
  end
end

-- Draw the leaderboard page.
local function ShowLeaderboard(frame)
  LayoutLeaderboardColumns(frame)
  frame.header1:SetText("Rank")
  frame.header2:SetText("Name")
  frame.header3:SetText("W")
  frame.header4:SetText("L")
  frame.header5:SetText("Rating")

  local list = ns.GetLeaderboard and ns.GetLeaderboard() or {}
  local pages = ClampPage(#list)
  local startIndex = (currentPage - 1) * PAGE_SIZE + 1

  if #list == 0 then
    frame.emptyText:SetText("No rated players yet.")
    frame.emptyText:Show()
  else
    frame.emptyText:Hide()
  end

  for i = 1, PAGE_SIZE do
    local row = frame.rows[i]
    local data = list[startIndex + i - 1]
    if data then
      row.col1:SetText(tostring(data.rank))
      row.col2:SetText(tostring(data.name))
      row.col3:SetText(tostring(data.wins))
      row.col4:SetText(tostring(data.losses))
      row.col5:SetText(tostring(data.rating))
      row:Show()
    else
      ClearRow(row)
    end
  end

  frame.pageText:SetText("Page " .. currentPage .. " / " .. pages)
end

-- Draw the recent-duels page. At most the last 20 saved duels are listed.
local function ShowRecentDuels(frame)
  LayoutRecentColumns(frame)
  frame.header1:SetText("Winner")
  frame.header2:SetText("Loser")
  frame.header3:SetText("")
  frame.header4:SetText("")
  frame.header5:SetText("Time")

  local list = ns.GetRecentDuels and ns.GetRecentDuels(20) or {}
  local pages = ClampPage(#list)
  local startIndex = (currentPage - 1) * PAGE_SIZE + 1

  if #list == 0 then
    frame.emptyText:SetText("No duels saved yet.")
    frame.emptyText:Show()
  else
    frame.emptyText:Hide()
  end

  for i = 1, PAGE_SIZE do
    local row = frame.rows[i]
    local duel = list[startIndex + i - 1]
    if duel then
      local winner = tostring(duel.winner or "")
      if duel.isTest then
        winner = winner .. " [fake]"
      elseif duel.test then
        winner = winner .. " [test]"
      end
      row.col1:SetText(winner)
      row.col2:SetText(tostring(duel.loser or ""))
      row.col3:SetText("")
      row.col4:SetText("")
      row.col5:SetText(DuelTimeText(duel))
      row:Show()
    else
      ClearRow(row)
    end
  end

  frame.pageText:SetText("Page " .. currentPage .. " / " .. pages)
end

-- Redraw whichever tab is open. Safe to call when the window is hidden.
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

  if currentTab == "recent" then
    ShowRecentDuels(frame)
  else
    ShowLeaderboard(frame)
  end
end

-- Switch tabs and start again at page 1.
local function SelectTab(tabName)
  currentTab = tabName
  currentPage = 1
  ns.RefreshUI()
end

-- Build the window once. Later calls reuse the same frame.
function ns.InitUI()
  if uiReady and ns.mainFrame then
    return ns.mainFrame
  end

  local frame = CreateSafeFrame("Frame", FRAME_NAME, UIParent)
  frame:SetWidth(460)
  frame:SetHeight(360)
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  frame:SetFrameStrata("DIALOG")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self)
    self:StartMoving()
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
  end)
  frame:Hide()
  PaintFrame(frame)

  -- Escape closes any frame named in UISpecialFrames.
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
  frame.closeButton = close

  frame.tabLeaderboard = MakeButton(frame, "Leaderboard", 120, 22)
  frame.tabLeaderboard:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -58)
  frame.tabLeaderboard:SetScript("OnClick", function()
    SelectTab("leaderboard")
  end)

  frame.tabRecent = MakeButton(frame, "Recent Duels", 120, 22)
  frame.tabRecent:SetPoint("LEFT", frame.tabLeaderboard, "RIGHT", 8, 0)
  frame.tabRecent:SetScript("OnClick", function()
    SelectTab("recent")
  end)

  local headerY = -90
  frame.header1 = MakeLabel(frame, GameFontNormalSmall or GameFontNormal, 11)
  frame.header1:SetPoint("TOPLEFT", frame, "TOPLEFT", 22, headerY)
  frame.header1:SetWidth(50)
  frame.header2 = MakeLabel(frame, GameFontNormalSmall or GameFontNormal, 11)
  frame.header2:SetPoint("TOPLEFT", frame, "TOPLEFT", 74, headerY)
  frame.header2:SetWidth(150)
  frame.header3 = MakeLabel(frame, GameFontNormalSmall or GameFontNormal, 11)
  frame.header3:SetPoint("TOPLEFT", frame, "TOPLEFT", 230, headerY)
  frame.header3:SetWidth(30)
  frame.header4 = MakeLabel(frame, GameFontNormalSmall or GameFontNormal, 11)
  frame.header4:SetPoint("TOPLEFT", frame, "TOPLEFT", 262, headerY)
  frame.header4:SetWidth(30)
  frame.header5 = MakeLabel(frame, GameFontNormalSmall or GameFontNormal, 11)
  frame.header5:SetPoint("TOPLEFT", frame, "TOPLEFT", 300, headerY)
  frame.header5:SetWidth(140)

  frame.rows = {}
  for i = 1, PAGE_SIZE do
    local row = CreateFrame("Frame", nil, frame)
    row:SetWidth(420)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", 22, headerY - 8 - (i * ROW_HEIGHT))

    row.col1 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col1:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.col1:SetWidth(50)
    row.col2 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col2:SetPoint("LEFT", row, "LEFT", 52, 0)
    row.col2:SetWidth(150)
    row.col3 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col3:SetPoint("LEFT", row, "LEFT", 208, 0)
    row.col3:SetWidth(30)
    row.col4 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col4:SetPoint("LEFT", row, "LEFT", 240, 0)
    row.col4:SetWidth(30)
    row.col5 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col5:SetPoint("LEFT", row, "LEFT", 278, 0)
    row.col5:SetWidth(140)

    frame.rows[i] = row
  end

  frame.emptyText = MakeLabel(frame, GameFontHighlight or GameFontNormal, 12)
  frame.emptyText:SetPoint("CENTER", frame, "CENTER", 0, 10)
  frame.emptyText:Hide()

  frame.prevButton = MakeButton(frame, "Prev", 70, 22)
  frame.prevButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 18, 16)
  frame.prevButton:SetScript("OnClick", function()
    currentPage = currentPage - 1
    ns.RefreshUI()
  end)

  frame.nextButton = MakeButton(frame, "Next", 70, 22)
  frame.nextButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -18, 16)
  frame.nextButton:SetScript("OnClick", function()
    currentPage = currentPage + 1
    ns.RefreshUI()
  end)

  frame.pageText = MakeLabel(frame, GameFontNormalSmall or GameFontNormal, 11)
  frame.pageText:SetPoint("BOTTOM", frame, "BOTTOM", 0, 20)
  if frame.pageText.SetJustifyH then
    frame.pageText:SetJustifyH("CENTER")
  end

  -- Mouse wheel changes page when the client supports it.
  if frame.EnableMouseWheel then
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta)
      if delta > 0 then
        currentPage = currentPage - 1
      else
        currentPage = currentPage + 1
      end
      ns.RefreshUI()
    end)
  end

  ns.mainFrame = frame
  uiReady = true
  ns.RefreshUI()
  return frame
end

-- /duelbook show opens the window, or closes it if it is already open.
function ns.ToggleMainWindow()
  local frame = ns.InitUI()
  if frame:IsShown() then
    frame:Hide()
  else
    currentPage = 1
    ns.RefreshUI()
    frame:Show()
  end
end

ns._uiAddonName = addonName
