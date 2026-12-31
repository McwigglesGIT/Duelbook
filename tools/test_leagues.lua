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

check("version is 0.9.2", ns.VERSION == "0.9.2" and ns.ADDON_VERSION == "0.9.2")
check("schema migrated 9 -> 10", DuelBookDB.schemaVersion == 10)
check("migration preserved existing duels", #DuelBookDB.duels == 1 and DuelBookDB.duels[1].winner == "Alpha")
check("migration preserved existing ratings", DuelBookDB.publicElo.alpha["60"].Alpha.publicElo == 1520)
check("migration initialized lifetimeWins/totalGames", DuelBookDB.publicElo.alpha["60"].Alpha.totalGames == 1)
check("migration initialized leagues & seasons", type(DuelBookDB.leagues.byId) == "table" and type(DuelBookDB.seasons) == "table")
check("migration defaults shareClassStats to true", DuelBookDB.settings.shareClassStats == true)
check("FEATURE_LEAGUES is true, FEATURE_RANKED is false", ns.FEATURE_LEAGUES == true and ns.FEATURE_RANKED == false)

-- 2. League creation for sizes 2, 3, 5, 8, 32 with byes
local function makePlayers(n)
  local list = {}
  for i = 1, n do
    list[i] = "Player" .. tostring(i)
  end
  return list
end

local sizes = {
  { n = 2, expectedSize = 2, expectedRounds = 1, expectedByes = 0 },
  { n = 3, expectedSize = 4, expectedRounds = 2, expectedByes = 1 },
  { n = 5, expectedSize = 8, expectedRounds = 3, expectedByes = 3 },
  { n = 8, expectedSize = 8, expectedRounds = 3, expectedByes = 0 },
  { n = 32, expectedSize = 32, expectedRounds = 5, expectedByes = 0 },
}

for _, spec in ipairs(sizes) do
  local lg, err = ns.CreateLeague("Cup " .. spec.n, makePlayers(spec.n))
  check("create " .. spec.n .. "-player league", lg ~= nil, err)
  local okStart, sErr = ns.StartLeague(lg.id)
  check("start " .. spec.n .. "-player league", okStart == true, sErr)
  check(spec.n .. "-player bracket size=" .. spec.expectedSize .. " rounds=" .. spec.expectedRounds,
    lg.size == spec.expectedSize and lg.totalRounds == spec.expectedRounds)
  local byes = 0
  for _, m in ipairs(lg.rounds[1]) do
    if m.resultType == "bye" then byes = byes + 1 end
  end
  check(spec.n .. "-player has " .. spec.expectedByes .. " byes", byes == spec.expectedByes, "got " .. byes)
  if spec.n ~= 32 then
    ns.DeleteLeague(lg.id)
  else
    -- Test chunked snapshot sync for 32-player bracket!
    local chunks = ns.EncodeLeagueSnapshotChunks(lg)
    check("32-player league encodes into multiple chunks", #chunks > 1, "chunks=" .. #chunks)
    local allUnderMax = true
    for _, c in ipairs(chunks) do
      if string.len(c) > ns.SHARE_MAX_LEN then allUnderMax = false end
    end
    check("every 32-player sync chunk <= SHARE_MAX_LEN (200)", allUnderMax)

    -- Simulate receiving on a member client
    local origPlayer = currentPlayer
    currentPlayer = "Player1"
    local savedId = lg.id
    DuelBookDB.leagues.byId[savedId] = nil
    for _, c in ipairs(chunks) do
      ns.HandleSharePayload(c, origPlayer)
    end
    local synced = ns.GetLeague(savedId)
    check("32-player chunked snapshot round-trips on member", synced ~= nil and #synced.players == 32 and synced.size == 32)
    check("member sees read-only (IsLeagueCreator == false)", ns.IsLeagueCreator(synced) == false)
    check("member keeps last syncedAt when creator offline", synced.syncedAt ~= nil and synced.syncedAt > 0)

    -- Reject spoofed snapshot from non-creator
    local spoofed = string.gsub(chunks[1], origPlayer, "Spoofer")
    local spoofRes = ns.HandleSharePayload(spoofed, "Spoofer")
    check("rejects spoofed non-creator snapshot", spoofRes == false)

    -- Reject oversized and malformed messages
    local huge = "DB5|1|LS|" .. savedId .. "|99|1|1|" .. origPlayer .. "|" .. string.rep("A", 250)
    check("rejects oversized snapshot chunk", ns.HandleSharePayload(huge, origPlayer) == false)
    check("rejects malformed snapshot chunk", ns.HandleSharePayload("DB5|1|LS|bad|notnum|1|1|" .. origPlayer .. "|junk", origPlayer) == false)

    currentPlayer = origPlayer
    ns.DeleteLeague(savedId)
  end
end

-- 3. Full tournament flow to champion + auto-advance (knockout & retreat) + Reset match + ratings untouched
local ratingBeforeAlpha = DuelBookDB.publicElo.alpha["60"].Alpha.publicElo
local duelCountBefore = #DuelBookDB.duels

local cup = ns.CreateLeague('Friday "Pro", Cup', { "Alice", "Bob", "Carol" })
ns.StartLeague(cup.id)
-- SeedOrder(4) = {1, 4, 2, 3} -> R1M1: Alice vs BYE (Alice auto-advances), R1M2: Bob vs Carol
check("3-player R1M1 is Alice bye", cup.rounds[1][1].winner == "Alice" and cup.rounds[1][1].resultType == "bye")
check("3-player R1M2 pairs Bob and Carol pending", ((cup.rounds[1][2].p1 == "Bob" and cup.rounds[1][2].p2 == "Carol") or (cup.rounds[1][2].p1 == "Carol" and cup.rounds[1][2].p2 == "Bob")) and cup.rounds[1][2].winner == nil)

-- Unpaired duel is ignored by Leagues
check("unpaired duel ignored by Leagues", ns.OnCapturedLeagueDuel("Alice", "Bob", "knockout") == false)

-- Simulated system chat duel (knockout) via global string advances R1M2
nowTime = nowTime + 10
ns.OnSystemChat("Bob has defeated Carol in a duel")
check("knockout advances Bob in R1M2", cup.rounds[1][2].winner == "Bob" and cup.rounds[1][2].resultType == "knockout")
check("Bob placed in Finals R2M1", cup.rounds[2][1].p1 == "Alice" and cup.rounds[2][1].p2 == "Bob")

-- Already-decided match is ignored
check("already-decided R1M2 ignored", ns.OnCapturedLeagueDuel("Carol", "Bob", "knockout") == false)

-- Finals via retreat global string
nowTime = nowTime + 10
ns.OnSystemChat("Alice has fled from Bob in a duel")
check("retreat crowns Bob as champion", cup.status == "finished" and cup.champion == "Bob" and cup.rounds[2][1].resultType == "fled")
check("league duels left Public ratings untouched", DuelBookDB.publicElo.alpha["60"].Alpha.publicElo == ratingBeforeAlpha and #DuelBookDB.duels == duelCountBefore)

-- Reset match (creator undo)
local okReset = ns.ResetLeagueMatch(cup.id, 1, 2)
check("ResetLeagueMatch clears R1M2 and cascades to Finals", okReset == true and cup.rounds[1][2].winner == nil and cup.rounds[2][1].p2 == nil and cup.status == "active" and cup.champion == nil)
local okByeReset = ns.ResetLeagueMatch(cup.id, 1, 1)
check("ResetLeagueMatch refuses bye slot", okByeReset == false)

-- Member match report (LR) accepted by creator
local repPayload = ns.EncodeLeagueMatchReport(cup.id, 1, 2, "Carol", "Bob", "knockout", nowTime + 5, "Carol")
local okRep = ns.HandleSharePayload(repPayload, "Carol")
check("creator accepts valid member match report (LR)", okRep == true and cup.rounds[1][2].winner == "Carol")

-- Spoofed LR (reporter ~= sender) rejected
local spoofLR = ns.EncodeLeagueMatchReport(cup.id, 2, 1, "Alice", "Carol", "knockout", nowTime + 15, "Alice")
check("creator rejects spoofed LR (reporter mismatch)", ns.HandleSharePayload(spoofLR, "Impostor") == false and cup.rounds[2][1].winner == nil)

-- Finish league cleanly for CSV export test
ns.OnCapturedLeagueDuel("Alice", "Carol", "knockout", nowTime + 20)
local csv = ns.ExportLeagueCSV(cup.id)
check("CSV export contains summary header & match header",
  string.find(csv, "league,creator,created_at_server_time,status,champion", 1, true) ~= nil
  and string.find(csv, "league,round,match,player1,player2,winner,result_type,decided_at_server_time", 1, true) ~= nil)
check("CSV export escapes commas and quotes properly",
  string.find(csv, '"Friday ""Pro"", Cup"', 1, true) ~= nil)

-- Slash commands
SlashCmdList["DUELBOOK"]("leagues")
check("/duelbook leagues opens leagues tab", ns.GetCurrentTab() == "leagues")
SlashCmdList["DUELBOOK"]('league export Friday')
check("/duelbook league export opens export dialog", ns.leagueExportFrame ~= nil and ns.leagueExportFrame:IsShown() == true)

-- Max 10 leagues cap & pruning
ns.DeleteLeague(cup.id)
for i = 1, 10 do
  local l = ns.CreateLeague("Finished " .. i, { "Alpha", "Beta" })
  ns.StartLeague(l.id)
  ns.OnCapturedLeagueDuel("Alpha", "Beta", "knockout", nowTime + 100 + i)
end
local eleventh = ns.CreateLeague("Eleventh", { "Alpha", "Beta" })
check("11th league prunes oldest finished league to stay at cap 10", eleventh ~= nil and #ns.GetLeaguesList() <= 10)

-- 4. Public Elo provisional-opponent scaling
check("scale factor: established (20) vs provisional (0) = 0.25", ns.OpponentScaleFactor(20, 0) == 0.25)
check("scale factor: established (20) vs provisional (10) = 0.5", ns.OpponentScaleFactor(20, 10) == 0.5)
check("scale factor: established (20) vs provisional (15) = 0.75", ns.OpponentScaleFactor(20, 15) == 0.75)
check("scale factor: established (20) vs established (20) = 1", ns.OpponentScaleFactor(20, 20) == 1)
check("scale factor: provisional (5) vs provisional (0) = 1", ns.OpponentScaleFactor(5, 0) == 1)

local w1, l1 = ns.CalculateElo(1500, 1500, 20, 0)
check("established beats 0-game provisional: +3 / -20", w1 == 1503 and l1 == 1480, tostring(w1) .. "/" .. tostring(l1))
local w2, l2 = ns.CalculateElo(1500, 1500, 0, 20)
check("0-game provisional beats established: +20 / -3", w2 == 1520 and l2 == 1497, tostring(w2) .. "/" .. tostring(l2))
local w3, l3 = ns.CalculateElo(1500, 1500, 25, 10)
check("established beats 10-game provisional: +6 / -20", w3 == 1506 and l3 == 1480, tostring(w3) .. "/" .. tostring(l3))

-- 5. Seasonal Soft Reset, Top-3 Archive, Idempotence, Peer Jump Guard, API Probe
check("soft reset math: 1700 -> 1600, 1300 -> 1400, 1500 -> 1500",
  ns.SoftResetRating(1700) == 1600 and ns.SoftResetRating(1300) == 1400 and ns.SoftResetRating(1500) == 1500)

-- Populate bracket 60 with 4 players, one established (25 games)
DuelBookDB.publicElo.alpha["60"] = {
  TopOne = { name = "TopOne", publicElo = 1800, rating = 1800, wins = 20, losses = 5, lifetimeWins = 20, lifetimeLosses = 5, totalGames = 25, lastDuelTime = nowTime },
  TopTwo = { name = "TopTwo", publicElo = 1700, rating = 1700, wins = 12, losses = 4, lifetimeWins = 12, lifetimeLosses = 4, totalGames = 16, lastDuelTime = nowTime },
  TopThree = { name = "TopThree", publicElo = 1600, rating = 1600, wins = 8, losses = 3, lifetimeWins = 8, lifetimeLosses = 3, totalGames = 11, lastDuelTime = nowTime },
  Fourth = { name = "Fourth", publicElo = 1400, rating = 1400, wins = 2, losses = 6, lifetimeWins = 2, lifetimeLosses = 6, totalGames = 8, lastDuelTime = nowTime },
}

-- Peer jump > 1 rejected (Season 1 -> Season 4)
check("peer season jump > 1 rejected", ns.HandlePeerSeason(4, "PeerA") == false and DuelBookDB.seasonId == 1)

-- Peer +1 (Season 1 -> Season 2) triggers rollover
local okRoll = ns.HandlePeerSeason(2, "PeerB")
check("peer season +1 triggers rollover to Season 2", okRoll == true and DuelBookDB.seasonId == 2)
check("Season 1 top 3 archived for bracket 60",
  DuelBookDB.seasons[1] ~= nil
  and #DuelBookDB.seasons[1].brackets["60"] == 3
  and DuelBookDB.seasons[1].brackets["60"][1].name == "TopOne"
  and DuelBookDB.seasons[1].brackets["60"][2].name == "TopTwo"
  and DuelBookDB.seasons[1].brackets["60"][3].name == "TopThree")
check("ratings soft-reset toward 1500",
  DuelBookDB.publicElo.alpha["60"].TopOne.publicElo == 1650
  and DuelBookDB.publicElo.alpha["60"].Fourth.publicElo == 1450)
check("season wins/losses reset to 0 while lifetime/totalGames preserved",
  DuelBookDB.publicElo.alpha["60"].TopOne.wins == 0
  and DuelBookDB.publicElo.alpha["60"].TopOne.losses == 0
  and DuelBookDB.publicElo.alpha["60"].TopOne.lifetimeWins == 20
  and DuelBookDB.publicElo.alpha["60"].TopOne.totalGames == 25
  and ns.IsProvisional(ns.PlayerGameCount(DuelBookDB.publicElo.alpha["60"].TopOne)) == false)

-- Idempotence: calling rollover to Season 2 again does nothing
local okDup = ns.ApplySeasonRollover(2, "addon")
check("season rollover is idempotent (never runs twice)", okDup == false and DuelBookDB.publicElo.alpha["60"].TopOne.publicElo == 1650)

-- RebuildRatings after rollover preserves soft-reset base
ns.RebuildRatings(true)
check("RebuildRatings preserves soft-reset ratings in Season 2", DuelBookDB.publicElo.alpha["60"].TopOne.publicElo == 1650)

-- Forever PvP API probe handles secret values safely
_G.C_PvP = { GetCurrentSeason = function() return _G.DUELBOOK_SECRET end }
check("DetectClientPvpSeason returns nil on secret value", ns.DetectClientPvpSeason() == nil)
_G.C_PvP = { GetCurrentSeason = function() return 3 end }
check("DetectClientPvpSeason reads valid integer season", ns.DetectClientPvpSeason() == 3)
_G.C_PvP = nil

-- 6. Class-vs-class duel stats, secret guard, backward-compatible comm, shareClassStats toggle
nowTime = nowTime + 200
ns.ConsiderDuel("Moose-Forever", "Saelindra-Forever", "knockout", 60, 60, "unit", "unit", false)
local lastDuel = DuelBookDB.duels[#DuelBookDB.duels]
check("captured duel stores winnerClass, loserClass, id, serverTime",
  lastDuel.winnerClass == "WARRIOR"
  and lastDuel.loserClass == "MAGE"
  and type(lastDuel.id) == "string" and lastDuel.id ~= ""
  and lastDuel.serverTime == nowTime)

-- Secret UnitClass leaves field nil without error
unitMap.target.class = _G.DUELBOOK_SECRET
check("ReadUnitClass returns nil on secret class without error", ns.ReadUnitClass("target") == nil)
unitMap.target.class = "MAGE"

-- Outgoing share includes class when shareClassStats = true, omits when false
DuelBookDB.settings.shareClassStats = true
local withClass = ns.EncodeDuel(lastDuel, "Moose-Forever")
local decWith = ns.DecodeShareMessage(withClass)
check("EncodeDuel includes class tokens when shareClassStats = true",
  decWith.winnerClass == "WARRIOR" and decWith.loserClass == "MAGE")

DuelBookDB.settings.shareClassStats = false
local withoutClass = ns.EncodeDuel(lastDuel, "Moose-Forever")
local decWithout = ns.DecodeShareMessage(withoutClass)
check("EncodeDuel omits class tokens when shareClassStats = false",
  decWithout.winnerClass == nil and decWithout.loserClass == nil)
DuelBookDB.settings.shareClassStats = true

-- Backward compatibility: old D payload without class fields is accepted cleanly
local oldD = "DB5|1|D|old1|Kael|Vex|" .. tostring(nowTime + 5) .. "|knockout|Kael|60|60|0.7.8|60"
local okOldD = ns.HandleSharePayload(oldD, "Kael")
check("new client accepts old D payload without class fields", okOldD == true)

-- Invalid class token in incoming D payload is stripped to nil
local badClassD = "DB5|1|D|badc1|Zed|Yor|" .. tostring(nowTime + 6) .. "|knockout|Zed|60|60|0.9.0|60|HACKER|PRIEST"
ns.HandleSharePayload(badClassD, "Zed")
local badRow = DuelBookDB.duels[#DuelBookDB.duels]
check("invalid class token rejected, valid token kept", badRow.winnerClass == nil and badRow.loserClass == "PRIEST")

print("")
print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
  os.exit(1)
end
