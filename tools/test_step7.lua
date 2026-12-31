-- Offline tests for DuelBook 0.6.0 matchmaking.
-- Deterministic pairing, gap widening, carry-over, daily cap,
-- 15-minute no-result, and round alignment.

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

-- 1700000100 is divisible by 300, so it is a round boundary.
local nowStamp = 1700000100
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
  function f:GetWidth() return self.width or 520 end
  function f:GetHeight() return self.height or 680 end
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

check("version is 0.9.2", ns.VERSION == "0.9.2")
check("schema is 10", DuelBookDB.schemaVersion == 10)
check("round seconds constant is 300", ns.MATCH_ROUND_SECONDS == 300)
check("round id aligns to the shared clock", ns.CurrentMatchRound(1700000100) == math.floor(1700000100 / 300))
check("next round is 300 seconds later", ns.NextMatchRoundStart(1700000100) == 1700000400)
check("countdown at a boundary is a full round", ns.SecondsToNextMatchRound(1700000100) == 300)
check("countdown mid-round", ns.SecondsToNextMatchRound(1700000160) == 240)

local roundId = ns.CurrentMatchRound(nowStamp)
local signedAt = nowStamp - 10

local ordered = {
  { name = "Dara Oakenshield", ratedRating = 1000, signedAt = signedAt, level = 60 },
  { name = "Asha Brightvale", ratedRating = 1200, signedAt = signedAt, level = 60 },
  { name = "Cora Windlane", ratedRating = 1020, signedAt = signedAt, level = 60 },
  { name = "Borin Stonehelm", ratedRating = 1180, signedAt = signedAt, level = 60 },
}
local shuffled = {
  ordered[3], ordered[1], ordered[4], ordered[2],
}

local pairsA = ns.ComputeRatedPairs(ordered, roundId, nowStamp)
local pairsB = ns.ComputeRatedPairs(shuffled, roundId, nowStamp)
check("four players make two pairs", #pairsA == 2, tostring(#pairsA))
check("differently ordered inputs pair the same", pairsA[1].a == pairsB[1].a and pairsA[1].b == pairsB[1].b and pairsA[2].a == pairsB[2].a and pairsA[2].b == pairsB[2].b)

local function PairHas(pairsOut, x, y)
  for i = 1, #pairsOut do
    local p = pairsOut[i]
    if (p.a == x and p.b == y) or (p.a == y and p.b == x) then
      return true
    end
  end
  return false
end
check("closest neighbours pair Asha with Borin", PairHas(pairsA, "Asha Brightvale", "Borin Stonehelm"))
check("closest neighbours pair Cora with Dara", PairHas(pairsA, "Cora Windlane", "Dara Oakenshield"))

-- Gap starts at 100. A 200-point gap should not pair on the first eligible round.
local wide = {
  { name = "High Rated", ratedRating = 1200, signedAt = nowStamp - 10, level = 60 },
  { name = "Low Rated", ratedRating = 1000, signedAt = nowStamp - 10, level = 60 },
}
local firstRound = ns.CurrentMatchRound(nowStamp)
local noPair = ns.ComputeRatedPairs(wide, firstRound, nowStamp)
check("gap of 200 does not pair at the starting allowance", #noPair == 0, tostring(#noPair))

-- After two waited rounds the allowance is 200.
local laterRound = firstRound + 2
local wideLater = {
  { name = "High Rated", ratedRating = 1200, signedAt = nowStamp - 10, level = 60 },
  { name = "Low Rated", ratedRating = 1000, signedAt = nowStamp - 10, level = 60 },
}
check("rounds waited grows from the sign-up stamp", ns.MatchRoundsWaited(nowStamp - 10, laterRound) >= 2)
check("allowed gap widens to 200", ns.MatchAllowedGap(nowStamp - 10, laterRound) == 200, tostring(ns.MatchAllowedGap(nowStamp - 10, laterRound)))
local widened = ns.ComputeRatedPairs(wideLater, laterRound, nowStamp)
check("widened gap pairs the waiting players", #widened == 1, tostring(#widened))

-- Carry-over: three players leave one unpaired.
local three = {
  { name = "Asha Brightvale", ratedRating = 1200, signedAt = signedAt, level = 60 },
  { name = "Borin Stonehelm", ratedRating = 1180, signedAt = signedAt, level = 60 },
  { name = "Cora Windlane", ratedRating = 900, signedAt = signedAt, level = 60 },
}
local threePairs, leftover = ns.ComputeRatedPairs(three, firstRound, nowStamp)
check("three players make one pair", #threePairs == 1, tostring(#threePairs))
check("unpaired player carries over", leftover and leftover[1] and leftover[1].name == "Cora Windlane", leftover and leftover[1] and leftover[1].name)

-- Daily cap uses shared confirmed results.
DuelBookDB.ratedDuels = {
  { winner = "Asha Brightvale", loser = "Borin Stonehelm", status = "confirmed", serverTime = nowStamp },
  { winner = "Borin Stonehelm", loser = "Asha Brightvale", status = "confirmed", serverTime = nowStamp + 1 },
  { winner = "Asha Brightvale", loser = "Borin Stonehelm", status = "confirmed", serverTime = nowStamp + 2 },
}
check("three confirmed results reach the daily cap", ns.PairAtDailyCap("Asha Brightvale", "Borin Stonehelm", nowStamp) == true)
local cappedPairs = ns.ComputeRatedPairs({
  { name = "Asha Brightvale", ratedRating = 1200, signedAt = signedAt, level = 60 },
  { name = "Borin Stonehelm", ratedRating = 1180, signedAt = signedAt, level = 60 },
}, firstRound, nowStamp)
check("capped pair is not matched again", #cappedPairs == 0, tostring(#cappedPairs))
DuelBookDB.ratedDuels = {}

-- Live four-player round through the sign-up list.
ns.RatedSignup()
local function SignRemote(name, rating)
  ns.HandleRatedSignup({
    name = name,
    level = 60,
    rating = rating,
    stamp = nowStamp,
    ratedVersion = 1,
  }, name)
end
SignRemote("Asha Brightvale", 1700)
SignRemote("Borin Stonehelm", 1680)
SignRemote("Cora Windlane", 1520)
-- Mod Host starts at 1500. Closest neighbours after sort:
-- Asha 1700, Borin 1680, Cora 1520, Mod Host 1500.
local liveRound = ns.CurrentMatchRound(nowStamp) + 1
ns.TakeMatchSnapshot(liveRound, nowStamp)
nowStamp = ns.MatchRoundStart(liveRound)
local livePairs = ns.RunMatchRound(liveRound, nowStamp)
check("live four-player round makes two pairs", livePairs and #livePairs == 2, livePairs and tostring(#livePairs))
local myMatch = ns.GetMyMatch()
check("local player is in a live match", myMatch ~= nil)
check("match starts pending until ack or grace", myMatch and (myMatch.status == "pending" or myMatch.status == "found"), myMatch and myMatch.status)

-- Opponent ack marks the match found.
if myMatch then
  local opponent = myMatch.a
  if opponent == "Mod Host" then
    opponent = myMatch.b
  end
  ns.HandleMatchAck({
    roundId = myMatch.roundId,
    nameA = myMatch.a,
    nameB = myMatch.b,
    stamp = nowStamp,
  }, opponent)
  check("matching ack marks opponent found", myMatch.status == "found", myMatch.status)
end

-- Ack grace: a pending match becomes found after 20 seconds.
if myMatch then
  myMatch.status = "pending"
  myMatch.createdAt = nowStamp
  nowStamp = nowStamp + 21
  ns.TickMatch()
  check("ack grace still shows the match", myMatch.status == "found", myMatch.status)
end

-- 15-minute no-result timeout returns both to the list.
if myMatch then
  myMatch.status = "found"
  myMatch.createdAt = nowStamp
  nowStamp = nowStamp + (15 * 60) + 1
  ns.TickMatch()
  check("15-minute timeout marks no result", myMatch.status == "noresult", myMatch.status)
  check("timed-out player stays signed up", ns.IsOnRatedList("Mod Host") == true)
end

-- Decode match ack.
local ack = ns.EncodeMatchAck(12, "Borin Stonehelm", "Asha Brightvale", nowStamp, 1)
local decoded = ns.DecodeShareMessage(ack)
check("match ack encodes names in sorted order", decoded and decoded.kind == "M" and decoded.nameA == "Asha Brightvale")

-- UI polish hooks.
ns.ShowRatedTab()
check("status strip exists", ns.mainFrame.statusStrip ~= nil)
check("primary button exists", ns.mainFrame.primaryButton ~= nil)
check("my match panel exists", ns.mainFrame.matchPanel ~= nil)
check("manual challenge fallback remains", ns.mainFrame.challengeButton ~= nil)
check("key binding helper exists", type(DuelBook_Toggle) == "function")
check("binding header is set", BINDING_HEADER_DUELBOOK == "DuelBook")

-- Report button re-sends a local capture; it does not pick a winner.
check("report re-send without a local capture fails", ns.ResendRatedReport() == false)

-- resettest clears matches too.
DuelBookDB.ratedMatches = { { id = "x", status = "found", test = true, season = "alpha" } }
SlashCmdList["DUELBOOK"]("resettest confirm")
check("resettest clears test-season matches", #DuelBookDB.ratedMatches == 0)

print("")
print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then
  os.exit(1)
end
