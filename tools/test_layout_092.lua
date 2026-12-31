-- Offline tests for DuelBook 0.9.2 options panel and Horde crest layout.

local failed = 0
local passed = 0

local function check(name, cond, detail)
  if cond then
    passed = passed + 1
    print("PASS  " .. name)
  else
    failed = failed + 1
    print("FAIL  " .. name .. (detail and ("  -- " .. detail) or ""))
  end
end

local printed = {}
DEFAULT_CHAT_FRAME = {
  AddMessage = function(_, text)
    printed[#printed + 1] = text
  end,
}
SlashCmdList = {}
UIParent = {}
UISpecialFrames = {}
GameFontNormal = {}
GameFontNormalLarge = {}
GameFontNormalSmall = {}
GameFontHighlight = {}
GameFontHighlightSmall = {}
GameFontDisable = {}

local nowStamp = 1700000000
function GetServerTime() return nowStamp end
function GetTime() return 100 end
function GetBuildInfo() return "1.60.1", "71619", "Dec 21 2026", 16001 end
function IsLoggedIn() return false end
function GetZoneText() return "Tirisfal Glades" end
function UnitFactionGroup() return "Horde" end

local units = { player = { name = "Mod Host", level = 60, classFile = "MAGE" } }
function UnitExists(unit) return units[unit] ~= nil end
function UnitIsPlayer(unit) return units[unit] ~= nil end
function UnitLevel(unit) return units[unit] and units[unit].level or nil end
function UnitName(unit)
  local row = units[unit]
  return row and row.name or nil
end
function UnitClass(unit)
  local row = units[unit]
  if not row then return nil end
  return row.classFile, row.classFile
end
function UnitAffectingCombat() return false end
function InCombatLockdown() return false end

DUEL_WINNER_KNOCKOUT = "%1$s has defeated %2$s in a duel"
DUEL_WINNER_RETREAT = "%2$s has fled from %1$s in a duel"
DUEL_REQUESTED = "%s has challenged you to a duel."
DUEL_COUNTDOWN = "Duel starting: %d"

function SendAddonMessage() end
function RegisterAddonMessagePrefix() return true end
function JoinChannelByName() return 0, "DuelBookShare" end
function SendChatMessage() end
function GetChannelName() return 7 end
function GetNumPartyMembers() return 1 end
function GetNumRaidMembers() return 0 end
function GetGuildInfo() return "Test Guild" end

local playedFiles = {}
function PlaySoundFile(path)
  playedFiles[#playedFiles + 1] = path
  if type(path) == "string" and string.find(path, "Announcer", 1, true) then
    return false
  end
  return true
end
function PlaySound()
  return true
end

local function NewRegion()
  local r = { shown = true, text = "" }
  function r:SetPoint() end
  function r:ClearAllPoints() end
  function r:SetAllPoints() end
  function r:SetWidth(w) self.width = w end
  function r:SetHeight(h) self.height = h end
  function r:GetWidth() return self.width or 0 end
  function r:SetTexture(path) self.texture = path end
  function r:GetTexture() return self.texture end
  function r:SetColorTexture() end
  function r:SetVertexColor() end
  function r:SetAlpha(a) self.alpha = a end
  function r:SetFont(fontFile, height, flags)
    if flags == nil then
      error("bad argument #3 to 'SetFont'")
    end
  end
  function r:SetFontObject() end
  function r:SetJustifyH() end
  function r:SetText(t) self.text = t end
  function r:GetText() return self.text end
  function r:SetTextColor() end
  function r:Show() self.shown = true end
  function r:Hide() self.shown = false end
  function r:IsShown() return self.shown end
  function r:SetTexCoord() end
  return r
end

local frames = {}
function CreateFrame(_, name)
  local f = { events = {}, shown = true, scripts = {}, mouse = true }
  function f:RegisterEvent(event) self.events[event] = true end
  function f:SetScript(script, fn) self.scripts[script] = fn; self[script] = fn end
  function f:SetWidth(w) self.width = w end
  function f:SetHeight(h) self.height = h end
  function f:GetWidth() return self.width or 460 end
  function f:GetHeight() return self.height or 488 end
  function f:SetPoint() end
  function f:ClearAllPoints() end
  function f:GetPoint() return "CENTER", nil, nil, 0, 40 end
  function f:SetFrameStrata() end
  function f:SetFrameLevel(level) self.level = level end
  function f:GetFrameLevel() return self.level or 1 end
  function f:EnableMouse(flag) self.mouse = flag ~= false end
  function f:EnableMouseWheel() end
  function f:SetMovable() end
  function f:RegisterForDrag() end
  function f:StartMoving() end
  function f:StopMovingOrSizing() end
  function f:SetScale(s) self.scale = s end
  function f:SetAlpha(a) self.alpha = a end
  function f:CreateTexture() return NewRegion() end
  function f:CreateFontString() return NewRegion() end
  function f:Show() self.shown = true end
  function f:Hide() self.shown = false end
  function f:IsShown() return self.shown end
  function f:SetText(t) self.text = t end
  function f:GetText() return self.text or "" end
  function f:SetAutoFocus() end
  function f:SetMultiLine() end
  function f:SetTextInsets() end
  function f:HighlightText() end
  function f:SetFocus() end
  function f:ClearFocus() end
  if name then _G[name] = f end
  frames[#frames + 1] = f
  return f
end

Minimap = {
  GetCenter = function() return 100, 100 end,
  GetEffectiveScale = function() return 1 end,
}
function GetCursorPosition() return 180, 100 end
function IsMouseButtonDown() return false end

dofile("tools/client_stub.lua")

local function record(obj)
  obj._points = {}
  function obj:SetPoint(point, a, b, c, d)
    self._points = self._points or {}
    if type(a) == "number" then
      self._points[#self._points + 1] = { point, self._parent, point, a, b }
    else
      self._points[#self._points + 1] = { point, a, b, c, d }
    end
  end
  function obj:ClearAllPoints() self._points = {} end
  return obj
end
local baseCreate = CreateFrame
function CreateFrame(kind, name, parent, template)
  local f = record(baseCreate(kind, name, parent, template))
  f._parent = parent
  local ct, cf = f.CreateTexture, f.CreateFontString
  function f:CreateTexture(...) return record(ct(self, ...)) end
  function f:CreateFontString(...)
    local label = record(cf(self, ...))
    label._isFont = true
    return label
  end
  return f
end

local ns = {}
local function loadAddonFile(path)
  local chunk, err = loadfile(path)
  if not chunk then error(err) end
  chunk("DuelBook", ns)
end

loadAddonFile("DuelBook/Core.lua")
loadAddonFile("DuelBook/Bugs.lua")
loadAddonFile("DuelBook/Levels.lua")
loadAddonFile("DuelBook/Rating.lua")
loadAddonFile("DuelBook/Store.lua")
loadAddonFile("DuelBook/Capture.lua")
loadAddonFile("DuelBook/Comm.lua")
loadAddonFile("DuelBook/Rated.lua")
loadAddonFile("DuelBook/Match.lua")
loadAddonFile("DuelBook/Leagues.lua")
loadAddonFile("DuelBook/UI.lua")
loadAddonFile("DuelBook/Toast.lua")
loadAddonFile("DuelBook/Minimap.lua")
loadAddonFile("DuelBook/Options.lua")
loadAddonFile("DuelBook/SelfTest.lua")
loadAddonFile("DuelBook/CommTest.lua")

DuelBookDB = nil
frames[1].OnEvent(frames[1], "ADDON_LOADED", "DuelBook")
frames[1].OnEvent(frames[1], "PLAYER_LOGIN")

local frame = ns.InitUI()
ns.ShowLadderWindow()

local function fractions(point)
  point = point or "CENTER"
  local x, y = 0.5, 0.5
  if string.find(point, "LEFT", 1, true) then x = 0 end
  if string.find(point, "RIGHT", 1, true) then x = 1 end
  if string.find(point, "TOP", 1, true) then y = 0 end
  if string.find(point, "BOTTOM", 1, true) then y = 1 end
  return x, y
end

-- Coordinates are measured from the main window's top-left, downward.
local function rect(obj, depth)
  depth = depth or 0
  if depth > 20 then error("anchor cycle") end
  if obj == frame or obj == UIParent then
    return { x = 0, y = 0, w = 560, h = 640 }
  end
  local w, h = obj.width or 0, obj.height or 0
  local points = obj._points or {}
  if #points == 0 then return nil end
  local xs, ys = {}, {}
  for _, p in ipairs(points) do
    local rr = p[2] and rect(p[2], depth + 1)
    if rr then
      local rx, ry = fractions(p[3])
      local ax, ay = fractions(p[1])
      local x = rr.x + rr.w * rx + (p[4] or 0)
      local y = rr.y + rr.h * ry - (p[5] or 0)
      if p[1] ~= "TOP" and p[1] ~= "BOTTOM" then xs[#xs + 1] = { x, ax } end
      if p[1] ~= "LEFT" and p[1] ~= "RIGHT" then ys[#ys + 1] = { y, ay } end
    end
  end
  local function solve(list, size)
    if #list == 0 then return 0, size end
    if #list >= 2 and list[1][2] ~= list[2][2] then
      local a1, a2 = list[1], list[2]
      size = (a2[1] - a1[1]) / (a2[2] - a1[2])
      return a1[1] - size * a1[2], size
    end
    return list[1][1] - size * list[1][2], size
  end
  if obj._isFont and h == 0 then h = 12 end
  local x, y
  x, w = solve(xs, w)
  y, h = solve(ys, h)
  return { x = x, y = y, w = w, h = h }
end

local function overlaps(a, b)
  local ra, rb = rect(a), rect(b)
  if not ra or not rb then return true end
  return ra.x < rb.x + rb.w and rb.x < ra.x + ra.w and ra.y < rb.y + rb.h and rb.y < ra.y + ra.h
end

for _, faction in ipairs({ "Horde", "Alliance" }) do
  function UnitFactionGroup() return faction end
  ns.ShowLadderWindow()
  for _, bracket in ipairs({ 10, 20, 30, 40, 50, 60 }) do
    ns.db.settings.ladderBracket = bracket
    ns.RefreshUI()
    local tag = faction .. " " .. tostring(bracket)
    check(tag .. ": Past Seasons is clear of dropdown", not overlaps(frame.pastSeasonsBtn, frame.ladderBracketButton))
    check(tag .. ": Past Seasons is clear of content", not overlaps(frame.pastSeasonsBtn, frame.ladderPanel))
    check(tag .. ": subtitle ends before Past Seasons", not overlaps(frame.header.sub, frame.pastSeasonsBtn))
  end
  frame.pastSeasonsBtn:OnClick()
  check(faction .. ": Back to Ladder is clear of dropdown", frame.pastSeasonsBtn:GetText() == "Back to Ladder" and frame.pastSeasonsPanel:IsShown() and not overlaps(frame.pastSeasonsBtn, frame.ladderBracketButton))
  check(faction .. ": archive cards stay above navigation", rect(frame.pastSeasonsPanel.cards[3]).y + rect(frame.pastSeasonsPanel.cards[3]).h <= 640 - 82 - 20)
  frame.pastSeasonsBtn:OnClick()
end

local sub = frame.header.sub
sub.GetUnboundedStringWidth = function(self)
  return string.len(tostring(self.text or "")) * 9
end
ns.RefreshUI()
check("long subtitle is shortened to fit", sub:GetUnboundedStringWidth() <= sub.width, sub.text)
check("short subtitle ends with an ellipsis when cut", string.sub(sub.text, -3) == "...")
sub.GetUnboundedStringWidth = nil

ns.SelectMainTab("recent")
check("Recent hides Past Seasons", not frame.pastSeasonsBtn:IsShown())
check("Recent shows its own dropdown", frame.recentBracketButton:IsShown())
check("Recent does not draw a second title over columns", not frame.recentTitle:IsShown())

ns.SelectMainTab("notifications")
check("Notifications hides Past Seasons", not frame.pastSeasonsBtn:IsShown())
check("Notifications Clear is clear of the first row", not overlaps(frame.notifyClear, frame.notifyRows[1]))
check("Notifications Clear is clear of subtitle", not overlaps(frame.notifyClear, frame.header.sub))

ns.SelectMainTab("leagues")
check("Leagues hides both dropdowns", not frame.ladderBracketButton:IsShown() and not frame.recentBracketButton:IsShown())
check("Leagues subtitle uses full width", frame.header.sub.width == 488)
local lp = frame.leaguesPanel
check("League title is clear of Export", not overlaps(lp.detailView.title, lp.detailView.exportBtn))
check("League list name is clear of status", not overlaps(lp.listView.rows[1].nameText, lp.listView.rows[1].statusText))

ns.newerVersion = "0.9.9"
ns.RefreshUI()
check("Leagues update notice is clear of bottom controls", not overlaps(frame.updateBanner, lp.detailView.deleteBtn) and not overlaps(frame.updateBanner, lp.detailView.syncBtn))
check("Leagues update notice is clear of title", not overlaps(frame.updateBanner, frame.header.title))
ns.SelectMainTab("ladder")
check("Ladder restores update notice position", rect(frame.updateBanner).y > 500)
ns.newerVersion = nil

local dlg = ns.ShowLeagueExportDialog(string.rep("W", 48), "a,b")
check("Export title is bounded", dlg.title.width == 488 and dlg.title:GetText() == "Export League CSV — " .. string.rep("W", 48))
check("Export title is clear of hint", not overlaps(dlg.title, dlg.hint))
check("Export edit box is clear of Close", not overlaps(dlg.edit, dlg.closeBtn))
check("Ranked remains locked", ns.FEATURE_RANKED == false)


-- 0.9.2 crest and options checks.
local media = "DuelBook/Media/Horde-Emblem.tga"
local fh = io.open(media, "rb")
check("Horde emblem file exists", fh ~= nil)
if fh then
  local header = fh:read(18)
  fh:close()
  local w = string.byte(header, 13) + string.byte(header, 14) * 256
  local h = string.byte(header, 15) + string.byte(header, 16) * 256
  local depth = string.byte(header, 17)
  check("Horde emblem is 128x128", w == 128 and h == 128, tostring(w) .. "x" .. tostring(h))
  check("Horde emblem has alpha", depth == 32, tostring(depth))
end

ns.db.settings.factionTheme = "horde"
ns.db.settings.showArmour = true
ns.ApplyWindowSettings()
ns.RefreshUI()
check("Horde crest emblem is shown", frame.crestEmblem and frame.crestEmblem:IsShown())
check("Horde crest uses the addon emblem", frame.crestEmblem and type(frame.crestEmblem.texture) == "string" and string.find(frame.crestEmblem.texture, "Horde-Emblem", 1, true) ~= nil, frame.crestEmblem and frame.crestEmblem.texture)
check("Horde crest is 82 wide", frame.crestEmblem and frame.crestEmblem.width == 82)

ns.db.settings.factionTheme = "alliance"
ns.ApplyWindowSettings()
ns.RefreshUI()
check("Alliance keeps its painted lion and hides the Horde emblem", frame.crestEmblem and not frame.crestEmblem:IsShown())

ns.db.settings.factionTheme = "horde"
ns.ApplyWindowSettings()
ns.ShowOptions()
local opt = ns.optionsFrame
check("options opens", opt and opt:IsShown())
local pts = opt._points or {}
local docked = false
for i = 1, #pts do
  if pts[i][2] == frame and (pts[i][4] or 0) == 0 then
    docked = true
  end
end
check("options docks flush to the main window", docked)
check("options matches the main window height", opt.height == frame.height or opt.height == 640)
check("options has a gold divider", opt.goldRule ~= nil)
check("options tabs are stored", opt.optionTabs and opt.optionTabs.window ~= nil)
check("window tab starts active", opt.optionTabs and opt.optionTabs.window and opt.optionTabs.window.active == true)
check("checkbox has a styled box", opt.lockCheck and opt.lockCheck.box ~= nil and opt.lockCheck.check ~= nil)
check("slider has a fill and thumb", opt.scaleSlider and opt.scaleSlider.fill ~= nil and opt.scaleSlider.thumb ~= nil)
check("bracket dropdown has a button plate", frame.ladderBracketButton and frame.ladderBracketButton.plate ~= nil)
check("past seasons button keeps its plate", frame.pastSeasonsBtn and frame.pastSeasonsBtn.bg ~= nil)

print("")
print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then os.exit(1) end
