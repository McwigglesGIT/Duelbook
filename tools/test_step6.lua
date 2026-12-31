-- Offline tests for DuelBook 0.5.0 rated tab.
-- Rated Elo isolation, sign-up dedupe/stale/reset, challenge expiry,
-- result confirmation/dispute, and the 3-per-day pair cap.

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

function SendAddonMessage() end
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
  function f:GetHeight() return self.height or 640 end
  function f:SetPoint() end
  function f:ClearAllPoints() end
  function f:GetPoint() return "CENTER", nil, nil, 0, 40 end
  function f:SetFrameStrata() end
  function f:EnableMouse() end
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
ns.RATED_OPEN_QUEUE = true
ns.FEATURE_RANKED = true
frames[1].OnEvent(frames[1], "ADDON_LOADED", "DuelBook")
frames[1].OnEvent(frames[1], "PLAYER_LOGIN")

check("version is 0.9.0", ns.VERSION == "0.9.0" and ns.ADDON_VERSION == "0.9.0")
check("schema is 10", DuelBookDB.schemaVersion == 10)
check("event log table exists", type(DuelBookDB.eventLog) == "table")
check("ratedElo.alpha exists", type(DuelBookDB.ratedElo.alpha) == "table")
check("reset hour defaults to 18", DuelBookDB.settings.ratedResetHour == 18)

-- Public duel must not touch rated Elo.
ns.ConsiderDuel("Asha Brightvale", "Borin Stonehelm", "knockout", 60, 60, "test", "test", false)
check("public duel updates public Elo", DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"].publicElo == 1520)
check("public duel leaves rated Elo empty", next(DuelBookDB.ratedElo.alpha) == nil)

-- Fake testduel touches neither ladder.
local publicBefore = DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"].publicElo
ns.InsertTestDuel("")
check("fake testduel leaves public Elo", DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"].publicElo == publicBefore)
check("fake testduel leaves rated Elo empty", next(DuelBookDB.ratedElo.alpha) == nil)

-- Sign-up refuses a player who is not 60.
units.player.level = 42
printed = {}
local refused = ns.RatedSignup()
check("under-60 sign-up refused", refused == false)
local sawWhy = false
local notes = DuelBookDB.notifications or {}
for i = 1, #notes do
  if string.find(notes[i].text or "", "level 60", 1, true) then
    sawWhy = true
  end
end
check("under-60 refusal says why", sawWhy)
units.player.level = 60

check("level 60 sign-up works", ns.RatedSignup() == true)
check("self is on the list", ns.IsOnRatedList("Mod Host") == true)

-- Incoming sign-up, duplicate refresh, malformed ignore.
local signupMsg = ns.EncodeRatedSignup("Asha Brightvale", 60, 1000, nowStamp, 1)
check("signup message decodes", ns.DecodeShareMessage(signupMsg).kind == "S")
ns.HandleSharePayload(signupMsg, "Asha Brightvale")
check("remote sign-up stored", ns.IsOnRatedList("Asha Brightvale") == true)
ns.HandleSharePayload(signupMsg, "Asha Brightvale")
local list = ns.GetRatedSignupList()
local ashaCount = 0
for i = 1, #list do
  if list[i].name == "Asha Brightvale" then
    ashaCount = ashaCount + 1
  end
end
check("duplicate sign-up stays one row", ashaCount == 1, tostring(ashaCount))

local badSignup = ns.DecodeShareMessage("DB5|1|S||60|1000|" .. nowStamp .. "|1")
check("malformed signup decoded as S", badSignup and badSignup.kind == "S")
local badAccepted = ns.HandleRatedSignup(badSignup, "Nobody")
check("malformed signup ignored", badAccepted == false)

-- Sort by rating.
ns.HandleRatedSignup({
  name = "Cora Windlane",
  level = 60,
  rating = 1600,
  stamp = nowStamp,
  ratedVersion = 1,
}, "Cora Windlane")
list = ns.GetRatedSignupList()
check("sign-up list sorts by rating", list[1].name == "Cora Windlane", list[1] and list[1].name)

-- Stale drop after 30 minutes with no re-announce.
local ashaRow = ns.GetRatedSignup("Asha Brightvale")
ashaRow.lastSeen = nowStamp - (31 * 60)
ns.PruneRatedSignups(nowStamp)
check("stale sign-up dropped", ns.IsOnRatedList("Asha Brightvale") == false)

-- Daily reset discards older entries.
ns.HandleRatedSignup({
  name = "Asha Brightvale",
  level = 60,
  rating = 1000,
  stamp = nowStamp,
  ratedVersion = 1,
}, "Asha Brightvale")
local lastReset = ns.LastRatedReset(nowStamp)
local old = ns.GetRatedSignup("Asha Brightvale")
old.signedAt = lastReset - 10
old.lastSeen = lastReset - 10
ns.PruneRatedSignups(nowStamp)
check("pre-reset sign-up discarded", ns.IsOnRatedList("Asha Brightvale") == false)

-- resettime command
SlashCmdList["DUELBOOK"]("resettime 19:30")
check("resettime saved hour", DuelBookDB.settings.ratedResetHour == 19)
check("resettime saved minute", DuelBookDB.settings.ratedResetMinute == 30)
SlashCmdList["DUELBOOK"]("resettime 18:00")

-- Put both players back on the list for challenge and result tests.
ns.RatedSignup()
ns.HandleRatedSignup({
  name = "Asha Brightvale",
  level = 60,
  rating = 1000,
  stamp = nowStamp,
  ratedVersion = 1,
}, "Asha Brightvale")

-- Challenge from a player not on the list is ignored.
ns.HandleRatedChallenge({
  fromName = "Ghost Player",
  toName = "Mod Host",
  stamp = nowStamp,
}, "Ghost Player")
check("challenge from unlisted player ignored", ns.challengePopup == nil or ns.challengePopup:IsShown() == false)

-- Incoming challenge shows the popup and never auto-accepts.
ns.InitUI()
ns.HandleSharePayload(ns.EncodeRatedChallenge("C", "Asha Brightvale", "Mod Host", nowStamp, 1), "Asha Brightvale")
check("challenge popup shown", ns.challengePopup and ns.challengePopup:IsShown() == true)
local pending = DuelBookDB.ratedChallenges[#DuelBookDB.ratedChallenges]
check("incoming challenge stays pending", pending and pending.status == "pending" and pending.toAccepted == false)

-- Expiry after 2 minutes hides the popup.
nowStamp = nowStamp + 121
ns.TickRated()
check("challenge expired", pending.status == "expired", pending.status)
check("popup hidden on expiry", ns.challengePopup:IsShown() == false)

-- Fresh challenge, accept, then both sides ready.
ns.HandleRatedSignup({
  name = "Asha Brightvale",
  level = 60,
  rating = 1000,
  stamp = nowStamp,
  ratedVersion = 1,
}, "Asha Brightvale")
ns.HandleRatedChallenge({
  fromName = "Asha Brightvale",
  toName = "Mod Host",
  stamp = nowStamp,
}, "Asha Brightvale")
check("accept works", ns.AcceptRatedChallenge() == true)
pending = DuelBookDB.ratedChallenges[#DuelBookDB.ratedChallenges]
check("accepted challenge is ready", pending.status == "accepted")

-- Rate-limit incoming challenges from the same sender.
local allowed = 0
for _ = 1, 5 do
  if ns.HandleRatedChallenge({
    fromName = "Asha Brightvale",
    toName = "Mod Host",
    stamp = nowStamp,
  }, "Asha Brightvale") then
    allowed = allowed + 1
  end
end
check("incoming challenges are rate-limited", allowed <= 3, tostring(allowed))

-- Rated result confirmation. Reports come from the two duelists.
local publicAsha = DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"] and DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"].publicElo
ns.HandleRatedReport({
  id = "Mod Host~Asha Brightvale~knockout~1",
  winner = "Mod Host",
  loser = "Asha Brightvale",
  stamp = nowStamp,
  outcome = "knockout",
  reporter = "Mod Host",
  winnerLevel = 60,
  loserLevel = 60,
}, "Mod Host")
local rated = DuelBookDB.ratedDuels[#DuelBookDB.ratedDuels]
check("one rated report stays unconfirmed", rated.status == "unconfirmed", rated.status)
check("one report does not change rated Elo", DuelBookDB.ratedElo.alpha["Mod Host"].ratedElo == 1500)

ns.HandleRatedReport({
  id = rated.id,
  winner = "Mod Host",
  loser = "Asha Brightvale",
  stamp = nowStamp,
  outcome = "knockout",
  reporter = "Asha Brightvale",
  winnerLevel = 60,
  loserLevel = 60,
}, "Asha Brightvale")
check("matching reports confirm", rated.status == "confirmed", rated.status)
check("rated winner starts from 1500 to 1520", DuelBookDB.ratedElo.alpha["Mod Host"].ratedElo == 1520, tostring(DuelBookDB.ratedElo.alpha["Mod Host"] and DuelBookDB.ratedElo.alpha["Mod Host"].ratedElo))
check("rated loser becomes 1480", DuelBookDB.ratedElo.alpha["Asha Brightvale"].ratedElo == 1480)
local publicAfter = DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"] and DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"].publicElo
check("rated confirm does not change public Elo", publicAfter == publicAsha, tostring(publicAsha) .. " vs " .. tostring(publicAfter))

-- Third-party report never confirms.
local thirdParty = ns.HandleRatedReport({
  id = "Other~Fight~knockout~2",
  winner = "Cora Windlane",
  loser = "Dara Oakenshield",
  stamp = nowStamp,
  outcome = "knockout",
  reporter = "Mod Host",
  winnerLevel = 60,
  loserLevel = 60,
}, "Mod Host")
check("third-party rated report ignored", thirdParty == false)

-- Disputed result.
nowStamp = nowStamp + 700
ns.HandleRatedSignup({
  name = "Asha Brightvale",
  level = 60,
  rating = DuelBookDB.ratedElo.alpha["Asha Brightvale"].ratedElo,
  stamp = nowStamp,
  ratedVersion = 1,
}, "Asha Brightvale")
ns.RatedSignup()
ns.HandleRatedReport({
  id = "dispute-1",
  winner = "Mod Host",
  loser = "Asha Brightvale",
  stamp = nowStamp,
  outcome = "knockout",
  reporter = "Mod Host",
  winnerLevel = 60,
  loserLevel = 60,
}, "Mod Host")
local disputed = DuelBookDB.ratedDuels[#DuelBookDB.ratedDuels]
local ratingBeforeDispute = DuelBookDB.ratedElo.alpha["Mod Host"].ratedElo
ns.HandleRatedReport({
  id = "dispute-1",
  winner = "Asha Brightvale",
  loser = "Mod Host",
  stamp = nowStamp,
  outcome = "knockout",
  reporter = "Asha Brightvale",
  winnerLevel = 60,
  loserLevel = 60,
}, "Asha Brightvale")
check("disagreeing reports are disputed", disputed.status == "disputed", disputed.status)
check("disputed result does not change rated Elo", DuelBookDB.ratedElo.alpha["Mod Host"].ratedElo == ratingBeforeDispute)

-- Unconfirmed timeout.
nowStamp = nowStamp + 700
ns.HandleRatedReport({
  id = "solo-1",
  winner = "Mod Host",
  loser = "Asha Brightvale",
  stamp = nowStamp,
  outcome = "fled",
  reporter = "Mod Host",
  winnerLevel = 60,
  loserLevel = 60,
}, "Mod Host")
local solo = DuelBookDB.ratedDuels[#DuelBookDB.ratedDuels]
nowStamp = nowStamp + 601
ns.TickRated()
check("one report after 10 minutes stays unconfirmed", solo.status == "unconfirmed", solo.status)

-- Pair cap: 3 confirmed credits, 4th is capped.
local function ConfirmPair(stamp)
  ns.HandleRatedSignup({
    name = "Asha Brightvale",
    level = 60,
    rating = ns.GetRatedRating("Asha Brightvale"),
    stamp = stamp,
    ratedVersion = 1,
  }, "Asha Brightvale")
  ns.RatedSignup()
  ns.HandleRatedReport({
    id = "cap-" .. tostring(stamp),
    winner = "Mod Host",
    loser = "Asha Brightvale",
    stamp = stamp,
    outcome = "knockout",
    reporter = "Mod Host",
    winnerLevel = 60,
    loserLevel = 60,
  }, "Mod Host")
  ns.HandleRatedReport({
    id = "cap-" .. tostring(stamp),
    winner = "Mod Host",
    loser = "Asha Brightvale",
    stamp = stamp,
    outcome = "knockout",
    reporter = "Asha Brightvale",
    winnerLevel = 60,
    loserLevel = 60,
  }, "Asha Brightvale")
  return DuelBookDB.ratedDuels[#DuelBookDB.ratedDuels]
end

-- One confirm already happened above. Two more reach the cap of 3.
nowStamp = nowStamp + 700
local second = ConfirmPair(nowStamp)
check("second pair credit confirms", second.status == "confirmed", second.status)
nowStamp = nowStamp + 700
local third = ConfirmPair(nowStamp)
check("third pair credit confirms", third.status == "confirmed", third.status)
local ratingAtCap = DuelBookDB.ratedElo.alpha["Mod Host"].ratedElo
nowStamp = nowStamp + 700
local fourth = ConfirmPair(nowStamp)
check("fourth same-day pair is capped", fourth.status == "capped", fourth.status)
check("capped duel does not change rated Elo", DuelBookDB.ratedElo.alpha["Mod Host"].ratedElo == ratingAtCap)

-- Pairing helper exists and stays unused by the tab.
local closest = ns.FindClosestRatedOpponent("Mod Host")
check("pairing helper returns a signed-up opponent", closest ~= nil and closest.name ~= "Mod Host")

-- Commands and UI.
ns.ShowRatedTab()
check("rated command opens the rated tab", ns.mainFrame:IsShown() == true)
check("primary action button exists", ns.mainFrame.primaryButton ~= nil)
check("sign-up button alias exists", ns.mainFrame.signupButton ~= nil)
check("manual texture path", ns.backdropStatus.path == "manual textures")
SlashCmdList["DUELBOOK"]("log 5")
check("event log command runs", true)
SlashCmdList["DUELBOOK"]("debug")
local sawVersion = false
for i = 1, #printed do
  if string.find(printed[i], "Version: 0.9.0", 1, true) then
    sawVersion = true
  end
end
check("debug prints version 0.9.0", sawVersion)

-- resettest clears rated alpha too.
SlashCmdList["DUELBOOK"]("resettest confirm")
check("resettest clears ratedElo.alpha", next(DuelBookDB.ratedElo.alpha) == nil)
check("resettest clears rated sign-ups", next(DuelBookDB.ratedSignups) == nil)
check("resettest leaves public release ready", type(DuelBookDB.publicElo.release) == "table")

print("")
print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then
  os.exit(1)
end