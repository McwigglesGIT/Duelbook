-- DuelBook Rating.lua
-- Step 3: Elo-style ratings for counted level-60 duels.
--
-- Start rating: 1000
-- K-factor: 32
-- Ratings are display-only. They never set a gold amount.
--
-- Public Elo lives in DuelBookDB.publicElo, split by season:
--   publicElo.alpha    test-season ladder, shown while TEST_SEASON is true
--   publicElo.release  full-release ladder, kept empty until the flag is flipped
-- ratedElo is updated only by Rated.lua. Public rebuilds never write it.
--
-- While ns.TEST_SEASON is true, real captured duels update publicElo.alpha only.
-- Fake /duelbook testduel rows (isTest = true) never change any ratings table.

local addonName, ns = ...

ns.RATING_START = 1000
ns.RATING_K = 32

-- false: unconfirmed reported duels still update the Public Ladder, but are marked.
-- true: only local captures and confirmed reports change ratings.
-- Leave this false unless the owner later asks for confirmed-only ratings.
ns.PUBLIC_LADDER_CONFIRMED_ONLY = false

-- Round to the nearest whole number. Lua 5.1 has no math.round.
local function RoundRating(value)
  if value >= 0 then
    return math.floor(value + 0.5)
  end
  return math.ceil(value - 0.5)
end

-- Which saved table the leaderboard and live updates should use.
function ns.GetActiveRatingsTable()
  if not ns.db then
    ns.InitDB()
  end
  if type(ns.db.publicElo) ~= "table" then
    ns.db.publicElo = { alpha = {}, release = {} }
  end
  local season = ns.TEST_SEASON and "alpha" or "release"
  if type(ns.db.publicElo[season]) ~= "table" then
    ns.db.publicElo[season] = {}
  end
  -- Keep the old step 3 names pointing at the same season table.
  -- publicElo.alpha replaces testRatings. publicElo.release replaces ratings.
  if ns.TEST_SEASON then
    ns.db.testRatings = ns.db.publicElo.alpha
  else
    ns.db.ratings = ns.db.publicElo.release
  end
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

-- Apply one finished duel to two rating numbers.
-- Returns newWinnerRating, newLoserRating, both rounded to whole numbers.
function ns.CalculateElo(winnerRating, loserRating)
  local expectedWin = ns.ExpectedScore(winnerRating, loserRating)
  local expectedLoss = ns.ExpectedScore(loserRating, winnerRating)
  local newWinner = RoundRating(winnerRating + ns.RATING_K * (1 - expectedWin))
  local newLoser = RoundRating(loserRating + ns.RATING_K * (0 - expectedLoss))
  return newWinner, newLoser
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

  local ratingsTable = ns.GetActiveRatingsTable()
  local winnerRow = ratingsTable[record.winner]
  local loserRow = ratingsTable[record.loser]
  local newWinner = winnerRow and (winnerRow.publicElo or winnerRow.rating) or ns.RATING_START
  local newLoser = loserRow and (loserRow.publicElo or loserRow.rating) or ns.RATING_START

  local label = "Ratings"
  if ns.TEST_SEASON then
    label = "Test ratings"
  end
  ns.Notify(label .. ": " .. record.winner .. " " .. newWinner .. "  |  " .. record.loser .. " " .. newLoser, "duel")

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
  if ns.PUBLIC_LADDER_CONFIRMED_ONLY then
    if duel.reported and duel.confirm ~= "confirmed" and not duel.localSeen then
      return false
    end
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
local function ReplayDuel(duel, ratingsTable)
  if not ns.ShouldCountDuelForLadder(duel) then
    return false
  end
  local winnerRow = ns.EnsurePlayerRating(duel.winner, ratingsTable)
  local loserRow = ns.EnsurePlayerRating(duel.loser, ratingsTable)
  local oldWinner = winnerRow.publicElo
  local oldLoser = loserRow.publicElo
  local newWinner, newLoser = ns.CalculateElo(oldWinner, oldLoser)
  winnerRow.publicElo = newWinner
  loserRow.publicElo = newLoser
  winnerRow.rating = newWinner
  loserRow.rating = newLoser
  winnerRow.wins = (winnerRow.wins or 0) + 1
  loserRow.losses = (loserRow.losses or 0) + 1
  local stamp = duel.serverTime or 0
  winnerRow.lastDuelTime = stamp
  loserRow.lastDuelTime = stamp
  duel.winnerDelta = newWinner - oldWinner
  duel.loserDelta = newLoser - oldLoser
  duel.winnerElo = newWinner
  duel.loserElo = newLoser
  return true
end

-- Wipe the active ratings table and replay saved history, oldest first.
-- Fake testduel rows are skipped. Duel history itself is not deleted.
-- During the test season this rebuilds testRatings and leaves real ratings empty.
-- quiet = true skips the chat summary (used on first load).
function ns.RebuildRatings(quiet)
  if not ns.db then
    ns.InitDB()
  end

  local counted = 0
  local duels = SortedDuels(ns.db.duels or {})

  if ns.TEST_SEASON then
    ns.db.publicElo.alpha = {}
    ns.db.testRatings = ns.db.publicElo.alpha
    for i = 1, #duels do
      if ReplayDuel(duels[i], ns.db.publicElo.alpha) then
        counted = counted + 1
      end
    end
    -- Real ratings stay empty and ready for the full release.
    if type(ns.db.publicElo.release) ~= "table" then
      ns.db.publicElo.release = {}
    end
    ns.db.ratingsMeta.testBuiltFromHistory = true
  else
    ns.db.publicElo.release = {}
    ns.db.ratings = ns.db.publicElo.release
    for i = 1, #duels do
      local duel = duels[i]
      -- After release, only non-test-season real duels rebuild the real table.
      if duel and not duel.test and duel.season ~= "alpha" then
        if ReplayDuel(duel, ns.db.publicElo.release) then
          counted = counted + 1
        end
      end
    end
    ns.db.ratingsMeta.builtFromHistory = true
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
    ns.db.publicElo.alpha = {}
    ns.db.testRatings = ns.db.publicElo.alpha
    ns.db.ratingsMeta.testBuiltFromHistory = true
    ns.Print("Test ratings cleared. Saved duels were not deleted.")
  else
    ns.db.publicElo.release = {}
    ns.db.ratings = ns.db.publicElo.release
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
    ns.db.publicElo = { alpha = {}, release = {} }
  end
  ns.db.publicElo.alpha = {}
  ns.db.testRatings = ns.db.publicElo.alpha
  if type(ns.db.publicElo.release) ~= "table" then
    ns.db.publicElo.release = {}
  end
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
-- During the test season this reads testRatings, never the real table.
function ns.GetLeaderboard()
  if not ns.db then
    ns.InitRatings()
  end
  local list = {}
  local ratings = ns.GetActiveRatingsTable()
  for name, row in pairs(ratings) do
    if type(row) == "table" then
      list[#list + 1] = {
        name = name,
        rating = row.publicElo or row.rating or ns.RATING_START,
        wins = row.wins or 0,
        losses = row.losses or 0,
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

-- Public ladder shows at most the top 50.
function ns.GetPublicLadder()
  local list = ns.GetLeaderboard()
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
function ns.GetRecentDuels(limit)
  if not ns.db then
    ns.InitDB()
  end
  limit = limit or 20
  local duels = ns.db.duels or {}
  local list = {}
  local first = #duels - limit + 1
  if first < 1 then
    first = 1
  end
  for i = #duels, first, -1 do
    list[#list + 1] = duels[i]
  end
  return list
end

-- Print the current leaderboard in chat. Useful if the window is closed.
function ns.PrintLeaderboard()
  local list = ns.GetLeaderboard()
  if ns.TEST_SEASON then
    ns.Print("Test season: ratings will reset at release.")
  end
  if #list == 0 then
    ns.Print("Leaderboard is empty. Count a real level-60 duel first.")
    return
  end
  ns.Print("Leaderboard:")
  for i = 1, #list do
    local row = list[i]
    ns.Print(string.format(
      "  %d. %s  rating %d  W %d  L %d",
      row.rank,
      row.name,
      row.rating,
      row.wins,
      row.losses
    ))
  end
end

ns._ratingAddonName = addonName
