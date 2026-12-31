-- DuelBook Capture.lua
-- Step 2: listen for duel results, keep same-bracket fights,
-- and save winner, loser, outcome, time, both levels, and the bracket.
--
-- Result lines are NOT hardcoded English. Patterns are built from the
-- client's own global strings so a different language still works.
--
-- This file does not move gold, open a trade window, or change ratings.

local addonName, ns = ...

-- In the real game, addonName and ns are provided. The offline test file
-- loads this chunk with those values already set.

-- How many ignored-duel notes to keep in memory for /duelbook skips.
local MAX_SKIPS = 20

-- Same winner/loser/outcome inside this many seconds is treated as a duplicate.
local DUPLICATE_WINDOW = 3

-- Levels remembered from units we have actually seen this session.
-- Key = normalized full name, value = { level = 60, seenAt = time, unit = "target" }
local levelCache = {}

-- Recently ignored duels, newest last. Not saved to disk.
local recentSkips = {}

-- Patterns built once from the client's global strings.
-- Each entry: { outcome = "knockout" or "fled", pattern = "...", roles = { winnerIndex, loserIndex } }
local duelPatterns = {}

-- Last counted result, used to ignore a repeated chat line.
local lastCounted = nil

local captureReady = false

-- Lua pattern magic characters. If a global string contains one of these,
-- it must be escaped or the pattern will not match the real chat line.
local MAGIC = {
  ["^"] = true, ["$"] = true, ["("] = true, [")"] = true, ["%"] = true,
  ["."] = true, ["["] = true, ["]"] = true, ["*"] = true, ["+"] = true,
  ["-"] = true, ["?"] = true,
}

-- Remember one ignored duel so /duelbook skips can show it.
local function RememberSkip(reason, winner, loser, outcome)
  recentSkips[#recentSkips + 1] = {
    reason = reason,
    winner = winner,
    loser = loser,
    outcome = outcome,
    when = ns.Now(),
  }
  while #recentSkips > MAX_SKIPS do
    table.remove(recentSkips, 1)
  end
  -- Always tell the player a nearby duel was ignored. Step 2 has no window yet,
  -- so chat is the only way to see that the level-60 rule worked.
  local who = ""
  if winner and loser then
    who = " (" .. tostring(winner) .. " vs " .. tostring(loser) .. ")"
  end
  ns.Notify("Ignored a duel" .. who .. ". " .. reason, "warn")
  ns.Debug("Skip detail: outcome=" .. tostring(outcome) .. " reason=" .. tostring(reason))
  if ns.AnnounceSkippedDuel then
    ns.AnnounceSkippedDuel(winner, loser, reason)
  end
end

-- Strip chat decorations so the remaining text is the plain system line.
-- Modern clients sometimes wrap names in colour codes or |Hplayer:...|h links.
function ns.StripChatDecorations(text)
  if type(text) ~= "string" then
    return nil
  end
  text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
  text = string.gsub(text, "|r", "")
  text = string.gsub(text, "|H.-|h%[(.-)%]|h", "%1")
  text = string.gsub(text, "|H.-|h(.-)|h", "%1")
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  return text
end

-- Clean one captured name: drop leftover brackets and extra spaces.
-- On Forever, a hyphen between first name and surname is treated as a space
-- so "Asha-Brightvale" and "Asha Brightvale" look up the same cached level.
function ns.NormalizeName(name)
  if type(name) ~= "string" then
    return nil
  end
  if ns.IsSecret(name) then
    return nil
  end
  name = ns.StripChatDecorations(name) or name
  name = string.gsub(name, "^%[(.-)%]$", "%1")
  name = string.gsub(name, "%-", " ")
  name = string.gsub(name, "%s+", " ")
  name = string.gsub(name, "^%s+", "")
  name = string.gsub(name, "%s+$", "")
  if name == "" then
    return nil
  end
  return name
end

-- Turn a GlobalStrings format such as "%1$s has defeated %2$s in a duel"
-- into a Lua pattern, and remember which capture is argument 1 and argument 2.
-- Handles positional tokens (%1$s, %2$s), plain %s, and escaped magic characters.
function ns.GlobalStringToPattern(fmt)
  if type(fmt) ~= "string" or fmt == "" then
    return nil, nil
  end

  local parts = { "^" }
  local argForCapture = {}
  local i = 1
  local n = string.len(fmt)
  local nextPlainArg = 1

  while i <= n do
    local pos, spec, consumed

    -- Positional form used by the duel winner strings: %1$s or %2$s
    local _, endPos, posText, specText = string.find(fmt, "^%%(%d)%$([sd])", i)
    if endPos then
      pos = tonumber(posText)
      spec = specText
      consumed = endPos
    else
      -- Plain form used by some other strings: %s or %d
      local _, endPlain, plainSpec = string.find(fmt, "^%%([sd])", i)
      if endPlain then
        pos = nextPlainArg
        nextPlainArg = nextPlainArg + 1
        spec = plainSpec
        consumed = endPlain
      end
    end

    if consumed then
      if spec == "s" then
        -- .+ lets Forever names contain a space ("First Surname").
        parts[#parts + 1] = "(.+)"
      else
        parts[#parts + 1] = "(%d+)"
      end
      argForCapture[#argForCapture + 1] = pos
      i = consumed + 1
    else
      local ch = string.sub(fmt, i, i)
      -- %% in a format string means a real percent sign.
      if ch == "%" and string.sub(fmt, i + 1, i + 1) == "%" then
        parts[#parts + 1] = "%%"
        i = i + 2
      else
        if MAGIC[ch] then
          parts[#parts + 1] = "%" .. ch
        else
          parts[#parts + 1] = ch
        end
        i = i + 1
      end
    end
  end

  parts[#parts + 1] = "$"
  return table.concat(parts), argForCapture
end

-- Read the winner and loser out of a pattern match.
-- roles maps capture number -> format argument number.
-- For both duel strings, argument 1 is the winner and argument 2 is the loser.
local function WinnerLoserFromMatch(roles, ...)
  local winner, loser
  local count = select("#", ...)
  for captureIndex = 1, count do
    local value = select(captureIndex, ...)
    local argNumber = roles[captureIndex]
    if argNumber == 1 then
      winner = value
    elseif argNumber == 2 then
      loser = value
    end
  end
  return ns.NormalizeName(winner), ns.NormalizeName(loser)
end

-- Build the knockout and fled patterns from the live global strings.
-- The owner's notes mentioned DUEL_WINNER_KNOCKED_OUT. That name is checked
-- in debug, but the real client string is DUEL_WINNER_KNOCKOUT.
function ns.BuildDuelPatterns()
  duelPatterns = {}

  local knockoutFmt = DUEL_WINNER_KNOCKOUT
  if type(knockoutFmt) ~= "string" or knockoutFmt == "" then
    -- Only used if the real global is missing. Debug will already have warned.
    knockoutFmt = DUEL_WINNER_KNOCKED_OUT
  end

  if type(knockoutFmt) == "string" and knockoutFmt ~= "" then
    local pattern, roles = ns.GlobalStringToPattern(knockoutFmt)
    if pattern then
      duelPatterns[#duelPatterns + 1] = {
        outcome = "knockout",
        source = (type(DUEL_WINNER_KNOCKOUT) == "string") and "DUEL_WINNER_KNOCKOUT" or "DUEL_WINNER_KNOCKED_OUT",
        pattern = pattern,
        roles = roles,
      }
    end
  end

  if type(DUEL_WINNER_RETREAT) == "string" and DUEL_WINNER_RETREAT ~= "" then
    local pattern, roles = ns.GlobalStringToPattern(DUEL_WINNER_RETREAT)
    if pattern then
      duelPatterns[#duelPatterns + 1] = {
        outcome = "fled",
        source = "DUEL_WINNER_RETREAT",
        pattern = pattern,
        roles = roles,
      }
    end
  end

  return duelPatterns
end

-- Try every built pattern against one system-chat line.
-- Returns winner, loser, outcome, or nil if the line is not a duel result.
function ns.ParseDuelMessage(text)
  text = ns.StripChatDecorations(text)
  if not text then
    return nil
  end
  if #duelPatterns == 0 then
    ns.BuildDuelPatterns()
  end
  for i = 1, #duelPatterns do
    local info = duelPatterns[i]
    local matches = { string.match(text, info.pattern) }
    if matches[1] then
      local winner, loser = WinnerLoserFromMatch(info.roles, unpack(matches))
      if winner and loser then
        return winner, loser, info.outcome
      end
    end
  end
  return nil
end

-- True when this client uses Forever-style two-part names.
local function UsesSurnames()
  if type(WOW_PROJECT_ID) == "number" then
    local camelot = WOW_PROJECT_CAMELOT or 18
    if WOW_PROJECT_ID == camelot then
      return true
    end
  end
  return false
end

-- Full display name for a unit token such as "player" or "target".
-- Forever: GetUnitName returns "First Surname". UnitName returns first, surname.
-- Classic-style: UnitName returns name, realm.
function ns.FullUnitName(unit)
  if type(unit) ~= "string" then
    return nil
  end

  if type(GetUnitName) == "function" then
    local full = ns.SafeCall(GetUnitName, unit, true)
    if type(full) == "string" and full ~= "" then
      return ns.NormalizeName(full)
    end
  end

  if type(UnitName) ~= "function" then
    return nil
  end
  local first, second = ns.SafeCall(UnitName, unit)
  if type(first) ~= "string" or first == "" then
    return nil
  end
  if type(second) == "string" and second ~= "" then
    if UsesSurnames() then
      return ns.NormalizeName(first .. " " .. second)
    end
    return ns.NormalizeName(first .. "-" .. second)
  end
  return ns.NormalizeName(first)
end

-- Read a unit's level if the game will tell us. Returns nil when unknown.
function ns.ReadUnitLevel(unit)
  if type(UnitLevel) ~= "function" then
    return nil
  end
  local level = ns.SafeCall(UnitLevel, unit)
  if type(level) ~= "number" then
    return nil
  end
  -- -1 means the game is hiding the real level (boss / skull).
  if level < 1 then
    return nil
  end
  return level
end

-- If this unit is a player we can see, store their name and level.

-- Known WoW non-localized class file tokens (0.9.0 class-vs-class stats).
ns.VALID_CLASSES = {
  WARRIOR = true,
  PALADIN = true,
  HUNTER = true,
  ROGUE = true,
  PRIEST = true,
  SHAMAN = true,
  MAGE = true,
  WARLOCK = true,
  DRUID = true,
  DEATHKNIGHT = true,
  MONK = true,
  DEMONHUNTER = true,
  EVOKER = true,
}

function ns.ValidateClassToken(token)
  if ns.IsSecret and ns.IsSecret(token) then
    return nil
  end
  if type(token) ~= "string" then
    return nil
  end
  local upper = string.upper(token)
  if ns.VALID_CLASSES[upper] then
    return upper
  end
  return nil
end

function ns.ReadUnitClass(unit)
  if type(UnitClass) ~= "function" then
    return nil
  end
  local ok, _, classFile = pcall(UnitClass, unit)
  if not ok then
    return nil
  end
  return ns.ValidateClassToken(classFile)
end

function ns.LookupClass(name)
  name = ns.NormalizeName(name)
  if not name then
    return nil
  end
  local units = { "player", "target", "focus", "mouseover" }
  for i = 1, 4 do
    units[#units + 1] = "party" .. i
  end
  for i = 1, 40 do
    units[#units + 1] = "raid" .. i
  end
  for i = 1, #units do
    local u = units[i]
    if type(UnitExists) == "function" then
      local okEx, exists = pcall(UnitExists, u)
      if okEx and exists and not (ns.IsSecret and ns.IsSecret(exists)) then
        local uName = ns.FullUnitName(u)
        if uName and uName == name then
          local token = ns.ReadUnitClass(u)
          if token then
            if ns.SaveClass then
              ns.SaveClass(name, token)
            end
            return token
          end
        end
      end
    end
  end
  if ns.GetClass then
    return ns.ValidateClassToken(ns.GetClass(name))
  end
  return nil
end

function ns.RememberUnit(unit)
  if type(UnitExists) == "function" then
    local exists = ns.SafeCall(UnitExists, unit)
    if not exists then
      return
    end
  end
  if type(UnitIsPlayer) == "function" then
    local isPlayer = ns.SafeCall(UnitIsPlayer, unit)
    if not isPlayer then
      return
    end
  end

  local name = ns.FullUnitName(unit)
  local level = ns.ReadUnitLevel(unit)
  if not name or not level then
    if name and not level then
      ns.Debug("Saw " .. name .. " on " .. tostring(unit) .. " but could not read a level.")
    end
    return
  end

  levelCache[name] = {
    level = level,
    seenAt = ns.Now(),
    unit = unit,
  }
  if ns.SaveLevel then
    ns.SaveLevel(name, level, unit)
  end
  if type(UnitClass) == "function" and ns.SaveClass then
    local _, classFile = ns.SafeCall(UnitClass, unit)
    if type(classFile) == "string" and classFile ~= "" then
      ns.SaveClass(name, classFile)
    end
  end

  -- Also remember the first word, but only as a weaker fallback key.
  -- Lookup still prefers the full name.
  local first = string.match(name, "^(%S+)")
  if first and first ~= name and not levelCache[first] then
    levelCache[first] = {
      level = level,
      seenAt = ns.Now(),
      unit = unit,
      weak = true,
    }
  end
end

-- Walk player, target, mouseover, focus, party, raid, and nameplates.
function ns.RememberVisibleUnits()
  ns.RememberUnit("player")
  ns.RememberUnit("target")
  ns.RememberUnit("mouseover")
  ns.RememberUnit("focus")

  local partyCount = 0
  if type(GetNumPartyMembers) == "function" then
    partyCount = ns.SafeCall(GetNumPartyMembers) or 0
  elseif type(GetNumSubgroupMembers) == "function" then
    partyCount = ns.SafeCall(GetNumSubgroupMembers) or 0
  end
  if type(partyCount) ~= "number" then
    partyCount = 0
  end
  for i = 1, partyCount do
    ns.RememberUnit("party" .. i)
  end

  local raidCount = 0
  if type(GetNumRaidMembers) == "function" then
    raidCount = ns.SafeCall(GetNumRaidMembers) or 0
  elseif type(IsInRaid) == "function" and ns.SafeCall(IsInRaid) and type(GetNumGroupMembers) == "function" then
    raidCount = ns.SafeCall(GetNumGroupMembers) or 0
  end
  if type(raidCount) ~= "number" then
    raidCount = 0
  end
  for i = 1, raidCount do
    ns.RememberUnit("raid" .. i)
  end

  for i = 1, 40 do
    ns.RememberUnit("nameplate" .. i)
  end
end

-- Find a cached level for a name from the duel result line.
-- Exact full-name match first. First-name match only if that cache entry is unique
-- enough: we stored a weak first-name key only when no other first name was cached.
function ns.LookupLevel(name)
  name = ns.NormalizeName(name)
  if not name then
    return nil, "empty name"
  end

  -- Refresh from whoever is visible right now, in case the moderator just targeted someone.
  ns.RememberVisibleUnits()

  local entry = levelCache[name]
  if entry and not entry.weak then
    return entry.level, "cache:" .. tostring(entry.unit)
  end

  -- First-name fallback only when exactly one full name in the cache starts
  -- with that first name. Two people named "Asha" must not share a level.
  local first = string.match(name, "^(%S+)")
  if first then
    local foundLevel, foundUnit, foundCount = nil, nil, 0
    for cachedName, cached in pairs(levelCache) do
      if not cached.weak then
        local cachedFirst = string.match(cachedName, "^(%S+)")
        if cachedFirst == first then
          foundCount = foundCount + 1
          foundLevel = cached.level
          foundUnit = cached.unit
        end
      end
    end
    if foundCount == 1 then
      return foundLevel, "cache-firstname:" .. tostring(foundUnit)
    end
  end

  -- Saved cache. A stored 60 stays valid because 60 is the level cap.
  -- A stored level below 60 is not trusted later: that player may have leveled.
  if ns.GetSavedLevel then
    local savedLevel, savedHow = ns.GetSavedLevel(name)
    if savedLevel == ns.REQUIRED_LEVEL then
      return savedLevel, savedHow
    end
  end

  if ns.QueueWhoLookup then
    ns.QueueWhoLookup(name)
  end

  return nil, "no visible unit matched this name"
end

-- Store a level learned from /who, then try pending duels again.
function ns.RememberWhoLevel(name, level)
  name = ns.NormalizeName(name)
  if not name or type(level) ~= "number" then
    return
  end
  levelCache[name] = {
    level = level,
    seenAt = ns.Now(),
    unit = "who",
  }
end

-- Decide whether a parsed duel may be saved.
-- Both levels must be known and both must fall in the same bracket.
-- Below 10 is never counted. Unknown level = do not count.
function ns.EvaluateDuel(winner, loser, outcome, winnerLevel, loserLevel, winnerHow, loserHow)
  if not winner or not loser then
    return false, "could not read both names from the result line"
  end
  if winner == loser then
    return false, "winner and loser resolved to the same name"
  end
  if not winnerLevel then
    return false, "could not determine " .. winner .. "'s level (" .. tostring(winnerHow) .. ")"
  end
  if not loserLevel then
    return false, "could not determine " .. loser .. "'s level (" .. tostring(loserHow) .. ")"
  end
  local bracket, reason = ns.SameBracket(winnerLevel, loserLevel)
  if not bracket then
    return false, reason or "different brackets"
  end
  if outcome ~= "knockout" and outcome ~= "fled" then
    return false, "unknown outcome type"
  end
  return true, "ok", bracket
end

-- Save one counted duel into DuelBookDB.duels.
function ns.SaveDuel(record)
  if not ns.db then
    ns.InitDB()
  end
  ns.db.duels[#ns.db.duels + 1] = record
end

-- Shared path for a real chat result and for /duelbook testduel.
-- isTest marks fake rows so they are easy to spot and delete.
function ns.ConsiderDuel(winner, loser, outcome, winnerLevel, loserLevel, winnerHow, loserHow, isTest)
  winner = ns.NormalizeName(winner)
  loser = ns.NormalizeName(loser)

  local ok, reason, bracket = ns.EvaluateDuel(winner, loser, outcome, winnerLevel, loserLevel, winnerHow, loserHow)
  if not ok then
    RememberSkip(reason, winner, loser, outcome)
    return false
  end

  local stamp, source = ns.Now()

  if not isTest
    and lastCounted
    and lastCounted.winner == winner
    and lastCounted.loser == loser
    and lastCounted.outcome == outcome
    and (stamp - lastCounted.serverTime) <= DUPLICATE_WINDOW then
    ns.Debug("Ignored a duplicate result line for the same duel.")
    return false
  end

  -- A reported copy of the same duel may already be saved. Merge, do not count twice.
  if not isTest and ns.FindMatchingDuel then
    local existing = ns.FindMatchingDuel(winner, loser, outcome, stamp)
    if existing then
      existing.localSeen = true
      existing.winnerLevel = winnerLevel
      existing.loserLevel = loserLevel
      if not existing.winnerClass then
        existing.winnerClass = ns.LookupClass(winner)
      end
      if not existing.loserClass then
        existing.loserClass = ns.LookupClass(loser)
      end
      if ns.MarkLocalDuel then
        ns.MarkLocalDuel(existing)
      end
      lastCounted = existing
      if ns.BroadcastDuel then
        ns.BroadcastDuel(existing)
      end
      if ns.OnLocalRatedDuel then
        ns.SafeHandler("rated local merge", ns.OnLocalRatedDuel, existing)
      end
      ns.Notify("Merged a local result with a duel that was already reported.", "duel")
      return true
    end
  end

  local record = {
    winner = winner,
    loser = loser,
    outcome = outcome,
    serverTime = stamp,
    timeSource = source,
    winnerLevel = winnerLevel,
    loserLevel = loserLevel,
    winnerClass = ns.LookupClass(winner),
    loserClass = ns.LookupClass(loser),
    bracket = bracket,
    pvpSeason = ns.GetCurrentSeasonId and ns.GetCurrentSeasonId() or (ns.SEASON_ID or 1),
    -- isTest marks a fake /duelbook testduel row. Those never change ratings.
    isTest = isTest and true or false,
    -- While the test season flag is on, every saved duel is stamped as test.
    test = ns.TEST_SEASON and true or false,
    season = ns.TEST_SEASON and (ns.TEST_SEASON_TAG or "alpha") or "release",
    localSeen = not isTest,
    reported = false,
    confirm = "local",
  }
  if ns.MakeDuelId then
    record.id = ns.MakeDuelId(winner, loser, outcome, stamp)
  else
    record.id = tostring(winner) .. ":" .. tostring(loser) .. ":" .. tostring(outcome) .. ":" .. tostring(stamp)
  end
  ns.SaveDuel(record)
  lastCounted = record
  local rankBefore
  if ns.PlayerLadderRank then
    rankBefore = ns.PlayerLadderRank(bracket)
  end
  -- Step 3: update Elo ratings for real counted duels. TEST rows are ignored there.
  if ns.ApplyRatedDuel then
    ns.ApplyRatedDuel(record)
  end
  if ns.AnnounceRecordedDuel then
    ns.SafeHandler("duel toast", ns.AnnounceRecordedDuel, record, rankBefore)
  end
  if not isTest and ns.BroadcastDuel then
    ns.BroadcastDuel(record)
  end
  if not isTest and ns.OnLocalRatedDuel then
    ns.SafeHandler("rated local", ns.OnLocalRatedDuel, record)
  end

  local tag = ""
  if record.isTest then
    tag = " [TEST]"
  end
  local bracketLabel = ns.BracketLabel and ns.BracketLabel(bracket) or tostring(bracket)
  ns.Notify("Counted" .. tag .. " " .. outcome .. ": " .. winner .. " (" .. winnerLevel .. ") beat " .. loser .. " (" .. loserLevel .. ") in " .. bracketLabel .. ".", "duel")
  ns.Notify("Saved as duel #" .. tostring(#ns.db.duels) .. " at " .. ns.FormatTime(stamp) .. ".", "duel")
  return true
end

-- A CHAT_MSG_SYSTEM line arrived. If it is a duel result, try to count it.
function ns.OnSystemChat(text)
  if ns.IsSecret(text) then
    ns.Debug("System chat text was hidden by the client, so this line was skipped.")
    return
  end
  if type(text) ~= "string" then
    return
  end

  local winner, loser, outcome = ns.ParseDuelMessage(text)
  if not winner then
    return
  end

  ns.Debug("Parsed duel line: winner=" .. winner .. " loser=" .. loser .. " outcome=" .. outcome)

  if ns.OnCapturedLeagueDuel then
    local okLeague, leagueMatched = pcall(ns.OnCapturedLeagueDuel, winner, loser, outcome)
    if not okLeague then
      ns.LogEvent("error", "league capture: " .. tostring(leagueMatched))
    elseif leagueMatched then
      return
    end
  end

  local winnerLevel, winnerHow = ns.LookupLevel(winner)
  local loserLevel, loserHow = ns.LookupLevel(loser)

  -- A known level below 10 cannot become valid later. Ignore now.
  -- Two known levels in different brackets are also ignored now.
  if (winnerLevel and not ns.BracketForLevel(winnerLevel))
    or (loserLevel and not ns.BracketForLevel(loserLevel)) then
    if ns.RecordIgnoredDuel then
      ns.RecordIgnoredDuel(winner, loser, outcome, "below level 10")
    end
    ns.ConsiderDuel(winner, loser, outcome, winnerLevel, loserLevel, winnerHow, loserHow, false)
    return
  end
  if winnerLevel and loserLevel then
    local same, why = ns.SameBracket(winnerLevel, loserLevel)
    if not same then
      if ns.RecordIgnoredDuel then
        ns.RecordIgnoredDuel(winner, loser, outcome, why or "different brackets")
      end
      ns.ConsiderDuel(winner, loser, outcome, winnerLevel, loserLevel, winnerHow, loserHow, false)
      return
    end
  end

  -- If a level is still unknown, wait instead of throwing the duel away.
  if not winnerLevel or not loserLevel then
    if ns.AddPendingDuel then
      ns.AddPendingDuel(winner, loser, outcome)
    else
      ns.ConsiderDuel(winner, loser, outcome, winnerLevel, loserLevel, winnerHow, loserHow, false)
    end
    return
  end

  ns.ConsiderDuel(winner, loser, outcome, winnerLevel, loserLevel, winnerHow, loserHow, false)
end

-- Insert a fake duel so step 2 can be tested without a second player.
-- testduel           -> 60/60 knockout, marked TEST
-- testduel fled      -> 60/60 fled, marked TEST
-- testduel 25        -> 25/25 knockout in 20-29, marked TEST, never counted
-- testduel under60   -> 60 vs 42, must be ignored
function ns.InsertTestDuel(kind)
  kind = string.lower(kind or "")
  kind = string.gsub(kind, "^%s+", "")
  kind = string.gsub(kind, "%s+$", "")

  if kind == "" or kind == "knockout" then
    ns.ConsiderDuel("Test Winner", "Test Loser", "knockout", 60, 60, "testduel", "testduel", true)
    return
  end
  if kind == "fled" or kind == "retreat" then
    ns.ConsiderDuel("Test Winner", "Test Fleer", "fled", 60, 60, "testduel", "testduel", true)
    return
  end
  if kind == "under60" or kind == "low" then
    ns.Print("Test: offering a fake duel where one player is level 42. It must be ignored.")
    ns.ConsiderDuel("Test Sixty", "Test Lowbie", "knockout", 60, 42, "testduel", "testduel", true)
    return
  end
  local level = tonumber(kind)
  if level then
    if not ns.BracketForLevel(level) then
      ns.Print("Test level must be 10 or higher.")
      return
    end
    ns.ConsiderDuel("Test Winner", "Test Loser", "knockout", level, level, "testduel", "testduel", true)
    return
  end

  ns.Print("Usage: /duelbook testduel    or    testduel fled    or    testduel 25    or    testduel under60")
end

-- Print the newest saved duels. Default is the last 10 in the player's own bracket.
-- /duelbook list 20 keeps only the 20-29 bracket. /duelbook list all shows every bracket.
function ns.ListRecentDuels(rest)
  if not ns.db then
    ns.InitDB()
  end
  rest = rest or ""
  rest = string.gsub(rest, "^%s+", "")
  rest = string.gsub(rest, "%s+$", "")

  local bracket
  if rest == "" then
    bracket = ns.PlayerBracket and ns.PlayerBracket() or 60
  elseif string.lower(rest) == "all" then
    bracket = nil
  else
    bracket = ns.ParseBracketArg and ns.ParseBracketArg(rest) or nil
    if not bracket then
      ns.Print("Usage: /duelbook list    or    /duelbook list 20")
      return
    end
  end

  local duels = ns.db.duels or {}
  local matched = {}
  for i = 1, #duels do
    local d = duels[i]
    local duelBracket = (ns.DuelBracket and ns.DuelBracket(d)) or tonumber(d and d.bracket) or 60
    if not bracket or duelBracket == bracket then
      matched[#matched + 1] = { index = i, duel = d }
    end
  end
  local total = #matched
  if total == 0 then
    if bracket then
      ns.Print("No duels saved in " .. ns.BracketLabel(bracket) .. ".")
    else
      ns.Print("No duels saved yet.")
    end
    return
  end

  local want = 10
  local first = total - want + 1
  if first < 1 then
    first = 1
  end

  local label = bracket and (" in " .. ns.BracketLabel(bracket)) or ""
  ns.Print("Saved duels " .. first .. "-" .. total .. " of " .. total .. label .. ":")
  for i = first, total do
    local row = matched[i]
    local d = row.duel
    local tag = ""
    if d.isTest then
      tag = " [TEST]"
    end
    local duelBracket = (ns.DuelBracket and ns.DuelBracket(d)) or d.bracket or 60
    ns.Print(string.format(
      "  #%d%s %s: %s (%s) beat %s (%s) [%s] at %s",
      row.index,
      tag,
      tostring(d.outcome),
      tostring(d.winner),
      tostring(d.winnerLevel),
      tostring(d.loser),
      tostring(d.loserLevel),
      ns.BracketLabel(duelBracket),
      ns.FormatTime(d.serverTime)
    ))
  end
end

-- Print ignored duels from this session.
function ns.ListRecentSkips()
  local saved = ns.db and ns.db.ignoredDuels or {}
  if #recentSkips == 0 and #saved == 0 then
    ns.Print("No ignored duels recorded this session.")
    return
  end
  if #recentSkips > 0 then
    ns.Print("Ignored duels this session:")
    for i = 1, #recentSkips do
      local s = recentSkips[i]
      ns.Print("  " .. tostring(s.winner) .. " vs " .. tostring(s.loser)
        .. " [" .. tostring(s.outcome) .. "]: " .. tostring(s.reason))
    end
  end
  if #saved > 0 then
    ns.Print("Saved ignored duels:")
    local first = #saved - 9
    if first < 1 then
      first = 1
    end
    for i = first, #saved do
      local s = saved[i]
      ns.Print("  " .. tostring(s.winner) .. " vs " .. tostring(s.loser)
        .. " [" .. tostring(s.outcome) .. "]: " .. tostring(s.reason))
    end
  end
end

-- Remove only rows marked isTest. Real captured duels stay.
function ns.ClearTestDuels()
  if not ns.db then
    ns.InitDB()
  end
  local kept = {}
  local removed = 0
  for i = 1, #ns.db.duels do
    local d = ns.db.duels[i]
    if d.isTest then
      removed = removed + 1
    else
      kept[#kept + 1] = d
    end
  end
  ns.db.duels = kept
  ns.Print("Removed " .. removed .. " TEST duel(s). Real duels left: " .. #kept .. ".")
end

-- Print whether each expected global exists, and the value if it does.
-- The owner should run /duelbook debug once in the Forever client and compare.
function ns.PrintGlobalChecks()
  ns.Print("Client string check (needed for duel capture):")

  local function ReportGlobal(name)
    local value = _G[name]
    if type(value) == "string" then
      ns.Print("  " .. name .. " EXISTS = " .. string.format("%q", value))
    elseif value == nil then
      ns.Print("  " .. name .. " is MISSING")
    else
      ns.Print("  " .. name .. " exists but is a " .. type(value) .. ", not text")
    end
  end

  -- Names from the original notes, plus the names research found on real clients.
  ReportGlobal("DUEL_WINNER_KNOCKED_OUT")
  ReportGlobal("DUEL_WINNER_KNOCKOUT")
  ReportGlobal("DUEL_WINNER_RETREAT")
  ReportGlobal("DUEL_REQUESTED")
  ReportGlobal("DUEL_COUNTDOWN")

  if type(GetServerTime) == "function" then
    local stamp = ns.SafeCall(GetServerTime)
    ns.Print("  GetServerTime EXISTS, sample = " .. tostring(stamp))
  else
    ns.Print("  GetServerTime is MISSING. DuelBook will fall back to time() (this computer's clock).")
  end

  if type(GetBuildInfo) == "function" then
    local version, build, _, toc = GetBuildInfo()
    ns.Print("  GetBuildInfo = " .. tostring(version) .. " build " .. tostring(build) .. " interface " .. tostring(toc))
  end

  ns.BuildDuelPatterns()
  if #duelPatterns == 0 then
    ns.Print("  No duel result patterns could be built. Capture will not work until the strings exist.")
  else
    for i = 1, #duelPatterns do
      local info = duelPatterns[i]
      ns.Print("  pattern " .. info.outcome .. " from " .. info.source .. " = " .. info.pattern)
    end
  end

  local playerName = ns.FullUnitName("player")
  local playerLevel = ns.ReadUnitLevel("player")
  ns.Print("  You are " .. tostring(playerName) .. ", level " .. tostring(playerLevel) .. ".")
end

-- Register the events step 2 needs. Safe to call more than once.
function ns.InitCapture()
  if captureReady then
    return
  end
  captureReady = true

  ns.BuildDuelPatterns()

  local frame = ns.frame
  if not frame then
    frame = CreateFrame("Frame")
    ns.frame = frame
  end

  -- RegisterEvent throws on unknown events in some Forever builds, so wrap it.
  local function Listen(event)
    local ok, err = pcall(frame.RegisterEvent, frame, event)
    if not ok then
      ns.Debug("Could not listen for " .. event .. ": " .. tostring(err))
    end
  end

  Listen("CHAT_MSG_SYSTEM")
  Listen("PLAYER_TARGET_CHANGED")
  Listen("UPDATE_MOUSEOVER_UNIT")
  Listen("PLAYER_FOCUS_CHANGED")
  Listen("GROUP_ROSTER_UPDATE")
  Listen("PARTY_MEMBERS_CHANGED")
  Listen("RAID_ROSTER_UPDATE")
  Listen("NAME_PLATE_UNIT_ADDED")
  Listen("DUEL_REQUESTED")
  Listen("DUEL_FINISHED")
  Listen("PLAYER_LEVEL_UP")

  -- Core.lua owns the frame's OnEvent script and forwards leftover events here.
  -- That avoids HookScript, which older classic clients do not have.
  function ns.HandleCaptureEvent(event, arg1)
    if event == "CHAT_MSG_SYSTEM" then
      ns.OnSystemChat(arg1)
    elseif event == "PLAYER_LEVEL_UP" then
      ns.RememberVisibleUnits()
      if ns.OnPlayerLevelUp then
        ns.OnPlayerLevelUp()
      end
    elseif event == "PLAYER_TARGET_CHANGED"
      or event == "UPDATE_MOUSEOVER_UNIT"
      or event == "PLAYER_FOCUS_CHANGED"
      or event == "GROUP_ROSTER_UPDATE"
      or event == "PARTY_MEMBERS_CHANGED"
      or event == "RAID_ROSTER_UPDATE" then
      ns.RememberVisibleUnits()
    elseif event == "DUEL_FINISHED" then
      ns.duelInProgress = false
      ns.RememberVisibleUnits()
      if ns.prunePending and ns.PruneSavedData then
        ns.PruneSavedData("after duel")
      end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
      ns.RememberUnit(arg1)
    elseif event == "DUEL_REQUESTED" then
      -- This event fires for the challenged player. arg1 is the challenger name
      -- on some clients; target/player levels are refreshed either way.
      ns.duelInProgress = true
      ns.RememberVisibleUnits()
      if type(arg1) == "string" and not ns.IsSecret(arg1) then
        ns.Debug("Duel requested by " .. arg1)
      end
    end
  end

  if #duelPatterns == 0 then
    ns.Notify("Duel result strings were not found. Type /duelbook debug.", "warn")
  end
end

-- Keep a quiet unused-name guard so luacheck knows addonName is intentional.
ns._captureAddonName = addonName
