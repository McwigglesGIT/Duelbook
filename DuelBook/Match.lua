-- DuelBook Match.lua
-- Automatic rated matchmaking.
--
-- Every client builds the same pairs from a frozen sign-up snapshot:
--   sort by rated rating, tie-break by name, pair closest neighbours.
-- Rounds use a shared clock. GetServerTime is preferred through ns.Now().
--
-- This file does not move gold or open a trade window.

local addonName, ns = ...

-- Round length, snapshot lead, rating-gap growth, and timeouts.
ns.MATCH_ROUND_SECONDS = 300
ns.MATCH_SNAPSHOT_LEAD = 15
ns.MATCH_GAP_START = 100
ns.MATCH_GAP_STEP = 50
ns.MATCH_GAP_MAX = 400
ns.MATCH_NO_RESULT_SECONDS = 15 * 60
ns.MATCH_ACK_GRACE_SECONDS = 20

local matchReady = false
local lastSnapshotRound = nil
local lastRunRound = nil

local function PlayerName()
  return ns.FullUnitName and ns.FullUnitName("player") or nil
end

local function Norm(name)
  if ns.NormalizeName then
    return ns.NormalizeName(name)
  end
  return name
end

local function EnsureDB()
  if not ns.db then
    ns.InitDB()
  end
  if type(ns.db.ratedMatches) ~= "table" then
    ns.db.ratedMatches = {}
  end
  if type(ns.db.ratedMatchAcks) ~= "table" then
    ns.db.ratedMatchAcks = {}
  end
  if type(ns.db.ratedMatchSnapshot) ~= "table" then
    ns.db.ratedMatchSnapshot = {}
  end
end

local function PairKey(a, b)
  a = Norm(a) or ""
  b = Norm(b) or ""
  if a < b then
    return a .. "~" .. b
  end
  return b .. "~" .. a
end

local function SortedPair(a, b)
  a = Norm(a)
  b = Norm(b)
  if not a or not b then
    return a, b
  end
  if a < b then
    return a, b
  end
  return b, a
end

function ns.CurrentMatchRound(now)
  now = now or ns.Now()
  return math.floor(now / ns.MATCH_ROUND_SECONDS)
end

function ns.MatchRoundStart(roundId)
  return (tonumber(roundId) or 0) * ns.MATCH_ROUND_SECONDS
end

function ns.NextMatchRoundStart(now)
  now = now or ns.Now()
  return (ns.CurrentMatchRound(now) + 1) * ns.MATCH_ROUND_SECONDS
end

function ns.SecondsToNextMatchRound(now)
  now = now or ns.Now()
  local left = ns.NextMatchRoundStart(now) - now
  if left < 0 then
    left = 0
  end
  return left
end

-- Rounds waited come from the shared sign-up stamp, not a local counter.
-- A player who signs up during round R first becomes eligible at round R+1.
function ns.MatchRoundsWaited(signedAt, roundId)
  signedAt = tonumber(signedAt) or 0
  roundId = tonumber(roundId) or ns.CurrentMatchRound()
  local signedRound = math.floor(signedAt / ns.MATCH_ROUND_SECONDS)
  local waited = roundId - signedRound - 1
  if waited < 0 then
    waited = 0
  end
  return waited
end

function ns.MatchAllowedGap(signedAt, roundId)
  local waited = ns.MatchRoundsWaited(signedAt, roundId)
  local gap = ns.MATCH_GAP_START + (waited * ns.MATCH_GAP_STEP)
  if gap > ns.MATCH_GAP_MAX then
    gap = ns.MATCH_GAP_MAX
  end
  return gap
end

-- Count confirmed rated results for this pair since the last daily reset.
-- This uses shared confirmed rows, not a local-only counter.
function ns.CountConfirmedPairToday(a, b, now)
  EnsureDB()
  now = now or ns.Now()
  local lastReset = ns.LastRatedReset and ns.LastRatedReset(now) or 0
  local key = PairKey(a, b)
  local count = 0
  local duels = ns.db.ratedDuels or {}
  for i = 1, #duels do
    local duel = duels[i]
    if duel and duel.status == "confirmed" and duel.winner and duel.loser then
      if PairKey(duel.winner, duel.loser) == key and (duel.serverTime or 0) >= lastReset then
        count = count + 1
      end
    end
  end
  return count
end

function ns.PairAtDailyCap(a, b, now)
  local cap = ns.RATED_PAIR_CAP or 3
  return ns.CountConfirmedPairToday(a, b, now) >= cap
end

local function CopyPlayer(row)
  return {
    name = row.name,
    ratedRating = row.ratedRating or (ns.RATED_START or 1500),
    signedAt = row.signedAt or 0,
    level = row.level or 60,
    classFile = row.classFile,
  }
end

local function SortPlayers(list)
  table.sort(list, function(a, b)
    local ra = a.ratedRating or (ns.RATED_START or 1500)
    local rb = b.ratedRating or (ns.RATED_START or 1500)
    if ra ~= rb then
      return ra > rb
    end
    return tostring(a.name) < tostring(b.name)
  end)
  return list
end

-- Deterministic pairing. Input order does not matter.
-- Closest neighbours are adjacent rows after the rating/name sort.
-- A pair is skipped when the rating gap is too wide or the daily cap is reached.
function ns.ComputeRatedPairs(players, roundId, now)
  roundId = roundId or ns.CurrentMatchRound(now)
  now = now or ns.Now()
  local list = {}
  for i = 1, #(players or {}) do
    local row = players[i]
    if row and row.name then
      list[#list + 1] = CopyPlayer(row)
    end
  end
  SortPlayers(list)

  local used = {}
  local pairsOut = {}
  local i = 1
  while i <= #list do
    local a = list[i]
    if used[a.name] then
      i = i + 1
    else
      local paired = false
      local j = i + 1
      while j <= #list do
        local b = list[j]
        if not used[b.name] then
          local gap = math.abs((a.ratedRating or (ns.RATED_START or 1500)) - (b.ratedRating or (ns.RATED_START or 1500)))
          local allowedA = ns.MatchAllowedGap(a.signedAt, roundId)
          local allowedB = ns.MatchAllowedGap(b.signedAt, roundId)
          -- Both players must accept the gap, so the tighter allowance wins.
          local allowed = allowedA
          if allowedB < allowed then
            allowed = allowedB
          end
          if gap <= allowed and not ns.PairAtDailyCap(a.name, b.name, now) then
            local left, right = SortedPair(a.name, b.name)
            pairsOut[#pairsOut + 1] = {
              a = left,
              b = right,
              ratingA = (left == a.name) and a.ratedRating or b.ratedRating,
              ratingB = (right == b.name) and b.ratedRating or a.ratedRating,
              roundId = roundId,
            }
            used[a.name] = true
            used[b.name] = true
            paired = true
            break
          end
        end
        j = j + 1
      end
      if not paired then
        used[a.name] = true
      end
      i = i + 1
    end
  end

  local leftover = {}
  for n = 1, #list do
    local row = list[n]
    local taken = false
    for p = 1, #pairsOut do
      if pairsOut[p].a == row.name or pairsOut[p].b == row.name then
        taken = true
        break
      end
    end
    if not taken then
      leftover[#leftover + 1] = row
    end
  end
  return pairsOut, leftover
end

function ns.TakeMatchSnapshot(roundId, now)
  EnsureDB()
  now = now or ns.Now()
  roundId = roundId or (ns.CurrentMatchRound(now) + 1)
  local players = {}
  local live = ns.GetRatedSignupList and ns.GetRatedSignupList() or {}
  for i = 1, #live do
    local row = live[i]
    if row and row.level == (ns.REQUIRED_LEVEL or 60) and not ns.GetActiveMatchFor(row.name) then
      players[#players + 1] = CopyPlayer(row)
    end
  end
  ns.db.ratedMatchSnapshot = {
    roundId = roundId,
    takenAt = now,
    players = players,
  }
  lastSnapshotRound = roundId
  ns.LogEvent("match", "snapshot for round " .. tostring(roundId) .. " with " .. #players .. " player(s)")
  return ns.db.ratedMatchSnapshot
end

function ns.GetMatchSnapshot(roundId)
  EnsureDB()
  local snap = ns.db.ratedMatchSnapshot
  if type(snap) == "table" and snap.roundId == roundId and type(snap.players) == "table" then
    return snap
  end
  return nil
end

function ns.GetActiveMatchFor(name)
  EnsureDB()
  name = Norm(name)
  if not name then
    return nil
  end
  for i = 1, #ns.db.ratedMatches do
    local match = ns.db.ratedMatches[i]
    if match and (match.status == "pending" or match.status == "found" or match.status == "reporting") then
      if match.a == name or match.b == name then
        return match
      end
    end
  end
  return nil
end

function ns.GetMyMatch()
  return ns.GetActiveMatchFor(PlayerName())
end

local function MatchId(roundId, a, b)
  local left, right = SortedPair(a, b)
  return tostring(roundId) .. "~" .. tostring(left) .. "~" .. tostring(right)
end

function ns.EncodeMatchAck(roundId, a, b, stamp, version)
  local left, right = SortedPair(a, b)
  return table.concat({
    "DB5",
    tostring(ns.SHARE_VERSION or 1),
    "M",
    tostring(roundId or 0),
    tostring(left or ""),
    tostring(right or ""),
    tostring(stamp or 0),
    tostring(version or ns.SHARE_VERSION or 1),
  }, "|")
end

function ns.EncodeMatchCancel(roundId, a, b, stamp, version)
  local left, right = SortedPair(a, b)
  return table.concat({
    "DB5",
    tostring(ns.SHARE_VERSION or 1),
    "X",
    tostring(roundId or 0),
    tostring(left or ""),
    tostring(right or ""),
    tostring(stamp or 0),
    tostring(version or ns.SHARE_VERSION or 1),
  }, "|")
end

local function RememberAck(roundId, a, b, fromName)
  EnsureDB()
  local id = MatchId(roundId, a, b)
  local row = ns.db.ratedMatchAcks[id]
  if type(row) ~= "table" then
    row = { roundId = roundId, a = SortedPair(a, b), b = select(2, SortedPair(a, b)), from = {} }
    ns.db.ratedMatchAcks[id] = row
  end
  if fromName then
    row.from[fromName] = true
  end
  return row
end

local function BothAcked(match)
  if not match then
    return false
  end
  local row = ns.db.ratedMatchAcks[match.id]
  if type(row) ~= "table" or type(row.from) ~= "table" then
    return false
  end
  return row.from[match.a] and row.from[match.b]
end

local function ActivateMatch(match, reason)
  if not match or match.status == "found" or match.status == "reporting" then
    return
  end
  match.status = "found"
  match.foundAt = ns.Now()
  ns.LogEvent("match", "opponent found (" .. tostring(reason) .. "): " .. match.a .. " vs " .. match.b)
  local me = PlayerName()
  if me and (me == match.a or me == match.b) then
    local opponent = match.a
    if opponent == me then
      opponent = match.b
    end
    local rating = ns.GetRatedRating and ns.GetRatedRating(opponent) or (ns.RATED_START or 1500)
    local signup = ns.GetRatedSignup and ns.GetRatedSignup(opponent)
    if signup and signup.ratedRating then
      rating = signup.ratedRating
    end
    ns.Notify("Opponent found: " .. opponent .. " (rated " .. tostring(rating) .. "). Find them and duel.", "info")
    if ns.NotifyMatchFound then
      ns.NotifyMatchFound()
    end
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
end

local function CreateMatch(pair, now)
  EnsureDB()
  local id = MatchId(pair.roundId, pair.a, pair.b)
  for i = 1, #ns.db.ratedMatches do
    if ns.db.ratedMatches[i] and ns.db.ratedMatches[i].id == id then
      return ns.db.ratedMatches[i]
    end
  end
  local match = {
    id = id,
    roundId = pair.roundId,
    a = pair.a,
    b = pair.b,
    ratingA = pair.ratingA,
    ratingB = pair.ratingB,
    createdAt = now,
    status = "pending",
    test = ns.TEST_SEASON and true or false,
    season = ns.TEST_SEASON and (ns.TEST_SEASON_TAG or "alpha") or "release",
  }
  ns.db.ratedMatches[#ns.db.ratedMatches + 1] = match
  return match
end

function ns.RunMatchRound(roundId, now)
  EnsureDB()
  now = now or ns.Now()
  roundId = roundId or ns.CurrentMatchRound(now)
  if lastRunRound == roundId then
    return ns.db.ratedMatches
  end

  local snap = ns.GetMatchSnapshot(roundId)
  if not snap then
    -- Late login or missed snapshot: freeze the list now and document the risk.
    snap = ns.TakeMatchSnapshot(roundId, now)
    ns.LogEvent("match", "round " .. tostring(roundId) .. " used a late snapshot")
  end

  local pairsOut = ns.ComputeRatedPairs(snap.players, roundId, now)
  local me = PlayerName()
  for i = 1, #pairsOut do
    local match = CreateMatch(pairsOut[i], now)
    if me and (me == match.a or me == match.b) then
      RememberAck(match.roundId, match.a, match.b, me)
      if ns.QueueShare then
        ns.QueueShare(ns.EncodeMatchAck(match.roundId, match.a, match.b, now, ns.SHARE_VERSION or 1))
      end
      ns.LogEvent("match", "paired with " .. ((me == match.a) and match.b or match.a) .. " in round " .. tostring(roundId))
    end
  end

  lastRunRound = roundId
  ns.db.lastMatchRound = roundId
  ns.LogEvent("match", "round " .. tostring(roundId) .. " produced " .. #pairsOut .. " pair(s)")
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return pairsOut
end

function ns.HandleMatchAck(msg, sender)
  if type(msg) ~= "table" then
    return false
  end
  local a = Norm(msg.nameA)
  local b = Norm(msg.nameB)
  local fromName = Norm(sender)
  local roundId = tonumber(msg.roundId)
  if not a or not b or a == b or not roundId then
    ns.LogEvent("match", "ignored malformed match ack")
    return false
  end
  if fromName and fromName ~= a and fromName ~= b then
    ns.LogEvent("match", "ignored match ack from a third party")
    return false
  end
  RememberAck(roundId, a, b, fromName or a)
  local match = nil
  local id = MatchId(roundId, a, b)
  for i = 1, #ns.db.ratedMatches do
    if ns.db.ratedMatches[i] and ns.db.ratedMatches[i].id == id then
      match = ns.db.ratedMatches[i]
      break
    end
  end
  if match and BothAcked(match) then
    ActivateMatch(match, "both acks")
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

function ns.HandleMatchCancel(msg, sender)
  if type(msg) ~= "table" then
    return false
  end
  local a = Norm(msg.nameA)
  local b = Norm(msg.nameB)
  local fromName = Norm(sender)
  if not a or not b then
    return false
  end
  if fromName and fromName ~= a and fromName ~= b then
    return false
  end
  local match = ns.GetActiveMatchFor(a)
  if match and ((match.a == a and match.b == b) or (match.a == b and match.b == a)) then
    ns.FinishMatchNoResult(match, "cancelled")
  end
  return true
end

function ns.FinishMatchNoResult(match, reason)
  if not match then
    return false
  end
  if match.status == "confirmed" or match.status == "noresult" then
    return false
  end
  match.status = "noresult"
  match.endedAt = ns.Now()
  match.reason = reason or "no result"
  ns.LogEvent("match", "no result: " .. tostring(match.a) .. " vs " .. tostring(match.b) .. " (" .. tostring(match.reason) .. ")")
  local me = PlayerName()
  if me and (me == match.a or me == match.b) then
    ns.Notify("Rated match had no result. Both players are back on the list.", "warn")
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

function ns.CancelMyMatch()
  local match = ns.GetMyMatch()
  if not match then
    ns.Tell("There is no active rated match to cancel.", "warn")
    return false
  end
  local now = ns.Now()
  if ns.QueueShare then
    ns.QueueShare(ns.EncodeMatchCancel(match.roundId, match.a, match.b, now, ns.SHARE_VERSION or 1))
  end
  return ns.FinishMatchNoResult(match, "no duel happened")
end

function ns.NoteRatedMatchProgress(duel)
  if not duel or not duel.winner or not duel.loser then
    return
  end
  local match = ns.GetActiveMatchFor(duel.winner)
  if not match then
    return
  end
  if not ((match.a == duel.winner and match.b == duel.loser) or (match.a == duel.loser and match.b == duel.winner)) then
    return
  end
  if duel.status == "confirmed" or duel.status == "capped" then
    match.status = "confirmed"
    match.endedAt = ns.Now()
    ns.LogEvent("match", "match confirmed: " .. match.a .. " vs " .. match.b)
  elseif duel.status == "disputed" then
    match.status = "reporting"
    match.reportStatus = "disputed"
  else
    match.status = "reporting"
    match.reportStatus = duel.status or "unconfirmed"
  end
end

function ns.ResendRatedReport()
  local record = ns.lastLocalRatedRecord
  if not record then
    ns.Tell("No local rated report is ready to send. Duel in game first.", "warn")
    return false
  end
  if ns.QueueShare and ns.EncodeRatedReport then
    local me = PlayerName()
    ns.QueueShare(ns.EncodeRatedReport(record, me))
    ns.LogEvent("match", "re-sent local rated report")
    ns.Tell("Local rated report sent again.", "info")
    return true
  end
  return false
end

function ns.PrintMyMatch()
  local match = ns.GetMyMatch()
  if not match then
    ns.Print("No active rated match. " .. ns.GetRatedStatusStrip())
    return
  end
  local me = PlayerName()
  local opponent = match.a
  if opponent == me then
    opponent = match.b
  end
  ns.Print("My match: " .. tostring(opponent) .. "  status " .. tostring(match.status) .. "  round " .. tostring(match.roundId))
  ns.Print("Find them and duel.")
end

function ns.GetRatedUiState()
  local me = PlayerName()
  if not me or not ns.IsOnRatedList or not ns.IsOnRatedList(me) then
    return "signup", "Sign up"
  end
  local match = ns.GetMyMatch()
  if match then
    if match.status == "reporting" or ns.lastLocalRatedRecord then
      return "report", "Report result"
    end
    if match.status == "found" then
      return "found", "Opponent found"
    end
    return "waiting", "Waiting for a match"
  end
  return "waiting", "Waiting for a match"
end

function ns.GetRatedStatusStrip()
  local me = PlayerName()
  local signed = me and ns.IsOnRatedList and ns.IsOnRatedList(me)
  local list = ns.GetRatedSignupList and ns.GetRatedSignupList() or {}
  local waiting = 0
  for i = 1, #list do
    if not ns.GetActiveMatchFor(list[i].name) then
      waiting = waiting + 1
    end
  end
  local left = ns.SecondsToNextMatchRound()
  local mins = math.floor(left / 60)
  local secs = left % 60
  local signedText = signed and "Signed up" or "Not signed up"
  return signedText .. "  |  " .. tostring(waiting) .. " waiting  |  next round in " .. string.format("%d:%02d", mins, secs)
end

function ns.TickMatch()
  if not (ns.RatedOpenQueue and ns.RatedOpenQueue()) then
    return
  end
  EnsureDB()
  local now = ns.Now()
  local roundId = ns.CurrentMatchRound(now)
  local nextStart = ns.NextMatchRoundStart(now)
  local lead = ns.MATCH_SNAPSHOT_LEAD or 15

  if (nextStart - now) <= lead then
    local upcoming = roundId + 1
    if lastSnapshotRound ~= upcoming then
      ns.TakeMatchSnapshot(upcoming, now)
    end
  end

  if lastRunRound ~= roundId and now >= ns.MatchRoundStart(roundId) then
    -- Run the round that just started, using the snapshot taken before it.
    if now < (ns.MatchRoundStart(roundId) + ns.MATCH_ROUND_SECONDS) then
      ns.RunMatchRound(roundId, now)
    end
  end

  for i = 1, #ns.db.ratedMatches do
    local match = ns.db.ratedMatches[i]
    if match and match.status == "pending" then
      if BothAcked(match) then
        ActivateMatch(match, "both acks")
      elseif (now - (match.createdAt or now)) >= ns.MATCH_ACK_GRACE_SECONDS then
        -- A missed ack should not stall the duel. Show the prompt after a short grace.
        ActivateMatch(match, "ack grace")
      end
    end
    if match and (match.status == "pending" or match.status == "found" or match.status == "reporting") then
      if (now - (match.createdAt or now)) >= ns.MATCH_NO_RESULT_SECONDS then
        ns.FinishMatchNoResult(match, "timeout")
      end
    end
  end
end

function ns.OnMatchLogin()
  if not (ns.RatedOpenQueue and ns.RatedOpenQueue()) then
    return
  end
  EnsureDB()
  if ns.db.lastMatchRound then
    lastRunRound = ns.db.lastMatchRound
  end
  ns.TickMatch()
end

function ns.ClearMatchSeasonData()
  EnsureDB()
  local kept = {}
  for i = 1, #ns.db.ratedMatches do
    local match = ns.db.ratedMatches[i]
    local seasonTest = match and (match.test or match.season == "alpha")
    if not seasonTest then
      kept[#kept + 1] = match
    end
  end
  ns.db.ratedMatches = kept
  ns.db.ratedMatchAcks = {}
  ns.db.ratedMatchSnapshot = {}
  ns.db.lastMatchRound = nil
  lastSnapshotRound = nil
  lastRunRound = nil
  ns.lastLocalRatedRecord = nil
end

function ns.InitMatch()
  if matchReady then
    return
  end
  matchReady = true
  EnsureDB()
end

ns._matchAddonName = addonName
