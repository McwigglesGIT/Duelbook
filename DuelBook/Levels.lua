-- DuelBook Levels.lua
-- Step 4: learn player levels without asking the moderator to target everyone.
--
-- Order:
--   1. visible units (player, target, mouseover, party, raid, nameplates)
--   2. session cache and saved cache
--   3. a quiet, rate-limited /who lookup
--
-- If a level is still unknown when a duel ends, the duel waits in a pending
-- list for up to 5 minutes.

local addonName, ns = ...

local WHO_INTERVAL = 5
local PENDING_SECONDS = 300

local whoQueue = {}
local whoQueued = {}
local lastWhoAt = 0
local whoBusy = false
local currentWhoName = nil
local levelsReady = false
local ticker = 0

ns.whoStatus = {
  sendWho = false,
  setWhoToUI = false,
  friendListSendWho = false,
  lastError = "",
  needsClick = false,
  lastQuery = "",
  lastResult = "",
  chatFilter = false,
  friendsUnregistered = false,
}

local whoFilterOn = false
local friendsWhoHeld = false

-- Save a learned level in the session cache and in SavedVariables.
function ns.SaveLevel(name, level, source)
  name = ns.NormalizeName and ns.NormalizeName(name) or name
  if not name or type(level) ~= "number" or level < 1 then
    return
  end
  if not ns.db then
    ns.InitDB()
  end
  if type(ns.db.levelCache) ~= "table" then
    ns.db.levelCache = {}
  end
  ns.db.levelCache[name] = {
    level = level,
    savedAt = ns.Now(),
    source = source or "unknown",
  }
end

-- Read a saved level. A saved 60 stays valid because 60 is the cap.
-- A saved level below 60 is used only as a hint; a fresh lookup can replace it.
function ns.GetSavedLevel(name)
  name = ns.NormalizeName and ns.NormalizeName(name) or name
  if not name or not ns.db or type(ns.db.levelCache) ~= "table" then
    return nil
  end
  local row = ns.db.levelCache[name]
  if type(row) ~= "table" or type(row.level) ~= "number" then
    return nil
  end
  if row.level == ns.REQUIRED_LEVEL then
    return row.level, "saved-60"
  end
  return row.level, "saved"
end

-- Add a name to the /who queue if it is not already waiting.
function ns.QueueWhoLookup(name)
  name = ns.NormalizeName and ns.NormalizeName(name) or name
  if not name or whoQueued[name] then
    return
  end
  whoQueued[name] = true
  whoQueue[#whoQueue + 1] = name
end

-- Seconds used for the 5-second /who gap. GetTime is preferred.
local function WhoClock()
  if type(GetTime) == "function" then
    local t = ns.SafeCall(GetTime)
    if type(t) == "number" then
      return t
    end
  end
  return ns.Now()
end

-- True when this client looks like it needs a hardware click before /who works.
local function LooksBlocked(err)
  err = string.lower(tostring(err or ""))
  if string.find(err, "blocked", 1, true) then
    return true
  end
  if string.find(err, "hardware", 1, true) then
    return true
  end
  if string.find(err, "protected", 1, true) then
    return true
  end
  return false
end

-- Hide system-chat /who lines while our own quiet lookup is in flight.
local function WhoChatFilter(_, _, message)
  if not whoFilterOn then
    return false
  end
  if type(message) ~= "string" then
    return false
  end
  if ns.IsSecret and ns.IsSecret(message) then
    return false
  end
  local lower = string.lower(message)
  if string.find(lower, "players found", 1, true) then
    return true
  end
  if string.find(lower, "player found", 1, true) then
    return true
  end
  if string.find(lower, "no players found", 1, true) then
    return true
  end
  if currentWhoName and string.find(message, currentWhoName, 1, true) then
    return true
  end
  return false
end

local function InstallWhoChatFilter()
  if ns.whoStatus.chatFilter then
    return
  end
  if type(ChatFrame_AddMessageEventFilter) == "function" then
    local ok = pcall(ChatFrame_AddMessageEventFilter, "CHAT_MSG_SYSTEM", WhoChatFilter)
    ns.whoStatus.chatFilter = ok and true or false
  end
end

-- Keep the Who window from popping up for our lookup, without hiding a
-- Friends window the player already opened.
local function HoldFriendsWho()
  if friendsWhoHeld then
    return
  end
  if FriendsFrame and type(FriendsFrame.UnregisterEvent) == "function" then
    local ok = pcall(FriendsFrame.UnregisterEvent, FriendsFrame, "WHO_LIST_UPDATE")
    if ok then
      friendsWhoHeld = true
      ns.whoStatus.friendsUnregistered = true
    end
  end
end

local function ReleaseFriendsWho()
  whoFilterOn = false
  if not friendsWhoHeld then
    return
  end
  friendsWhoHeld = false
  if FriendsFrame and type(FriendsFrame.RegisterEvent) == "function" then
    pcall(FriendsFrame.RegisterEvent, FriendsFrame, "WHO_LIST_UPDATE")
  end
end

-- Exact-name query when the client accepts n-"Name".
local function WhoQueryText(name)
  if string.find(name, " ", 1, true) then
    return 'n-"' .. name .. '"'
  end
  return 'n-"' .. name .. '"'
end

-- Send one /who query. Never throws. Avoids opening the Who window when possible.
local function SendWhoQuery(name)
  ns.whoStatus.lastQuery = name
  ns.whoStatus.lastError = ""
  whoFilterOn = true
  InstallWhoChatFilter()
  HoldFriendsWho()

  -- 1 sends results to WHO_LIST_UPDATE / the who list, not the chat frame.
  if type(SetWhoToUI) == "function" then
    ns.whoStatus.setWhoToUI = true
    pcall(SetWhoToUI, 1)
  elseif C_FriendList and type(C_FriendList.SetWhoToUi) == "function" then
    pcall(C_FriendList.SetWhoToUi, true)
  end

  local query = WhoQueryText(name)

  if type(SendWho) == "function" then
    ns.whoStatus.sendWho = true
    local ok, err = pcall(SendWho, query)
    if ok then
      return true
    end
    ns.whoStatus.lastError = tostring(err)
    if LooksBlocked(err) then
      ns.whoStatus.needsClick = true
    end
    ReleaseFriendsWho()
    return false
  end

  -- Guarded modern fallback. Not required, and never used unless SendWho is missing.
  if C_FriendList and type(C_FriendList.SendWho) == "function" then
    ns.whoStatus.friendListSendWho = true
    local ok, err = pcall(C_FriendList.SendWho, query)
    if ok then
      return true
    end
    ns.whoStatus.lastError = tostring(err)
    if LooksBlocked(err) then
      ns.whoStatus.needsClick = true
    end
    ReleaseFriendsWho()
    return false
  end

  ns.whoStatus.lastError = "SendWho is missing"
  ReleaseFriendsWho()
  return false
end

-- Start the next queued /who if 5 seconds have passed.
function ns.PumpWhoQueue(fromClick)
  if whoBusy then
    return
  end
  if #whoQueue == 0 then
    return
  end
  if ns.whoStatus.needsClick and not fromClick then
    return
  end

  local now = WhoClock()
  if (now - lastWhoAt) < WHO_INTERVAL then
    return
  end

  local name = table.remove(whoQueue, 1)
  whoQueued[name] = nil
  currentWhoName = name
  whoBusy = true
  lastWhoAt = now

  local sent = SendWhoQuery(name)
  if not sent then
    whoBusy = false
    currentWhoName = nil
    -- Put the name back if a click might make the query work later.
    if ns.whoStatus.needsClick then
      ns.QueueWhoLookup(name)
    end
  end
end

-- Called from a DuelBook window click so a hardware-restricted /who can run.
function ns.RunQueuedWhoFromClick()
  ns.PumpWhoQueue(true)
end

-- Read one who-list row. Classic GetWhoInfo returns values; some clients return a table.
local function ReadWhoRow(index)
  local whoName, whoLevel, whoClass
  if type(GetWhoInfo) == "function" then
    -- SafeCall only keeps four returns. Who rows need the fifth value (class).
    local ok, a, b, c, _, e = pcall(GetWhoInfo, index)
    if ok and not (ns.IsSecret and (ns.IsSecret(a) or ns.IsSecret(c))) then
      if type(a) == "table" then
        whoName = a.fullName or a.name
        whoLevel = a.level
        whoClass = a.filename or a.classFile or a.classStr
      else
        -- Classic GetWhoInfo: name, guild, level, race, class
        whoName = a
        whoLevel = c
        whoClass = e
        if type(whoLevel) ~= "number" and type(b) == "number" then
          whoLevel = b
        end
      end
    end
  elseif C_FriendList and type(C_FriendList.GetWhoInfo) == "function" then
    local info = ns.SafeCall(C_FriendList.GetWhoInfo, index)
    if type(info) == "table" then
      whoName = info.fullName or info.name
      whoLevel = info.level
      whoClass = info.filename or info.classFile or info.classStr
    end
  end
  return whoName, whoLevel, whoClass
end

-- Read /who results from the who-list API, not from chat.
local function ReadWhoResults()
  local count = 0
  if type(GetNumWhoResults) == "function" then
    count = ns.SafeCall(GetNumWhoResults) or 0
  elseif C_FriendList and type(C_FriendList.GetNumWhoResults) == "function" then
    count = ns.SafeCall(C_FriendList.GetNumWhoResults) or 0
  end
  if type(count) ~= "number" then
    count = 0
  end

  local wanted = currentWhoName
  local matchedWanted = false

  for i = 1, count do
    local whoName, whoLevel, whoClass = ReadWhoRow(i)
    whoName = ns.NormalizeName and ns.NormalizeName(whoName) or whoName
    if whoName and type(whoLevel) == "number" and whoLevel > 0 then
      ns.SaveLevel(whoName, whoLevel, "who")
      ns.whoStatus.lastResult = whoName .. " = " .. tostring(whoLevel)
      if ns.RememberWhoLevel then
        ns.RememberWhoLevel(whoName, whoLevel)
      end
      if whoClass and ns.SaveClass then
        ns.SaveClass(whoName, whoClass)
      end
      if wanted and whoName == wanted then
        matchedWanted = true
      end
    end
  end

  -- One result for an exact-name query is that player, even if the API
  -- returned only a first name.
  if wanted and not matchedWanted and count == 1 then
    local _, whoLevel, whoClass = ReadWhoRow(1)
    if type(whoLevel) == "number" and whoLevel > 0 then
      ns.SaveLevel(wanted, whoLevel, "who")
      if ns.RememberWhoLevel then
        ns.RememberWhoLevel(wanted, whoLevel)
      end
      if whoClass and ns.SaveClass then
        ns.SaveClass(wanted, whoClass)
      end
      ns.whoStatus.lastResult = wanted .. " = " .. tostring(whoLevel)
      matchedWanted = true
    end
  end

  if wanted and not matchedWanted then
    ns.whoStatus.lastResult = wanted .. " = not found"
  end
end

-- Add a duel to the pending list when a level is still unknown.
function ns.AddPendingDuel(winner, loser, outcome)
  if not ns.db then
    ns.InitDB()
  end
  if type(ns.db.pendingDuels) ~= "table" then
    ns.db.pendingDuels = {}
  end
  ns.db.pendingDuels[#ns.db.pendingDuels + 1] = {
    winner = winner,
    loser = loser,
    outcome = outcome,
    queuedAt = ns.Now(),
    sawWinner = false,
    sawLoser = false,
  }
  ns.QueueWhoLookup(winner)
  ns.QueueWhoLookup(loser)
  ns.Notify("Waiting for levels: " .. winner .. " vs " .. loser .. ". The duel will count if both are 60.", "info")
end

-- Save an ignored duel with one of the three step 4 reasons.
function ns.RecordIgnoredDuel(winner, loser, outcome, reason)
  if not ns.db then
    ns.InitDB()
  end
  if type(ns.db.ignoredDuels) ~= "table" then
    ns.db.ignoredDuels = {}
  end
  ns.db.ignoredDuels[#ns.db.ignoredDuels + 1] = {
    winner = winner,
    loser = loser,
    outcome = outcome,
    reason = reason,
    when = ns.Now(),
  }
  while #ns.db.ignoredDuels > 50 do
    table.remove(ns.db.ignoredDuels, 1)
  end
end

-- Try to finish pending duels now that a level may have arrived.
function ns.ResolvePendingDuels()
  if not ns.db or type(ns.db.pendingDuels) ~= "table" then
    return
  end
  if not ns.LookupLevel or not ns.ConsiderDuel then
    return
  end

  local kept = {}
  local now = ns.Now()
  for i = 1, #ns.db.pendingDuels do
    local pending = ns.db.pendingDuels[i]
    local winnerLevel = ns.LookupLevel(pending.winner)
    local loserLevel = ns.LookupLevel(pending.loser)
    if winnerLevel then
      pending.sawWinner = true
    end
    if loserLevel then
      pending.sawLoser = true
    end

    if winnerLevel and loserLevel then
      local bracket, reason = ns.SameBracket(winnerLevel, loserLevel)
      if bracket then
        ns.ConsiderDuel(pending.winner, pending.loser, pending.outcome, winnerLevel, loserLevel, "pending", "pending", false)
      else
        reason = reason or "different brackets"
        ns.RecordIgnoredDuel(pending.winner, pending.loser, pending.outcome, reason)
        ns.Notify("Ignored a duel (" .. pending.winner .. " vs " .. pending.loser .. "). " .. reason
          .. " (saw " .. pending.winner .. " " .. winnerLevel .. ", " .. pending.loser .. " " .. loserLevel .. ")", "warn")
        if ns.AnnounceSkippedDuel then
          ns.AnnounceSkippedDuel(pending.winner, pending.loser, reason)
        end
      end
    elseif (now - (pending.queuedAt or now)) >= PENDING_SECONDS then
      local reason = "unknown level"
      if not pending.sawWinner and not pending.sawLoser then
        reason = "duelist out of range"
      end
      ns.RecordIgnoredDuel(pending.winner, pending.loser, pending.outcome, reason)
      ns.Notify("Ignored a duel (" .. pending.winner .. " vs " .. pending.loser .. "). " .. reason, "warn")
      if ns.AnnounceSkippedDuel then
        ns.AnnounceSkippedDuel(pending.winner, pending.loser, reason)
      end
    else
      kept[#kept + 1] = pending
    end
  end
  ns.db.pendingDuels = kept
end

function ns.ListPendingDuels()
  local list = ns.db and ns.db.pendingDuels or {}
  if #list == 0 then
    ns.Print("No duels are waiting for a level.")
    return
  end
  ns.Print("Pending duels:")
  for i = 1, #list do
    local p = list[i]
    ns.Print("  " .. tostring(p.winner) .. " vs " .. tostring(p.loser) .. " [" .. tostring(p.outcome) .. "]")
  end
end

function ns.PrintWhoDebug()
  ns.Print("Who lookup check:")
  ns.Print("  SendWho exists: " .. tostring(type(SendWho) == "function"))
  ns.Print("  SetWhoToUI exists: " .. tostring(type(SetWhoToUI) == "function"))
  local friendWho = C_FriendList and type(C_FriendList.SendWho) == "function"
  ns.Print("  C_FriendList.SendWho exists: " .. tostring(friendWho and true or false))
  ns.Print("  needs a click: " .. tostring(ns.whoStatus.needsClick))
  ns.Print("  last query: " .. tostring(ns.whoStatus.lastQuery))
  ns.Print("  last result: " .. tostring(ns.whoStatus.lastResult))
  ns.Print("  chat filter installed: " .. tostring(ns.whoStatus.chatFilter))
  if ns.whoStatus.lastError ~= "" then
    ns.Print("  last error: " .. ns.whoStatus.lastError)
  end
  if ns.whoStatus.needsClick then
    ns.Print("  /who looks blocked until a click. Open the DuelBook window and click it to send the next queued lookup.")
  elseif type(SendWho) ~= "function" and not (C_FriendList and type(C_FriendList.SendWho) == "function") then
    ns.Print("  /who lookups cannot run: no SendWho API on this client.")
  else
    ns.Print("  /who lookups are available. A live client test still has to confirm they stay quiet.")
  end
end

function ns.HandleLevelEvent(event)
  if event == "WHO_LIST_UPDATE" then
    ReadWhoResults()
    whoBusy = false
    currentWhoName = nil
    ReleaseFriendsWho()
    ns.ResolvePendingDuels()
  end
end

function ns.InitLevels()
  if levelsReady then
    return
  end
  levelsReady = true

  local frame = ns.frame
  if not frame then
    return
  end

  local function Listen(event)
    pcall(frame.RegisterEvent, frame, event)
  end
  Listen("WHO_LIST_UPDATE")

  -- OnUpdate timer: no C_Timer. Checks the who queue and pending timeout.
  frame:SetScript("OnUpdate", function(_, elapsed)
    ticker = ticker + (elapsed or 0)
    if ticker < 1 then
      return
    end
    ticker = 0
    ns.PumpWhoQueue(false)
    ns.ResolvePendingDuels()
    if whoBusy and currentWhoName and (WhoClock() - lastWhoAt) > 8 then
      -- The who reply never arrived. Free the queue so later names can run.
      local missed = currentWhoName
      whoBusy = false
      currentWhoName = nil
      ReleaseFriendsWho()
      ns.QueueWhoLookup(missed)
    end
    if ns.TickCommTest then
      ns.TickCommTest()
    end
    if ns.TickShare then
      ns.TickShare()
    end
    if ns.TickRated then
      ns.SafeHandler("rated tick", ns.TickRated)
    end
  end)
end

ns._levelsAddonName = addonName
