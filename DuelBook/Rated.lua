-- DuelBook Rated.lua
-- Rated tab: daily sign-up, manual challenges, rated results, and rated Elo.
--
-- Public Elo is never written here. Rated Elo is never written by public duels.
-- Automatic matchmaking is not built. Pairing helpers stay separate for a later step.
--
-- This file does not move gold or open a trade window.

local addonName, ns = ...

ns.RATED_START = 1500
ns.RATED_STALE_SECONDS = 30 * 60
ns.RATED_REANNOUNCE_SECONDS = 10 * 60
ns.RATED_CHALLENGE_SECONDS = 2 * 60
ns.RATED_REPORT_SECONDS = 10 * 60
ns.RATED_PAIR_CAP = 3
ns.RATED_CHALLENGE_LIMIT = 3
ns.RATED_CHALLENGE_WINDOW = 10
ns.RATED_RESET_HOUR = 18
ns.RATED_RESET_MINUTE = 0

local ratedReady = false
local selectedName = nil
local lastReannounceAt = 0
local challengeRecv = {}
local lastPairResetAt = 0

local function PlayerName()
  return ns.FullUnitName and ns.FullUnitName("player") or nil
end

local function Norm(name)
  if ns.NormalizeName then
    return ns.NormalizeName(name)
  end
  return name
end

local function ClockNow()
  if type(GetTime) == "function" then
    local t = ns.SafeCall(GetTime)
    if type(t) == "number" then
      return t
    end
  end
  return ns.Now()
end

local function EnsureDB()
  if not ns.db then
    ns.InitDB()
  end
  if type(ns.db.ratedSignups) ~= "table" then
    ns.db.ratedSignups = {}
  end
  if type(ns.db.ratedDuels) ~= "table" then
    ns.db.ratedDuels = {}
  end
  if type(ns.db.ratedChallenges) ~= "table" then
    ns.db.ratedChallenges = {}
  end
  if type(ns.db.ratedPairCounts) ~= "table" then
    ns.db.ratedPairCounts = {}
  end
  if type(ns.db.ratedElo) ~= "table" then
    ns.db.ratedElo = { alpha = {}, release = {} }
  end
end

function ns.GetActiveRatedTable()
  EnsureDB()
  local season = ns.TEST_SEASON and "alpha" or "release"
  if type(ns.db.ratedElo[season]) ~= "table" then
    ns.db.ratedElo[season] = {}
  end
  return ns.db.ratedElo[season]
end

function ns.EnsureRatedPlayer(name, ratingsTable)
  ratingsTable = ratingsTable or ns.GetActiveRatedTable()
  name = Norm(name)
  if not name then
    return nil
  end
  local row = ratingsTable[name]
  if type(row) ~= "table" then
    row = {
      name = name,
      ratedElo = ns.RATED_START,
      rating = ns.RATED_START,
      wins = 0,
      losses = 0,
      lastDuelTime = 0,
    }
    ratingsTable[name] = row
    return row
  end
  if row.ratedElo == nil then
    row.ratedElo = row.rating or ns.RATED_START
  end
  if row.rating == nil then
    row.rating = row.ratedElo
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

function ns.GetRatedRating(name)
  name = Norm(name)
  if not name then
    return ns.RATED_START
  end
  local row = ns.GetActiveRatedTable()[name]
  if type(row) == "table" then
    return row.ratedElo or row.rating or ns.RATED_START
  end
  return ns.RATED_START
end

-- Daily reset clock --------------------------------------------------------

function ns.GetRatedResetClock()
  EnsureDB()
  local hour = ns.RATED_RESET_HOUR
  local minute = ns.RATED_RESET_MINUTE
  if ns.db.settings then
    if type(ns.db.settings.ratedResetHour) == "number" then
      hour = ns.db.settings.ratedResetHour
    end
    if type(ns.db.settings.ratedResetMinute) == "number" then
      minute = ns.db.settings.ratedResetMinute
    end
  end
  return hour, minute
end

-- Last reset stamp. GetServerTime is preferred through ns.Now().
-- date("*t") reads that stamp in the client's local timezone.
function ns.LastRatedReset(now)
  now = now or ns.Now()
  local hour, minute = ns.GetRatedResetClock()
  local ok, parts = pcall(date, "*t", now)
  if not ok or type(parts) ~= "table" then
    return now - (now % 86400) + (hour * 3600) + (minute * 60)
  end
  local today = time({
    year = parts.year,
    month = parts.month,
    day = parts.day,
    hour = hour,
    min = minute,
    sec = 0,
  })
  if type(today) ~= "number" then
    return now
  end
  if now >= today then
    return today
  end
  return today - 86400
end

function ns.SetRatedResetTime(text)
  text = tostring(text or "")
  local hour, minute = string.match(text, "^(%d%d?):(%d%d)$")
  hour = tonumber(hour)
  minute = tonumber(minute)
  if not hour or not minute or hour < 0 or hour > 23 or minute < 0 or minute > 59 then
    ns.Tell("Usage: /duelbook resettime HH:MM", "info")
    ns.Tell("Example: /duelbook resettime 18:00", "info")
    return false
  end
  EnsureDB()
  ns.db.settings.ratedResetHour = hour
  ns.db.settings.ratedResetMinute = minute
  ns.LogEvent("rated", "reset time set to " .. string.format("%02d:%02d", hour, minute))
  ns.Tell("Rated reset time set to " .. string.format("%02d:%02d", hour, minute) .. " server time.", "info")
  ns.PruneRatedSignups()
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

local function PairKey(a, b)
  a = Norm(a) or ""
  b = Norm(b) or ""
  if a < b then
    return a .. "~" .. b
  end
  return b .. "~" .. a
end

local function ResetPairCountsIfNeeded(now)
  now = now or ns.Now()
  local lastReset = ns.LastRatedReset(now)
  if lastPairResetAt ~= lastReset then
    if lastPairResetAt ~= 0 then
      ns.db.ratedPairCounts = {}
      ns.LogEvent("rated", "pair counts cleared at daily reset")
    end
    lastPairResetAt = lastReset
    ns.db.ratedPairResetAt = lastReset
  end
end

-- Sign-up list ------------------------------------------------------------

function ns.IsOnRatedList(name)
  name = Norm(name)
  if not name or not ns.db or type(ns.db.ratedSignups) ~= "table" then
    return false
  end
  local row = ns.db.ratedSignups[name]
  return type(row) == "table"
end

function ns.GetRatedSignup(name)
  name = Norm(name)
  if not name or not ns.db or type(ns.db.ratedSignups) ~= "table" then
    return nil
  end
  return ns.db.ratedSignups[name]
end

function ns.PruneRatedSignups(now)
  EnsureDB()
  now = now or ns.Now()
  local lastReset = ns.LastRatedReset(now)
  ResetPairCountsIfNeeded(now)
  local removed = 0
  for name, row in pairs(ns.db.ratedSignups) do
    local drop = false
    if type(row) ~= "table" then
      drop = true
    else
      local signedAt = row.signedAt or 0
      local lastSeen = row.lastSeen or signedAt
      if signedAt < lastReset or lastSeen < lastReset then
        drop = true
      elseif (now - lastSeen) > ns.RATED_STALE_SECONDS then
        drop = true
      end
    end
    if drop then
      ns.db.ratedSignups[name] = nil
      removed = removed + 1
    end
  end
  if removed > 0 then
    ns.LogEvent("rated", "pruned " .. removed .. " sign-up row(s)")
  end
  return removed
end

function ns.GetRatedSignupList()
  EnsureDB()
  ns.PruneRatedSignups()
  local list = {}
  for name, row in pairs(ns.db.ratedSignups) do
    if type(row) == "table" then
      list[#list + 1] = {
        name = name,
        level = row.level or 60,
        ratedRating = row.ratedRating or ns.GetRatedRating(name),
        signedAt = row.signedAt or 0,
        lastSeen = row.lastSeen or 0,
        classFile = row.classFile or (ns.GetClass and ns.GetClass(name)) or nil,
      }
    end
  end
  table.sort(list, function(a, b)
    if a.ratedRating ~= b.ratedRating then
      return a.ratedRating > b.ratedRating
    end
    return tostring(a.name) < tostring(b.name)
  end)
  return list
end

function ns.SetRatedSelection(name)
  selectedName = Norm(name)
  return selectedName
end

function ns.GetRatedSelection()
  return selectedName
end

local function OwnLevel()
  local level = ns.ReadUnitLevel and ns.ReadUnitLevel("player")
  if type(level) == "number" then
    return level
  end
  local name = PlayerName()
  if name and ns.LookupLevel then
    return ns.LookupLevel(name)
  end
  return nil
end

local function UpsertSignup(name, level, rating, signedAt, lastSeen, classFile, version)
  EnsureDB()
  name = Norm(name)
  if not name then
    return nil
  end
  local existing = ns.db.ratedSignups[name]
  local row = existing
  if type(row) ~= "table" then
    row = {}
    ns.db.ratedSignups[name] = row
  end
  row.name = name
  row.level = level or row.level or 60
  row.ratedRating = rating or row.ratedRating or ns.GetRatedRating(name)
  row.signedAt = signedAt or row.signedAt or ns.Now()
  row.lastSeen = lastSeen or ns.Now()
  row.version = version or row.version or ns.SHARE_VERSION or 1
  if classFile and classFile ~= "" then
    row.classFile = classFile
    if ns.SaveClass then
      ns.SaveClass(name, classFile)
    end
  elseif ns.GetClass then
    row.classFile = row.classFile or ns.GetClass(name)
  end
  return row, existing ~= nil
end

function ns.EncodeRatedSignup(name, level, rating, stamp, version)
  return table.concat({
    "DB5",
    tostring(ns.SHARE_VERSION or 1),
    "S",
    tostring(name or ""),
    tostring(level or 0),
    tostring(rating or ns.RATED_START),
    tostring(stamp or 0),
    tostring(version or ns.SHARE_VERSION or 1),
  }, "|")
end

function ns.EncodeRatedWithdraw(name, stamp, version)
  return table.concat({
    "DB5",
    tostring(ns.SHARE_VERSION or 1),
    "W",
    tostring(name or ""),
    tostring(stamp or 0),
    tostring(version or ns.SHARE_VERSION or 1),
  }, "|")
end

function ns.EncodeRatedChallenge(kind, fromName, toName, stamp, version)
  return table.concat({
    "DB5",
    tostring(ns.SHARE_VERSION or 1),
    tostring(kind or "C"),
    tostring(fromName or ""),
    tostring(toName or ""),
    tostring(stamp or 0),
    tostring(version or ns.SHARE_VERSION or 1),
  }, "|")
end

function ns.EncodeRatedReport(duel, reporter)
  return table.concat({
    "DB5",
    tostring(ns.SHARE_VERSION or 1),
    "R",
    tostring(duel.id or ""),
    tostring(duel.winner or ""),
    tostring(duel.loser or ""),
    tostring(duel.serverTime or 0),
    tostring(duel.outcome or ""),
    tostring(reporter or ""),
    tostring(duel.winnerLevel or 60),
    tostring(duel.loserLevel or 60),
  }, "|")
end

function ns.RatedSignup()
  EnsureDB()
  local name = PlayerName()
  if not name then
    ns.Tell("Cannot sign up: your name could not be read.", "info")
    ns.LogEvent("rated", "signup refused: name unreadable")
    return false
  end
  local level = OwnLevel()
  if not level then
    ns.Tell("Cannot sign up: your level could not be read.", "info")
    ns.LogEvent("rated", "signup refused: level unreadable")
    return false
  end
  if level ~= ns.REQUIRED_LEVEL then
    ns.Tell("Cannot sign up: rated duels are level 60 only. You are level " .. tostring(level) .. ".", "info")
    ns.LogEvent("rated", "signup refused: level " .. tostring(level))
    return false
  end

  local now = ns.Now()
  local rating = ns.GetRatedRating(name)
  ns.EnsureRatedPlayer(name)
  local classFile = ""
  if type(UnitClass) == "function" then
    local _, file = ns.SafeCall(UnitClass, "player")
    if type(file) == "string" then
      classFile = file
    end
  end
  UpsertSignup(name, level, rating, now, now, classFile, ns.SHARE_VERSION or 1)
  lastReannounceAt = now
  if ns.QueueShare then
    ns.QueueShare(ns.EncodeRatedSignup(name, level, rating, now, ns.SHARE_VERSION or 1))
  end
  ns.LogEvent("rated", "signed up " .. name .. " rating " .. tostring(rating))
  ns.Tell("Signed up for today's rated duels. Rated rating: " .. tostring(rating) .. ".", "info")
  if ns.db.settings and ns.db.settings.shareEnabled == false then
    ns.Tell("Sharing is off, so other DuelBook users will not see this sign-up.", "info")
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

function ns.RatedWithdraw()
  EnsureDB()
  local name = PlayerName()
  if not name then
    ns.Tell("Cannot withdraw: your name could not be read.", "info")
    return false
  end
  if not ns.IsOnRatedList(name) then
    ns.Tell("You are not on today's rated list.", "info")
    return false
  end
  ns.db.ratedSignups[name] = nil
  local now = ns.Now()
  if ns.QueueShare then
    ns.QueueShare(ns.EncodeRatedWithdraw(name, now, ns.SHARE_VERSION or 1))
  end
  ns.CancelRatedChallengesFor(name, "withdraw")
  ns.LogEvent("rated", "withdrew " .. name)
  ns.Tell("You left today's rated list.", "info")
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

local function StampFreshForSignup(stamp)
  if type(stamp) ~= "number" or stamp <= 0 then
    return false
  end
  local now = ns.Now()
  if stamp > now + 600 then
    return false
  end
  if stamp < ns.LastRatedReset(now) then
    return false
  end
  return true
end

function ns.HandleRatedSignup(msg, sender)
  if type(msg) ~= "table" then
    return false
  end
  local name = Norm(msg.name)
  local senderName = Norm(sender)
  if not name or not senderName or name ~= senderName then
    ns.LogEvent("rated", "ignored malformed sign-up")
    return false
  end
  if msg.level ~= ns.REQUIRED_LEVEL then
    ns.LogEvent("rated", "ignored sign-up from " .. name .. ": not level 60")
    return false
  end
  local rating = tonumber(msg.rating)
  if type(rating) ~= "number" or rating < 1 or rating > 5000 then
    ns.LogEvent("rated", "ignored malformed sign-up rating from " .. name)
    return false
  end
  if not StampFreshForSignup(msg.stamp) then
    ns.LogEvent("rated", "ignored stale or old-day sign-up from " .. name)
    return false
  end
  local version = tonumber(msg.ratedVersion or msg.version)
  if version and version ~= (ns.SHARE_VERSION or 1) then
    ns.LogEvent("rated", "ignored sign-up with wrong version from " .. name)
    return false
  end

  local now = ns.Now()
  local _, duplicate = UpsertSignup(name, msg.level, rating, msg.stamp, now, msg.classFile, version or 1)
  if duplicate then
    ns.Debug("Refreshed rated sign-up for " .. name)
  else
    ns.LogEvent("rated", "sign-up received: " .. name .. " rating " .. tostring(rating))
    ns.Tell(name .. " signed up for today's rated duels.", "info")
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

function ns.HandleRatedWithdraw(msg, sender)
  if type(msg) ~= "table" then
    return false
  end
  local name = Norm(msg.name)
  local senderName = Norm(sender)
  if not name or not senderName or name ~= senderName then
    ns.LogEvent("rated", "ignored malformed withdraw")
    return false
  end
  if not ns.IsOnRatedList(name) then
    return true
  end
  ns.db.ratedSignups[name] = nil
  ns.CancelRatedChallengesFor(name, "withdraw")
  ns.LogEvent("rated", "withdraw received: " .. name)
  ns.Tell(name .. " left today's rated list.", "info")
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

-- Challenges --------------------------------------------------------------

local function ChallengeId(fromName, toName, stamp)
  return tostring(fromName) .. "~" .. tostring(toName) .. "~" .. tostring(math.floor((stamp or 0) / 10))
end

local function FindChallenge(fromName, toName)
  EnsureDB()
  fromName = Norm(fromName)
  toName = Norm(toName)
  local now = ns.Now()
  for i = 1, #ns.db.ratedChallenges do
    local row = ns.db.ratedChallenges[i]
    if row then
      local same = (row.fromName == fromName and row.toName == toName)
        or (row.fromName == toName and row.toName == fromName)
      local live = row.status == "pending" or row.status == "accepted"
      if same and live and (now - (row.stamp or 0)) <= (ns.RATED_CHALLENGE_SECONDS + 30) then
        return row
      end
    end
  end
  return nil
end

function ns.CancelRatedChallengesFor(name, reason)
  EnsureDB()
  name = Norm(name)
  local now = ns.Now()
  for i = 1, #ns.db.ratedChallenges do
    local row = ns.db.ratedChallenges[i]
    if row and (row.fromName == name or row.toName == name) and (row.status == "pending" or row.status == "accepted") then
      row.status = "cancelled"
      row.endedAt = now
      row.reason = reason
    end
  end
  if ns.HideChallengePopup then
    ns.HideChallengePopup()
  end
end

local function ChallengeSenderAllowed(sender)
  sender = tostring(sender or "")
  local now = ClockNow()
  local bucket = challengeRecv[sender] or {}
  local kept = {}
  for i = 1, #bucket do
    if (now - bucket[i]) < ns.RATED_CHALLENGE_WINDOW then
      kept[#kept + 1] = bucket[i]
    end
  end
  if #kept >= ns.RATED_CHALLENGE_LIMIT then
    challengeRecv[sender] = kept
    return false
  end
  kept[#kept + 1] = now
  challengeRecv[sender] = kept
  return true
end

function ns.RatedChallengeSelected()
  local target = selectedName
  if not target then
    -- The Challenge button stays disabled until a name is selected.
    return false
  end
  return ns.RatedChallenge(target)
end

function ns.RatedChallenge(target)
  EnsureDB()
  local me = PlayerName()
  target = Norm(target)
  if not me or not target then
    ns.Tell("Cannot challenge: a name is missing.", "info")
    return false
  end
  if me == target then
    ns.Tell("You cannot challenge yourself.", "info")
    return false
  end
  local myLevel = OwnLevel()
  if myLevel ~= ns.REQUIRED_LEVEL then
    ns.Tell("Cannot challenge: rated duels are level 60 only.", "info")
    return false
  end
  if not ns.IsOnRatedList(me) then
    ns.Tell("Sign up for today's rated duels before challenging.", "info")
    return false
  end
  local row = ns.GetRatedSignup(target)
  if not row then
    ns.Tell(target .. " is not on today's rated list.", "info")
    return false
  end
  if row.level ~= ns.REQUIRED_LEVEL then
    ns.Tell(target .. " is not level 60.", "info")
    return false
  end

  local now = ns.Now()
  local challenge = {
    id = ChallengeId(me, target, now),
    fromName = me,
    toName = target,
    stamp = now,
    fromAccepted = true,
    toAccepted = false,
    status = "pending",
  }
  ns.db.ratedChallenges[#ns.db.ratedChallenges + 1] = challenge
  if ns.QueueShare then
    ns.QueueShare(ns.EncodeRatedChallenge("C", me, target, now, ns.SHARE_VERSION or 1))
  end
  ns.LogEvent("rated", "challenge sent to " .. target)
  ns.Tell("Challenge sent to " .. target .. ". It expires in 2 minutes.", "info")
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

local function BothAccepted(challenge)
  return challenge and challenge.fromAccepted and challenge.toAccepted
end

local function AnnounceReady(challenge)
  local me = PlayerName()
  if not me or not challenge then
    return
  end
  local opponent = challenge.fromName
  if opponent == me then
    opponent = challenge.toName
  end
  local rating = ns.GetRatedRating(opponent)
  local row = ns.GetRatedSignup(opponent)
  if row and row.ratedRating then
    rating = row.ratedRating
  end
  challenge.status = "accepted"
  challenge.acceptedAt = ns.Now()
  ns.LogEvent("rated", "challenge accepted with " .. opponent .. " rating " .. tostring(rating))
  ns.Tell("Rated challenge accepted. Opponent: " .. opponent .. " (rated " .. tostring(rating) .. ").", "info")
  ns.Tell("Duel " .. opponent .. " in the game now.", "info")
  if ns.ShowRatedReady then
    ns.ShowRatedReady(opponent, rating)
  end
end

function ns.HandleRatedChallenge(msg, sender)
  if type(msg) ~= "table" then
    return false
  end
  local fromName = Norm(msg.fromName)
  local toName = Norm(msg.toName)
  local senderName = Norm(sender)
  local me = PlayerName()
  if not fromName or not toName or fromName == toName then
    ns.LogEvent("rated", "ignored malformed challenge")
    return false
  end
  if senderName and senderName ~= fromName then
    ns.LogEvent("rated", "ignored challenge whose sender did not match")
    return false
  end
  if not me or toName ~= me then
    return false
  end
  if not ChallengeSenderAllowed(fromName) then
    ns.LogEvent("rated", "rate-limited challenge from " .. fromName)
    return false
  end
  if not ns.IsOnRatedList(fromName) then
    ns.LogEvent("rated", "ignored challenge from " .. fromName .. ": not on the list")
    return false
  end
  local fromRow = ns.GetRatedSignup(fromName)
  if not fromRow or fromRow.level ~= ns.REQUIRED_LEVEL then
    ns.LogEvent("rated", "ignored challenge from " .. fromName .. ": not level 60")
    return false
  end
  if not ns.IsOnRatedList(me) or OwnLevel() ~= ns.REQUIRED_LEVEL then
    ns.LogEvent("rated", "ignored challenge: you are not signed up at level 60")
    return false
  end
  if type(msg.stamp) ~= "number" or (ns.Now() - msg.stamp) > ns.RATED_CHALLENGE_SECONDS then
    ns.LogEvent("rated", "ignored expired challenge from " .. fromName)
    return false
  end

  local challenge = {
    id = ChallengeId(fromName, toName, msg.stamp),
    fromName = fromName,
    toName = toName,
    stamp = msg.stamp,
    fromAccepted = true,
    toAccepted = false,
    status = "pending",
  }
  ns.db.ratedChallenges[#ns.db.ratedChallenges + 1] = challenge
  ns.LogEvent("rated", "challenge received from " .. fromName)
  ns.Tell(fromName .. " challenged you to a rated duel.", "info")
  if ns.ShowChallengePopup then
    ns.ShowChallengePopup(fromName, fromRow.ratedRating or ns.GetRatedRating(fromName), challenge.id)
  end
  return true
end

function ns.AcceptRatedChallenge()
  EnsureDB()
  local me = PlayerName()
  local pending = nil
  local now = ns.Now()
  for i = #ns.db.ratedChallenges, 1, -1 do
    local row = ns.db.ratedChallenges[i]
    if row and row.status == "pending" and row.toName == me and (now - (row.stamp or 0)) <= ns.RATED_CHALLENGE_SECONDS then
      pending = row
      break
    end
  end
  if not pending then
    ns.Tell("There is no rated challenge to accept.", "info")
    if ns.HideChallengePopup then
      ns.HideChallengePopup()
    end
    return false
  end
  pending.toAccepted = true
  if ns.QueueShare then
    ns.QueueShare(ns.EncodeRatedChallenge("Y", pending.fromName, pending.toName, pending.stamp, ns.SHARE_VERSION or 1))
  end
  ns.LogEvent("rated", "accepted challenge from " .. pending.fromName)
  if ns.HideChallengePopup then
    ns.HideChallengePopup()
  end
  if BothAccepted(pending) then
    AnnounceReady(pending)
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

function ns.DeclineRatedChallenge()
  EnsureDB()
  local me = PlayerName()
  local pending = nil
  for i = #ns.db.ratedChallenges, 1, -1 do
    local row = ns.db.ratedChallenges[i]
    if row and row.status == "pending" and row.toName == me then
      pending = row
      break
    end
  end
  if ns.HideChallengePopup then
    ns.HideChallengePopup()
  end
  if not pending then
    return false
  end
  pending.status = "declined"
  pending.endedAt = ns.Now()
  if ns.QueueShare then
    ns.QueueShare(ns.EncodeRatedChallenge("N", pending.fromName, pending.toName, pending.stamp, ns.SHARE_VERSION or 1))
  end
  ns.LogEvent("rated", "declined challenge from " .. pending.fromName)
  ns.Tell("Rated challenge declined.", "info")
  return true
end

function ns.HandleRatedChallengeReply(msg, sender)
  if type(msg) ~= "table" then
    return false
  end
  local fromName = Norm(msg.fromName)
  local toName = Norm(msg.toName)
  local senderName = Norm(sender)
  local me = PlayerName()
  if not fromName or not toName or not me then
    return false
  end
  if me ~= fromName and me ~= toName then
    return false
  end
  if senderName and senderName ~= fromName and senderName ~= toName then
    return false
  end
  local challenge = FindChallenge(fromName, toName)
  if not challenge then
    return false
  end
  if msg.kind == "N" then
    challenge.status = "declined"
    challenge.endedAt = ns.Now()
    ns.LogEvent("rated", "challenge declined by " .. tostring(senderName))
    ns.Tell("Rated challenge declined.", "info")
    if ns.HideChallengePopup then
      ns.HideChallengePopup()
    end
    return true
  end
  if msg.kind == "Y" then
    if senderName == challenge.toName then
      challenge.toAccepted = true
    elseif senderName == challenge.fromName then
      challenge.fromAccepted = true
    end
    ns.LogEvent("rated", "challenge accept received from " .. tostring(senderName))
    if BothAccepted(challenge) then
      AnnounceReady(challenge)
    end
    return true
  end
  return false
end

function ns.ExpireRatedChallenges(now)
  EnsureDB()
  now = now or ns.Now()
  local expired = 0
  for i = 1, #ns.db.ratedChallenges do
    local row = ns.db.ratedChallenges[i]
    if row and row.status == "pending" and (now - (row.stamp or 0)) > ns.RATED_CHALLENGE_SECONDS then
      row.status = "expired"
      row.endedAt = now
      expired = expired + 1
    end
  end
  if expired > 0 then
    ns.LogEvent("rated", "expired " .. expired .. " challenge(s)")
    if ns.HideChallengePopup then
      ns.HideChallengePopup()
    end
    ns.Tell("A rated challenge expired.", "info")
  end
  return expired
end

-- Pairing helper kept separate for a later automatic matcher.
-- This step does not call it from the Rated tab.
function ns.FindClosestRatedOpponent(name)
  name = Norm(name) or PlayerName()
  if not name then
    return nil
  end
  local mine = ns.GetRatedRating(name)
  local list = ns.GetRatedSignupList()
  local best = nil
  local bestDiff = nil
  for i = 1, #list do
    local row = list[i]
    if row.name ~= name then
      local diff = math.abs((row.ratedRating or ns.RATED_START) - mine)
      if not best or diff < bestDiff or (diff == bestDiff and row.name < best.name) then
        best = row
        bestDiff = diff
      end
    end
  end
  return best
end

-- Rated results -----------------------------------------------------------

local function FindRatedDuel(id, winner, loser, stamp)
  EnsureDB()
  for i = 1, #ns.db.ratedDuels do
    local duel = ns.db.ratedDuels[i]
    if duel then
      if id and duel.id == id then
        return duel
      end
      if duel.winner == winner and duel.loser == loser then
        local diff = math.abs((duel.serverTime or 0) - (stamp or 0))
        if diff <= ns.RATED_REPORT_SECONDS then
          return duel
        end
      end
      -- Opposite report of the same pair still belongs to the same fight.
      if duel.winner == loser and duel.loser == winner then
        local diff = math.abs((duel.serverTime or 0) - (stamp or 0))
        if diff <= ns.RATED_REPORT_SECONDS then
          return duel
        end
      end
    end
  end
  return nil
end

local function EnsureReports(duel)
  if type(duel.reports) ~= "table" then
    duel.reports = {}
  end
  return duel.reports
end

function ns.RebuildRatedRatings(quiet)
  EnsureDB()
  local season = ns.TEST_SEASON and "alpha" or "release"
  ns.db.ratedElo[season] = {}
  local list = {}
  for i = 1, #ns.db.ratedDuels do
    list[i] = ns.db.ratedDuels[i]
  end
  table.sort(list, function(a, b)
    local ta = (a and a.serverTime) or 0
    local tb = (b and b.serverTime) or 0
    if ta ~= tb then
      return ta < tb
    end
    return tostring(a and a.id or "") < tostring(b and b.id or "")
  end)
  local counted = 0
  local ratings = ns.db.ratedElo[season]
  for i = 1, #list do
    local duel = list[i]
    if duel and duel.status == "confirmed" and duel.winner and duel.loser and not duel.isTest then
      local winnerRow = ns.EnsureRatedPlayer(duel.winner, ratings)
      local loserRow = ns.EnsureRatedPlayer(duel.loser, ratings)
      local oldWinner = winnerRow.ratedElo
      local oldLoser = loserRow.ratedElo
      local winnerGames = (winnerRow.wins or 0) + (winnerRow.losses or 0)
      local loserGames = (loserRow.wins or 0) + (loserRow.losses or 0)
      local newWinner, newLoser = ns.CalculateElo(oldWinner, oldLoser, winnerGames, loserGames)
      winnerRow.ratedElo = newWinner
      winnerRow.rating = newWinner
      loserRow.ratedElo = newLoser
      loserRow.rating = newLoser
      winnerRow.wins = (winnerRow.wins or 0) + 1
      loserRow.losses = (loserRow.losses or 0) + 1
      winnerRow.lastDuelTime = duel.serverTime or 0
      loserRow.lastDuelTime = duel.serverTime or 0
      duel.winnerDelta = newWinner - oldWinner
      duel.loserDelta = newLoser - oldLoser
      counted = counted + 1
    end
  end
  if not quiet then
    ns.Print("Rated ratings rebuilt from " .. counted .. " confirmed rated duel(s).")
  end
  return counted
end

local function ReportsAgree(duel)
  local reports = EnsureReports(duel)
  local winnerReport = reports[duel.winner]
  local loserReport = reports[duel.loser]
  if not winnerReport or not loserReport then
    return nil
  end
  if winnerReport.winner == loserReport.winner and winnerReport.loser == loserReport.loser then
    return true
  end
  return false
end

local function BothSignedAndSixty(duel)
  if not ns.IsOnRatedList(duel.winner) or not ns.IsOnRatedList(duel.loser) then
    return false
  end
  local w = ns.GetRatedSignup(duel.winner)
  local l = ns.GetRatedSignup(duel.loser)
  if not w or not l then
    return false
  end
  if w.level ~= ns.REQUIRED_LEVEL or l.level ~= ns.REQUIRED_LEVEL then
    return false
  end
  if duel.winnerLevel and duel.winnerLevel ~= ns.REQUIRED_LEVEL then
    return false
  end
  if duel.loserLevel and duel.loserLevel ~= ns.REQUIRED_LEVEL then
    return false
  end
  return true
end

function ns.ResolveRatedDuel(duel)
  if not duel then
    return duel
  end
  if duel.status == "confirmed" or duel.status == "capped" then
    return duel
  end
  local agree = ReportsAgree(duel)
  if agree == false then
    duel.status = "disputed"
    ns.LogEvent("rated", "disputed result: " .. tostring(duel.winner) .. " vs " .. tostring(duel.loser))
    ns.Tell("Rated duel disputed: " .. tostring(duel.winner) .. " vs " .. tostring(duel.loser) .. ". Ratings were not changed.", "info")
    return duel
  end
  if agree ~= true then
    local first = duel.firstReportAt or duel.serverTime or ns.Now()
    if (ns.Now() - first) > ns.RATED_REPORT_SECONDS then
      duel.status = "unconfirmed"
    else
      duel.status = "unconfirmed"
    end
    return duel
  end

  local reports = EnsureReports(duel)
  local a = reports[duel.winner]
  local b = reports[duel.loser]
  local gap = math.abs((a.stamp or 0) - (b.stamp or 0))
  if gap > ns.RATED_REPORT_SECONDS then
    duel.status = "unconfirmed"
    ns.LogEvent("rated", "unconfirmed result: reports more than 10 minutes apart")
    return duel
  end
  if not BothSignedAndSixty(duel) then
    duel.status = "unconfirmed"
    ns.LogEvent("rated", "unconfirmed result: both players must be signed up at level 60")
    return duel
  end

  ResetPairCountsIfNeeded()
  local key = PairKey(duel.winner, duel.loser)
  local count = ns.db.ratedPairCounts[key] or 0
  if ns.CountConfirmedPairToday then
    count = ns.CountConfirmedPairToday(duel.winner, duel.loser)
  end
  if count >= ns.RATED_PAIR_CAP then
    duel.status = "capped"
    ns.LogEvent("rated", "pair cap reached for " .. key)
    ns.Tell("Rated credit skipped: " .. duel.winner .. " and " .. duel.loser .. " already have 3 rated results today.", "info")
    return duel
  end

  duel.status = "confirmed"
  ns.db.ratedPairCounts[key] = count + 1
  ns.RebuildRatedRatings(true)
  ns.LogEvent("rated", "confirmed rated duel: " .. duel.winner .. " beat " .. duel.loser)
  ns.Tell("Rated result confirmed: " .. duel.winner .. " beat " .. duel.loser .. ".", "info")
  local ratings = ns.GetActiveRatedTable()
  local winnerRow = ratings[duel.winner]
  local loserRow = ratings[duel.loser]
  if winnerRow and loserRow then
    ns.Tell("Rated ratings: " .. duel.winner .. " " .. tostring(winnerRow.ratedElo) .. "  |  " .. duel.loser .. " " .. tostring(loserRow.ratedElo), "info")
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return duel
end

local function AddRatedReport(winner, loser, outcome, stamp, reporter, winnerLevel, loserLevel, id)
  EnsureDB()
  winner = Norm(winner)
  loser = Norm(loser)
  reporter = Norm(reporter)
  if not winner or not loser or winner == loser or not reporter then
    return nil
  end
  if reporter ~= winner and reporter ~= loser then
    ns.LogEvent("rated", "ignored rated report from a third party: " .. reporter)
    return nil
  end
  if winnerLevel ~= ns.REQUIRED_LEVEL or loserLevel ~= ns.REQUIRED_LEVEL then
    return nil
  end
  if outcome ~= "knockout" and outcome ~= "fled" then
    return nil
  end

  local duel = FindRatedDuel(id, winner, loser, stamp)
  if not duel then
    duel = {
      id = id or (ns.MakeDuelId and ns.MakeDuelId(winner, loser, outcome, stamp)) or (winner .. "~" .. loser),
      winner = winner,
      loser = loser,
      outcome = outcome,
      serverTime = stamp,
      winnerLevel = winnerLevel,
      loserLevel = loserLevel,
      reports = {},
      status = "unconfirmed",
      firstReportAt = ns.Now(),
      isTest = false,
      test = ns.TEST_SEASON and true or false,
      season = ns.TEST_SEASON and (ns.TEST_SEASON_TAG or "alpha") or "release",
    }
    ns.db.ratedDuels[#ns.db.ratedDuels + 1] = duel
  end

  local reports = EnsureReports(duel)
  if reports[reporter] then
    ns.Debug("Ignored a duplicate rated report from " .. reporter)
    ns.ResolveRatedDuel(duel)
    return duel
  end
  reports[reporter] = {
    winner = winner,
    loser = loser,
    stamp = stamp,
    outcome = outcome,
  }
  -- If the second report names the opposite winner, keep the first saved pair
  -- and let ResolveRatedDuel mark the fight disputed.
  ns.LogEvent("rated", "rated report from " .. reporter .. ": " .. winner .. " beat " .. loser)
  ns.ResolveRatedDuel(duel)
  if ns.NoteRatedMatchProgress then
    ns.NoteRatedMatchProgress(duel)
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return duel
end

function ns.OnLocalRatedDuel(record)
  if not (ns.RatedOpenQueue and ns.RatedOpenQueue()) then
    return false
  end
  if type(record) ~= "table" or record.isTest then
    return false
  end
  local me = PlayerName()
  if not me then
    return false
  end
  if me ~= record.winner and me ~= record.loser then
    -- A moderator capture is not a duelist report.
    return false
  end
  local duel = AddRatedReport(
    record.winner,
    record.loser,
    record.outcome,
    record.serverTime,
    me,
    record.winnerLevel,
    record.loserLevel,
    record.id
  )
  if duel then
    ns.lastLocalRatedRecord = record
  end
  if duel and ns.QueueShare then
    ns.QueueShare(ns.EncodeRatedReport(record, me))
  end
  return duel ~= nil
end

function ns.HandleRatedReport(msg, sender)
  if type(msg) ~= "table" then
    return false
  end
  local winner = Norm(msg.winner)
  local loser = Norm(msg.loser)
  local reporter = Norm(msg.reporter) or Norm(sender)
  local senderName = Norm(sender)
  if senderName and reporter and senderName ~= reporter then
    ns.LogEvent("rated", "ignored rated report whose sender did not match the reporter")
    return false
  end
  if not reporter or (reporter ~= winner and reporter ~= loser) then
    ns.LogEvent("rated", "ignored rated report from a third party")
    return false
  end
  local duel = AddRatedReport(
    winner,
    loser,
    msg.outcome,
    msg.stamp,
    reporter,
    msg.winnerLevel,
    msg.loserLevel,
    msg.id
  )
  return duel ~= nil
end

function ns.GetRatedRecent(limit)
  EnsureDB()
  limit = limit or 20
  local list = {}
  local duels = ns.db.ratedDuels
  local first = #duels - limit + 1
  if first < 1 then
    first = 1
  end
  for i = #duels, first, -1 do
    list[#list + 1] = duels[i]
  end
  return list
end

function ns.GetRatedLadder()
  local ratings = ns.GetActiveRatedTable()
  local list = {}
  for name, row in pairs(ratings) do
    if type(row) == "table" then
      list[#list + 1] = {
        name = name,
        rating = row.ratedElo or row.rating or ns.RATED_START,
        wins = row.wins or 0,
        losses = row.losses or 0,
        games = (row.wins or 0) + (row.losses or 0),
        provisional = ns.IsProvisional and ns.IsProvisional((row.wins or 0) + (row.losses or 0)) or false,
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
  local top = {}
  local limit = 50
  if #list < limit then
    limit = #list
  end
  for i = 1, limit do
    list[i].rank = i
    top[i] = list[i]
  end
  return top
end

function ns.TickRated()
  if not ns.db then
    return
  end
  if not (ns.RatedOpenQueue and ns.RatedOpenQueue()) then
    return
  end
  local now = ns.Now()
  ns.PruneRatedSignups(now)
  ns.ExpireRatedChallenges(now)
  for i = 1, #(ns.db.ratedDuels or {}) do
    local duel = ns.db.ratedDuels[i]
    if duel and duel.status ~= "confirmed" and duel.status ~= "disputed" and duel.status ~= "capped" then
      local first = duel.firstReportAt or duel.serverTime or now
      if (now - first) > ns.RATED_REPORT_SECONDS then
        if duel.status ~= "unconfirmed" then
          duel.status = "unconfirmed"
          ns.LogEvent("rated", "unconfirmed result timed out: " .. tostring(duel.winner) .. " vs " .. tostring(duel.loser))
        else
          duel.status = "unconfirmed"
        end
      end
    end
  end

  local me = PlayerName()
  if me and ns.IsOnRatedList(me) then
    if (now - lastReannounceAt) >= ns.RATED_REANNOUNCE_SECONDS then
      local row = ns.GetRatedSignup(me)
      local level = OwnLevel() or 60
      local rating = ns.GetRatedRating(me)
      lastReannounceAt = now
      if row then
        row.lastSeen = now
        row.ratedRating = rating
      end
      if ns.QueueShare then
        ns.QueueShare(ns.EncodeRatedSignup(me, level, rating, row and row.signedAt or now, ns.SHARE_VERSION or 1))
      end
      ns.LogEvent("rated", "re-announced sign-up")
    end
  end

  if ns.TickMatch then
    ns.TickMatch()
  end
end

function ns.OnRatedLogin()
  if not (ns.RatedOpenQueue and ns.RatedOpenQueue()) then
    return
  end
  EnsureDB()
  ns.PruneRatedSignups()
  ns.ExpireRatedChallenges()
  ns.LogEvent("rated", "login prune complete")
end

function ns.ClearRatedSeasonData()
  EnsureDB()
  if ns.TEST_SEASON then
    ns.db.ratedElo.alpha = {}
  end
  local kept = {}
  for i = 1, #ns.db.ratedDuels do
    local duel = ns.db.ratedDuels[i]
    local seasonTest = duel and (duel.test or duel.season == "alpha")
    if not seasonTest then
      kept[#kept + 1] = duel
    end
  end
  ns.db.ratedDuels = kept
  ns.db.ratedSignups = {}
  ns.db.ratedChallenges = {}
  ns.db.ratedPairCounts = {}
  selectedName = nil
  if ns.ClearMatchSeasonData then
    ns.ClearMatchSeasonData()
  end
end

function ns.InitRated()
  if ratedReady then
    return
  end
  ratedReady = true
  EnsureDB()
  if ns.db.ratedPairResetAt then
    lastPairResetAt = ns.db.ratedPairResetAt
  end
end

ns._ratedAddonName = addonName
