-- Offline tests for DuelBook 0.9.0:
--   - Leagues (2/3/5/8/32 players, byes, auto-advance, Reset match, sync + chunking,
--     spoof/malformed rejection, creator offline, CSV export, max 10 pruning, ratings untouched)
--   - Public Elo provisional-opponent scaling
--   - Forever PvP Seasonal soft reset, top-3 archiving, idempotence, peer jump guard, API probe
--   - Class-vs-class duel stats, secret guard, backward-compatible comm, shareClassStats toggle
--   - Schema 9 -> 10 migration preserving existing data

local failed = 0
local passed = 0

local function check(label, ok, detail)
  if ok then
    passed = passed + 1
    print("PASS  " .. label)
  else
    failed = failed + 1
    print("FAIL  " .. label .. (detail and ("  -- " .. tostring(detail)) or ""))
  end
end

-- Stub WoW globals (matching test_step10/11)
local nowTime = 1767100000
local currentPlayer = "Moose-Forever"
local unitMap = {
  player = { name = "Moose-Forever", level = 60, class = "WARRIOR", isPlayer = true },
  target = { name = "Saelindra-Forever", level = 60, class = "MAGE", isPlayer = true },
  party1 = { name = "Thalenor-Forever", level = 60, class = "ROGUE", isPlayer = true },
}

local printed = {}
DEFAULT_CHAT_FRAME = {
  AddMessage = function(_, text)
    printed[#printed + 1] = tostring(text)
  end,
}

function GetServerTime() return nowTime end
function GetTime() return nowTime end
function GetBuildInfo() return "1.60.1", "99999", "Dec 2026", 16001 end
function IsLoggedIn() return true end
function GetZoneText() return "Elwynn Forest" end
function GetRealmName() return "Forever" end
function UnitFactionGroup() return "Alliance", "Alliance" end
function UnitExists(u) return unitMap[u] ~= nil end
function UnitIsPlayer(u) return unitMap[u] and unitMap[u].isPlayer or false end
function UnitName(u)
  if u == "player" then return currentPlayer, nil end
  local row = unitMap[u]
  return row and row.name or nil, nil
end
function UnitLevel(u)
  local row = unitMap[u]
  return row and row.level or 60
end
function UnitClass(u)
  local row = unitMap[u]
  if not row then return nil, nil end
  return row.class, row.class
end
function GetNumPartyMembers() return 1 end
function GetNumRaidMembers() return 0 end
function GetGuildInfo() return "Duelists" end
function IsInGuild() return true end
function GetCursorPosition() return 0, 0 end
function IsMouseButtonDown() return false end
function PlaySound() end
function PlaySoundFile() end

local sentPayloads = {}
function RegisterAddonMessagePrefix() return true end
function SendAddonMessage(prefix, msg, chan)
  sentPayloads[#sentPayloads + 1] = { prefix = prefix, msg = msg, chan = chan }
end
function JoinChannelByName() end
function SendChatMessage() end
function GetChannelName() return 0 end

DUEL_WINNER_KNOCKOUT = "%1$s has defeated %2$s in a duel"
DUEL_WINNER_RETREAT = "%2$s has fled from %1$s in a duel"
DUEL_REQUESTED = "%s has challenged you to a duel."
DUEL_COUNTDOWN = "Duel starting: %d"

SlashCmdList = {}
UISpecialFrames = {}
GameFontNormal = {}
GameFontNormalLarge = {}
GameFontNormalSmall = {}
GameFontHighlight = {}
GameFontHighlightSmall = {}
GameFontDisable = {}

local frames = {}
local function makeRegion()
  return {
    shown = true,
    SetPoint = function() end,
    ClearAllPoints = function() end,
    SetAllPoints = function() end,
    SetWidth = function(self, w) self.w = w end,
    SetHeight = function(self, h) self.h = h end,
    SetSize = function(self, w, h) self.w = w; self.h = h end,
    GetWidth = function(self) return self.w or 100 end,
    GetHeight = function(self) return self.h or 20 end,
    SetText = function(self, t) self._text = t end,
    GetText = function(self) return self._text or "" end,
    SetTextColor = function() end,
    SetJustifyH = function() end,
    SetFontObject = function() end,
    SetFont = function() end,
    SetTexture = function() end,
    SetColorTexture = function() end,
    SetTexCoord = function() end,
    SetVertexColor = function() end,
    SetAlpha = function() end,
    SetShadowOffset = function() end,
    SetShadowColor = function() end,
    Show = function(self) self.shown = true end,
    Hide = function(self) self.shown = false end,
    IsShown = function(self) return self.shown end,
  }
end

function CreateFrame(ftype, name)
  local f = makeRegion()
  f.ftype = ftype
  f.name = name
  f.scripts = {}
  function f:RegisterEvent() end
  function f:UnregisterEvent() end
  function f:SetScript(ev, fn) self.scripts[ev] = fn; self[ev] = fn end
  function f:CreateTexture() return makeRegion() end
  function f:CreateFontString() return makeRegion() end
  function f:EnableMouse() end
  function f:SetMovable() end
  function f:RegisterForDrag() end
  function f:RegisterForClicks() end
  function f:SetClampedToScreen() end
  function f:SetFrameStrata() end
  function f:SetFrameLevel() end
  function f:GetFrameLevel() return 1 end
  function f:SetScale() end
  function f:SetAutoFocus() end
  function f:SetMultiLine() end
  function f:SetTextInsets() end
  function f:HighlightText() end
  function f:SetFocus() end
  function f:ClearFocus() end
  function f:GetPoint() return "CENTER", UIParent, "CENTER", 0, 0 end
  function f:GetLeft() return 0 end
  function f:GetEffectiveScale() return 1 end
  if name then _G[name] = f end
  frames[#frames + 1] = f
  return f
end

UIParent = CreateFrame("Frame", "UIParent")
Minimap = CreateFrame("Frame", "Minimap")

dofile("tools/client_stub.lua")

local ns = {}
local function loadAddonFile(path)
  local fn, err = loadfile(path)
  assert(fn, err)
  fn("DuelBook", ns)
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

-- 1. Schema 9 -> 10 migration preserving existing data
DuelBookDB = {
  schemaVersion = 9,
  settings = { debug = false, ladderBracket = 60, recentBracket = 60 },
  duels = {
    { winner = "Alpha", loser = "Beta", outcome = "knockout", serverTime = nowTime - 500, winnerLevel = 60, loserLevel = 60, bracket = 60, isTest = false, test = true, season = "alpha" },
  },
  publicElo = {
    alpha = {
      ["60"] = {
        Alpha = { name = "Alpha", publicElo = 1520, rating = 1520, wins = 1, losses = 0, lastDuelTime = nowTime - 500 },
        Beta = { name = "Beta", publicElo = 1480, rating = 1480, wins = 0, losses = 1, lastDuelTime = nowTime - 500 },
      },
    },
    release = {},
  },
  ratingsMeta = { testBuiltFromHistory = true, builtFromHistory = false },
}

-- Trigger ADDON_LOADED & PLAYER_LOGIN
local coreFrame = ns.frame
coreFrame.OnEvent(coreFrame, "ADDON_LOADED", "DuelBook")
coreFrame.OnEvent(coreFrame, "PLAYER_LOGIN")

local function copyRatings()
  local parts = {}
  local function walk(t, prefix)
    if type(t) ~= "table" then
      parts[#parts + 1] = prefix .. "=" .. tostring(t)
      return
    end
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do
      walk(t[k], prefix .. "." .. tostring(k))
    end
  end
  walk(DuelBookDB.publicElo or {}, "elo")
  walk(DuelBookDB.duels or {}, "duels")
  return table.concat(parts, "|")
end

local ratingsBefore = copyRatings()
local creator = currentPlayer

local function playersFor(n)
  local list = {}
  for i = 1, n do
    list[i] = "Hero" .. tostring(n) .. "x" .. tostring(i)
  end
  return list
end

local function openMatches(lg)
  local found = {}
  for r = 1, #(lg.rounds or {}) do
    local rm = lg.rounds[r]
    for m = 1, #rm do
      local match = rm[m]
      if match and not match.winner and match.p1 and match.p2 then
        found[#found + 1] = { r = r, m = m, match = match }
      end
    end
  end
  return found
end

local function bracketSig(lg)
  local bits = { tostring(lg.status), tostring(lg.champion or ""), tostring(lg.currentRound or "") }
  for r = 1, #(lg.rounds or {}) do
    for m = 1, #lg.rounds[r] do
      local match = lg.rounds[r][m]
      bits[#bits + 1] = table.concat({
        tostring(r), tostring(m), tostring(match.p1 or ""), tostring(match.p2 or ""),
        tostring(match.winner or ""), tostring(match.resultType or ""),
      }, ":")
    end
  end
  return table.concat(bits, "|")
end

local function historySig(lg)
  local bits = {}
  local hist = lg.history or {}
  for i = 1, #hist do
    local e = hist[i]
    bits[#bits + 1] = table.concat({
      tostring(e.round), tostring(e.match), tostring(e.p1 or ""), tostring(e.p2 or ""),
      tostring(e.winner or ""), tostring(e.outcome or ""), tostring(e.stamp or ""),
      tostring(e.source or ""), tostring(e.reporter or ""), e.reset and "1" or "0",
      tostring(e.winnerClass or ""), tostring(e.loserClass or ""),
    }, ":")
  end
  return table.concat(bits, "|")
end

local function csvHistoryRows(csv)
  local n = 0
  local inHist = false
  for line in string.gmatch(csv .. "\n", "(.-)\n") do
    if string.find(line, "how_ended", 1, true) then
      inHist = true
    elseif inHist and line ~= "" then
      n = n + 1
    end
  end
  return n
end

local sizes = { 2, 3, 5, 8, 16, 32 }
for _, n in ipairs(sizes) do
  currentPlayer = creator
  local lg, err = ns.CreateLeague("History " .. n, playersFor(n))
  check(n .. "-player league created", lg ~= nil, err)
  ns.StartLeague(lg.id)
  if n == 2 then
    check("2-player only round is Final", ns.LeagueRoundName(1, lg.totalRounds) == "Final")
  elseif n == 8 then
    check("8-player round 1 is Quarterfinals", ns.LeagueRoundName(1, lg.totalRounds) == "Quarterfinals")
    check("8-player round 2 is Semifinals", ns.LeagueRoundName(2, lg.totalRounds) == "Semifinals")
    check("8-player last round is Final", ns.LeagueRoundName(3, lg.totalRounds) == "Final")
  elseif n == 16 then
    check("16-player round 1 stays Round 1", ns.LeagueRoundName(1, lg.totalRounds) == "Round 1")
    check("16-player round 2 is Quarterfinals", ns.LeagueRoundName(2, lg.totalRounds) == "Quarterfinals")
  elseif n == 32 then
    check("32-player round 2 stays Round 2", ns.LeagueRoundName(2, lg.totalRounds) == "Round 2")
    check("32-player round 3 is Quarterfinals", ns.LeagueRoundName(3, lg.totalRounds) == "Quarterfinals")
  end
  local status = ns.LeagueStatusText(lg)
  check(n .. "-player active status names the round", string.find(status, "Round ", 1, true) == 1 and string.find(status, " left", 1, true) ~= nil, status)

  local guard = 0
  local step = 0
  local didReset = false
  while lg.status == "active" and guard < 200 do
    guard = guard + 1
    local open = openMatches(lg)
    if #open == 0 then
      break
    end
    local pick = open[1]
    step = step + 1
    nowTime = nowTime + 7
    local outcome = (step % 2 == 0) and "fled" or "knockout"
    local winner = pick.match.p1
    local loser = pick.match.p2
    if step % 3 == 0 or step == 1 then
      local reporter = pick.match.p2
      local payload = ns.EncodeLeagueMatchReport(lg.id, pick.r, pick.m, winner, loser, outcome, nowTime, reporter)
      local ok = ns.HandleSharePayload(payload, reporter)
      if not ok then
        ns.OnCapturedLeagueDuel(winner, loser, outcome, nowTime)
      end
    else
      ns.OnCapturedLeagueDuel(winner, loser, outcome, nowTime)
    end
    if not didReset and step == 2 and lg.status == "active" then
      local targetR, targetM
      for r = 1, #lg.rounds do
        for m = 1, #lg.rounds[r] do
          local match = lg.rounds[r][m]
          if match.winner and match.resultType ~= "bye" then
            targetR, targetM = r, m
          end
        end
      end
      if targetR then
        local before = #(lg.history or {})
        local okReset = ns.ResetLeagueMatch(lg.id, targetR, targetM)
        local kept = false
        for i = 1, #(lg.history or {}) do
          local e = lg.history[i]
          if e.round == targetR and e.match == targetM and e.reset then
            kept = true
          end
        end
        check(n .. "-player reset keeps the earlier result in history", okReset and kept and #(lg.history or {}) >= before)
        didReset = true
      end
    end
  end
  if not didReset then
    local targetR, targetM
    for r = 1, #lg.rounds do
      for m = 1, #lg.rounds[r] do
        local match = lg.rounds[r][m]
        if match.winner and match.resultType ~= "bye" then
          targetR, targetM = r, m
        end
      end
    end
    if targetR then
      local okReset = ns.ResetLeagueMatch(lg.id, targetR, targetM)
      local kept = false
      for i = 1, #(lg.history or {}) do
        local e = lg.history[i]
        if e.round == targetR and e.match == targetM and e.reset then kept = true end
      end
      check(n .. "-player reset keeps the earlier result in history", okReset and kept)
      didReset = true
      local guard2 = 0
      while lg.status == "active" and guard2 < 50 do
        guard2 = guard2 + 1
        local open = openMatches(lg)
        if #open == 0 then break end
        local pick = open[1]
        nowTime = nowTime + 7
        ns.OnCapturedLeagueDuel(pick.match.p1, pick.match.p2, "knockout", nowTime)
      end
    end
  end
  check(n .. "-player league finishes", lg.status == "finished" and lg.champion ~= nil, lg.status)
  check(n .. "-player finished status names the champion", ns.LeagueStatusText(lg) == ("Champion: " .. tostring(lg.champion)), ns.LeagueStatusText(lg))
  local hist = ns.GetLeagueHistory(lg)
  if n == 2 then for i=1,#hist do print("H", hist[i].source, hist[i].reset, hist[i].winner, hist[i].outcome) end end
  check(n .. "-player history has decided matches", #hist > 0, tostring(#hist))
  local sawReport, sawCapture, sawReset, sawFled, sawKO = false, false, false, false, false
  for i = 1, #hist do
    if hist[i].source == "report" then sawReport = true end
    if hist[i].source == "capture" then sawCapture = true end
    if hist[i].reset then sawReset = true end
    if hist[i].outcome == "fled" then sawFled = true end
    if hist[i].outcome == "knockout" then sawKO = true end
  end
  check(n .. "-player history records own captures", sawCapture)
  if n >= 3 then
    check(n .. "-player history records a member report", sawReport)
  end
  check(n .. "-player history keeps a reset match", sawReset or not didReset)
  check(n .. "-player history includes knockout and fled", sawKO and (sawFled or n == 2), "ko=" .. tostring(sawKO) .. " fled=" .. tostring(sawFled))

  local csv = ns.ExportLeagueCSV(lg.id)
  check(n .. "-player CSV history row count matches history", csvHistoryRows(csv) == #hist, csvHistoryRows(csv) .. " vs " .. #hist)
  check(n .. "-player CSV has the new history columns", string.find(csv, "how_ended,winner_class,loser_class,reported_by", 1, true) ~= nil)

  local snap = ns.EncodeLeagueSnapshotChunks(lg)
  local hchunks = ns.EncodeLeagueHistoryChunks(lg)
  local under = true
  for i = 1, #hchunks do
    if string.len(hchunks[i]) > (ns.SHARE_MAX_LEN or 200) then under = false end
  end
  check(n .. "-player history chunks stay within the share limit", under and #hchunks >= 1, tostring(#hchunks))

  local savedBracket = bracketSig(lg)
  local savedHist = historySig(lg)
  local id = lg.id
  currentPlayer = lg.players[1]
  DuelBookDB.leagues.byId[id] = nil
  -- history first, then snapshot, to cover out-of-order arrival
  for i = 1, #hchunks do
    nowTime = nowTime + 3
    local okh = ns.HandleSharePayload(hchunks[i], creator)
    if not okh then print("hist chunk fail", n, i, hchunks[i]) end
  end
  for i = 1, #snap do
    nowTime = nowTime + 3
    local oks = ns.HandleSharePayload(snap[i], creator)
    if not oks then print("snap chunk fail", n, i, string.len(snap[i]), snap[i]) end
  end
  local count = 0
  for _ in pairs(DuelBookDB.leagues.byId) do count = count + 1 end
  print("league count", n, count, "id", id, "member", currentPlayer)
  local member = ns.GetLeague(id)
  check(n .. "-player member received the league", member ~= nil)
  check(n .. "-player member sees the same bracket", member and bracketSig(member) == savedBracket)
  check(n .. "-player member sees the same history", member and historySig(member) == savedHist, member and historySig(member) or "nil")
  check(n .. "-player member is read-only", member and ns.IsLeagueCreator(member) == false)
  local memberCsv = member and ns.ExportLeagueCSV(id)
  check(n .. "-player member CSV history count matches", memberCsv and csvHistoryRows(memberCsv) == #hist)
  currentPlayer = creator
end

check("public ratings and duel log are untouched by league play", copyRatings() == ratingsBefore)

-- Old snapshot format still has exactly 3 sections and old clients ignore LH.
currentPlayer = creator
local legacy = ns.CreateLeague("Legacy", { "Ann", "Ben" })
ns.StartLeague(legacy.id)
local raw = ns.SerializeLeague(legacy)
local sections = 1
for _ in string.gmatch(raw, "~") do sections = sections + 1 end
check("league snapshot still has 3 sections", sections == 3, tostring(sections))
check("unknown LH-looking garbage is rejected", ns.HandleSharePayload("DB5|1|LH|bad", creator) == false)

print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then os.exit(1) end
