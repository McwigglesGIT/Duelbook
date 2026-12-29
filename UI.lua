-- DuelBook UI.lua
-- Step 5: polished window.
-- Step 5b: solid black PvP-style backdrop.
-- Rated tab: daily sign-up list, challenges, matchmaking, and the rated leaderboard.
-- Layout takes booking-list ideas only: one large action button and live status.
--
-- Panels use CreateTexture solid fills and border pieces only.
-- SetBackdrop is not called on plain frames. BackdropTemplate is not used.
-- That keeps one paint path on both 1.12-style frames and Forever's modern UI.

local addonName, ns = ...

local FRAME_NAME = "DuelBookMainFrame"
local POPUP_NAME = "DuelBookChallengePopup"
local LADDER_ROWS = 8
local RECENT_ROWS = 6
local SIGNUP_ROWS = 5
local RATED_LADDER_ROWS = 4
local RATED_RECENT_ROWS = 3
local ROW_HEIGHT = 18
local CARD_HEIGHT = 22

local currentTab = "ladder"
local uiReady = false

ns.backdropStatus = {
  path = "not built yet",
  nativeSetBackdrop = false,
  mixinPresent = false,
  textures = {},
}

local pendingPopupId = nil
local InitChallengePopup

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

local function CreateSafeFrame(frameType, name, parent, template)
  -- FauxScrollFrameTemplate is still allowed. BackdropTemplate is not used.
  if template and template ~= "BackdropTemplate" then
    local ok, frame = pcall(CreateFrame, frameType, name, parent, template)
    if ok and frame then
      return frame
    end
  end
  return CreateFrame(frameType, name, parent)
end

-- Record whether a named texture path actually loaded.
local function NoteTexture(path, loaded)
  ns.backdropStatus.textures[path] = loaded and true or false
end

-- Solid colour. Modern clients need SetColorTexture. 1.12 uses SetTexture(r,g,b,a).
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
    -- Last resort: a white fill tinted with vertex colour.
    pcall(tex.SetTexture, tex, "Interface\\Buttons\\WHITE8X8")
    if tex.SetVertexColor then
      pcall(tex.SetVertexColor, tex, r, g, b, a)
    end
  end
end

-- True when the path loaded. A missing file must not stay as a green square.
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

-- Paint a texture, or a solid colour if the path is missing.
local function PaintTexture(tex, path, r, g, b, a)
  if not tex then
    return false
  end
  if path and TextureLoaded(tex, path) then
    return true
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

local function PickBorderPath()
  local paths = {
    "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
    "Interface\\DialogFrame\\UI-DialogBox-Border",
    "Interface\\Tooltips\\UI-Tooltip-Border",
  }
  return paths
end

-- Draw a manual gold/dark border so the panel still has edges without SetBackdrop.
local function DrawManualBorder(frame)
  if not frame.CreateTexture then
    return
  end
  if frame.manualBorder then
    return
  end
  frame.manualBorder = {}
  local borderPath = nil
  local probe = frame:CreateTexture(nil, "BORDER")
  local paths = PickBorderPath()
  for i = 1, #paths do
    if TextureLoaded(probe, paths[i]) then
      borderPath = paths[i]
      break
    end
  end
  probe:Hide()

  local width = 520
  local height = 680
  if frame.GetWidth then
    width = frame:GetWidth() or width
  end
  if frame.GetHeight then
    height = frame:GetHeight() or height
  end
  local thick = 12
  if width < 80 or height < 80 then
    thick = 4
  end

  local function Edge(point, rel, x, y, w, h)
    local tex = frame:CreateTexture(nil, "BORDER")
    tex:SetPoint(point, frame, rel, x, y)
    tex:SetWidth(w)
    tex:SetHeight(h)
    if not (borderPath and TextureLoaded(tex, borderPath)) then
      SetSolid(tex, 0.82, 0.66, 0.18, 1)
    elseif tex.SetVertexColor then
      pcall(tex.SetVertexColor, tex, 1, 0.86, 0.35, 1)
    end
    frame.manualBorder[#frame.manualBorder + 1] = tex
  end

  Edge("TOPLEFT", "TOPLEFT", 0, 0, width, thick)
  Edge("BOTTOMLEFT", "BOTTOMLEFT", 0, 0, width, thick)
  Edge("TOPLEFT", "TOPLEFT", 0, 0, thick, height)
  Edge("TOPRIGHT", "TOPRIGHT", 0, 0, thick, height)
end

local function PaintFrame(frame)
  -- Always draw an opaque black fill first. Alpha stays near 1 so the panel
  -- cannot look transparent even if a later backdrop call fails.
  if frame.CreateTexture and not frame.fallbackBg then
    frame.fallbackBg = Solid(frame, "BACKGROUND", 0, 0, 0, 0.96)
  elseif frame.fallbackBg then
    SetSolid(frame.fallbackBg, 0, 0, 0, 0.96)
  end

  -- Record whether the old APIs exist, but do not call them.
  ns.backdropStatus.nativeSetBackdrop = frame and frame.SetBackdrop and true or false
  ns.backdropStatus.mixinPresent = BackdropTemplateMixin and true or false
  ns.backdropStatus.path = "manual textures"

  -- Manual fill and border are the only paint path.
  DrawManualBorder(frame)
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
end

-- /duelbook debug already calls PrintWhoDebug. Add the backdrop report there
-- so Core.lua does not need a change.
do
  local previousWhoDebug = ns.PrintWhoDebug
  function ns.PrintWhoDebug()
    if previousWhoDebug then
      previousWhoDebug()
    end
    ns.PrintBackdropDebug()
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
  local button = CreateFrame("Button", nil, parent)
  button:SetWidth(width)
  button:SetHeight(height)
  if button.CreateTexture then
    button.bg = button:CreateTexture(nil, "BACKGROUND")
    button.bg:SetAllPoints(button)
    PaintTexture(button.bg, "Interface\\Tooltips\\UI-Tooltip-Background", 0.08, 0.06, 0.04, 1)
    if button.bg.SetVertexColor then
      pcall(button.bg.SetVertexColor, button.bg, 0.15, 0.12, 0.08, 1)
    end
  end
  button.label = MakeLabel(button, GameFontNormalSmall or GameFontNormal, 12)
  button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
  if button.label.SetJustifyH then
    button.label:SetJustifyH("CENTER")
  end
  button.label:SetText(text or "")
  function button:SetText(value)
    self.label:SetText(value or "")
  end
  function button:GetText()
    return self.label:GetText()
  end
  return button
end

local function ClassRGB(classFile)
  if not classFile then
    return 1, 0.82, 0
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
  return 1, 0.82, 0
end

local function ColorLabel(label, r, g, b)
  if label and label.SetTextColor then
    label:SetTextColor(r, g, b)
  end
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
    return "no rating change", 0.7, 0.7, 0.7
  end
  if duel.winnerDelta == nil then
    return "", 1, 1, 1
  end
  local win = duel.winnerDelta
  local lose = duel.loserDelta or 0
  local winText = (win >= 0 and "+" or "") .. tostring(win)
  local loseText = (lose >= 0 and "+" or "") .. tostring(lose)
  return winText .. " / " .. loseText, 0.2, 0.9, 0.2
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

function ns.SetWindowScale(value)
  local scale = tonumber(value)
  if not scale or scale < 0.7 or scale > 1.3 then
    ns.Print("Usage: /duelbook scale 0.7 to 1.3")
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
  ns.Print("Window scale set to " .. tostring(scale) .. ".")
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

local function HighlightTabs(frame)
  local function PaintTab(tab, active)
    if not tab or not tab.bg then
      return
    end
    if active then
      PaintTexture(tab.bg, "Interface\\PaperDollInfoFrame\\UI-Character-ActiveTab", 0.45, 0.32, 0.08, 1)
      ColorLabel(tab.label, 1, 0.82, 0)
    else
      PaintTexture(tab.bg, "Interface\\PaperDollInfoFrame\\UI-Character-InActiveTab", 0.10, 0.08, 0.05, 1)
      ColorLabel(tab.label, 0.8, 0.8, 0.8)
    end
  end
  PaintTab(frame.tabLadder, currentTab == "ladder")
  PaintTab(frame.tabRated, currentTab == "rated")
end

local function ClearLadderRow(row)
  row.col1:SetText("")
  row.col2:SetText("")
  row.col3:SetText("")
  row.col4:SetText("")
  row.col5:SetText("")
  row:Hide()
end

local function StripeRow(row, index)
  if not row.stripe then
    return
  end
  if (index % 2) == 0 then
    SetSolid(row.stripe, 0.16, 0.12, 0.06, 0.70)
  else
    SetSolid(row.stripe, 0.05, 0.04, 0.03, 0.55)
  end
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
      StripeRow(row, offset + i)
      local rank = data.rank or (offset + i)
      local mark = tostring(rank)
      if rank == 1 then
        mark = "1*"
      elseif rank == 2 then
        mark = "2*"
      elseif rank == 3 then
        mark = "3*"
      end
      row.col1:SetText(mark)
      if rank <= 3 then
        ColorLabel(row.col1, 1, 0.82, 0)
        ColorLabel(row.col2, 1, 0.82, 0)
      else
        ColorLabel(row.col1, 0.9, 0.9, 0.9)
        local r, g, b = ClassRGB(data.classFile)
        ColorLabel(row.col2, r, g, b)
      end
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
      StripeRow(row, recentOffset + i)
      local winner = tostring(duel.winner or "")
      if duel.isTest then
        winner = winner .. " [fake]"
      elseif duel.test then
        winner = winner .. " [test]"
      end
      if duel.confirm == "unconfirmed" then
        winner = winner .. " [?]"
      elseif duel.confirm == "confirmed" then
        winner = winner .. " [ok]"
      end
      if ns.GetRatedRecent then
        local ratedRows = ns.GetRatedRecent(50)
        for r = 1, #ratedRows do
          local rated = ratedRows[r]
          if rated and rated.winner == duel.winner and rated.loser == duel.loser then
            if rated.status == "disputed" then
              winner = winner .. " [disputed]"
            elseif rated.status == "unconfirmed" then
              winner = winner .. " [unconfirmed]"
            elseif rated.status == "capped" then
              winner = winner .. " [capped]"
            end
            break
          end
        end
      end
      row.col1:SetText(winner)
      row.col2:SetText(tostring(duel.loser or ""))
      row.col3:SetText(ns.FormatTimeAgo(duel.serverTime))
      local text, r, g, b = DeltaText(duel)
      row.col4:SetText(text)
      if duel.winnerDelta and duel.winnerDelta < 0 then
        ColorLabel(row.col4, 0.9, 0.2, 0.2)
      else
        ColorLabel(row.col4, r, g, b)
      end
      if duel.loserDelta and duel.loserDelta < 0 then
        -- Keep the pair readable: winner change stays green, loser change is in the same string.
        ColorLabel(row.col4, 0.85, 0.85, 0.85)
        if duel.winnerDelta and duel.winnerDelta >= 0 then
          ColorLabel(row.col4, 0.3, 0.9, 0.3)
        end
      end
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

local function HideLadderWidgets(frame)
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
end

local function HideRatedWidgets(frame)
  if not frame.ratedPanel then
    return
  end
  frame.ratedPanel:Hide()
end

local function RatedStatusText(duel)
  local status = duel and duel.status or "unconfirmed"
  if status == "confirmed" then
    return "[ok]", 0.3, 0.9, 0.3
  end
  if status == "disputed" then
    return "[disputed]", 0.95, 0.35, 0.2
  end
  if status == "capped" then
    return "[capped]", 0.9, 0.75, 0.2
  end
  return "[unconfirmed]", 0.85, 0.85, 0.4
end

local function StatusDotColor(name)
  if ns.GetActiveMatchFor and ns.GetActiveMatchFor(name) then
    return 0.95, 0.75, 0.15
  end
  if ns.IsOnRatedList and ns.IsOnRatedList(name) then
    return 0.25, 0.85, 0.30
  end
  return 0.45, 0.45, 0.45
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

  if frame.statusStrip then
    local strip = ns.GetRatedStatusStrip and ns.GetRatedStatusStrip() or "Rated list"
    frame.statusStrip:SetText(strip)
  end

  local label = "Sign up"
  if ns.GetRatedUiState then
    label = select(2, ns.GetRatedUiState()) or label
  end
  if frame.primaryButton then
    frame.primaryButton:SetText(label or "Sign up")
  end
  if frame.signupButton and frame.signupButton ~= frame.primaryButton then
    frame.signupButton:SetText(label or "Sign up")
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
      frame.matchTitle:SetText("My match")
      frame.matchBody:SetText(tostring(opponent) .. "   rated " .. tostring(rating) .. "   " .. tostring(live))
      frame.matchHint:SetText("Find them and duel")
      frame.matchPanel:Show()
    else
      frame.matchTitle:SetText("My match")
      frame.matchBody:SetText("No opponent yet.")
      frame.matchHint:SetText("")
      frame.matchPanel:Show()
    end
  end

  local selected = ns.GetRatedSelection and ns.GetRatedSelection() or nil
  local list = ns.GetRatedSignupList and ns.GetRatedSignupList() or {}
  if #list == 0 then
    frame.ratedEmpty:SetText("No rated sign-ups yet.")
    frame.ratedEmpty:Show()
  else
    frame.ratedEmpty:Hide()
  end
  for i = 1, SIGNUP_ROWS do
    local row = frame.signupRows[i]
    local data = list[i]
    if data then
      StripeRow(row, i)
      if selected and data.name == selected and row.stripe then
        SetSolid(row.stripe, 0.40, 0.28, 0.08, 0.90)
      end
      if row.dot then
        local dr, dg, db = StatusDotColor(data.name)
        SetSolid(row.dot, dr, dg, db, 1)
      end
      local r, g, b = ClassRGB(data.classFile)
      ColorLabel(row.col1, r, g, b)
      row.col1:SetText(tostring(data.name))
      row.col2:SetText(tostring(data.level or 60))
      row.col3:SetText(tostring(data.ratedRating or 1000))
      row.col4:SetText(ns.FormatTimeAgo(data.signedAt))
      row.playerName = data.name
      row:Show()
    else
      row.col1:SetText("")
      row.col2:SetText("")
      row.col3:SetText("")
      row.col4:SetText("")
      row.playerName = nil
      row:Hide()
    end
  end

  local ladder = ns.GetRatedLadder and ns.GetRatedLadder() or {}
  for i = 1, RATED_LADDER_ROWS do
    local row = frame.ratedLadderRows[i]
    local data = ladder[i]
    if data then
      StripeRow(row, i)
      row.col1:SetText(tostring(data.rank or i))
      local r, g, b = ClassRGB(data.classFile)
      ColorLabel(row.col2, r, g, b)
      row.col2:SetText(tostring(data.name))
      row.col3:SetText(tostring(data.wins or 0))
      row.col4:SetText(tostring(data.losses or 0))
      row.col5:SetText(tostring(data.rating or 1000))
      row:Show()
    else
      row.col1:SetText("")
      row.col2:SetText("")
      row.col3:SetText("")
      row.col4:SetText("")
      row.col5:SetText("")
      row:Hide()
    end
  end

  local recent = ns.GetRatedRecent and ns.GetRatedRecent(20) or {}
  for i = 1, RATED_RECENT_ROWS do
    local row = frame.ratedRecentRows[i]
    local duel = recent[i]
    if duel then
      StripeRow(row, i)
      row.col1:SetText(tostring(duel.winner or ""))
      row.col2:SetText(tostring(duel.loser or ""))
      local text, r, g, b = RatedStatusText(duel)
      row.col3:SetText(text)
      ColorLabel(row.col3, r, g, b)
      row:Show()
    else
      row.col1:SetText("")
      row.col2:SetText("")
      row.col3:SetText("")
      row:Hide()
    end
  end
end

function ns.RefreshUI()
  local frame = ns.mainFrame
  if not frame then
    return
  end

  HighlightTabs(frame)

  if ns.TEST_SEASON then
    frame.seasonText:SetText("Test season: ratings will reset at release")
    frame.seasonText:Show()
  else
    frame.seasonText:SetText("")
    frame.seasonText:Hide()
  end

  if currentTab == "rated" then
    ShowRatedTabContents(frame)
  else
    HideRatedWidgets(frame)
    if frame.recentScroll then
      frame.recentScroll:Show()
    end
    ShowPublicLadder(frame)
  end
end

function ns.ShowRatedTab()
  local frame = ns.InitUI()
  currentTab = "rated"
  ApplySavedScale(frame)
  RestoreWindowPosition(frame)
  ns.RefreshUI()
  frame:Show()
end

local function SelectTab(tabName)
  currentTab = tabName
  ns.RefreshUI()
end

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
  PaintFrame(button)
  if button.fallbackBg then
    SetSolid(button.fallbackBg, 0.05, 0.04, 0.02, 1)
  end

  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetWidth(20)
  icon:SetHeight(20)
  icon:SetPoint("CENTER", button, "CENTER", 0, 0)
  if not PaintTexture(icon, "Interface\\Icons\\Ability_DualWield", 0.8, 0.7, 0.2, 1) then
    PaintTexture(icon, "Interface\\Icons\\INV_Sword_04", 0.8, 0.7, 0.2, 1)
  end

  local border = button:CreateTexture(nil, "OVERLAY")
  border:SetWidth(52)
  border:SetHeight(52)
  border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
  if not PaintTexture(border, "Interface\\Minimap\\MiniMap-TrackingBorder", 0.82, 0.66, 0.18, 1) then
    PaintTexture(border, "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", 0.82, 0.66, 0.18, 1)
  end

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

local function MakeRow(parent, y, stripe)
  local row = CreateFrame("Frame", nil, parent)
  row:SetWidth(440)
  row:SetHeight(ROW_HEIGHT)
  row:SetPoint("TOPLEFT", parent, "TOPLEFT", 22, y)
  if stripe and row.CreateTexture then
    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints(row)
    SetSolid(row.stripe, 0.05, 0.04, 0.03, 0.55)
  end
  return row
end

function ns.InitUI()
  if uiReady and ns.mainFrame then
    InitMinimapButton()
    ApplySavedScale(ns.mainFrame)
    return ns.mainFrame
  end

  -- Plain frame only. The paint path is CreateTexture fills, not SetBackdrop.
  local frame = CreateSafeFrame("Frame", FRAME_NAME, UIParent, nil)
  frame:SetWidth(520)
  frame:SetHeight(680)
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

  -- Title banner across the top.
  frame.banner = CreateFrame("Frame", nil, frame)
  frame.banner:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -10)
  frame.banner:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -10)
  frame.banner:SetHeight(28)
  if frame.banner.CreateTexture then
    frame.banner.bg = frame.banner:CreateTexture(nil, "ARTWORK")
    frame.banner.bg:SetAllPoints(frame.banner)
    if not PaintTexture(frame.banner.bg, "Interface\\DialogFrame\\UI-DialogBox-Header", 0.28, 0.20, 0.06, 1) then
      PaintTexture(frame.banner.bg, "Interface\\DialogFrame\\UI-DialogBox-Gold-Background", 0.28, 0.20, 0.06, 1)
    end

    frame.banner.iconLeft = frame.banner:CreateTexture(nil, "OVERLAY")
    frame.banner.iconLeft:SetWidth(18)
    frame.banner.iconLeft:SetHeight(18)
    frame.banner.iconLeft:SetPoint("LEFT", frame.banner, "LEFT", 8, 0)
    if not PaintTexture(frame.banner.iconLeft, "Interface\\Icons\\Ability_DualWield", 0.9, 0.75, 0.2, 1) then
      PaintTexture(frame.banner.iconLeft, "Interface\\Icons\\INV_Sword_04", 0.9, 0.75, 0.2, 1)
    end

    frame.banner.iconRight = frame.banner:CreateTexture(nil, "OVERLAY")
    frame.banner.iconRight:SetWidth(18)
    frame.banner.iconRight:SetHeight(18)
    frame.banner.iconRight:SetPoint("RIGHT", frame.banner, "RIGHT", -28, 0)
    if not PaintTexture(frame.banner.iconRight, "Interface\\TargetingFrame\\UI-PVP-FFA", 0.8, 0.15, 0.12, 1) then
      if not PaintTexture(frame.banner.iconRight, "Interface\\PvPRankBadges\\PvPRank01", 0.8, 0.15, 0.12, 1) then
        PaintTexture(frame.banner.iconRight, "Interface\\Icons\\INV_Sword_04", 0.8, 0.15, 0.12, 1)
      end
    end

    frame.banner.accent = frame:CreateTexture(nil, "ARTWORK")
    frame.banner.accent:SetPoint("TOPLEFT", frame.banner, "BOTTOMLEFT", 4, -1)
    frame.banner.accent:SetPoint("TOPRIGHT", frame.banner, "BOTTOMRIGHT", -4, -1)
    frame.banner.accent:SetHeight(2)
    SetSolid(frame.banner.accent, 0.70, 0.08, 0.08, 1)
  end

  frame.title = MakeLabel(frame.banner, GameFontNormalLarge or GameFontNormal, 14)
  frame.title:SetPoint("CENTER", frame.banner, "CENTER", 0, 0)
  if frame.title.SetJustifyH then
    frame.title:SetJustifyH("CENTER")
  end
  frame.title:SetText("DuelBook")
  ColorLabel(frame.title, 1, 0.82, 0)

  frame.seasonText = MakeLabel(frame, GameFontHighlightSmall or GameFontNormalSmall or GameFontNormal, 11)
  frame.seasonText:SetPoint("TOP", frame.banner, "BOTTOM", 0, -6)
  frame.seasonText:SetText("Test season: ratings will reset at release")

  local close = MakeButton(frame, "X", 22, 22)
  close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -12)
  close:SetScript("OnClick", function()
    frame:Hide()
  end)

  frame.ladderTitle = MakeLabel(frame, GameFontNormalSmall or GameFontNormal, 11)
  frame.ladderTitle:SetPoint("TOPLEFT", frame, "TOPLEFT", 22, -62)
  frame.ladderTitle:SetText("Rank   Name                         W    L    Rating")

  local scroll = CreateSafeFrame("ScrollFrame", "DuelBookLadderScroll", frame, "FauxScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -82)
  scroll:SetWidth(430)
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
    local row = MakeRow(frame, -82 - ((i - 1) * ROW_HEIGHT), true)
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
  frame.recentTitle:SetPoint("TOPLEFT", frame, "TOPLEFT", 22, -244)
  frame.recentTitle:SetText("Recent Duels (last 20)")

  local recentScroll = CreateSafeFrame("ScrollFrame", "DuelBookRecentScroll", frame, "FauxScrollFrameTemplate")
  recentScroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -266)
  recentScroll:SetWidth(430)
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
    local row = MakeRow(frame, -266 - ((i - 1) * ROW_HEIGHT), true)
    row.col1 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 11)
    row.col1:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.col1:SetWidth(150)
    row.col2 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 11)
    row.col2:SetPoint("LEFT", row, "LEFT", 152, 0)
    row.col2:SetWidth(120)
    row.col3 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 11)
    row.col3:SetPoint("LEFT", row, "LEFT", 274, 0)
    row.col3:SetWidth(70)
    row.col4 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 11)
    row.col4:SetPoint("LEFT", row, "LEFT", 346, 0)
    row.col4:SetWidth(110)
    frame.recentRows[i] = row
  end

  frame.emptyText = MakeLabel(frame, GameFontHighlight or GameFontNormal, 12)
  frame.emptyText:SetPoint("TOPLEFT", frame, "TOPLEFT", 22, -104)
  frame.emptyText:Hide()

  frame.ratedText = MakeLabel(frame, GameFontNormal or GameFontHighlight, 13)
  frame.ratedText:SetPoint("CENTER", frame, "CENTER", 0, 10)
  frame.ratedText:SetText("")
  frame.ratedText:Hide()

  frame.ratedPanel = CreateFrame("Frame", nil, frame)
  frame.ratedPanel:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -58)
  frame.ratedPanel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 44)
  frame.ratedPanel:Hide()

  frame.statusStrip = MakeLabel(frame.ratedPanel, GameFontHighlightSmall or GameFontNormal, 12)
  frame.statusStrip:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 10, -4)
  if frame.statusStrip.SetWidth then
    frame.statusStrip:SetWidth(470)
  end
  frame.statusStrip:SetText("Not signed up")
  ColorLabel(frame.statusStrip, 1, 0.82, 0)

  frame.ratedStatus = frame.statusStrip

  frame.primaryButton = MakeButton(frame.ratedPanel, "Sign up", 280, 28)
  frame.primaryButton:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 10, -24)
  if frame.primaryButton.bg then
    SetSolid(frame.primaryButton.bg, 0.42, 0.30, 0.08, 1)
  end
  frame.primaryButton:SetScript("OnClick", function()
    if ns.RatedPrimaryAction then
      ns.SafeHandler("rated primary", ns.RatedPrimaryAction)
    elseif ns.RatedSignup then
      ns.SafeHandler("signup click", ns.RatedSignup)
    end
  end)
  frame.signupButton = frame.primaryButton

  frame.withdrawButton = MakeButton(frame.ratedPanel, "Withdraw", 90, 22)
  frame.withdrawButton:SetPoint("LEFT", frame.primaryButton, "RIGHT", 8, 0)
  frame.withdrawButton:SetScript("OnClick", function()
    if ns.RatedWithdraw then
      ns.SafeHandler("withdraw click", ns.RatedWithdraw)
    end
  end)

  frame.challengeButton = MakeButton(frame.ratedPanel, "Challenge", 90, 22)
  frame.challengeButton:SetPoint("LEFT", frame.withdrawButton, "RIGHT", 8, 0)
  frame.challengeButton:SetScript("OnClick", function()
    if ns.RatedChallengeSelected then
      ns.SafeHandler("challenge click", ns.RatedChallengeSelected)
    end
  end)

  frame.cancelMatchButton = MakeButton(frame.ratedPanel, "No duel happened", 130, 22)
  frame.cancelMatchButton:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 10, -56)
  frame.cancelMatchButton:SetScript("OnClick", function()
    if ns.CancelMyMatch then
      ns.SafeHandler("match cancel", ns.CancelMyMatch)
    end
  end)

  frame.matchPanel = CreateFrame("Frame", nil, frame.ratedPanel)
  frame.matchPanel:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 150, -54)
  frame.matchPanel:SetWidth(320)
  frame.matchPanel:SetHeight(36)
  if frame.matchPanel.CreateTexture then
    frame.matchPanel.bg = frame.matchPanel:CreateTexture(nil, "BACKGROUND")
    frame.matchPanel.bg:SetAllPoints(frame.matchPanel)
    SetSolid(frame.matchPanel.bg, 0.10, 0.08, 0.04, 0.95)
    frame.matchPanel.edge = frame.matchPanel:CreateTexture(nil, "BORDER")
    frame.matchPanel.edge:SetPoint("TOPLEFT", frame.matchPanel, "TOPLEFT", 0, 0)
    frame.matchPanel.edge:SetPoint("TOPRIGHT", frame.matchPanel, "TOPRIGHT", 0, 0)
    frame.matchPanel.edge:SetHeight(1)
    SetSolid(frame.matchPanel.edge, 0.82, 0.66, 0.18, 1)
  end
  frame.matchTitle = MakeLabel(frame.matchPanel, GameFontNormalSmall or GameFontNormal, 11)
  frame.matchTitle:SetPoint("TOPLEFT", frame.matchPanel, "TOPLEFT", 8, -3)
  frame.matchTitle:SetText("My match")
  ColorLabel(frame.matchTitle, 1, 0.82, 0)
  frame.matchBody = MakeLabel(frame.matchPanel, GameFontHighlightSmall or GameFontNormal, 12)
  frame.matchBody:SetPoint("TOPLEFT", frame.matchPanel, "TOPLEFT", 8, -16)
  frame.matchBody:SetText("No opponent yet.")
  frame.matchHint = MakeLabel(frame.matchPanel, GameFontHighlightSmall or GameFontNormal, 11)
  frame.matchHint:SetPoint("TOPRIGHT", frame.matchPanel, "TOPRIGHT", -8, -3)
  frame.matchHint:SetText("")

  frame.signupTitle = MakeLabel(frame.ratedPanel, GameFontNormalSmall or GameFontNormal, 11)
  frame.signupTitle:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 10, -96)
  frame.signupTitle:SetText("     Name                         Lv   Rating   Signed up")
  ColorLabel(frame.signupTitle, 1, 0.82, 0)

  frame.ratedEmpty = MakeLabel(frame.ratedPanel, GameFontHighlightSmall or GameFontNormal, 12)
  frame.ratedEmpty:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 10, -116)
  frame.ratedEmpty:Hide()

  frame.signupRows = {}
  for i = 1, SIGNUP_ROWS do
    local row = CreateFrame("Frame", nil, frame.ratedPanel)
    row:SetWidth(470)
    row:SetHeight(CARD_HEIGHT)
    row:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 10, -114 - ((i - 1) * CARD_HEIGHT))
    row:EnableMouse(true)
    if row.CreateTexture then
      row.stripe = row:CreateTexture(nil, "BACKGROUND")
      row.stripe:SetAllPoints(row)
      SetSolid(row.stripe, 0.05, 0.04, 0.03, 0.55)
      row.dot = row:CreateTexture(nil, "ARTWORK")
      row.dot:SetWidth(8)
      row.dot:SetHeight(8)
      row.dot:SetPoint("LEFT", row, "LEFT", 4, 0)
      SetSolid(row.dot, 0.25, 0.85, 0.30, 1)
    end
    row.col1 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col1:SetPoint("LEFT", row, "LEFT", 18, 0)
    row.col1:SetWidth(200)
    row.col2 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col2:SetPoint("LEFT", row, "LEFT", 230, 0)
    row.col2:SetWidth(30)
    row.col3 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col3:SetPoint("LEFT", row, "LEFT", 270, 0)
    row.col3:SetWidth(60)
    row.col4 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col4:SetPoint("LEFT", row, "LEFT", 340, 0)
    row.col4:SetWidth(90)
    row:SetScript("OnMouseDown", function(self)
      if self.playerName and ns.SetRatedSelection then
        ns.SetRatedSelection(self.playerName)
        ns.RefreshUI()
      end
    end)
    row:SetScript("OnEnter", function(self)
      if self.stripe then
        SetSolid(self.stripe, 0.28, 0.20, 0.06, 0.90)
      end
    end)
    row:SetScript("OnLeave", function()
      ns.RefreshUI()
    end)
    frame.signupRows[i] = row
  end

  frame.ratedLadderTitle = MakeLabel(frame.ratedPanel, GameFontNormalSmall or GameFontNormal, 11)
  frame.ratedLadderTitle:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 10, -230)
  frame.ratedLadderTitle:SetText("Rated leaderboard (top 50)    W    L    Rating")
  ColorLabel(frame.ratedLadderTitle, 1, 0.82, 0)

  frame.ratedLadderRows = {}
  for i = 1, RATED_LADDER_ROWS do
    local row = CreateFrame("Frame", nil, frame.ratedPanel)
    row:SetWidth(470)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 10, -248 - ((i - 1) * ROW_HEIGHT))
    if row.CreateTexture then
      row.stripe = row:CreateTexture(nil, "BACKGROUND")
      row.stripe:SetAllPoints(row)
      SetSolid(row.stripe, 0.05, 0.04, 0.03, 0.55)
    end
    row.col1 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col1:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.col1:SetWidth(30)
    row.col2 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col2:SetPoint("LEFT", row, "LEFT", 34, 0)
    row.col2:SetWidth(190)
    row.col3 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col3:SetPoint("LEFT", row, "LEFT", 230, 0)
    row.col3:SetWidth(30)
    row.col4 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col4:SetPoint("LEFT", row, "LEFT", 262, 0)
    row.col4:SetWidth(30)
    row.col5 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 12)
    row.col5:SetPoint("LEFT", row, "LEFT", 300, 0)
    row.col5:SetWidth(70)
    frame.ratedLadderRows[i] = row
  end

  frame.ratedRecentTitle = MakeLabel(frame.ratedPanel, GameFontNormalSmall or GameFontNormal, 11)
  frame.ratedRecentTitle:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 10, -326)
  frame.ratedRecentTitle:SetText("Rated recent")
  ColorLabel(frame.ratedRecentTitle, 1, 0.82, 0)

  frame.ratedRecentRows = {}
  for i = 1, RATED_RECENT_ROWS do
    local row = CreateFrame("Frame", nil, frame.ratedPanel)
    row:SetWidth(470)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", frame.ratedPanel, "TOPLEFT", 10, -344 - ((i - 1) * ROW_HEIGHT))
    if row.CreateTexture then
      row.stripe = row:CreateTexture(nil, "BACKGROUND")
      row.stripe:SetAllPoints(row)
      SetSolid(row.stripe, 0.05, 0.04, 0.03, 0.55)
    end
    row.col1 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 11)
    row.col1:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.col1:SetWidth(160)
    row.col2 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 11)
    row.col2:SetPoint("LEFT", row, "LEFT", 164, 0)
    row.col2:SetWidth(160)
    row.col3 = MakeLabel(row, GameFontHighlightSmall or GameFontNormal, 11)
    row.col3:SetPoint("LEFT", row, "LEFT", 328, 0)
    row.col3:SetWidth(110)
    frame.ratedRecentRows[i] = row
  end

  -- Real tab buttons along the bottom.
  frame.tabLadder = MakeButton(frame, "Public Ladder", 140, 24)
  frame.tabLadder:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 18, 14)
  frame.tabLadder:SetScript("OnClick", function()
    SelectTab("ladder")
  end)

  frame.tabRated = MakeButton(frame, "Rated", 90, 24)
  frame.tabRated:SetPoint("LEFT", frame.tabLadder, "RIGHT", 8, 0)
  frame.tabRated:SetScript("OnClick", function()
    SelectTab("rated")
  end)

  ns.mainFrame = frame
  uiReady = true
  InitMinimapButton()
  InitChallengePopup()
  ns.RefreshUI()
  return frame
end

InitChallengePopup = function()
  if ns.challengePopup then
    return ns.challengePopup
  end
  local popup = CreateSafeFrame("Frame", POPUP_NAME, UIParent, nil)
  popup:SetWidth(280)
  popup:SetHeight(120)
  popup:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
  popup:SetFrameStrata("FULLSCREEN_DIALOG")
  popup:EnableMouse(true)
  popup:Hide()
  PaintFrame(popup)

  popup.title = MakeLabel(popup, GameFontNormal or GameFontHighlight, 13)
  popup.title:SetPoint("TOP", popup, "TOP", 0, -16)
  if popup.title.SetJustifyH then
    popup.title:SetJustifyH("CENTER")
  end
  popup.title:SetText("Rated challenge")
  ColorLabel(popup.title, 1, 0.82, 0)

  popup.body = MakeLabel(popup, GameFontHighlightSmall or GameFontNormal, 12)
  popup.body:SetPoint("TOP", popup.title, "BOTTOM", 0, -10)
  popup.body:SetWidth(250)
  if popup.body.SetJustifyH then
    popup.body:SetJustifyH("CENTER")
  end
  popup.body:SetText("")

  popup.accept = MakeButton(popup, "Accept", 90, 22)
  popup.accept:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 28, 16)
  popup.accept:SetScript("OnClick", function()
    if ns.AcceptRatedChallenge then
      ns.SafeHandler("challenge accept", ns.AcceptRatedChallenge)
    end
  end)

  popup.decline = MakeButton(popup, "Decline", 90, 22)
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
  local popup = ns.challengePopup or InitChallengePopup()
  pendingPopupId = challengeId
  popup.body:SetText(tostring(fromName) .. " (rated " .. tostring(rating or 1000) .. ") challenged you.")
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
  ns.Print("Ready: " .. tostring(opponent) .. " rated " .. tostring(rating or 1000) .. ". Start the in-game duel.")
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
      ns.Print("Find " .. tostring(opponent) .. " and duel.")
    end
    return true
  end
  ns.Print("Waiting for the next matchmaking round.")
  return true
end

-- Key binding support. Bindings.xml is loaded by the client from the addon folder.
-- It is not listed in the .toc.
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
  ApplySavedScale(frame)
  if frame:IsShown() then
    frame:Hide()
  else
    RestoreWindowPosition(frame)
    ns.RefreshUI()
    frame:Show()
  end
end

ns._uiAddonName = addonName
