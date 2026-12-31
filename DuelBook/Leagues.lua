-- DuelBook Leagues.lua
-- 0.9.0: Private, user-created single-elimination brackets (2 to 32 players).
-- Winners advance automatically from captured duel results. No manual winner picking.
-- Leagues never affect Public or Ranked ratings.
-- This file does not move gold or open a trade window.

local addonName, ns = ...

ns.LEAGUE_MIN_PLAYERS = 2
ns.LEAGUE_MAX_PLAYERS = 32
ns.LEAGUE_MAX_CHUNKS = 30
ns.LEAGUE_CHUNK_TIMEOUT = 120
ns.LEAGUE_MAX_NAME_LEN = 48

local chunkBuffers = {}

local function Now()
  if ns.Now then
    return ns.Now()
  end
  return 0
end

local function Norm(name)
  if ns.IsSecret and ns.IsSecret(name) then
    return nil
  end
  if ns.NormalizeName then
    return ns.NormalizeName(name)
  end
  if type(name) ~= "string" then
    return nil
  end
  name = string.gsub(name, "^%s+", "")
  name = string.gsub(name, "%s+$", "")
  if name == "" then
    return nil
  end
  return name
end

local function PlayerName()
  if ns.FullUnitName then
    return ns.FullUnitName("player")
  end
  if type(UnitName) == "function" then
    local ok, name = pcall(UnitName, "player")
    if ok and not (ns.IsSecret and ns.IsSecret(name)) then
      return Norm(name)
    end
  end
  return nil
end

local function NamesMatch(a, b)
  a = Norm(a)
  b = Norm(b)
  if not a or not b then
    return false
  end
  return string.lower(a) == string.lower(b)
end

local function EnsureLeaguesDB()
  if not ns.db then
    ns.InitDB()
  end
  if type(ns.db.leagues) ~= "table" then
    ns.db.leagues = { nextId = 1, byId = {} }
  end
  if type(ns.db.leagues.byId) ~= "table" then
    ns.db.leagues.byId = {}
  end
  if type(ns.db.leagues.nextId) ~= "number" or ns.db.leagues.nextId < 1 then
    ns.db.leagues.nextId = 1
  end
  return ns.db.leagues
end

local function CleanLeagueName(name)
  if ns.IsSecret and ns.IsSecret(name) then
    return nil
  end
  if type(name) ~= "string" then
    return nil
  end
  name = string.gsub(name, "[%c|]", " ")
  name = string.gsub(name, "^%s+", "")
  name = string.gsub(name, "%s+$", "")
  if name == "" then
    return nil
  end
  if string.len(name) > ns.LEAGUE_MAX_NAME_LEN then
    name = string.sub(name, 1, ns.LEAGUE_MAX_NAME_LEN)
  end
  return name
end

local function ValidPlayerName(name)
  name = Norm(name)
  if not name then
    return nil
  end
  local len = string.len(name)
  if len < 2 or len > 48 then
    return nil
  end
  if string.find(name, "[|%c]") then
    return nil
  end
  return name
end

local function NextPowerOfTwo(n)
  local p = 2
  while p < n do
    p = p * 2
  end
  return p
end

local function Log2(n)
  local r = 0
  local v = n
  while v > 1 do
    v = math.floor(v / 2)
    r = r + 1
  end
  return r
end

-- Standard single-elimination seed placement so top seeds get byes first
-- and meet as late as possible.
-- size 2 -> {1, 2}
-- size 4 -> {1, 4, 2, 3}
-- size 8 -> {1, 8, 4, 5, 2, 7, 3, 6}
local function SeedOrder(size)
  local order = { 1, 2 }
  local current = 2
  while current < size do
    local nextOrder = {}
    local targetSum = current * 2 + 1
    for i = 1, #order do
      local seed = order[i]
      if i % 2 == 1 then
        nextOrder[#nextOrder + 1] = seed
        nextOrder[#nextOrder + 1] = targetSum - seed
      else
        nextOrder[#nextOrder + 1] = targetSum - seed
        nextOrder[#nextOrder + 1] = seed
      end
    end
    order = nextOrder
    current = current * 2
  end
  return order
end

local function ComputeCurrentRound(league)
  if not league or type(league.rounds) ~= "table" or #league.rounds == 0 then
    return 0
  end
  if league.status == "finished" then
    return league.totalRounds or #league.rounds
  end
  for r = 1, #league.rounds do
    local roundMatches = league.rounds[r]
    if type(roundMatches) == "table" then
      for m = 1, #roundMatches do
        local match = roundMatches[m]
        if match and not match.winner then
          return r
        end
      end
    end
  end
  return league.totalRounds or #league.rounds
end

function ns.IsLeagueCreator(league)
  if type(league) ~= "table" then
    return false
  end
  local me = PlayerName()
  if not me or not league.creator then
    return false
  end
  return NamesMatch(me, league.creator)
end

function ns.GetLeague(leagueId)
  if type(leagueId) ~= "string" or leagueId == "" then
    return nil
  end
  local store = EnsureLeaguesDB()
  return store.byId[leagueId]
end

function ns.FindLeagueByName(query)
  query = CleanLeagueName(query)
  if not query then
    return nil
  end
  local low = string.lower(query)
  local store = EnsureLeaguesDB()
  local prefixMatch = nil
  for _, league in pairs(store.byId) do
    if type(league) == "table" and type(league.name) == "string" then
      local lLow = string.lower(league.name)
      if lLow == low then
        return league
      end
      if not prefixMatch and string.sub(lLow, 1, string.len(low)) == low then
        prefixMatch = league
      end
    end
  end
  return prefixMatch
end

local STATUS_RANK = {
  active = 1,
  setup = 2,
  finished = 3,
  cancelled = 4,
}

function ns.GetLeaguesList()
  local store = EnsureLeaguesDB()
  local list = {}
  for _, league in pairs(store.byId) do
    if type(league) == "table" and league.id then
      list[#list + 1] = league
    end
  end
  table.sort(list, function(a, b)
    local ra = STATUS_RANK[a.status or "setup"] or 9
    local rb = STATUS_RANK[b.status or "setup"] or 9
    if ra ~= rb then
      return ra < rb
    end
    local ua = tonumber(a.updatedAt) or 0
    local ub = tonumber(b.updatedAt) or 0
    if ua ~= ub then
      return ua > ub
    end
    return tostring(a.name or "") < tostring(b.name or "")
  end)
  return list
end

function ns.PruneLeagues()
  local store = EnsureLeaguesDB()
  local maxKeep = ns.MAX_LEAGUES or 10
  local all = {}
  for id, league in pairs(store.byId) do
    if type(league) == "table" then
      all[#all + 1] = { id = id, league = league }
    end
  end
  if #all <= maxKeep then
    return 0
  end
  -- Prune cancelled first, then finished, oldest updatedAt first.
  local pruneOrder = {
    cancelled = 1,
    finished = 2,
    setup = 3,
    active = 4,
  }
  table.sort(all, function(a, b)
    local pa = pruneOrder[a.league.status or "finished"] or 2
    local pb = pruneOrder[b.league.status or "finished"] or 2
    if pa ~= pb then
      return pa < pb
    end
    return (tonumber(a.league.updatedAt) or 0) < (tonumber(b.league.updatedAt) or 0)
  end)
  local removed = 0
  local needDrop = #all - maxKeep
  for i = 1, needDrop do
    local entry = all[i]
    if entry and (entry.league.status == "cancelled" or entry.league.status == "finished") then
      store.byId[entry.id] = nil
      removed = removed + 1
    end
  end
  return removed
end

function ns.LeagueStatusText(league)
  if ns.LeagueProgressText then
    return ns.LeagueProgressText(league)
  end
  return ""
end

function ns.CreateLeague(name, initialPlayers)
  local clean = CleanLeagueName(name)
  if not clean then
    return nil, "Enter a league name."
  end
  local creator = PlayerName()
  if not creator then
    return nil, "Player name is not available yet."
  end
  local store = EnsureLeaguesDB()
  -- Try pruning old finished/cancelled leagues if at cap.
  local count = 0
  for _ in pairs(store.byId) do
    count = count + 1
  end
  local maxKeep = ns.MAX_LEAGUES or 10
  if count >= maxKeep then
    ns.PruneLeagues()
    count = 0
    for _ in pairs(store.byId) do
      count = count + 1
    end
    if count >= maxKeep then
      -- Prune one oldest finished/cancelled explicitly.
      local oldestId, oldestTime
      for id, lg in pairs(store.byId) do
        if lg.status == "finished" or lg.status == "cancelled" then
          local t = tonumber(lg.updatedAt) or 0
          if not oldestTime or t < oldestTime then
            oldestTime = t
            oldestId = id
          end
        end
      end
      if oldestId then
        store.byId[oldestId] = nil
      else
        return nil, "You already have " .. tostring(maxKeep) .. " active leagues. Delete or finish one first."
      end
    end
  end

  local stamp = Now()
  local id = "L" .. tostring(store.nextId) .. "-" .. tostring(stamp)
  store.nextId = store.nextId + 1

  local league = {
    id = id,
    name = clean,
    creator = creator,
    createdAt = stamp,
    updatedAt = stamp,
    syncedAt = stamp,
    status = "setup",
    size = 0,
    currentRound = 0,
    totalRounds = 0,
    champion = nil,
    players = {},
    rounds = {},
    seq = 1,
  }
  store.byId[id] = league

  if type(initialPlayers) == "table" then
    for i = 1, #initialPlayers do
      ns.AddLeaguePlayer(id, initialPlayers[i])
    end
  end

  if ns.LogEvent then
    ns.LogEvent("league", "Created league '" .. clean .. "' (" .. id .. ").")
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return league
end

function ns.AddLeaguePlayer(leagueId, playerName)
  local league = ns.GetLeague(leagueId)
  if not league then
    return false, "League not found."
  end
  if not ns.IsLeagueCreator(league) then
    return false, "Only the league creator can add players."
  end
  if league.status ~= "setup" then
    return false, "Players can only be added before the league starts."
  end
  local clean = ValidPlayerName(playerName)
  if not clean then
    return false, "Enter a valid player name."
  end
  if #league.players >= ns.LEAGUE_MAX_PLAYERS then
    return false, "A league can have at most " .. tostring(ns.LEAGUE_MAX_PLAYERS) .. " players."
  end
  for i = 1, #league.players do
    if NamesMatch(league.players[i], clean) then
      return false, clean .. " is already in this league."
    end
  end
  league.players[#league.players + 1] = clean
  league.updatedAt = Now()
  league.syncedAt = league.updatedAt
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

function ns.AddTargetToLeague(leagueId)
  if type(UnitExists) ~= "function" then
    return false, "No target."
  end
  local okEx, exists = pcall(UnitExists, "target")
  if not okEx or not exists or (ns.IsSecret and ns.IsSecret(exists)) then
    return false, "Target a player first."
  end
  if type(UnitIsPlayer) == "function" then
    local okPl, isPl = pcall(UnitIsPlayer, "target")
    if not okPl or not isPl or (ns.IsSecret and ns.IsSecret(isPl)) then
      return false, "Your target is not a player."
    end
  end
  local targetName = ns.FullUnitName and ns.FullUnitName("target") or nil
  if not targetName then
    return false, "Could not read target name."
  end
  return ns.AddLeaguePlayer(leagueId, targetName)
end

function ns.AddGroupToLeague(leagueId)
  local league = ns.GetLeague(leagueId)
  if not league then
    return 0, "League not found."
  end
  local added = 0
  local units = { "player" }
  local raid = 0
  if type(GetNumRaidMembers) == "function" then
    local ok, n = pcall(GetNumRaidMembers)
    if ok and type(n) == "number" and not (ns.IsSecret and ns.IsSecret(n)) then
      raid = n
    end
  end
  if raid > 0 then
    for i = 1, raid do
      units[#units + 1] = "raid" .. i
    end
  else
    for i = 1, 4 do
      units[#units + 1] = "party" .. i
    end
  end
  for i = 1, #units do
    local u = units[i]
    local okEx, exists = true, true
    if type(UnitExists) == "function" then
      okEx, exists = pcall(UnitExists, u)
    end
    if okEx and exists and not (ns.IsSecret and ns.IsSecret(exists)) then
      local name = ns.FullUnitName and ns.FullUnitName(u) or nil
      if name then
        local ok = ns.AddLeaguePlayer(leagueId, name)
        if ok then
          added = added + 1
        end
      end
    end
  end
  return added
end

function ns.RemoveLeaguePlayer(leagueId, playerName)
  local league = ns.GetLeague(leagueId)
  if not league then
    return false, "League not found."
  end
  if not ns.IsLeagueCreator(league) then
    return false, "Only the league creator can remove players."
  end
  if league.status ~= "setup" then
    return false, "Players can only be removed before the league starts."
  end
  for i = 1, #league.players do
    if NamesMatch(league.players[i], playerName) then
      table.remove(league.players, i)
      league.updatedAt = Now()
      league.syncedAt = league.updatedAt
      if ns.RefreshUI then
        ns.RefreshUI()
      end
      return true
    end
  end
  return false, "Player not found in league."
end

function ns.ShuffleLeaguePlayers(leagueId)
  local league = ns.GetLeague(leagueId)
  if not league then
    return false, "League not found."
  end
  if not ns.IsLeagueCreator(league) then
    return false, "Only the league creator can shuffle players."
  end
  if league.status ~= "setup" then
    return false, "Players can only be shuffled before the league starts."
  end
  local list = league.players
  for i = #list, 2, -1 do
    local j = math.random(1, i)
    list[i], list[j] = list[j], list[i]
  end
  league.updatedAt = Now()
  league.syncedAt = league.updatedAt
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

local function PlaceInNextRound(league, roundIndex, matchIndex, winnerName)
  local nextRound = league.rounds[roundIndex + 1]
  if not nextRound then
    return
  end
  local nextMatchIdx = math.ceil(matchIndex / 2)
  local nextMatch = nextRound[nextMatchIdx]
  if not nextMatch then
    return
  end
  if matchIndex % 2 == 1 then
    nextMatch.p1 = winnerName
  else
    nextMatch.p2 = winnerName
  end
end

function ns.StartLeague(leagueId)
  local league = ns.GetLeague(leagueId)
  if not league then
    return false, "League not found."
  end
  if not ns.IsLeagueCreator(league) then
    return false, "Only the league creator can start this league."
  end
  if league.status ~= "setup" then
    return false, "League has already started."
  end
  local n = #(league.players or {})
  if n < ns.LEAGUE_MIN_PLAYERS then
    return false, "Add at least " .. tostring(ns.LEAGUE_MIN_PLAYERS) .. " players to start."
  end
  if n > ns.LEAGUE_MAX_PLAYERS then
    return false, "At most " .. tostring(ns.LEAGUE_MAX_PLAYERS) .. " players allowed."
  end

  local size = NextPowerOfTwo(n)
  local totalRounds = Log2(size)
  local order = SeedOrder(size)
  local stamp = Now()

  local rounds = {}
  -- Round 1
  local r1 = {}
  local numR1 = size / 2
  for m = 1, numR1 do
    local s1 = order[m * 2 - 1]
    local s2 = order[m * 2]
    local p1 = league.players[s1]
    local p2 = league.players[s2]
    r1[m] = {
      round = 1,
      match = m,
      p1 = p1,
      p2 = p2,
      winner = nil,
      resultType = nil,
      decidedAt = nil,
    }
  end
  rounds[1] = r1

  -- Remaining rounds
  local count = numR1 / 2
  for r = 2, totalRounds do
    local rm = {}
    for m = 1, count do
      rm[m] = {
        round = r,
        match = m,
        p1 = nil,
        p2 = nil,
        winner = nil,
        resultType = nil,
        decidedAt = nil,
      }
    end
    rounds[r] = rm
    count = count / 2
  end

  league.size = size
  league.totalRounds = totalRounds
  league.rounds = rounds
  league.status = "active"
  league.champion = nil

  -- Auto-advance Round 1 byes
  for m = 1, numR1 do
    local match = rounds[1][m]
    if match.p1 and not match.p2 then
      match.winner = match.p1
      match.resultType = "bye"
      match.decidedAt = stamp
      PlaceInNextRound(league, 1, m, match.p1)
    elseif match.p2 and not match.p1 then
      match.winner = match.p2
      match.resultType = "bye"
      match.decidedAt = stamp
      PlaceInNextRound(league, 1, m, match.p2)
    end
  end

  league.currentRound = ComputeCurrentRound(league)
  league.seq = (league.seq or 0) + 1
  league.updatedAt = stamp
  league.syncedAt = stamp

  if ns.LogEvent then
    ns.LogEvent("league", "Started league '" .. league.name .. "' (" .. tostring(n) .. " players, bracket size " .. tostring(size) .. ").")
  end
  if ns.Notify then
    ns.Notify("League '" .. league.name .. "' started (" .. tostring(n) .. " players, " .. tostring(totalRounds) .. " rounds).", "system")
  end
  ns.BroadcastLeagueSnapshot(league)
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

function ns.CancelLeague(leagueId)
  local league = ns.GetLeague(leagueId)
  if not league then
    return false, "League not found."
  end
  if not ns.IsLeagueCreator(league) then
    return false, "Only the league creator can cancel this league."
  end
  if league.status == "cancelled" then
    return false, "League is already cancelled."
  end
  local stamp = Now()
  league.status = "cancelled"
  league.seq = (league.seq or 0) + 1
  league.updatedAt = stamp
  league.syncedAt = stamp
  if ns.LogEvent then
    ns.LogEvent("league", "Cancelled league '" .. league.name .. "'.")
  end
  if ns.Notify then
    ns.Notify("League '" .. league.name .. "' was cancelled.", "system")
  end
  ns.BroadcastLeagueSnapshot(league)
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

function ns.DeleteLeague(leagueId)
  local store = EnsureLeaguesDB()
  local league = store.byId[leagueId]
  if not league then
    return false, "League not found."
  end
  local name = league.name or leagueId
  store.byId[leagueId] = nil
  if ns.LogEvent then
    ns.LogEvent("league", "Deleted league '" .. name .. "'.")
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

-- Internal: apply a verified match result to a creator-owned league.
local RecordHistory, MarkHistoryReset
local function ApplyMatchResult(league, roundIndex, matchIndex, winner, outcome, stamp, source, reporter)
  local roundMatches = league.rounds and league.rounds[roundIndex]
  local match = roundMatches and roundMatches[matchIndex]
  if not match or match.winner then
    return false
  end
  -- Canonicalize winner name to match the roster entry spelling.
  local winCanon = NamesMatch(match.p1, winner) and match.p1 or match.p2
  local loseCanon = NamesMatch(match.p1, winner) and match.p2 or match.p1
  match.winner = winCanon
  match.resultType = outcome
  match.decidedAt = stamp or Now()
  RecordHistory(league, roundIndex, matchIndex, match, winCanon, outcome, match.decidedAt, source or "capture", reporter or league.creator)

  local me = PlayerName()
  if roundIndex >= league.totalRounds then
    league.status = "finished"
    league.champion = winCanon
    league.currentRound = league.totalRounds
    if ns.Notify then
      ns.Notify("League '" .. league.name .. "' champion crowned: " .. winCanon .. "!", "duel")
      if me and NamesMatch(me, loseCanon) then
        ns.Notify("You were eliminated in the finals of '" .. league.name .. "' by " .. winCanon .. ".", "duel")
      end
    end
  else
    PlaceInNextRound(league, roundIndex, matchIndex, winCanon)
    league.currentRound = ComputeCurrentRound(league)
    if ns.Notify then
      if me and NamesMatch(me, winCanon) then
        ns.Notify("You advanced to Round " .. tostring(roundIndex + 1) .. " in '" .. league.name .. "'!", "duel")
      elseif me and NamesMatch(me, loseCanon) then
        ns.Notify("You were eliminated from '" .. league.name .. "' by " .. winCanon .. ".", "duel")
      else
        ns.Notify("League '" .. league.name .. "': " .. winCanon .. " beat " .. loseCanon .. " (Round " .. tostring(roundIndex) .. ").", "duel")
      end
    end
  end

  league.seq = (league.seq or 0) + 1
  league.updatedAt = stamp or Now()
  league.syncedAt = league.updatedAt
  if ns.LogEvent then
    ns.LogEvent("league", "Match R" .. tostring(roundIndex) .. "M" .. tostring(matchIndex) .. " in '" .. league.name .. "': " .. winCanon .. " (" .. tostring(outcome) .. ").")
  end
  ns.BroadcastLeagueSnapshot(league)
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

-- Find an active, undecided match matching {winner, loser}.
local function FindOpenMatch(league, pA, pB)
  if type(league) ~= "table" or league.status ~= "active" or type(league.rounds) ~= "table" then
    return nil, nil, nil
  end
  for r = 1, #league.rounds do
    local roundMatches = league.rounds[r]
    if type(roundMatches) == "table" then
      for m = 1, #roundMatches do
        local match = roundMatches[m]
        if match and not match.winner and match.p1 and match.p2 then
          if (NamesMatch(match.p1, pA) and NamesMatch(match.p2, pB))
            or (NamesMatch(match.p1, pB) and NamesMatch(match.p2, pA)) then
            return r, m, match
          end
        end
      end
    end
  end
  return nil, nil, nil
end

-- Called from Capture.lua when a duel finishes in system chat.
-- Returns true if the duel matched an active league pairing (so ratings stay untouched).
function ns.OnCapturedLeagueDuel(winner, loser, outcome, stamp)
  winner = Norm(winner)
  loser = Norm(loser)
  if not winner or not loser or winner == loser then
    return false
  end
  if outcome ~= "knockout" and outcome ~= "fled" then
    return false
  end
  stamp = tonumber(stamp) or Now()

  local store = EnsureLeaguesDB()
  local matchedAny = false
  for _, league in pairs(store.byId) do
    if type(league) == "table" and league.status == "active" then
      local r, m = FindOpenMatch(league, winner, loser)
      if r and m then
        matchedAny = true
        if ns.IsLeagueCreator(league) then
          ApplyMatchResult(league, r, m, winner, outcome, stamp, "capture", PlayerName() or league.creator)
        else
          local me = PlayerName() or ""
          ns.BroadcastLeagueMatchReport(league.id, r, m, winner, loser, outcome, stamp, me)
          if ns.LogEvent then
            ns.LogEvent("league", "Sent match report for '" .. league.name .. "' R" .. tostring(r) .. "M" .. tostring(m) .. " to creator " .. tostring(league.creator) .. ".")
          end
        end
      end
    end
  end
  return matchedAny
end

-- Recursively clear a downstream slot when resetting an earlier match.
local function ClearDownstreamSlot(league, roundIndex, matchIndex, slotKey)
  local roundMatches = league.rounds and league.rounds[roundIndex]
  local match = roundMatches and roundMatches[matchIndex]
  if not match then
    return
  end
  match[slotKey] = nil
  if match.winner then
    if match.resultType ~= "bye" then
      MarkHistoryReset(league, roundIndex, matchIndex)
    end
    match.winner = nil
    match.resultType = nil
    match.decidedAt = nil
    match.reports = nil
    local nextMatchIdx = math.ceil(matchIndex / 2)
    local nextSlot = (matchIndex % 2 == 1) and "p1" or "p2"
    ClearDownstreamSlot(league, roundIndex + 1, nextMatchIdx, nextSlot)
  end
end

-- Creator-only undo for a mistakenly captured duel result.
-- Clears the match back to pending; never picks a winner.
function ns.ResetLeagueMatch(leagueId, roundIndex, matchIndex)
  local league = ns.GetLeague(leagueId)
  if not league then
    return false, "League not found."
  end
  if not ns.IsLeagueCreator(league) then
    return false, "Only the league creator can reset a match."
  end
  if league.status ~= "active" and league.status ~= "finished" then
    return false, "League is not active."
  end
  local roundMatches = league.rounds and league.rounds[roundIndex]
  local match = roundMatches and roundMatches[matchIndex]
  if not match then
    return false, "Match not found."
  end
  if not match.winner then
    return false, "Match is already pending."
  end
  if match.resultType == "bye" then
    return false, "Bye slots cannot be reset."
  end

  MarkHistoryReset(league, roundIndex, matchIndex)
  match.winner = nil
  match.resultType = nil
  match.decidedAt = nil
  match.reports = nil

  local nextMatchIdx = math.ceil(matchIndex / 2)
  local nextSlot = (matchIndex % 2 == 1) and "p1" or "p2"
  ClearDownstreamSlot(league, roundIndex + 1, nextMatchIdx, nextSlot)

  if league.status == "finished" then
    league.status = "active"
    league.champion = nil
  end
  league.currentRound = ComputeCurrentRound(league)
  league.seq = (league.seq or 0) + 1
  league.updatedAt = Now()
  league.syncedAt = league.updatedAt

  if ns.LogEvent then
    ns.LogEvent("league", "Reset match R" .. tostring(roundIndex) .. "M" .. tostring(matchIndex) .. " in '" .. league.name .. "' to pending.")
  end
  if ns.Notify then
    ns.Notify("Match reset to pending in '" .. league.name .. "' (Round " .. tostring(roundIndex) .. ", Match " .. tostring(matchIndex) .. ").", "system")
  end
  ns.BroadcastLeagueSnapshot(league)
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

-- Serialization & Sync -----------------------------------------------------

local function EscapeToken(str)
  str = tostring(str or "")
  return (string.gsub(str, "[%%|;,=~\r\n]", function(ch)
    return string.format("%%%02X", string.byte(ch))
  end))
end

local function UnescapeToken(str)
  str = tostring(str or "")
  return (string.gsub(str, "%%(%x%x)", function(hex)
    return string.char(tonumber(hex, 16))
  end))
end

local function SplitChar(str, sep)
  local parts = {}
  local start = 1
  while true do
    local pos = string.find(str, sep, start, true)
    if not pos then
      parts[#parts + 1] = string.sub(str, start)
      break
    end
    parts[#parts + 1] = string.sub(str, start, pos - 1)
    start = pos + 1
  end
  return parts
end

function ns.SerializeLeague(league)
  local header = table.concat({
    EscapeToken(league.id),
    EscapeToken(league.name),
    EscapeToken(league.creator),
    tostring(league.createdAt or 0),
    tostring(league.updatedAt or 0),
    EscapeToken(league.status or "setup"),
    tostring(league.size or 0),
    tostring(league.totalRounds or 0),
    tostring(league.currentRound or 0),
    EscapeToken(league.champion or ""),
    tostring(league.seq or 1),
  }, ",")

  local pList = {}
  for i = 1, #(league.players or {}) do
    pList[i] = EscapeToken(league.players[i])
  end
  local playersStr = table.concat(pList, ",")

  local mList = {}
  if type(league.rounds) == "table" then
    for r = 1, #league.rounds do
      local rm = league.rounds[r]
      if type(rm) == "table" then
        for m = 1, #rm do
          local match = rm[m]
          if match then
            mList[#mList + 1] = table.concat({
              tostring(r),
              tostring(m),
              EscapeToken(match.p1 or ""),
              EscapeToken(match.p2 or ""),
              EscapeToken(match.winner or ""),
              EscapeToken(match.resultType or ""),
              tostring(match.decidedAt or 0),
            }, ",")
          end
        end
      end
    end
  end
  local matchesStr = table.concat(mList, ";")

  return header .. "~" .. playersStr .. "~" .. matchesStr
end

local VALID_STATUS = {
  setup = true,
  active = true,
  finished = true,
  cancelled = true,
}

local VALID_RESULT = {
  [""] = true,
  knockout = true,
  fled = true,
  bye = true,
}

function ns.DeserializeLeague(raw)
  if type(raw) ~= "string" or raw == "" or string.len(raw) > 6000 then
    return nil, "invalid payload"
  end
  local sections = SplitChar(raw, "~")
  if #sections ~= 3 then
    return nil, "bad section count"
  end
  local h = SplitChar(sections[1], ",")
  if #h < 11 then
    return nil, "bad header"
  end
  local id = UnescapeToken(h[1])
  local name = CleanLeagueName(UnescapeToken(h[2]))
  local creator = ValidPlayerName(UnescapeToken(h[3]))
  local createdAt = tonumber(h[4])
  local updatedAt = tonumber(h[5])
  local status = UnescapeToken(h[6])
  local size = tonumber(h[7])
  local totalRounds = tonumber(h[8])
  local currentRound = tonumber(h[9])
  local champion = UnescapeToken(h[10])
  local seq = tonumber(h[11])

  if not id or id == "" or string.len(id) > 32 then
    return nil, "bad id"
  end
  if not name or not creator or not VALID_STATUS[status] then
    return nil, "bad metadata"
  end
  if not createdAt or not updatedAt or not seq or seq < 1 then
    return nil, "bad numbers"
  end
  if not size or size < 0 or size > ns.LEAGUE_MAX_PLAYERS then
    return nil, "bad size"
  end
  if not totalRounds or totalRounds < 0 or totalRounds > 5 then
    return nil, "bad rounds"
  end

  local players = {}
  if sections[2] ~= "" then
    local pParts = SplitChar(sections[2], ",")
    if #pParts > ns.LEAGUE_MAX_PLAYERS then
      return nil, "too many players"
    end
    for i = 1, #pParts do
      local p = ValidPlayerName(UnescapeToken(pParts[i]))
      if not p then
        return nil, "bad player name"
      end
      players[i] = p
    end
  end

  local rounds = {}
  if sections[3] ~= "" then
    local mParts = SplitChar(sections[3], ";")
    if #mParts > 64 then
      return nil, "too many matches"
    end
    for i = 1, #mParts do
      local f = SplitChar(mParts[i], ",")
      if #f < 7 then
        return nil, "bad match row"
      end
      local r = tonumber(f[1])
      local m = tonumber(f[2])
      if not r or not m or r < 1 or r > 5 or m < 1 or m > 16 then
        return nil, "bad match index"
      end
      local p1 = UnescapeToken(f[3])
      local p2 = UnescapeToken(f[4])
      local win = UnescapeToken(f[5])
      local rtype = UnescapeToken(f[6])
      local dec = tonumber(f[7]) or 0
      if not VALID_RESULT[rtype] then
        return nil, "bad result type"
      end
      if not rounds[r] then
        rounds[r] = {}
      end
      rounds[r][m] = {
        round = r,
        match = m,
        p1 = p1 ~= "" and p1 or nil,
        p2 = p2 ~= "" and p2 or nil,
        winner = win ~= "" and win or nil,
        resultType = rtype ~= "" and rtype or nil,
        decidedAt = dec > 0 and dec or nil,
      }
    end
  end

  return {
    id = id,
    name = name,
    creator = creator,
    createdAt = createdAt,
    updatedAt = updatedAt,
    syncedAt = Now(),
    status = status,
    size = size,
    totalRounds = totalRounds,
    currentRound = currentRound or 0,
    champion = champion ~= "" and champion or nil,
    players = players,
    rounds = rounds,
    seq = seq,
  }
end

function ns.EncodeLeagueSnapshotChunks(league)
  if type(league) ~= "table" or not league.id then
    return {}
  end
  local raw = ns.SerializeLeague(league)
  local maxLen = ns.SHARE_MAX_LEN or 200
  local prefixSample = table.concat({
    "DB5",
    tostring(ns.SHARE_VERSION or 1),
    "LS",
    tostring(league.id),
    tostring(league.seq or 1),
    "99",
    "99",
    tostring(league.creator or ""),
    "",
  }, "|")
  local budget = maxLen - string.len(prefixSample)
  if budget < 20 then
    budget = 20
  end
  local total = math.ceil(string.len(raw) / budget)
  if total < 1 then
    total = 1
  end
  if total > ns.LEAGUE_MAX_CHUNKS then
    return {}
  end
  local chunks = {}
  for part = 1, total do
    local sIdx = (part - 1) * budget + 1
    local eIdx = part * budget
    local slice = string.sub(raw, sIdx, eIdx)
    chunks[part] = table.concat({
      "DB5",
      tostring(ns.SHARE_VERSION or 1),
      "LS",
      tostring(league.id),
      tostring(league.seq or 1),
      tostring(part),
      tostring(total),
      tostring(league.creator or ""),
      slice,
    }, "|")
  end
  return chunks
end

function ns.BroadcastLeagueSnapshot(league)
  if not league or not ns.IsLeagueCreator(league) then
    return false
  end
  if not ns.QueueShare then
    return false
  end
  local chunks = ns.EncodeLeagueSnapshotChunks(league)
  if #chunks == 0 then
    return false
  end
  for i = 1, #chunks do
    ns.QueueShare(chunks[i])
  end
  if ns.BroadcastLeagueHistory then
    ns.BroadcastLeagueHistory(league)
  end
  return true
end

local function PruneChunkBuffers(now)
  local cutoff = now - (ns.LEAGUE_CHUNK_TIMEOUT or 120)
  for key, buf in pairs(chunkBuffers) do
    if (buf.startedAt or 0) < cutoff then
      chunkBuffers[key] = nil
    end
  end
end

local function NotifyMemberChanges(oldLeague, newLeague)
  if not ns.Notify then
    return
  end
  local me = PlayerName()
  if not oldLeague then
    if newLeague.status == "active" then
      ns.Notify("League '" .. newLeague.name .. "' started (" .. tostring(#(newLeague.players or {})) .. " players).", "system")
    end
    return
  end
  if oldLeague.status == "setup" and newLeague.status == "active" then
    ns.Notify("League '" .. newLeague.name .. "' started!", "system")
  end
  if oldLeague.status ~= "finished" and newLeague.status == "finished" and newLeague.champion then
    ns.Notify("League '" .. newLeague.name .. "' champion crowned: " .. newLeague.champion .. "!", "duel")
  end
  if me and type(newLeague.rounds) == "table" then
    for r = 1, #newLeague.rounds do
      local rm = newLeague.rounds[r]
      local oldRm = oldLeague.rounds and oldLeague.rounds[r]
      if type(rm) == "table" then
        for m = 1, #rm do
          local nm = rm[m]
          local om = oldRm and oldRm[m]
          if nm and nm.winner and (not om or not om.winner) and nm.resultType ~= "bye" then
            if NamesMatch(nm.winner, me) and r < (newLeague.totalRounds or 1) then
              ns.Notify("You advanced to Round " .. tostring(r + 1) .. " in '" .. newLeague.name .. "'!", "duel")
            elseif (NamesMatch(nm.p1, me) or NamesMatch(nm.p2, me)) and not NamesMatch(nm.winner, me) then
              ns.Notify("You were eliminated from '" .. newLeague.name .. "' by " .. nm.winner .. ".", "duel")
            end
          end
        end
      end
    end
  end
end

function ns.HandleLeagueSnapshotChunk(msg, sender)
  if type(msg) ~= "table" then
    return false
  end
  local senderName = ValidPlayerName(sender)
  local creatorName = ValidPlayerName(msg.creator)
  if not senderName or not creatorName or not NamesMatch(senderName, creatorName) then
    return false
  end
  local id = msg.leagueId
  local seq = tonumber(msg.seq)
  local part = tonumber(msg.part)
  local total = tonumber(msg.total)
  local chunk = msg.chunk
  if type(id) ~= "string" or id == "" or string.len(id) > 32 then
    return false
  end
  if not seq or seq < 1 or not part or not total or part < 1 or part > total or total > ns.LEAGUE_MAX_CHUNKS then
    return false
  end
  if type(chunk) ~= "string" then
    return false
  end

  local store = EnsureLeaguesDB()
  local existing = store.byId[id]
  if existing then
    if not NamesMatch(existing.creator, senderName) then
      return false
    end
    if seq <= (existing.seq or 0) then
      return false
    end
  end

  local now = Now()
  PruneChunkBuffers(now)
  local key = string.lower(senderName) .. ":" .. id .. ":" .. tostring(seq)
  local buf = chunkBuffers[key]
  if not buf then
    buf = { total = total, parts = {}, count = 0, startedAt = now }
    chunkBuffers[key] = buf
  end
  if buf.total ~= total then
    chunkBuffers[key] = nil
    return false
  end
  if not buf.parts[part] then
    buf.parts[part] = chunk
    buf.count = buf.count + 1
  end

  if buf.count < total then
    return true
  end

  -- Reassemble
  local pieces = {}
  for i = 1, total do
    if not buf.parts[i] then
      return false
    end
    pieces[i] = buf.parts[i]
  end
  chunkBuffers[key] = nil

  local raw = table.concat(pieces, "")
  local parsed = ns.DeserializeLeague(raw)
  if not parsed then
    return false
  end
  if parsed.id ~= id or not NamesMatch(parsed.creator, senderName) then
    return false
  end
  parsed.syncedAt = now
  if existing and type(existing.history) == "table" then
    parsed.history = existing.history
    parsed.historySeq = existing.historySeq
  end
  store.byId[id] = parsed
  if ns.AttachPendingHistory then
    ns.AttachPendingHistory(parsed)
  end
  ns.PruneLeagues()
  NotifyMemberChanges(existing, parsed)
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

function ns.EncodeLeagueMatchReport(leagueId, roundIndex, matchIndex, winner, loser, outcome, stamp, reporter)
  return table.concat({
    "DB5",
    tostring(ns.SHARE_VERSION or 1),
    "LR",
    tostring(leagueId or ""),
    tostring(roundIndex or 0),
    tostring(matchIndex or 0),
    tostring(winner or ""),
    tostring(loser or ""),
    tostring(outcome or ""),
    tostring(stamp or Now()),
    tostring(reporter or ""),
  }, "|")
end

function ns.BroadcastLeagueMatchReport(leagueId, roundIndex, matchIndex, winner, loser, outcome, stamp, reporter)
  if not ns.QueueShare then
    return false
  end
  local payload = ns.EncodeLeagueMatchReport(leagueId, roundIndex, matchIndex, winner, loser, outcome, stamp, reporter)
  return ns.QueueShare(payload)
end

function ns.HandleLeagueMatchReport(msg, sender)
  if type(msg) ~= "table" then
    return false
  end
  local senderName = ValidPlayerName(sender)
  if not senderName then
    return false
  end
  local reporter = ValidPlayerName(msg.reporter)
  if reporter and not NamesMatch(reporter, senderName) then
    return false
  end
  local league = ns.GetLeague(msg.leagueId)
  if not league or not ns.IsLeagueCreator(league) or league.status ~= "active" then
    return false
  end
  local r = tonumber(msg.round)
  local m = tonumber(msg.match)
  local winner = ValidPlayerName(msg.winner)
  local loser = ValidPlayerName(msg.loser)
  local outcome = msg.outcome
  local stamp = tonumber(msg.stamp)
  if not r or not m or not winner or not loser or winner == loser then
    return false
  end
  if outcome ~= "knockout" and outcome ~= "fled" then
    return false
  end
  local now = Now()
  if not stamp or stamp <= 0 or stamp > now + 600 or stamp < now - (14 * 86400) then
    return false
  end

  local roundMatches = league.rounds and league.rounds[r]
  local match = roundMatches and roundMatches[m]
  if not match or match.winner or not match.p1 or not match.p2 then
    return false
  end
  if not ((NamesMatch(match.p1, winner) and NamesMatch(match.p2, loser))
    or (NamesMatch(match.p1, loser) and NamesMatch(match.p2, winner))) then
    return false
  end

  if type(match.reports) ~= "table" then
    match.reports = {}
  end
  match.reports[string.lower(senderName)] = {
    winner = winner,
    outcome = outcome,
    stamp = stamp,
  }

  local requireWitness = ns.CountOnlyWitnessed and ns.CountOnlyWitnessed() or false
  if requireWitness then
    local agreeing = 0
    for _, rep in pairs(match.reports) do
      if NamesMatch(rep.winner, winner) and rep.outcome == outcome then
        agreeing = agreeing + 1
      end
    end
    if agreeing < 2 then
      return true
    end
  end

  return ApplyMatchResult(league, r, m, winner, outcome, stamp, "report", senderName)
end

-- CSV Export ---------------------------------------------------------------

local function EscapeCsv(val)
  local s = tostring(val or "")
  if string.find(s, '[,"\r\n]') then
    s = string.gsub(s, '"', '""')
    return '"' .. s .. '"'
  end
  return s
end

function ns.ExportLeagueCSV(leagueId)
  local league = ns.GetLeague(leagueId)
  if not league then
    return nil, "League not found."
  end
  local lines = {}
  -- Section 1: League summary header
  lines[#lines + 1] = "league,creator,created_at_server_time,status,champion"
  lines[#lines + 1] = table.concat({
    EscapeCsv(league.name),
    EscapeCsv(league.creator),
    EscapeCsv(league.createdAt or 0),
    EscapeCsv(league.status or "setup"),
    EscapeCsv(league.champion or ""),
  }, ",")
  lines[#lines + 1] = ""
  -- Section 2: Match rows
  lines[#lines + 1] = "league,round,match,player1,player2,winner,result_type,decided_at_server_time"
  if type(league.rounds) == "table" then
    for r = 1, #league.rounds do
      local rm = league.rounds[r]
      if type(rm) == "table" then
        for m = 1, #rm do
          local match = rm[m]
          if match then
            lines[#lines + 1] = table.concat({
              EscapeCsv(league.name),
              EscapeCsv(r),
              EscapeCsv(m),
              EscapeCsv(match.p1 or "BYE"),
              EscapeCsv(match.p2 or (r == 1 and "BYE" or "")),
              EscapeCsv(match.winner or ""),
              EscapeCsv(match.resultType or "pending"),
              EscapeCsv(match.decidedAt or ""),
            }, ",")
          end
        end
      end
    end
  end
  lines[#lines + 1] = ""
  lines[#lines + 1] = "league,round,match,player1,player2,winner,result_type,decided_at_server_time,how_ended,winner_class,loser_class,reported_by,status"
  local hist = type(league.history) == "table" and league.history or {}
  for i = 1, #hist do
    local e = hist[i]
    local reported = e.reporter or ""
    if e.source == "capture" then
      reported = "Own capture"
      if e.reporter and e.reporter ~= "" then
        reported = "Own capture (" .. e.reporter .. ")"
      end
    elseif reported ~= "" then
      reported = "Report by " .. reported
    else
      reported = "Member report"
    end
    lines[#lines + 1] = table.concat({
      EscapeCsv(league.name),
      EscapeCsv(e.round),
      EscapeCsv(e.match),
      EscapeCsv(e.p1 or ""),
      EscapeCsv(e.p2 or ""),
      EscapeCsv(e.winner or ""),
      EscapeCsv(e.outcome or ""),
      EscapeCsv(e.stamp or ""),
      EscapeCsv(e.outcome or ""),
      EscapeCsv(e.winnerClass or ""),
      EscapeCsv(e.loserClass or ""),
      EscapeCsv(reported),
      EscapeCsv(e.reset and "Reset" or "Decided"),
    }, ",")
  end
  return table.concat(lines, "\n")
end

function ns.OpenLeagueExportByName(name)
  local league = ns.FindLeagueByName(name)
  if not league then
    ns.Print("No league found matching '" .. tostring(name or "") .. "'. Open /duelbook leagues to view your leagues.")
    return false
  end
  local csv = ns.ExportLeagueCSV(league.id)
  if ns.ShowLeagueExportDialog then
    ns.ShowLeagueExportDialog(league.name, csv)
    return true
  end
  ns.Print("CSV export for " .. league.name .. " is ready (" .. tostring(string.len(csv or "")) .. " bytes).")
  return true
end

function ns.InitLeagues()
  EnsureLeaguesDB()
end

function ns.OnLeaguesLogin()
  EnsureLeaguesDB()
  ns.PruneLeagues()
end


-- 0.9.2 match history -------------------------------------------------------
-- Every decided match is kept, including matches the creator later reset.
-- History is synced to members in separate LH chunks so older clients,
-- which only understand the LS snapshot, keep receiving the bracket.

ns.LEAGUE_HISTORY_MAX = 120

local function ClassOf(name)
  if ns.GetClass and name then
    local c = ns.GetClass(name)
    if type(c) == "string" and c ~= "" and string.len(c) <= 16 then
      return c
    end
  end
  return nil
end

RecordHistory = function(league, roundIndex, matchIndex, match, winner, outcome, stamp, source, reporter)
  if type(league.history) ~= "table" then
    league.history = {}
  end
  local loser = NamesMatch(match.p1, winner) and match.p2 or match.p1
  local entry = {
    round = roundIndex,
    match = matchIndex,
    p1 = match.p1,
    p2 = match.p2,
    winner = winner,
    loser = loser,
    outcome = outcome,
    stamp = stamp or Now(),
    winnerClass = ClassOf(winner),
    loserClass = ClassOf(loser),
    source = source or "capture",
    reporter = reporter or league.creator,
    reset = false,
  }
  league.history[#league.history + 1] = entry
  while #league.history > ns.LEAGUE_HISTORY_MAX do
    table.remove(league.history, 1)
  end
end

MarkHistoryReset = function(league, roundIndex, matchIndex)
  if type(league.history) ~= "table" then
    return
  end
  for i = #league.history, 1, -1 do
    local e = league.history[i]
    if e.round == roundIndex and e.match == matchIndex and not e.reset then
      e.reset = true
      e.resetAt = Now()
      return
    end
  end
end

function ns.GetLeagueHistory(league, roundFilter)
  local out = {}
  if type(league) ~= "table" or type(league.history) ~= "table" then
    return out
  end
  for i = 1, #league.history do
    local e = league.history[i]
    if not roundFilter or roundFilter == 0 or e.round == roundFilter then
      out[#out + 1] = e
    end
  end
  return out
end

function ns.GetLeagueMatchHistory(league, roundIndex, matchIndex)
  local out = {}
  if type(league) ~= "table" or type(league.history) ~= "table" then
    return out
  end
  for i = 1, #league.history do
    local e = league.history[i]
    if e.round == roundIndex and e.match == matchIndex then
      out[#out + 1] = e
    end
  end
  return out
end

function ns.LeagueRoundName(roundIndex, totalRounds)
  roundIndex = tonumber(roundIndex) or 0
  totalRounds = tonumber(totalRounds) or 0
  local left = totalRounds - roundIndex
  if totalRounds > 0 and left == 0 then
    return "Final"
  end
  if left == 1 then
    return "Semifinals"
  end
  if left == 2 then
    return "Quarterfinals"
  end
  return "Round " .. tostring(roundIndex)
end

function ns.LeagueProgressText(league)
  if type(league) ~= "table" then
    return ""
  end
  if league.status == "setup" then
    return "Setting up  ·  " .. tostring(#(league.players or {})) .. " players"
  end
  if league.status == "cancelled" then
    return "Cancelled"
  end
  if league.status == "finished" then
    return "Champion: " .. tostring(league.champion or "unknown")
  end
  if league.status ~= "active" then
    return tostring(league.status or "")
  end
  local round = league.currentRound or ComputeCurrentRound(league)
  local total = league.totalRounds or #(league.rounds or {})
  local left = 0
  local rm = league.rounds and league.rounds[round]
  if type(rm) == "table" then
    for m = 1, #rm do
      if rm[m] and not rm[m].winner then
        left = left + 1
      end
    end
  end
  local word = left == 1 and " match left" or " matches left"
  return "Round " .. tostring(round) .. " of " .. tostring(total) .. ", " .. tostring(left) .. word
end

local HISTORY_OUTCOMES = { knockout = true, fled = true }

function ns.SerializeLeagueHistory(league)
  local rows = {}
  local hist = type(league.history) == "table" and league.history or {}
  for i = 1, #hist do
    local e = hist[i]
    rows[#rows + 1] = table.concat({
      tostring(e.round or 0),
      tostring(e.match or 0),
      EscapeToken(e.p1 or ""),
      EscapeToken(e.p2 or ""),
      EscapeToken(e.winner or ""),
      EscapeToken(e.outcome or ""),
      tostring(e.stamp or 0),
      EscapeToken(e.winnerClass or ""),
      EscapeToken(e.loserClass or ""),
      EscapeToken(e.source or ""),
      EscapeToken(e.reporter or ""),
      e.reset and "1" or "0",
      tostring(e.resetAt or 0),
    }, ",")
  end
  return table.concat(rows, ";")
end

function ns.DeserializeLeagueHistory(raw)
  local out = {}
  if type(raw) ~= "string" then
    return nil
  end
  if raw == "" then
    return out
  end
  if string.len(raw) > 12000 then
    return nil
  end
  local parts = SplitChar(raw, ";")
  if #parts > ns.LEAGUE_HISTORY_MAX then
    return nil
  end
  for i = 1, #parts do
    local f = SplitChar(parts[i], ",")
    if #f < 13 then
      return nil
    end
    local r = tonumber(f[1])
    local m = tonumber(f[2])
    local p1 = ValidPlayerName(UnescapeToken(f[3]))
    local p2 = ValidPlayerName(UnescapeToken(f[4]))
    local winner = ValidPlayerName(UnescapeToken(f[5]))
    local outcome = UnescapeToken(f[6])
    local stamp = tonumber(f[7])
    local wc = UnescapeToken(f[8])
    local lc = UnescapeToken(f[9])
    local source = UnescapeToken(f[10])
    local reporter = UnescapeToken(f[11])
    if not r or not m or r < 1 or r > 5 or m < 1 or m > 16 then
      return nil
    end
    if not p1 or not p2 or not winner or not HISTORY_OUTCOMES[outcome] then
      return nil
    end
    if not (NamesMatch(winner, p1) or NamesMatch(winner, p2)) then
      return nil
    end
    if source ~= "capture" and source ~= "report" then
      return nil
    end
    if string.len(wc) > 16 or string.len(lc) > 16 then
      return nil
    end
    out[#out + 1] = {
      round = r,
      match = m,
      p1 = p1,
      p2 = p2,
      winner = winner,
      loser = NamesMatch(winner, p1) and p2 or p1,
      outcome = outcome,
      stamp = stamp or 0,
      winnerClass = wc ~= "" and wc or nil,
      loserClass = lc ~= "" and lc or nil,
      source = source,
      reporter = reporter,
      reset = f[12] == "1",
      resetAt = (tonumber(f[13]) or 0) > 0 and tonumber(f[13]) or nil,
    }
  end
  return out
end

local historyBuffers = {}
local pendingHistory = {}

function ns.EncodeLeagueHistoryChunks(league)
  if type(league) ~= "table" or not league.id then
    return {}
  end
  local raw = ns.SerializeLeagueHistory(league)
  local maxLen = ns.SHARE_MAX_LEN or 200
  local prefixSample = table.concat({
    "DB5", tostring(ns.SHARE_VERSION or 1), "LH", tostring(league.id),
    tostring(league.seq or 1), "99", "99", tostring(league.creator or ""), "",
  }, "|")
  local budget = maxLen - string.len(prefixSample)
  if budget < 20 then
    budget = 20
  end
  local total = math.max(1, math.ceil(string.len(raw) / budget))
  if total > 60 then
    return {}
  end
  local chunks = {}
  for part = 1, total do
    chunks[part] = table.concat({
      "DB5", tostring(ns.SHARE_VERSION or 1), "LH", tostring(league.id),
      tostring(league.seq or 1), tostring(part), tostring(total),
      tostring(league.creator or ""), string.sub(raw, (part - 1) * budget + 1, part * budget),
    }, "|")
  end
  return chunks
end

function ns.BroadcastLeagueHistory(league)
  if not league or not ns.IsLeagueCreator(league) or not ns.QueueShare then
    return false
  end
  local chunks = ns.EncodeLeagueHistoryChunks(league)
  for i = 1, #chunks do
    ns.QueueShare(chunks[i])
  end
  return #chunks > 0
end

function ns.HandleLeagueHistoryChunk(msg, sender)
  if type(msg) ~= "table" then
    return false
  end
  local senderName = ValidPlayerName(sender)
  local creatorName = ValidPlayerName(msg.creator)
  if not senderName or not creatorName or not NamesMatch(senderName, creatorName) then
    return false
  end
  local id = msg.leagueId
  local seq = tonumber(msg.seq)
  local part = tonumber(msg.part)
  local total = tonumber(msg.total)
  if type(id) ~= "string" or id == "" or string.len(id) > 32 then
    return false
  end
  if not seq or seq < 1 or not part or not total or part < 1 or part > total or total > 60 then
    return false
  end
  if type(msg.chunk) ~= "string" then
    return false
  end
  local store = EnsureLeaguesDB()
  local existing = store.byId[id]
  if existing and ns.IsLeagueCreator(existing) then
    return false
  end
  if existing and not NamesMatch(existing.creator, senderName) then
    return false
  end
  local key = string.lower(senderName) .. ":" .. id .. ":" .. tostring(seq)
  local buf = historyBuffers[key]
  if not buf then
    buf = { total = total, parts = {}, count = 0 }
    historyBuffers[key] = buf
  end
  if buf.total ~= total then
    historyBuffers[key] = nil
    return false
  end
  if not buf.parts[part] then
    buf.parts[part] = msg.chunk
    buf.count = buf.count + 1
  end
  if buf.count < total then
    return true
  end
  local pieces = {}
  for i = 1, total do
    if not buf.parts[i] then
      return false
    end
    pieces[i] = buf.parts[i]
  end
  historyBuffers[key] = nil
  local parsed = ns.DeserializeLeagueHistory(table.concat(pieces, ""))
  if not parsed then
    return false
  end
  if existing and (existing.seq or 0) == seq then
    existing.history = parsed
    existing.historySeq = seq
  elseif existing and (existing.seq or 0) > seq then
    return false
  else
    pendingHistory[id] = { seq = seq, history = parsed, creator = senderName }
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

function ns.AttachPendingHistory(league)
  if type(league) ~= "table" then
    return
  end
  local pending = pendingHistory[league.id]
  if pending and pending.seq == league.seq and NamesMatch(pending.creator, league.creator) then
    league.history = pending.history
    league.historySeq = pending.seq
    pendingHistory[league.id] = nil
  end
end

ns._leaguesAddonName = addonName
