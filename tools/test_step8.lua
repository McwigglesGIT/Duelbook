-- Offline tests for DuelBook 0.7.1 options, bug capture, and armour decorations.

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

function GetServerTime()
  return 1700000000
end
function GetTime()
  return 100
end
function GetBuildInfo()
  return "1.60.1", "71619", "Dec 21 2026", 16001
end
function IsLoggedIn()
  return false
end
function GetZoneText()
  return "Elwynn Forest"
end
function UnitFactionGroup()
  return "Horde"
end

local units = {
  player = { name = "Mod Host", level = 60, classFile = "MAGE" },
}
function UnitExists(unit) return units[unit] ~= nil end
function UnitIsPlayer(unit) return units[unit] ~= nil end
function UnitLevel(unit) return units[unit] and units[unit].level or nil end
function UnitName(unit)
  local row = units[unit]
  return row and row.name or nil
end
function UnitClass(unit)
  local row = units[unit]
  if not row then
    return nil
  end
  return row.classFile, row.classFile
end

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

local previousHandler = function() return "previous" end
local installedHandler = nil
function geterrorhandler()
  return previousHandler
end
function seterrorhandler(handler)
  installedHandler = handler
end
function PlaySound() end
function FlashClientIcon() end

local function NewRegion()
  local r = { shown = true, text = "" }
  function r:SetPoint() end
  function r:ClearAllPoints() end
  function r:SetAllPoints() end
  function r:SetWidth(w) self.width = w end
  function r:SetHeight(h) self.height = h end
  function r:SetTexture(path) self.texture = path end
  function r:GetTexture() return self.texture end
  function r:SetColorTexture(cr, cg, cb, ca) self.color = { cr, cg, cb, ca } end
  function r:SetVertexColor(cr, cg, cb, ca) self.vertex = { cr, cg, cb, ca } end
  function r:SetGradient() end
  function r:SetGradientAlpha() end
  function r:SetFont(fontFile, height, flags)
    if flags == nil then
      error("bad argument #3 to 'SetFont' (Usage: local success = self:SetFont(fontFile, height, flags))")
    end
  end
  function r:SetFontObject() end
  function r:SetJustifyH() end
  function r:SetText(t) self.text = t end
  function r:GetText() return self.text end
  function r:SetTextColor() end
  function r:Show() self.shown = true end
  function r:Hide() self.shown = false end
  return r
end

local frames = {}
function CreateFrame(_, name)
  local f = { events = {}, shown = true, scripts = {}, mouse = true }
  function f:RegisterEvent(event) self.events[event] = true end
  function f:UnregisterEvent(event) self.events[event] = nil end
  function f:SetScript(script, fn) self.scripts[script] = fn; self[script] = fn end
  function f:SetWidth(w) self.width = w end
  function f:SetHeight(h) self.height = h end
  function f:GetWidth() return self.width or 460 end
  function f:GetHeight() return self.height or 700 end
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
  function f:StartMoving() self.moved = true end
  function f:StopMovingOrSizing() end
  function f:SetScale(s) self.scale = s end
  function f:GetLeft() return 0 end
  function f:GetEffectiveScale() return 1 end
  function f:CreateTexture() return NewRegion() end
  function f:CreateFontString() return NewRegion() end
  function f:Show() self.shown = true end
  function f:Hide()
    self.shown = false
    if self.scripts.OnHide then
      self.scripts.OnHide(self)
    end
  end
  function f:IsShown() return self.shown end
  function f:SetText(t) self.text = t end
  function f:GetText() return self.text or "" end
  function f:SetTextColor() end
  function f:SetAutoFocus() end
  function f:SetMultiLine(flag) self.multi = flag end
  function f:SetTextInsets() end
  function f:HighlightText() self.highlighted = true end
  function f:SetFocus() self.focused = true end
  function f:ClearFocus() self.focused = false end
  if name then
    _G[name] = f
  end
  frames[#frames + 1] = f
  return f
end

Minimap = {
  GetCenter = function() return 100, 100 end,
  GetEffectiveScale = function() return 1 end,
}
function GetCursorPosition()
  return 180, 100
end

local ns = {}
local function loadAddonFile(path)
  local chunk, err = loadfile(path)
  if not chunk then
    error(err)
  end
  chunk("DuelBook", ns)
end

loadAddonFile("DuelBook/Core.lua")
loadAddonFile("DuelBook/Bugs.lua")
loadAddonFile("DuelBook/Levels.lua")
loadAddonFile("DuelBook/Rating.lua")
loadAddonFile("DuelBook/Capture.lua")
loadAddonFile("DuelBook/Comm.lua")
loadAddonFile("DuelBook/Rated.lua")
loadAddonFile("DuelBook/Match.lua")
loadAddonFile("DuelBook/UI.lua")
loadAddonFile("DuelBook/Minimap.lua")
loadAddonFile("DuelBook/Options.lua")
loadAddonFile("DuelBook/CommTest.lua")

-- Old schema 5 data must keep its choices and gain the new keys.
DuelBookDB = {
  schemaVersion = 5,
  settings = {
    debug = true,
    windowScale = 1.1,
    shareEnabled = false,
    ratedResetHour = 19,
    ratedResetMinute = 30,
    tipJarEnabled = false,
  },
  duels = {},
}
frames[1].OnEvent(frames[1], "ADDON_LOADED", "DuelBook")
frames[1].OnEvent(frames[1], "PLAYER_LOGIN")

check("version is 0.9.2", ns.VERSION == "0.9.2" and ns.ADDON_VERSION == "0.9.2")
check("schema is 10", DuelBookDB.schemaVersion == 10)
check("old scale survived migration", DuelBookDB.settings.windowScale == 1.1)
check("old share choice survived", DuelBookDB.settings.shareEnabled == false)
check("new lock default filled", DuelBookDB.settings.windowLocked == false)
check("armour defaults on", DuelBookDB.settings.showArmour == true)
check("faction theme defaults to auto", DuelBookDB.settings.factionTheme == "auto")
check("bugs table exists", type(DuelBookDB.bugs) == "table" and type(DuelBookDB.bugs.list) == "table")
check("bugs schema is 1", DuelBookDB.bugs.schema == 1)

ns.InitUI()
ns.InitOptions()
check("pauldron frames exist", ns.mainFrame.pauldronLeft ~= nil and ns.mainFrame.pauldronRight ~= nil)
check("pauldron frames ignore the mouse", ns.mainFrame.pauldronLeft.mouse == false and ns.mainFrame.pauldronRight.mouse == false)
check("watermark exists", ns.mainFrame.watermark ~= nil)
check("auto theme resolves to Horde in this mock", ns.ResolveFactionTheme() == "horde")

ns.mainFrame.settingsButton.scripts.OnClick()
check("cog opens options", ns.optionsFrame:IsShown() == true)
check("escape lists options while it is open", UISpecialFrames[#UISpecialFrames] == "DuelBookOptionsFrame")

SlashCmdList["DUELBOOK"]("options")
check("slash options shows the panel", ns.optionsFrame:IsShown() == true)
ns.optionsFrame:Hide()
SlashCmdList["DUELBOOK"]("config")
check("config alias opens options", ns.optionsFrame:IsShown() == true)

DuelBookDB.settings.windowLocked = true
ns.mainFrame.scripts.OnDragStart(ns.mainFrame)
check("locked window does not start moving", ns.mainFrame.moved ~= true)
DuelBookDB.settings.windowLocked = false

ns.SetWindowScale("1.2", true)
check("silent scale updates the setting", DuelBookDB.settings.windowScale == 1.2)

-- Debug throw needs debug on. Migration kept debug true.
local before = #DuelBookDB.bugs.list
SlashCmdList["DUELBOOK"]("debug throw")
check("debug throw captures one issue", #DuelBookDB.bugs.list == before + 1)
local first = DuelBookDB.bugs.list[#DuelBookDB.bugs.list]
check("captured issue has a count", first.count == 1)
SlashCmdList["DUELBOOK"]("debug throw")
check("identical error increments count", first.count == 2, tostring(first.count))
check("session indicator counts the issue", ns.SessionBugCount() >= 1)
ns.RefreshBugIndicator()
check("red dot shows after a captured issue", ns.mainFrame.bugDot.shown == true)

for i = 1, 60 do
  ns.CaptureBug("unique error " .. tostring(i), "cap-test", "error")
end
check("stored bugs are capped at 50", #DuelBookDB.bugs.list <= 50, tostring(#DuelBookDB.bugs.list))

local report = ns.FormatBugReport("Ladder rows overlapped.")
check("report includes version", string.find(report, "0.9.2", 1, true) ~= nil)
check("report includes the paste line", string.find(report, "Paste this at github.com/McwigglesGIT/Duelbook/issues/new", 1, true) ~= nil)
check("report includes the description", string.find(report, "Ladder rows overlapped.", 1, true) ~= nil)
check("report includes a captured error heading", string.find(report, "## Captured errors", 1, true) ~= nil)

ns.OpenBugReport("")
check("report dialog opens", ns.reportFrame:IsShown() == true)
ns.reportFrame.edit:SetText("Copy box should open after save.")
ns.reportFrame.save.scripts.OnClick()
check("saving a report opens the copy box", ns.copyFrame:IsShown() == true)
check("copy box is highlighted", ns.copyFrame.edit.highlighted == true)
check("copy box text has the paste line", string.find(ns.copyFrame.edit:GetText() or "", "issues/new", 1, true) ~= nil)

check("error handler was chained", type(installedHandler) == "function")
if installedHandler then
  local result = installedHandler("other addon failed")
  check("previous error handler still runs", result == "previous")
end

SlashCmdList["DUELBOOK"]("bugs")
local sawList = false
for i = 1, #printed do
  if string.find(printed[i], "Captured issues:", 1, true) then
    sawList = true
  end
end
check("bugs command lists counts", sawList)

SlashCmdList["DUELBOOK"]("bugs clear")
check("clear without confirm keeps issues", #DuelBookDB.bugs.list > 0)
SlashCmdList["DUELBOOK"]("bugs clear confirm")
check("clear confirm empties issues", #DuelBookDB.bugs.list == 0)
check("clear confirm empties reports", #DuelBookDB.bugs.reports == 0)

-- Settings persist in the saved table the way /reload would read them back.
DuelBookDB.settings.windowOpacity = 0.7
DuelBookDB.settings.chatVerbosity = "quiet"
DuelBookDB.settings.showArmour = false
ns.InitDB()
check("opacity survives a second load", DuelBookDB.settings.windowOpacity == 0.7)
check("verbosity survives a second load", DuelBookDB.settings.chatVerbosity == "quiet")
check("armour toggle survives a second load", DuelBookDB.settings.showArmour == false)

local extractor = io.popen("python3 tools/extract_bugs.py tools/sample_DuelBook.lua")
local extracted = extractor:read("*a")
extractor:close()
check("extractor prints the sample issue", string.find(extracted, "Issue 1 (2x)", 1, true) ~= nil, extracted)
check("extractor prints the player description", string.find(extracted, "options window did not stay open", 1, true) ~= nil)
check("extractor prints the paste line", string.find(extracted, "Paste this at github.com/McwigglesGIT/Duelbook/issues/new", 1, true) ~= nil)

print("")
print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then
  os.exit(1)
end
