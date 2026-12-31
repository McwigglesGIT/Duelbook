-- DuelBook Store.lua
-- 0.7.5 save safety and storage caps.
-- Prune on login and after a rebuild. Never prune mid-combat or during a duel.
-- This file does not move gold or open a trade window.

local addonName, ns = ...

ns.MAX_DUELS = 3000
ns.LEVEL_CACHE_MAX = 5000
ns.LEVEL_CACHE_DAYS = 30
ns.SEEN_SHARE_MAX = 400
ns.RATING_SNAPSHOT_MAX = 3

local function Now()
  return ns.Now and ns.Now() or 0
end

function ns.StoreBusy()
  if ns.duelInProgress then
    return true
  end
  if type(InCombatLockdown) == "function" then
    local ok, locked = pcall(InCombatLockdown)
    if ok and locked then
      return true
    end
  end
  if type(UnitAffectingCombat) == "function" then
    local ok, fighting = pcall(UnitAffectingCombat, "player")
    if ok and fighting then
      return true
    end
  end
  return false
end

local function CountKeys(tbl)
  local n = 0
  if type(tbl) ~= "table" then
    return 0
  end
  for _ in pairs(tbl) do
    n = n + 1
  end
  return n
end

-- Rough SavedVariables size. Walks tables and adds string and number text.
function ns.EstimateSaveSize(value, seen)
  seen = seen or {}
  local kind = type(value)
  if kind == "string" then
    return string.len(value) + 2
  end
  if kind == "number" or kind == "boolean" then
    return string.len(tostring(value))
  end
  if kind ~= "table" or seen[value] then
    return 0
  end
  seen[value] = true
  local total = 2
  for key, child in pairs(value) do
    total = total + ns.EstimateSaveSize(key, seen) + ns.EstimateSaveSize(child, seen) + 2
  end
  return total
end

function ns.PrintSaveStats()
  if not ns.db then
    ns.InitDB()
  end
  local db = ns.db
  ns.Print("Saved tables:")
  ns.Print("  duels: " .. tostring(#(db.duels or {})) .. " / " .. tostring(ns.MAX_DUELS))
  ns.Print("  level cache: " .. tostring(CountKeys(db.levelCache)) .. " / " .. tostring(ns.LEVEL_CACHE_MAX))
  ns.Print("  seen share: " .. tostring(CountKeys(db.seenShare)) .. " / " .. tostring(ns.SEEN_SHARE_MAX))
  ns.Print("  notifications: " .. tostring(#(db.notifications or {})) .. " / " .. tostring(ns.NOTIFICATION_MAX or 100))
  ns.Print("  event log: " .. tostring(#(db.eventLog or {})) .. " / " .. tostring(ns.EVENT_LOG_MAX or 200))
  ns.Print("  rating snapshots: " .. tostring(#(db.ratingSnapshots or {})) .. " / " .. tostring(ns.RATING_SNAPSHOT_MAX))
  ns.Print("  leagues: " .. tostring(CountKeys(db.leagues and db.leagues.byId)) .. " / " .. tostring(ns.MAX_LEAGUES or 10))
  ns.Print("  archived seasons: " .. tostring(CountKeys(db.seasons)))
  ns.Print("  estimated save size: " .. tostring(ns.EstimateSaveSize(db)) .. " bytes")
end

local function PruneLevelCache()
  local cache = ns.db.levelCache
  if type(cache) ~= "table" then
    ns.db.levelCache = {}
    return 0
  end
  local cutoff = Now() - ((ns.LEVEL_CACHE_DAYS or 30) * 86400)
  local removed = 0
  local rows = {}
  for name, row in pairs(cache) do
    local stamp = 0
    if type(row) == "table" then
      stamp = tonumber(row.savedAt) or 0
    end
    if stamp > 0 and stamp < cutoff then
      cache[name] = nil
      removed = removed + 1
    else
      rows[#rows + 1] = { name = name, stamp = stamp }
    end
  end
  local maxKeep = ns.LEVEL_CACHE_MAX or 5000
  if #rows > maxKeep then
    table.sort(rows, function(a, b)
      return a.stamp < b.stamp
    end)
    local drop = #rows - maxKeep
    for i = 1, drop do
      cache[rows[i].name] = nil
      removed = removed + 1
    end
  end
  return removed
end

local function PruneSeenShare()
  local seen = ns.db.seenShare
  if type(seen) ~= "table" then
    ns.db.seenShare = {}
    return 0
  end
  local cutoff = Now() - 600
  local removed = 0
  local rows = {}
  for key, stamp in pairs(seen) do
    stamp = tonumber(stamp) or 0
    if stamp < cutoff then
      seen[key] = nil
      removed = removed + 1
    else
      rows[#rows + 1] = { key = key, stamp = stamp }
    end
  end
  local maxKeep = ns.SEEN_SHARE_MAX or 400
  if #rows > maxKeep then
    table.sort(rows, function(a, b)
      return a.stamp < b.stamp
    end)
    local drop = #rows - maxKeep
    for i = 1, drop do
      seen[rows[i].key] = nil
      removed = removed + 1
    end
  end
  return removed
end

local function CapList(list, maxKeep)
  if type(list) ~= "table" then
    return 0
  end
  local removed = 0
  while #list > maxKeep do
    table.remove(list, 1)
    removed = removed + 1
  end
  return removed
end

-- Drop the oldest duels after folding them into the rating base.
-- Returns how many duel rows were removed.
function ns.PruneDuelHistory()
  if not ns.db then
    ns.InitDB()
  end
  local duels = ns.db.duels or {}
  local maxKeep = ns.MAX_DUELS or 3000
  if #duels <= maxKeep then
    return 0
  end
  if not ns.FoldOldDuels then
    return 0
  end
  return ns.FoldOldDuels(maxKeep) or 0
end

function ns.PruneSavedData(reason)
  if not ns.db then
    return false
  end
  if ns.StoreBusy() then
    ns.LogEvent("store", "Prune skipped (" .. tostring(reason or "manual") .. "): combat or a duel is in progress.")
    ns.prunePending = true
    return false
  end
  ns.prunePending = false
  ns.pruneInsideRebuild = true

  local duelRemoved = ns.PruneDuelHistory()
  local levelRemoved = PruneLevelCache()
  local seenRemoved = PruneSeenShare()
  local noteRemoved = CapList(ns.db.notifications, ns.NOTIFICATION_MAX or 100)
  local logRemoved = CapList(ns.db.eventLog, ns.EVENT_LOG_MAX or 200)
  local snapRemoved = CapList(ns.db.ratingSnapshots, ns.RATING_SNAPSHOT_MAX or 3)
  local leagueRemoved = ns.PruneLeagues and (ns.PruneLeagues() or 0) or 0

  if duelRemoved > 0 or levelRemoved > 0 or seenRemoved > 0 or noteRemoved > 0 or logRemoved > 0 or snapRemoved > 0 or leagueRemoved > 0 then
    ns.LogEvent("store", "Pruned " .. tostring(reason or "saved data")
      .. ": duels " .. tostring(duelRemoved)
      .. ", levels " .. tostring(levelRemoved)
      .. ", seen " .. tostring(seenRemoved)
      .. ", notices " .. tostring(noteRemoved)
      .. ", log " .. tostring(logRemoved)
      .. ", snapshots " .. tostring(snapRemoved) .. ", leagues " .. tostring(leagueRemoved) .. ".")
  end
  ns.pruneInsideRebuild = false
  return true
end

function ns.MarkCleanSave()
  if not ns.db then
    return
  end
  ns.db.lastCleanSave = Now()
  ns.db.sessionOpen = false
end

function ns.CheckCleanSession()
  if not ns.db then
    ns.InitDB()
  end
  if ns.db.sessionOpen then
    ns.Notify("The last session did not end cleanly. Duels from that session may be missing. Shared data from other players can refill them.", "warn")
    ns.LogEvent("warn", "Previous session did not stamp a clean save.")
  end
  ns.db.sessionOpen = true
end

function ns.OnStoreLogin()
  ns.CheckCleanSession()
  ns.PruneSavedData("login")
end

ns._storeAddonName = addonName
