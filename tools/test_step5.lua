-- Offline tests for DuelBook step 5.
-- Message encode/decode, dedupe, confirmation, throttle, scale, and sharing.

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

local nowStamp = 1700000000
local whoClock = 100
function GetServerTime()
  return nowStamp
end
function GetTime()
  return whoClock
end
function GetBuildInfo()
  return "1.60.1", "71619", "Dec 21 2026", 16001
end
function IsLoggedIn()
  return false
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

local addonSent = {}
function SendAddonMessage(prefix, message, channel, target)
  addonSent[#addonSent + 1] = { prefix, message, channel, target }
end
function RegisterAddonMessagePrefix()
  return true
end
function JoinChannelByName()
  return 0, "DuelBookShare"
end
function SendChatMessage() end
function GetChannelName()
  return 7
end
function GetNumPartyMembers()
  return 1
end
function GetNumRaidMembers()
  return 0
end
function GetGuildInfo()
  return "Test Guild"
end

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
  function f:GetWidth() return self.width or 500 end
  function f:GetHeight() return self.height or 540 end
  function f:SetPoint() end
  function f:ClearAllPoints() end
  function f:GetPoint() return "CENTER", nil, nil, 0, 40 end
  function f:SetFrameStrata() end
  function f:EnableMouse() end
  function f:SetMovable() end
  function f:RegisterForDrag() end
  function f:StartMoving() end
  function f:StopMovingOrSizing() end
  function f:SetBackdrop() end
  function f:SetBackdropColor() end
  function f:SetBackdropBorderColor() end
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

check("schema is 10", DuelBookDB.schemaVersion == 10)
check("share starts on", DuelBookDB.settings.shareEnabled == true)
check("confirmed-only switch defaults off", ns.PUBLIC_LADDER_CONFIRMED_ONLY == false)

-- Encode / decode
local announce = ns.EncodeAnnounce("Asha Brightvale", 60, "MAGE")
local decoded = ns.DecodeShareMessage(announce)
check("announce encodes", decoded and decoded.kind == "A" and decoded.name == "Asha Brightvale")
check("announce keeps class", decoded.classFile == "MAGE")

local duelMsg = ns.EncodeDuel({
  id = "Asha Brightvale~Borin Stonehelm~knockout~28333333",
  winner = "Asha Brightvale",
  loser = "Borin Stonehelm",
  serverTime = 1700000000,
  outcome = "knockout",
  winnerLevel = 60,
  loserLevel = 60,
}, "Asha Brightvale")
local duelDecoded = ns.DecodeShareMessage(duelMsg)
check("duel encodes winner", duelDecoded and duelDecoded.winner == "Asha Brightvale")
check("duel encodes time", duelDecoded.stamp == 1700000000)

local bad, err = ns.DecodeShareMessage("hello")
check("malformed message rejected", bad == nil, err)
local huge = string.rep("x", 250)
bad, err = ns.DecodeShareMessage(huge)
check("oversized message rejected", bad == nil, err)
bad, err = ns.DecodeShareMessage("DB5|9|A|Asha Brightvale|60|MAGE")
check("wrong version rejected", bad == nil, err)

-- Deterministic ids
local id1 = ns.MakeDuelId("Asha Brightvale", "Borin Stonehelm", "knockout", 1700000000)
local id2 = ns.MakeDuelId("Asha Brightvale", "Borin Stonehelm", "knockout", 1700000010)
check("nearby times share one id window", id1 == id2, id1 .. " vs " .. id2)

-- Receive announce caches level
ns.HandleSharePayload(announce, "Asha Brightvale")
check("announced level cached", ns.LookupLevel("Asha Brightvale") == 60)
check("announced class cached", ns.GetClass("Asha Brightvale") == "MAGE")

-- One-sided report is unconfirmed and still rates
local before = #DuelBookDB.duels
ns.HandleSharePayload(duelMsg, "Asha Brightvale")
check("reported duel stored", #DuelBookDB.duels == before + 1)
local stored = DuelBookDB.duels[#DuelBookDB.duels]
check("one-sided report is unconfirmed", stored.confirm == "unconfirmed", stored.confirm)
check("unconfirmed report updates ladder", DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"].publicElo == 1520)

-- Duplicate id ignored as a second count
ns.HandleSharePayload(duelMsg, "Asha Brightvale")
check("duplicate report does not add a row", #DuelBookDB.duels == before + 1)
check("duplicate does not change rating again", DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"].publicElo == 1520)

-- Other duelist confirms
local confirmMsg = ns.EncodeDuel(stored, "Borin Stonehelm")
ns.HandleSharePayload(confirmMsg, "Borin Stonehelm")
check("both sides make the duel confirmed", stored.confirm == "confirmed", stored.confirm)
check("confirm does not double count", DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"].wins == 1)

-- Self messages ignored
local selfMsg = ns.EncodeAnnounce("Mod Host", 60, "MAGE")
local accepted = ns.HandleSharePayload(selfMsg, "Mod Host")
check("message from self ignored", accepted == false)

-- Local capture merges with a report of the same duel
units.target = { name = "Cora Windlane", level = 60, classFile = "ROGUE" }
units.mouseover = { name = "Dara Oakenshield", level = 60, classFile = "HUNTER" }
local report = ns.EncodeDuel({
  id = ns.MakeDuelId("Cora Windlane", "Dara Oakenshield", "knockout", nowStamp),
  winner = "Cora Windlane",
  loser = "Dara Oakenshield",
  serverTime = nowStamp,
  outcome = "knockout",
  winnerLevel = 60,
  loserLevel = 60,
}, "Cora Windlane")
ns.HandleSharePayload(report, "Cora Windlane")
local countAfterReport = #DuelBookDB.duels
ns.OnSystemChat("Cora Windlane has defeated Dara Oakenshield in a duel")
check("local capture merges instead of adding a row", #DuelBookDB.duels == countAfterReport)
local merged = ns.FindMatchingDuel("Cora Windlane", "Dara Oakenshield", "knockout", nowStamp)
check("merged duel is marked local", merged and merged.localSeen == true)

-- Out of order rebuild stays deterministic
ns.HandleSharePayload(ns.EncodeDuel({
  winner = "Zed Late",
  loser = "Amy Early",
  serverTime = nowStamp - 100,
  outcome = "fled",
  winnerLevel = 60,
  loserLevel = 60,
  id = ns.MakeDuelId("Zed Late", "Amy Early", "fled", nowStamp - 100),
}, "Zed Late"), "Zed Late")
local eloAfterLate = DuelBookDB.publicElo.alpha["60"]["Zed Late"].publicElo
ns.RebuildRatings(true)
check("rebuild after out-of-order report is stable", DuelBookDB.publicElo.alpha["60"]["Zed Late"].publicElo == eloAfterLate)

-- Throttle: more than 4 sends in 10 seconds are queued
addonSent = {}
for _ = 1, 6 do
  ns.QueueShare(ns.EncodeAnnounce("Mod Host", 60, "MAGE"))
end
check("throttle allows only a few sends", ns._ShareSendCount() <= 4, tostring(ns._ShareSendCount()))
check("extra sends wait in the queue", ns._ShareQueueLength() >= 1, tostring(ns._ShareQueueLength()))

-- Share off ignores incoming
SlashCmdList["DUELBOOK"]("share off")
check("share off saved", DuelBookDB.settings.shareEnabled == false)
local ignored = ns.HandleSharePayload(ns.EncodeAnnounce("New Person", 60, "PRIEST"), "New Person")
check("share off ignores incoming", ignored == false)
SlashCmdList["DUELBOOK"]("share on")

-- Scale command
SlashCmdList["DUELBOOK"]("scale 1.2")
check("scale saved", DuelBookDB.settings.windowScale == 1.2)
check("scale applied", ns.mainFrame.scale == 1.2)
SlashCmdList["DUELBOOK"]("scale 2")
check("bad scale rejected", DuelBookDB.settings.windowScale == 1.2)

-- Rated tab still placeholder
ns.ToggleMainWindow()
ns.mainFrame.tabRated.scripts.OnClick()
check("locked ranked tab stays closed", ns.GetCurrentTab() == "ladder")
check("rated tab shows the sign-up button", ns.mainFrame.signupButton ~= nil)
check("bottom ladder tab exists", ns.mainFrame.tabLadder ~= nil)
check("backdrop path recorded", ns.backdropStatus and ns.backdropStatus.path == "manual textures")
check("opaque fallback background exists", ns.mainFrame.fallbackBg ~= nil)
SlashCmdList["DUELBOOK"]("debug")
local sawBackdrop = false
for i = 1, #printed do
  if string.find(printed[i], "Backdrop check:", 1, true) then
    sawBackdrop = true
  end
end
check("debug prints the backdrop path", sawBackdrop)

-- resettest clears shared test-season rows too
SlashCmdList["DUELBOOK"]("resettest confirm")
check("resettest clears shared duels", #DuelBookDB.duels == 0)
check("resettest clears publicElo.alpha", next(DuelBookDB.publicElo.alpha["60"]) == nil)

print("")
print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then
  os.exit(1)
end
