-- Offline tests for DuelBook 0.6.1 window redesign.
-- Checks version, rank bands, custom scroll gutters, and that recent rows
-- no longer append [test] to winner names.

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

local function NewRegion()
  local r = { shown = true, text = "" }
  function r:SetPoint() end
  function r:SetAllPoints() end
  function r:SetWidth(w) self.width = w end
  function r:SetHeight(h) self.height = h end
  function r:SetTexture(path) self.texture = path end
  function r:GetTexture() return self.texture end
  function r:SetColorTexture(cr, cg, cb, ca) self.color = { cr, cg, cb, ca } end
  function r:SetVertexColor() end
  function r:SetRotation() end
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
  local f = { events = {}, shown = true, scripts = {} }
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
  function f:EnableMouse() end
  function f:EnableMouseWheel() end
  function f:SetMovable() end
  function f:RegisterForDrag() end
  function f:StartMoving() end
  function f:StopMovingOrSizing() end
  function f:SetScale(s) self.scale = s end
  function f:CreateTexture() return NewRegion() end
  function f:CreateFontString() return NewRegion() end
  function f:Show() self.shown = true end
  function f:Hide() self.shown = false end
  function f:IsShown() return self.shown end
  function f:SetText(t) self.text = t end
  function f:SetTextColor() end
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
loadAddonFile("DuelBook/Levels.lua")
loadAddonFile("DuelBook/Rating.lua")
loadAddonFile("DuelBook/Capture.lua")
loadAddonFile("DuelBook/Comm.lua")
loadAddonFile("DuelBook/Rated.lua")
loadAddonFile("DuelBook/Match.lua")
loadAddonFile("DuelBook/UI.lua")
loadAddonFile("DuelBook/Minimap.lua")
loadAddonFile("DuelBook/CommTest.lua")

DuelBookDB = nil
frames[1].OnEvent(frames[1], "ADDON_LOADED", "DuelBook")
frames[1].OnEvent(frames[1], "PLAYER_LOGIN")

check("version is 0.9.0", ns.VERSION == "0.9.0" and ns.ADDON_VERSION == "0.9.0")
check("schema is 10", DuelBookDB.schemaVersion == 10)
check("test season stays on", ns.TEST_SEASON == true)

local name, badge = ns.GetRankBand(1500)
check("starting rating is the Duelist band", name == "Duelist" and badge == 3, tostring(name) .. " " .. tostring(badge))
name, badge = ns.GetRankBand(1440)
check("low rating is the Squire band", name == "Squire" and badge == 1)
name, badge = ns.GetRankBand(2200)
check("high rating is the Sovereign band", name == "Sovereign" and badge == 14)

ns.InitUI()
check("window uses manual textures", ns.backdropStatus.path == "manual textures")
check("opaque fallback background exists", ns.mainFrame.fallbackBg ~= nil)
check("custom ladder gutter exists", ns.mainFrame.ladderGutter ~= nil)
check("custom recent gutter exists", ns.mainFrame.recentGutter ~= nil)
check("no FauxScrollFrame ladder widget", ns.mainFrame.scroll == ns.mainFrame.ladderGutter)
check("close button exists", ns.mainFrame.closeButton ~= nil)
check("settings button exists", ns.mainFrame.settingsButton ~= nil)
check("recent nav tab exists", ns.mainFrame.tabRecent ~= nil)
check("live refresh script exists", ns.mainFrame.scripts.OnUpdate ~= nil)
check("rank badge probe ran", type(ns.rankBadgeLoaded) == "table")

ns.ConsiderDuel("Asha Brightvale", "Borin Stonehelm", "knockout", 60, 60, "test", "test", false)
ns.ToggleMainWindow()
check("ladder title returns on the ladder tab", ns.mainFrame.ladderTitle.shown == true)
check("top ladder row has a rank emblem", ns.mainFrame.ladderRows[1].emblem ~= nil)
check("ladder name is not marked with an asterisk", ns.mainFrame.ladderRows[1].col1:GetText() == "1")

ns.mainFrame.tabRecent.scripts.OnClick()
local winner = ns.mainFrame.recentRows[1].col2:GetText()
check("recent winner name has no [test] suffix", winner == "Asha Brightvale", tostring(winner))
check("recent status badge is separate from the name", ns.mainFrame.recentRows[1].col1:GetText() == "T")

ns.ShowRatedTab()
check("rated primary button exists", ns.mainFrame.primaryButton ~= nil)
check("my match panel exists", ns.mainFrame.matchPanel ~= nil)
check("my match panel has an emblem slot", ns.mainFrame.matchPanel.emblem ~= nil)

print("")
print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then
  os.exit(1)
end
