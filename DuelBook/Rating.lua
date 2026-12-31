-- DuelBook Rating.lua
-- Step 3: Elo-style ratings for counted public duels.
-- Step 10: each level bracket has its own public ladder.
--
-- Start rating: 1500
-- K-factor: 40 for the first 19 counted games, then 24, or 16 at 2200+.
-- Each player uses their own K.
-- Ratings are display-only. They never set a gold amount.
--
-- Public Elo lives in DuelBookDB.publicElo, split by season, then bracket:
--   publicElo.alpha["60"]    test-season level 60 ladder
--   publicElo.alpha["20"]    test-season 20-29 ladder
--   publicElo.release[...]   full-release ladders, kept empty until the flag is flipped
-- ratedElo is updated only by Rated.lua. Public rebuilds never write it.
-- Rated stays level 60 only.
--
-- While ns.TEST_SEASON is true, real captured duels update publicElo.alpha only.
-- Fake /duelbook testduel rows (isTest = true) never change any ratings table.

local addonName, ns = ...

ns.RATING_START = 1500
ns.RATING_K = 24
ns.RATING_K_PROVISIONAL = 40
ns.RATING_K_HIGH = 16
ns.RATING_PROVISIONAL_GAMES = 20
ns.RATING_HIGH_MARK = 2200
ns.PUBLIC_PAIR_CAP = 3
-- Ranked Weekly will reset on Tuesday 15:00 server time. Public ladders never reset.
-- Lua weekday: Sunday = 1, Tuesday = 3.
ns.WEEKLY_RESET_WDAY = 3
ns.WEEKLY_RESET_HOUR = 15
ns.WEEKLY_RESET_MINUTE = 0

-- false: unconfirmed reported duels still update the Public Ladder, but are marked.
-- true: only witnessed duels change ratings. A witnessed duel has a report
-- from a third addon user who was not one of the duelists.
-- Default OFF during the test season. It turns ON at official release.
ns.PUBLIC_LADDER_CONFIRMED_ONLY = false

function ns.CountOnlyWitnessed()
  if ns.db and ns.db.settings and ns.db.settings.countOnlyWitnessed ~= nil then
    return ns.db.settings.countOnlyWitnessed and true or false
  end
  if ns.TEST_SEASON then
    return false
  end
  return true
end

function ns.SetCountOnlyWitnessed(value)
  if not ns.db then
    ns.InitDB()
  end
  ns.db.settings.countOnlyWitnessed = value and true or false
  ns.PUBLIC_LADDER_CONFIRMED_ONLY = ns.db.settings.countOnlyWitnessed
  if ns.RebuildRatings then
    ns.RebuildRatings(true)
  end
end

-- Round to the nearest whole number. Lua 5.1 has no math.round.
local function RoundRating(value)
  if value >= 0 then
    return math.floor(value + 0.5)
  end
  return math.ceil(value - 0.5)
end

-- Empty bracket tables for one season.
function ns.EmptyBracketSeason()
  local season = {}
  local keys = ns.BRACKET_KEYS or { 10, 20, 30, 40, 50, 60 }
  for i = 1, #keys do
    season[tostring(keys[i])] = {}
  end
  return season
end

-- Bracket stored on a duel, or derived from the two levels.
function ns.DuelBracket(duel)
  if type(duel) ~= "table" then
    return nil
  end
  if duel.winnerLevel and duel.loserLevel and ns.SameBracket then
    local bracket = ns.SameBracket(duel.winnerLevel, duel.loserLevel)
    if bracket then
      return bracket
    end
    return nil
  end
  local stored = tonumber(duel.bracket)
  if stored == 10 or stored == 20 or stored == 30 or stored == 40 or stored == 50 or stored == 60 then
    return stored
  end
  return nil
end

function ns.GetLadderBracket()
  if not ns.db then
    ns.InitDB()
  end
  local bracket = ns.db.settings and tonumber(ns.db.settings.ladderBracket)
  if bracket == 10 or bracket == 20 or bracket == 30 or bracket == 40 or bracket == 50 or bracket == 60 then
    return bracket
  end
  return ns.PlayerBracket and ns.PlayerBracket() or 60
end

function ns.GetRecentBracket()
  if not ns.db then
    ns.InitDB()
  end
  local value = ns.db.settings and ns.db.settings.recentBracket
  if value == "all" then
    return "all"
  end
  local bracket = tonumber(value)
  if bracket == 10 or bracket == 20 or bracket == 30 or bracket == 40 or bracket == 50 or bracket == 60 then
    return bracket
  end
  return ns.PlayerBracket and ns.PlayerBracket() or 60
end

-- Which saved table the leaderboard and live updates should use.
-- bracket defaults to the ladder filter, then level 60.
function ns.GetActiveRatingsTable(bracket)
  if not ns.db then
    ns.InitDB()
  end
  if type(ns.db.publicElo) ~= "table" then
    ns.db.publicElo = { alpha = ns.EmptyBracketSeason(), release = ns.EmptyBracketSeason() }
  end
  local season = ns.TEST_SEASON and "alpha" or "release"
  if ns.EnsureSeasonBrackets then
    ns.db.publicElo[season] = ns.EnsureSeasonBrackets(ns.db.publicElo[season])
  elseif type(ns.db.publicElo[season]) ~= "table" then
    ns.db.publicElo[season] = ns.EmptyBracketSeason()
  end
  -- Keep the old step 3 names pointing at the level 60 ladder.
  if ns.TEST_SEASON then
    ns.db.testRatings = ns.db.publicElo.alpha["60"]
  else
    ns.db.ratings = ns.db.publicElo.release["60"]
  end
  bracket = tonumber(bracket) or ns.GetLadderBracket()
  local key = ns.BracketKey and ns.BracketKey(bracket) or tostring(bracket or 60)
  if type(ns.db.publicElo[season][key]) ~= "table" then
    ns.db.publicElo[season][key] = {}
  end
  return ns.db.publicElo[season][key]
end

-- Season table for rebuilds. Callers pick the bracket inside it.
function ns.GetActiveSeasonTable()
  ns.GetActiveRatingsTable(60)
  local season = ns.TEST_SEASON and "alpha" or "release"
  return ns.db.publicElo[season]
end

-- Stamp old step 2 rows that were saved before the test-season fields existed.
-- Fake testduel rows keep isTest = true. Real captured rows become test-season rows.
function ns.StampExistingDuelsForTestSeason()
  if not ns.TEST_SEASON or not ns.db or type(ns.db.duels) ~= "table" then
    return
  end
  for i = 1, #ns.db.duels do
    local duel = ns.db.duels[i]
    if type(duel) == "table" then
      if duel.test == nil then
        duel.test = true
      end
      if duel.season == nil then
        duel.season = ns.TEST_SEASON_TAG or "alpha"
      end
    end
  end
end

-- Make sure the ratings tables exist without wiping players already stored.
function ns.InitRatings()
  if not ns.db then
    ns.InitDB()
  end
  if type(ns.db.ratings) ~= "table" then
    ns.db.ratings = {}
  end
  if type(ns.db.testRatings) ~= "table" then
    ns.db.testRatings = {}
  end
  if ns.MigrateDB then
    ns.MigrateDB()
  end
  if type(ns.db.ratingsMeta) ~= "table" then
    ns.db.ratingsMeta = {}
  end
  if ns.db.ratingsMeta.builtFromHistory == nil then
    ns.db.ratingsMeta.builtFromHistory = false
  end
  if ns.db.ratingsMeta.testBuiltFromHistory == nil then
    ns.db.ratingsMeta.testBuiltFromHistory = false
  end

  ns.StampExistingDuelsForTestSeason()

  -- First time step 3 loads, rebuild the active table from saved history.
  -- After that, login does not rebuild, so a manual reset stays reset.
  if ns.TEST_SEASON then
    if not ns.db.ratingsMeta.testBuiltFromHistory then
      ns.RebuildRatings(true)
    end
  elseif not ns.db.ratingsMeta.builtFromHistory then
    ns.RebuildRatings(true)
  end
  if ns.db.ratingsMeta.ratedNeedsRebuild and ns.RebuildRatedRatings then
    ns.RebuildRatedRatings(true)
    ns.db.ratingsMeta.ratedNeedsRebuild = false
  end
end

-- Return the saved row for one player in the given table.
-- Existing rating, wins, losses, and last duel time are never overwritten here.
function ns.EnsurePlayerRating(name, ratingsTable)
  ratingsTable = ratingsTable or ns.GetActiveRatingsTable()
  local row = ratingsTable[name]
  if type(row) ~= "table" then
    row = {
      name = name,
      publicElo = ns.RATING_START,
      rating = ns.RATING_START,
      wins = 0,
      losses = 0,
      lifetimeWins = 0,
      lifetimeLosses = 0,
      totalGames = 0,
      lastDuelTime = 0,
    }
    ratingsTable[name] = row
    return row
  end

  if row.publicElo == nil then
    row.publicElo = row.rating or ns.RATING_START
  end
  if row.rating == nil then
    row.rating = row.publicElo
  end
  if row.name == nil then
    row.name = name
  end
  if row.wins == nil then
    row.wins = 0
  end
  if row.losses == nil then
    row.losses = 0
  end
  if row.lifetimeWins == nil then
    row.lifetimeWins = row.wins or 0
  end
  if row.lifetimeLosses == nil then
    row.lifetimeLosses = row.losses or 0
  end
  if row.totalGames == nil then
    row.totalGames = (row.lifetimeWins or 0) + (row.lifetimeLosses or 0)
  end
  if row.lastDuelTime == nil then
    row.lastDuelTime = 0
  end
  return row
end

-- Expected score for a player rated `mine` against a player rated `theirs`.
-- Equal ratings give 0.5. A higher rating gives a number above 0.5.
function ns.ExpectedScore(mine, theirs)
  return 1 / (1 + 10 ^ ((theirs - mine) / 400))
end

-- K for one player. Provisional games use 40. At 20 games, 24, or 16 from 2200.
function ns.KFactor(rating, games)
  games = tonumber(games) or 0
  rating = tonumber(rating) or ns.RATING_START
  if games < (ns.RATING_PROVISIONAL_GAMES or 20) then
    return ns.RATING_K_PROVISIONAL or 40
  end
  if rating >= (ns.RATING_HIGH_MARK or 2200) then
    return ns.RATING_K_HIGH or 16
  end
  return ns.RATING_K or 24
end

function ns.IsProvisional(games)
  return (tonumber(games) or 0) < (ns.RATING_PROVISIONAL_GAMES or 20)
end

function ns.FormatRating(rating, games)
  local text = tostring(rating or ns.RATING_START)
  if ns.IsProvisional(games) then
    return text .. " ?"
  end
  return text
end

function ns.PlayerGameCount(row)
  if type(row) ~= "table" then
    return 0
  end
  local seasonGames = (tonumber(row.wins) or 0) + (tonumber(row.losses) or 0)
  local lifetime = (tonumber(row.lifetimeWins) or 0) + (tonumber(row.lifetimeLosses) or 0)
  local total = tonumber(row.totalGames) or 0
  if lifetime > total then
    total = lifetime
  end
  if seasonGames > total then
    total = seasonGames
  end
  return total
end

-- Established players (20+ games) scale their rating change when facing a
-- provisional opponent (< 20 games) by f = clamp(opponentGames / 20, 0.25, 1).
-- Provisional players always keep full unscaled K (40).
function ns.OpponentScaleFactor(myGames, opponentGames)
  local limit = ns.RATING_PROVISIONAL_GAMES or 20
  myGames = tonumber(myGames) or 0
  opponentGames = tonumber(opponentGames) or 0
  if myGames >= limit and opponentGames < limit then
    local f = opponentGames / limit
    if f < 0.25 then
      f = 0.25
    elseif f > 1 then
      f = 1
    end
    return f
  end
  return 1
end

-- Apply one finished duel to two rating numbers.
-- Each player uses their own K from their rating and counted games.
-- Established players vs provisional opponents scale by OpponentScaleFactor.
-- Missing game counts are treated as provisional.
-- Returns newWinnerRating, newLoserRating, both rounded to whole numbers.
function ns.CalculateElo(winnerRating, loserRating, winnerGames, loserGames)
  local wGames = tonumber(winnerGames) or 0
  local lGames = tonumber(loserGames) or 0
  local expectedWin = ns.ExpectedScore(winnerRating, loserRating)
  local expectedLoss = ns.ExpectedScore(loserRating, winnerRating)
  local kWin = ns.KFactor(winnerRating, wGames)
  local kLoss = ns.KFactor(loserRating, lGames)
  local scaleWin = ns.OpponentScaleFactor(wGames, lGames)
  local scaleLoss = ns.OpponentScaleFactor(lGames, wGames)
  local newWinner = RoundRating(winnerRating + kWin * scaleWin * (1 - expectedWin))
  local newLoser = RoundRating(loserRating + kLoss * scaleLoss * (0 - expectedLoss))
  return newWinner, newLoser
end

local function ServerDay(stamp)
  if type(date) == "function" then
    local ok, text = pcall(date, "%Y-%m-%d", stamp or 0)
    if ok and type(text) == "string" then
      return text
    end
  end
  return tostring(math.floor((stamp or 0) / 86400))
end

local function PairDayKey(duel)
  local a = tostring(duel and duel.winner or "")
  local b = tostring(duel and duel.loser or "")
  if a > b then
    a, b = b, a
  end
  return a .. "\t" .. b .. "\t" .. ServerDay(duel and duel.serverTime)
end

-- True when this saved row is a fake /duelbook testduel and must not change ratings.
local function IsFakeTestDuel(record)
  return record and record.isTest and true or false
end

-- Update stored ratings after Capture saves a duel.
-- Fake testduel rows are ignored. During the test season, real captured
-- duels update testRatings only. The real ratings table is not touched.
function ns.ApplyRatedDuel(record)
  if type(record) ~= "table" then
    return false
  end
  if IsFakeTestDuel(record) then
    ns.Debug("Fake testduel left out of ratings: " .. tostring(record.winner) .. " vs " .. tostring(record.loser))
    return false
  end
  if not record.winner or not record.loser then
    return false
  end
  if not ns.ShouldCountDuelForLadder(record) then
    return false
  end

  if not ns.db then
    ns.InitRatings()
  end

  -- Rebuild by time so a late or out-of-order report still lands in the same place
  -- on every client.
  ns.RebuildRatings(true)

  local bracket = ns.DuelBracket(record) or 60
  local ratingsTable = ns.GetActiveRatingsTable(bracket)
  local winnerRow = ratingsTable[record.winner]
  local loserRow = ratingsTable[record.loser]
  local newWinner = winnerRow and (winnerRow.publicElo or winnerRow.rating) or ns.RATING_START
  local newLoser = loserRow and (loserRow.publicElo or loserRow.rating) or ns.RATING_START

  local label = "Ratings"
  if ns.TEST_SEASON then
    label = "Test ratings"
  end
  local bracketLabel = ns.BracketLabel and ns.BracketLabel(bracket) or ("Level " .. tostring(bracket))
  ns.Notify(label .. " (" .. bracketLabel .. "): " .. record.winner .. " " .. newWinner .. "  |  " .. record.loser .. " " .. newLoser, "duel")

  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

-- True when this duel should change Public Ladder ratings.
function ns.ShouldCountDuelForLadder(duel)
  if not duel or IsFakeTestDuel(duel) or not duel.winner or not duel.loser then
    return false
  end
  if ns.CountOnlyWitnessed and ns.CountOnlyWitnessed() then
    if not duel.witnessed then
      return false
    end
  end
  if not ns.DuelBracket(duel) then
    return false
  end
  return true
end

-- Oldest first, then winner, then loser, so every client rebuilds the same way.
local function SortedDuels(duels)
  local list = {}
  for i = 1, #duels do
    list[i] = duels[i]
  end
  table.sort(list, function(a, b)
    local ta = (a and a.serverTime) or 0
    local tb = (b and b.serverTime) or 0
    if ta ~= tb then
      return ta < tb
    end
    local wa = tostring(a and a.winner or "")
    local wb = tostring(b and b.winner or "")
    if wa ~= wb then
      return wa < wb
    end
    return tostring(a and a.loser or "") < tostring(b and b.loser or "")
  end)
  return list
end

-- Replay one duel into a ratings table. Fake testduel rows are skipped.
-- Public pairs only move ratings for the first 3 counted duels that server day.
local function ReplayDuel(duel, seasonTable, pairCounts)
  if not ns.ShouldCountDuelForLadder(duel) then
    return false
  end
  if pairCounts then
    local key = PairDayKey(duel)
    local seen = pairCounts[key] or 0
    if seen >= (ns.PUBLIC_PAIR_CAP or 3) then
      duel.ratingSkip = "daily pair cap"
      duel.winnerDelta = 0
      duel.loserDelta = 0
      return false
    end
    pairCounts[key] = seen + 1
  end
  duel.ratingSkip = nil
  local bracket = ns.DuelBracket(duel)
  local key = ns.BracketKey and ns.BracketKey(bracket) or tostring(bracket)
  if type(seasonTable[key]) ~= "table" then
    seasonTable[key] = {}
  end
  local ratingsTable = seasonTable[key]
  local winnerRow = ns.EnsurePlayerRating(duel.winner, ratingsTable)
  local loserRow = ns.EnsurePlayerRating(duel.loser, ratingsTable)
  local oldWinner = winnerRow.publicElo
  local oldLoser = loserRow.publicElo
  local winnerGames = ns.PlayerGameCount(winnerRow)
  local loserGames = ns.PlayerGameCount(loserRow)
  local newWinner, newLoser = ns.CalculateElo(oldWinner, oldLoser, winnerGames, loserGames)
  winnerRow.publicElo = newWinner
  loserRow.publicElo = newLoser
  winnerRow.rating = newWinner
  loserRow.rating = newLoser
  winnerRow.wins = (winnerRow.wins or 0) + 1
  loserRow.losses = (loserRow.losses or 0) + 1
  winnerRow.lifetimeWins = (winnerRow.lifetimeWins or 0) + 1
  loserRow.lifetimeLosses = (loserRow.lifetimeLosses or 0) + 1
  winnerRow.totalGames = winnerGames + 1
  loserRow.totalGames = loserGames + 1
  local stamp = duel.serverTime or 0
  winnerRow.lastDuelTime = stamp
  loserRow.lastDuelTime = stamp
  duel.winnerDelta = newWinner - oldWinner
  duel.loserDelta = newLoser - oldLoser
  duel.winnerElo = newWinner
  duel.loserElo = newLoser
  return true
end

local function CopyRatingRow(row)
  if type(row) ~= "table" then
    return nil
  end
  local w = row.wins or 0
  local l = row.losses or 0
  local lw = row.lifetimeWins
  if lw == nil then lw = w end
  local ll = row.lifetimeLosses
  if ll == nil then ll = l end
  local tg = row.totalGames
  if tg == nil then tg = lw + ll end
  return {
    name = row.name,
    publicElo = row.publicElo or row.rating or ns.RATING_START,
    rating = row.rating or row.publicElo or ns.RATING_START,
    wins = w,
    losses = l,
    lifetimeWins = lw,
    lifetimeLosses = ll,
    totalGames = tg,
    lastDuelTime = row.lastDuelTime or 0,
  }
end

local function CopySeasonBrackets(src)
  local dest = ns.EmptyBracketSeason()
  if type(src) ~= "table" then
    return dest
  end
  for key, rows in pairs(src) do
    if type(rows) == "table" then
      dest[key] = dest[key] or {}
      for name, row in pairs(rows) do
        local copy = CopyRatingRow(row)
        if copy then
          copy.name = copy.name or name
          dest[key][name] = copy
        end
      end
    end
  end
  return dest
end

local function CopyPairCounts(src)
  local dest = {}
  if type(src) ~= "table" then
    return dest
  end
  for key, value in pairs(src) do
    dest[key] = value
  end
  return dest
end

local function EnsureRatingBase()
  if type(ns.db.ratingBase) ~= "table" then
    ns.db.ratingBase = {}
  end
  local season = ns.TEST_SEASON and "alpha" or "release"
  if type(ns.db.ratingBase[season]) ~= "table" then
    ns.db.ratingBase[season] = {
      brackets = ns.EmptyBracketSeason(),
      pairCounts = {},
      folded = 0,
    }
  end
  if type(ns.db.ratingBase[season].brackets) ~= "table" then
    ns.db.ratingBase[season].brackets = ns.EmptyBracketSeason()
  end
  if type(ns.db.ratingBase[season].pairCounts) ~= "table" then
    ns.db.ratingBase[season].pairCounts = {}
  end
  return ns.db.ratingBase[season]
end

local function PushRatingSnapshot()
  if type(ns.db.ratingSnapshots) ~= "table" then
    ns.db.ratingSnapshots = {}
  end
  local season = ns.TEST_SEASON and "alpha" or "release"
  ns.db.ratingSnapshots[#ns.db.ratingSnapshots + 1] = {
    time = ns.Now and ns.Now() or 0,
    season = season,
    brackets = CopySeasonBrackets(ns.db.publicElo and ns.db.publicElo[season]),
  }
  while #ns.db.ratingSnapshots > (ns.RATING_SNAPSHOT_MAX or 3) do
    table.remove(ns.db.ratingSnapshots, 1)
  end
end

function ns.RestoreLatestRatingSnapshot()
  local snaps = ns.db and ns.db.ratingSnapshots
  if type(snaps) ~= "table" or #snaps == 0 then
    return false
  end
  local snap = snaps[#snaps]
  local season = snap.season or (ns.TEST_SEASON and "alpha" or "release")
  ns.db.publicElo[season] = CopySeasonBrackets(snap.brackets)
  if season == "alpha" then
    ns.db.testRatings = ns.db.publicElo.alpha["60"]
  else
    ns.db.ratings = ns.db.publicElo.release["60"]
  end
  return true
end

-- Fold the oldest duels into the rating base, then keep the newest maxKeep rows.
function ns.FoldOldDuels(maxKeep)
  if not ns.db then
    ns.InitDB()
  end
  maxKeep = maxKeep or ns.MAX_DUELS or 3000
  local duels = SortedDuels(ns.db.duels or {})
  if #duels <= maxKeep then
    return 0
  end
  local drop = #duels - maxKeep
  local base = EnsureRatingBase()
  local brackets = CopySeasonBrackets(base.brackets)
  local pairCounts = CopyPairCounts(base.pairCounts)
  for i = 1, drop do
    local duel = duels[i]
    if ns.TEST_SEASON or (duel and not duel.test and duel.season ~= "alpha") then
      ReplayDuel(duel, brackets, pairCounts)
    end
  end
  local kept = {}
  local keptDays = {}
  for i = drop + 1, #duels do
    kept[#kept + 1] = duels[i]
    keptDays[ServerDay(duels[i] and duels[i].serverTime)] = true
  end
  local keptPairs = {}
  for key, value in pairs(pairCounts) do
    local day = string.match(key, "\t([^\t]+)$")
    if day and keptDays[day] then
      keptPairs[key] = value
    end
  end
  base.brackets = brackets
  base.pairCounts = keptPairs
  base.folded = (base.folded or 0) + drop
  ns.db.duels = kept
  ns.RebuildRatings(true)
  return drop
end

-- Start from the folded rating base, then replay the kept duel records.
-- Fake testduel rows are skipped. Duel history itself is not deleted.
-- During the test season this rebuilds testRatings and leaves real ratings empty.
-- quiet = true skips the chat summary (used on first load).
function ns.RebuildRatings(quiet)
  if not ns.db then
    ns.InitDB()
  end

  local counted = 0
  local duels = SortedDuels(ns.db.duels or {})
  local base = EnsureRatingBase()
  local pairCounts = CopyPairCounts(base.pairCounts)

  local baseSeasonId = tonumber(base.seasonId) or 1
  if ns.TEST_SEASON then
    ns.db.publicElo.alpha = CopySeasonBrackets(base.brackets)
    ns.db.testRatings = ns.db.publicElo.alpha["60"]
    for i = 1, #duels do
      local duel = duels[i]
      local duelSeason = tonumber(duel and duel.pvpSeason) or 1
      if duelSeason >= baseSeasonId then
        if ReplayDuel(duel, ns.db.publicElo.alpha, pairCounts) then
          counted = counted + 1
        end
      end
    end
    -- Real ratings stay empty and ready for the full release.
    ns.db.publicElo.release = ns.EnsureSeasonBrackets and ns.EnsureSeasonBrackets(ns.db.publicElo.release) or ns.EmptyBracketSeason()
    ns.db.ratingsMeta.testBuiltFromHistory = true
  else
    ns.db.publicElo.release = CopySeasonBrackets(base.brackets)
    ns.db.ratings = ns.db.publicElo.release["60"]
    for i = 1, #duels do
      local duel = duels[i]
      -- After release, only non-test-season real duels from the current season rebuild the real table.
      local duelSeason = tonumber(duel and duel.pvpSeason) or 1
      if duel and not duel.test and duel.season ~= "alpha" and duelSeason >= baseSeasonId then
        if ReplayDuel(duel, ns.db.publicElo.release, pairCounts) then
          counted = counted + 1
        end
      end
    end
    ns.db.ratingsMeta.builtFromHistory = true
  end

  PushRatingSnapshot()
  if ns.PruneSavedData and not ns.pruneInsideRebuild then
    ns.pruneInsideRebuild = true
    ns.PruneSavedData("rebuild")
    ns.pruneInsideRebuild = false
  end

  if not quiet then
    if ns.TEST_SEASON then
      ns.Print("Test ratings rebuilt from " .. counted .. " real captured duel(s). Fake testduel rows were skipped.")
    else
      ns.Print("Ratings rebuilt from " .. counted .. " real saved duel(s).")
    end
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return counted
end

-- Clear the active ratings only. Saved duel history stays.
-- This is cheap and safe because /duelbook rebuildratings can restore
-- ratings from that history. The owner must type the word confirm.
function ns.ResetRatings(confirmWord)
  if confirmWord ~= "confirm" then
    ns.Print("This clears the active ratings only. Saved duels stay.")
    ns.Print("Type /duelbook resetratings confirm to continue.")
    ns.Print("You can restore ratings later with /duelbook rebuildratings.")
    return false
  end

  if not ns.db then
    ns.InitDB()
  end

  if ns.TEST_SEASON then
    ns.db.publicElo.alpha = ns.EmptyBracketSeason()
    ns.db.testRatings = ns.db.publicElo.alpha["60"]
    ns.db.ratingsMeta.testBuiltFromHistory = true
    ns.Print("Test ratings cleared. Saved duels were not deleted.")
  else
    ns.db.publicElo.release = ns.EmptyBracketSeason()
    ns.db.ratings = ns.db.publicElo.release["60"]
    ns.db.ratingsMeta.builtFromHistory = true
    ns.Print("Ratings cleared. Saved duels were not deleted.")
  end
  ns.Print("Type /duelbook rebuildratings if you want the leaderboard back.")
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

-- Wipe test-season duels and test ratings only.
-- Real ratings stay as they are (empty during the test season).
-- The owner must type: /duelbook resettest confirm
function ns.ResetTestSeason(confirmWord)
  if confirmWord ~= "confirm" then
    ns.Print("This wipes test-season duels and test ratings only.")
    ns.Print("Real ratings are left alone.")
    ns.Print("Type /duelbook resettest confirm to continue.")
    return false
  end

  if not ns.db then
    ns.InitDB()
  end

  local kept = {}
  local removed = 0
  local duels = ns.db.duels or {}
  for i = 1, #duels do
    local duel = duels[i]
    local isSeasonTest = duel and (duel.test or duel.isTest or duel.season == "alpha")
    if isSeasonTest then
      removed = removed + 1
    elseif duel then
      kept[#kept + 1] = duel
    end
  end
  ns.db.duels = kept
  if type(ns.db.publicElo) ~= "table" then
    ns.db.publicElo = { alpha = ns.EmptyBracketSeason(), release = ns.EmptyBracketSeason() }
  end
  ns.db.publicElo.alpha = ns.EmptyBracketSeason()
  ns.db.testRatings = ns.db.publicElo.alpha["60"]
  ns.db.publicElo.release = ns.EnsureSeasonBrackets and ns.EnsureSeasonBrackets(ns.db.publicElo.release) or ns.EmptyBracketSeason()
  if type(ns.db.ratingBase) ~= "table" then
    ns.db.ratingBase = {}
  end
  ns.db.ratingBase.alpha = { brackets = ns.EmptyBracketSeason(), pairCounts = {}, folded = 0 }
  ns.db.ratingSnapshots = {}
  if type(ns.db.ratings) ~= "table" then
    ns.db.ratings = {}
  end
  if type(ns.db.ratingsMeta) ~= "table" then
    ns.db.ratingsMeta = {}
  end
  ns.db.ratingsMeta.testBuiltFromHistory = true

  if ns.ClearRatedSeasonData then
    ns.ClearRatedSeasonData()
  elseif type(ns.db.ratedElo) == "table" then
    ns.db.ratedElo.alpha = {}
  end

  ns.Print("Removed " .. removed .. " test-season duel(s) and cleared test ratings.")
  ns.Print("Rated test-season ratings and today's rated list were also cleared.")
  ns.Print("Real ratings were not changed. Rows left in the duel list: " .. #kept .. ".")
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

-- Build a sorted list for the leaderboard: highest rating first.
-- Ties break by more wins, then by name.
-- During the test season this reads the test-season bracket, never the real table.
function ns.GetLeaderboard(bracket)
  if not ns.db then
    ns.InitRatings()
  end
  local list = {}
  local ratings = ns.GetActiveRatingsTable(bracket or ns.GetLadderBracket())
  for name, row in pairs(ratings) do
    if type(row) == "table" then
      list[#list + 1] = {
        name = name,
        rating = row.publicElo or row.rating or ns.RATING_START,
        wins = row.wins or 0,
        losses = row.losses or 0,
        lifetimeWins = row.lifetimeWins or row.wins or 0,
        lifetimeLosses = row.lifetimeLosses or row.losses or 0,
        games = ns.PlayerGameCount(row),
        provisional = ns.IsProvisional(ns.PlayerGameCount(row)),
        lastDuelTime = row.lastDuelTime or 0,
        classFile = ns.GetClass and ns.GetClass(name) or nil,
      }
    end
  end

  table.sort(list, function(a, b)
    if a.rating ~= b.rating then
      return a.rating > b.rating
    end
    if a.wins ~= b.wins then
      return a.wins > b.wins
    end
    return tostring(a.name) < tostring(b.name)
  end)

  for i = 1, #list do
    list[i].rank = i
  end
  return list
end

-- Public ladder shows at most the top 50 of one bracket.
function ns.GetPublicLadder(bracket)
  local list = ns.GetLeaderboard(bracket or ns.GetLadderBracket())
  local top = {}
  local limit = 50
  if #list < limit then
    limit = #list
  end
  for i = 1, limit do
    top[i] = list[i]
  end
  return top
end

-- Newest saved duels, newest first, up to `limit` rows.
-- bracket "all" or nil shows every bracket. A number keeps that bracket only.
function ns.GetRecentDuels(limit, bracket)
  if not ns.db then
    ns.InitDB()
  end
  limit = limit or 20
  local duels = ns.db.duels or {}
  local list = {}
  local want = bracket
  if want == nil then
    want = "all"
  end
  for i = #duels, 1, -1 do
    local duel = duels[i]
    local duelBracket = ns.DuelBracket(duel) or tonumber(duel and duel.bracket) or 60
    if want == "all" or tonumber(want) == duelBracket then
      list[#list + 1] = duel
      if #list >= limit then
        break
      end
    end
  end
  return list
end

-- Print the current leaderboard in chat. Useful if the window is closed.
function ns.PrintLeaderboard()
  local bracket = ns.GetLadderBracket()
  local list = ns.GetLeaderboard(bracket)
  if ns.TEST_SEASON then
    ns.Print("Test season: ratings will reset at release.")
  end
  if #list == 0 then
    ns.Print("Leaderboard is empty. Count a real duel in " .. (ns.BracketLabel and ns.BracketLabel(bracket) or "this bracket") .. " first.")
    return
  end
  ns.Print("Leaderboard (" .. (ns.BracketLabel and ns.BracketLabel(bracket) or tostring(bracket)) .. "):")
  for i = 1, #list do
    local row = list[i]
    ns.Print(string.format(
      "  %d. %s  rating %s  W %d  L %d",
      row.rank,
      row.name,
      ns.FormatRating(row.rating, row.games),
      row.wins,
      row.losses
    ))
  end
end


-- Forever PvP Seasons (0.9.0) ----------------------------------------------

function ns.GetCurrentSeasonId()
  if ns.db and type(ns.db.seasonId) == "number" and ns.db.seasonId >= 1 then
    return ns.db.seasonId
  end
  return ns.SEASON_ID or 1
end

function ns.GetSeasonLabel(seasonId)
  local id = tonumber(seasonId) or ns.GetCurrentSeasonId()
  return "Season " .. tostring(id)
end

function ns.SoftResetRating(oldRating)
  local old = tonumber(oldRating) or ns.RATING_START
  return RoundRating(ns.RATING_START + (old - ns.RATING_START) * 0.5)
end

-- Probe WoW: Forever's PvP season API safely. Returns a positive integer or nil.
function ns.DetectClientPvpSeason()
  local val
  if type(C_PvP) == "table" and type(C_PvP.GetCurrentSeason) == "function" then
    local ok, res = pcall(C_PvP.GetCurrentSeason)
    if ok then
      val = res
    end
  elseif type(GetCurrentArenaSeason) == "function" then
    local ok, res = pcall(GetCurrentArenaSeason)
    if ok then
      val = res
    end
  end
  if val == nil then
    return nil
  end
  if ns.IsSecret and ns.IsSecret(val) then
    return nil
  end
  local num = tonumber(val)
  if type(num) ~= "number" or num < 1 or num > 1000 or math.floor(num) ~= num then
    return nil
  end
  return num
end

local function TopThreeForBracket(bracketTbl)
  local rows = {}
  if type(bracketTbl) ~= "table" then
    return rows
  end
  for name, row in pairs(bracketTbl) do
    if type(row) == "table" then
      rows[#rows + 1] = {
        name = row.name or name,
        rating = row.publicElo or row.rating or ns.RATING_START,
        wins = row.wins or 0,
        losses = row.losses or 0,
      }
    end
  end
  table.sort(rows, function(a, b)
    if a.rating ~= b.rating then
      return a.rating > b.rating
    end
    if a.wins ~= b.wins then
      return a.wins > b.wins
    end
    return tostring(a.name) < tostring(b.name)
  end)
  local top = {}
  local limit = 3
  if #rows < limit then
    limit = #rows
  end
  for i = 1, limit do
    top[i] = rows[i]
  end
  return top
end

-- Archive top 3 of every bracket into DuelBookDB.seasons[oldId] and soft-reset
-- all active Public ratings toward 1500. Idempotent: never runs twice for the same season.
function ns.ApplySeasonRollover(newSeasonId, source)
  if not ns.db then
    ns.InitDB()
  end
  newSeasonId = tonumber(newSeasonId)
  if type(newSeasonId) ~= "number" or newSeasonId < 1 or math.floor(newSeasonId) ~= newSeasonId then
    return false, "invalid season id"
  end
  local current = ns.GetCurrentSeasonId()
  if newSeasonId <= current then
    return false, "already at or past season"
  end
  if (source == "peer" or source == "client") and newSeasonId > current + 1 then
    return false, "season jump exceeds 1"
  end
  if type(ns.db.seasons) ~= "table" then
    ns.db.seasons = {}
  end

  local oldId = current
  local seasonKey = ns.TEST_SEASON and "alpha" or "release"
  local activeSeason = ns.db.publicElo and ns.db.publicElo[seasonKey]
  if ns.EnsureSeasonBrackets then
    activeSeason = ns.EnsureSeasonBrackets(activeSeason)
    ns.db.publicElo[seasonKey] = activeSeason
  elseif type(activeSeason) ~= "table" then
    activeSeason = ns.EmptyBracketSeason()
    ns.db.publicElo[seasonKey] = activeSeason
  end

  -- Archive top 3 for every bracket (only if not already archived).
  if not ns.db.seasons[oldId] then
    local archivedBrackets = {}
    local keys = ns.BRACKET_KEYS or { 10, 20, 30, 40, 50, 60 }
    for i = 1, #keys do
      local bKey = tostring(keys[i])
      archivedBrackets[bKey] = TopThreeForBracket(activeSeason[bKey])
    end
    ns.db.seasons[oldId] = {
      id = oldId,
      label = ns.GetSeasonLabel(oldId),
      archivedAt = ns.Now and ns.Now() or 0,
      brackets = archivedBrackets,
    }
  end

  -- Soft-reset every player's rating toward 1500. Reset season wins/losses to 0.
  -- Preserve lifetimeWins, lifetimeLosses, and totalGames so nobody becomes provisional again.
  local keys = ns.BRACKET_KEYS or { 10, 20, 30, 40, 50, 60 }
  for i = 1, #keys do
    local bKey = tostring(keys[i])
    local bracketTbl = activeSeason[bKey]
    if type(bracketTbl) == "table" then
      for _, row in pairs(bracketTbl) do
        if type(row) == "table" then
          local oldRating = row.publicElo or row.rating or ns.RATING_START
          local newRating = ns.SoftResetRating(oldRating)
          local totalGames = ns.PlayerGameCount(row)
          row.lifetimeWins = row.lifetimeWins or (row.wins or 0)
          row.lifetimeLosses = row.lifetimeLosses or (row.losses or 0)
          row.totalGames = totalGames
          row.wins = 0
          row.losses = 0
          row.publicElo = newRating
          row.rating = newRating
        end
      end
    end
  end

  -- Persist soft-reset table into ratingBase so future RebuildRatings calls preserve it.
  local base = EnsureRatingBase()
  base.brackets = CopySeasonBrackets(activeSeason)
  base.pairCounts = {}
  base.seasonId = newSeasonId

  ns.db.seasonId = newSeasonId
  if ns.TEST_SEASON then
    ns.db.testRatings = activeSeason["60"]
  else
    ns.db.ratings = activeSeason["60"]
  end

  if ns.LogEvent then
    ns.LogEvent("season", "Rolled over from Season " .. tostring(oldId) .. " to Season " .. tostring(newSeasonId) .. " (" .. tostring(source or "addon") .. ").")
  end
  if ns.Notify then
    ns.Notify("Season " .. tostring(newSeasonId) .. " has begun. Ratings were softened toward 1500, and Season " .. tostring(oldId) .. "'s top 3 were saved.", "system")
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

function ns.CheckSeasonRollover()
  if not ns.db then
    ns.InitDB()
  end
  local current = ns.GetCurrentSeasonId()
  local target = tonumber(ns.SEASON_ID) or 1
  if target > current then
    -- Step one season at a time if needed.
    if target > current + 1 then
      target = current + 1
    end
    return ns.ApplySeasonRollover(target, "addon")
  end
  local clientSeason = ns.DetectClientPvpSeason()
  if clientSeason and clientSeason == current + 1 then
    return ns.ApplySeasonRollover(clientSeason, "client")
  end
  return false
end

function ns.HandlePeerSeason(peerSeasonId, sender)
  peerSeasonId = tonumber(peerSeasonId)
  if type(peerSeasonId) ~= "number" or math.floor(peerSeasonId) ~= peerSeasonId then
    return false
  end
  local current = ns.GetCurrentSeasonId()
  if peerSeasonId ~= current + 1 then
    return false
  end
  if ns.LogEvent then
    ns.LogEvent("season", "Peer " .. tostring(sender or "?") .. " advertised Season " .. tostring(peerSeasonId) .. ".")
  end
  return ns.ApplySeasonRollover(peerSeasonId, "peer")
end

function ns.GetPastSeasons()
  if not ns.db or type(ns.db.seasons) ~= "table" then
    return {}
  end
  local list = {}
  for _, entry in pairs(ns.db.seasons) do
    if type(entry) == "table" and entry.id then
      list[#list + 1] = entry
    end
  end
  table.sort(list, function(a, b)
    return (tonumber(a.id) or 0) > (tonumber(b.id) or 0)
  end)
  return list
end

ns._ratingAddonName = addonName
