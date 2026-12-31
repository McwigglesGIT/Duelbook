-- DuelBook Core.lua
-- Step 1: start the addon, prepare saved data, and register /duelbook.
-- Step 2: hand chat, login, and slash commands to the capture code.
-- Step 3: start ratings and the main window, and add /duelbook show.
-- Step 4: migrate ratings to publicElo, start level lookup, and add commtest.
-- Step 5: window scale, share on/off, and start the sharing code.
-- Step 6: event log, rated sign-up, challenges, and rated Elo.
-- Step 7: automatic matchmaking, match acks, and the 0.6.0 window polish.
-- Step 7b: 0.6.1 visual redesign of the main window.
-- Step 8: options window, bug capture, and 0.7.0.
-- Step 9: 0.7.1 layout cleanup, notifications, and the closed rated queue.
-- Step 10: 0.7.2 public level brackets, faction themes, and Elo tuning. Rated stays level 60.
-- 0.7.8 hotfix: the minimap button stays where a button bar puts it, and hidden (secret) event values are skipped.
-- 0.7.7 hotfix: ticker above the tabs, gold title, larger Horde crest, and the same test-season rules.
-- 0.7.5: selftest, save safety, storage caps, witnessed-duel setting, and a cleaner window.
-- 0.7.4 hotfix: minimap button drag stops when the mouse is released, plus /duelbook minimap reset.
-- 0.7.3: SetFont passes the flags string this client requires.
--
-- This file does not move gold or open a trade window.

-- The game passes two hidden values into every addon file:
--   addonName = "DuelBook"
--   ns        = a table shared by every file in this addon
local addonName, ns = ...

ns.addonName = addonName
ns.ADDON_VERSION = "0.9.1"
ns.VERSION = "0.9.1"
ns.SCHEMA_VERSION = 10
ns.NOTIFICATION_MAX = 100
ns.EVENT_LOG_MAX = 200
ns.REQUIRED_LEVEL = 60
ns.MIN_BRACKET_LEVEL = 10
ns.BRACKET_KEYS = { 10, 20, 30, 40, 50, 60 }
-- Ranked Weekly and Leagues stay visible but locked until the owner opens them.
ns.FEATURE_RANKED = false
ns.FEATURE_LEAGUES = true
ns.SEASON_ID = 1
ns.SEASON_LABEL = "Season 1"
ns.MAX_LEAGUES = 10

-- Test season is on until the full release.
-- Flip this to false for the full release. While it is true, every saved duel
-- is stamped as a test-season duel, and Elo updates go to the test ratings
-- table only. The real ratings table stays empty and ready.
ns.TEST_SEASON = true
ns.TEST_SEASON_TAG = "alpha"

-- Open rated sign-up, challenges, and automatic matchmaking stay off.
-- Rated Championship tools come in a later step. The rated ladder still shows.
ns.RATED_OPEN_QUEUE = false

-- Bracket for a level seen at duel time. Below 10 is never counted.
-- 10-19, 20-29, 30-39, 40-49, 50-59, and 60 are separate brackets.
function ns.BracketForLevel(level)
  level = tonumber(level)
  if not level or level < (ns.MIN_BRACKET_LEVEL or 10) then
    return nil
  end
  if level >= 60 then
    return 60
  end
  return math.floor(level / 10) * 10
end

function ns.BracketKey(bracket)
  bracket = tonumber(bracket)
  if not bracket then
    return nil
  end
  return tostring(bracket)
end

function ns.BracketLabel(bracket)
  if bracket == "all" or bracket == nil then
    return "All"
  end
  bracket = tonumber(bracket)
  if bracket == 60 then
    return "Level 60"
  end
  if not bracket then
    return "Level 60"
  end
  return tostring(bracket) .. "-" .. tostring(bracket + 9)
end

-- The player's own public bracket. Under level 10 still opens the 10-19 ladder.
function ns.PlayerBracket()
  local level = nil
  if ns.ReadUnitLevel then
    level = ns.ReadUnitLevel("player")
  elseif type(UnitLevel) == "function" then
    local ok, value = pcall(UnitLevel, "player")
    if ok then
      level = tonumber(value)
    end
  end
  local bracket = ns.BracketForLevel(level)
  if not bracket then
    return 10
  end
  return bracket
end

-- Dropdown text. The player's own bracket is marked, for example "Level 20-29 (you)".
function ns.BracketMenuLabel(bracket)
  if bracket == "all" or bracket == nil then
    return "All"
  end
  bracket = tonumber(bracket)
  local label = ns.BracketLabel(bracket)
  if bracket and bracket ~= 60 then
    label = "Level " .. label
  end
  if bracket and bracket == ns.PlayerBracket() then
    label = label .. " (you)"
  end
  return label
end

function ns.ResetBracketFiltersToPlayer()
  if not ns.db then
    ns.InitDB()
  end
  local bracket = ns.PlayerBracket()
  ns.db.settings.ladderBracket = bracket
  ns.db.settings.recentBracket = bracket
  ns.lastPlayerBracket = bracket
  return bracket
end

function ns.OnPlayerLevelUp()
  local bracket = ns.PlayerBracket()
  local previous = ns.lastPlayerBracket
  if not previous then
    ns.lastPlayerBracket = bracket
    return false
  end
  if previous == bracket then
    return false
  end
  ns.ResetBracketFiltersToPlayer()
  local name = ns.BracketLabel(bracket)
  ns.Notify("You've entered the " .. name .. " ladder.", "info")
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

-- Accept 20, 20-29, 60, or Level 60. Returns a bracket number or nil.
function ns.ParseBracketArg(text)
  text = string.lower(tostring(text or ""))
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  if text == "" or text == "all" then
    return nil
  end
  if text == "level 60" or text == "60" then
    return 60
  end
  local startLevel = string.match(text, "^(%d+)")
  local level = tonumber(startLevel)
  if not level then
    return nil
  end
  return ns.BracketForLevel(level)
end

-- Both levels known, both at least 10, and both in the same bracket.
function ns.SameBracket(winnerLevel, loserLevel)
  local left = ns.BracketForLevel(winnerLevel)
  local right = ns.BracketForLevel(loserLevel)
  if not left or not right then
    return nil, "below level 10"
  end
  if left ~= right then
    return nil, "different brackets"
  end
  return left, "ok"
end

function ns.RatedOpenQueue()
  return ns.RATED_OPEN_QUEUE == true
end

function ns.RatedQueueClosedMessage()
  return "Rated sign-up is handled by moderators in championship events (coming soon)."
end

function ns.RankedComingSoonMessage()
  return "Ranked Weekly is coming soon."
end

function ns.RankedEnabled()
  return ns.FEATURE_RANKED == true
end

function ns.LeaguesEnabled()
  return ns.FEATURE_LEAGUES == true
end

-- Printed in front of every chat line so you can see the addon is talking.
local PREFIX = "|cff66ccffDuelBook:|r "

-- Default saved data. New keys are filled in later without wiping old data.
-- Tip-module keys are reserved now so a later step does not need a data migration.
-- No tip logic lives in this step.
local DEFAULTS = {
  schemaVersion = 1,
  settings = {
    -- Reserved. Stays false. The tip module is not built in this step.
    tipJarEnabled = false,
    -- When true, ignored duels and extra capture details print in chat.
    debug = false,
    -- Saved window position. Filled in when the player drags the window.
    window = {},
    -- Minimap button. hide false means the button is shown.
    minimap = { hide = false, angle = 225 },
    -- Older keys kept so a previous save still migrates cleanly.
    minimapAngle = 225,
    -- Window scale from /duelbook scale. 1 is the normal size.
    windowScale = 1,
    -- Sharing is on unless the player types /duelbook share off.
    shareEnabled = true,
    -- Include non-localized class tokens on shared duel results.
    shareClassStats = true,
    -- Last detected transport: addon, channel, or none. Empty until checked.
    transport = "",
    -- Daily rated reset, server time. Default 18:00.
    ratedResetHour = 18,
    ratedResetMinute = 0,
    -- 0.7.0 options. Missing keys are filled in without wiping saved choices.
    windowLocked = false,
    windowOpacity = 0.98,
    minimapShown = true,
    soundOnMatch = true,
    flashOnMatch = true,
    chatVerbosity = "normal",
    -- PvP armour on the main window. auto follows UnitFactionGroup.
    showArmour = true,
    factionTheme = "auto",
    -- When false, addon notices stay on the Notifications tab.
    notifyInChat = false,
    -- Ladder and Recent open on the player's own bracket.
    ladderBracket = 60,
    recentBracket = 60,
    -- OFF during the test season. Turns ON at official release.
    countOnlyWitnessed = false,
    -- Duel result banner. Banner sound is the master switch for toast audio.
    showDuelBanner = true,
    bannerSound = true,
    victorySound = "announcer",
    defeatSound = "announcer",
    toast = {},
  },
  -- Newest notification is last. The tab shows them newest first.
  notifications = {},
  notificationsUnread = 0,
  -- Captured errors and player bug reports. See Bugs.lua.
  bugs = {
    schema = 1,
    nextId = 1,
    list = {},
    reports = {},
  },
  -- Capped ring buffer of rated events and handler errors.
  eventLog = {},
  -- Class file names learned from units, /who, or a login announce.
  classCache = {},
  -- Counted same-bracket duels, oldest first. Each row stores its bracket.
  duels = {},
  -- Persistence-test marker. Written only by /duelbook persisttest.
  persist = {
    counter = 0,
    writtenAt = 0,
    timeSource = "",
    duelCountAtWrite = 0,
  },
  -- Public Elo, split by season so test-season numbers never mix with release numbers.
  -- publicElo.alpha   = test season (shown now)
  -- publicElo.release = full release (kept empty until TEST_SEASON is flipped off)
  -- Public Elo is split by season, then by bracket key "10".."60".
  publicElo = {
    alpha = {},
    release = {},
  },
  -- Rated Elo, separate from public Elo. Test season uses ratedElo.alpha.
  ratedElo = {
    alpha = {},
    release = {},
  },
  -- Today's shared rated sign-up list.
  ratedSignups = {},
  -- Rated duel reports and their confirm / disputed / unconfirmed status.
  ratedDuels = {},
  -- Accepted challenges, used only as history. Credit follows the owner spec.
  ratedChallenges = {},
  -- Pair counts since the last daily reset, to limit boosting.
  ratedPairCounts = {},
  -- Automatic matchmaking rows, acks, and the frozen round snapshot.
  ratedMatches = {},
  ratedMatchAcks = {},
  ratedMatchSnapshot = {},
  -- Old step 3 tables are kept after migration so no saved row is thrown away.
  ratings = {},
  testRatings = {},
  ratingsMeta = {
    builtFromHistory = false,
    testBuiltFromHistory = false,
  },
  -- Session levels saved with a timestamp. A saved 60 stays valid.
  levelCache = {},
  -- Duels waiting for a missing level.
  pendingDuels = {},
  seenShare = {},
  ratingBase = {},
  ratingSnapshots = {},
  selftest = {},
  lastCleanSave = 0,
  sessionOpen = false,
  -- Ignored duels and the reason they were ignored.
  ignoredDuels = {},
  -- WoW: Forever PvP season tracking and archived top-3 standings.
  seasonId = 1,
  seasons = {},
  -- Custom single-elimination Leagues (0.9.0).
  leagues = {
    nextId = 1,
    byId = {},
  },
  -- Reserved for the later tip module. Left empty on purpose.
  tipWindows = {},
  tipEntries = {},
}

-- Copy missing keys from src into dst. Existing values are never overwritten.
-- Nested tables are merged the same way, so a new settings key can appear
-- without erasing settings the player already has.
local function MergeDefaults(dst, src)
  for key, value in pairs(src) do
    if type(value) == "table" then
      if type(dst[key]) ~= "table" then
        dst[key] = {}
      end
      MergeDefaults(dst[key], value)
    elseif dst[key] == nil then
      dst[key] = value
    end
  end
end

-- True when Forever (or a similar modern client) has hidden this value from addons.
-- Classic-style clients do not have issecretvalue, so this returns false there.
function ns.IsSecret(value)
  if type(issecretvalue) == "function" then
    local ok, secret = pcall(issecretvalue, value)
    if ok and secret then
      return true
    end
  end
  return false
end

-- Call a game function safely. Returns nil if the function is missing or errors.
function ns.SafeCall(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, a, b, c, d = pcall(fn, ...)
  if not ok then
    return nil
  end
  if ns.IsSecret(a) or ns.IsSecret(b) or ns.IsSecret(c) or ns.IsSecret(d) then
    return nil
  end
  return a, b, c, d
end

local function StripCodes(text)
  text = tostring(text or "")
  text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
  text = string.gsub(text, "|r", "")
  return text
end

local function ViewingNotifications()
  if not ns.mainFrame or not ns.mainFrame.IsShown or not ns.mainFrame:IsShown() then
    return false
  end
  return ns.GetCurrentTab and ns.GetCurrentTab() == "notifications"
end

-- Store one addon notice. Chat stays quiet unless the options toggle is on.
-- kind is info, warn, duel, or system.
function ns.Notify(text, kind)
  text = StripCodes(text)
  if text == "" then
    return
  end
  if kind ~= "info" and kind ~= "warn" and kind ~= "duel" and kind ~= "system" then
    kind = "info"
  end
  if not ns.db then
    ns.InitDB()
  end
  if type(ns.db.notifications) ~= "table" then
    ns.db.notifications = {}
  end
  ns.db.notifications[#ns.db.notifications + 1] = {
    time = ns.Now(),
    kind = kind,
    text = text,
  }
  while #ns.db.notifications > (ns.NOTIFICATION_MAX or 100) do
    table.remove(ns.db.notifications, 1)
  end
  if ViewingNotifications() then
    ns.db.notificationsUnread = 0
  else
    local unread = (ns.db.notificationsUnread or 0) + 1
    if unread > #ns.db.notifications then
      unread = #ns.db.notifications
    end
    ns.db.notificationsUnread = unread
  end
  if ns.db.settings and ns.db.settings.notifyInChat then
    ns.Print(text, "normal")
  end
  if ns.RefreshNotifyBadge then
    ns.RefreshNotifyBadge()
  end
  if ns.RefreshUI and ns.mainFrame and ns.mainFrame.IsShown and ns.mainFrame:IsShown() then
    ns.RefreshUI()
  end
end

-- Slash commands answer in chat. The same action from a button uses Notify.
function ns.Tell(text, kind)
  if ns.inSlash then
    ns.Print(text)
  else
    ns.Notify(text, kind or "info")
  end
end

function ns.UnreadNotifications()
  if not ns.db then
    return 0
  end
  return ns.db.notificationsUnread or 0
end

function ns.MarkNotificationsRead()
  if ns.db then
    ns.db.notificationsUnread = 0
  end
  if ns.RefreshNotifyBadge then
    ns.RefreshNotifyBadge()
  end
end

function ns.ClearNotifications()
  if not ns.db then
    ns.InitDB()
  end
  ns.db.notifications = {}
  ns.db.notificationsUnread = 0
  if ns.RefreshNotifyBadge then
    ns.RefreshNotifyBadge()
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
end

-- Print one line to the default chat window.
-- Used for slash-command answers. Notices use ns.Notify.
-- level is "always", "normal", or "verbose".
-- quiet hides normal lines. verbose also shows extra lines.
function ns.Print(text, level)
  level = level or "always"
  local verbosity = "normal"
  if ns.db and ns.db.settings and type(ns.db.settings.chatVerbosity) == "string" then
    verbosity = ns.db.settings.chatVerbosity
  end
  if verbosity == "quiet" and level ~= "always" then
    return
  end
  if level == "verbose" and verbosity ~= "verbose" then
    return
  end
  local line = PREFIX .. tostring(text)
  if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
    DEFAULT_CHAT_FRAME:AddMessage(line)
  else
    print(line)
  end
end

-- Print only when /duelbook debug is turned on.
function ns.Debug(text)
  if ns.db and ns.db.settings and ns.db.settings.debug then
    ns.Print("|cffaaaaaa" .. tostring(text) .. "|r")
  end
end

-- Append one line to the capped event log. Oldest rows fall off at 200.
function ns.LogEvent(kind, text)
  if not ns.db then
    return
  end
  if type(ns.db.eventLog) ~= "table" then
    ns.db.eventLog = {}
  end
  local stamp = ns.Now()
  ns.db.eventLog[#ns.db.eventLog + 1] = {
    time = stamp,
    kind = tostring(kind or "event"),
    text = tostring(text or ""),
  }
  while #ns.db.eventLog > (ns.EVENT_LOG_MAX or 200) do
    table.remove(ns.db.eventLog, 1)
  end
  -- Internal sanity warnings are also stored as bug records. Chat stays quiet.
  if (kind == "warn" or kind == "sanity") and ns.CaptureBug then
    ns.CaptureBug(tostring(text or "sanity warning"), "sanity", "sanity")
  end
end

-- Run a handler safely. Errors go to the event log and never become a Lua popup
-- from this wrapper.
function ns.SafeHandler(name, fn, ...)
  if type(fn) ~= "function" then
    return false
  end
  local ok, result = pcall(fn, ...)
  if not ok then
    ns.LogEvent("error", tostring(name) .. ": " .. tostring(result))
    ns.Debug("Handler error in " .. tostring(name) .. ": " .. tostring(result))
    if ns.CaptureBug then
      ns.CaptureBug(tostring(result), name, "handler")
    end
    return false
  end
  if result == nil then
    return true
  end
  return result
end

function ns.PrintEventLog(rest)
  if not ns.db then
    ns.InitDB()
  end
  local log = ns.db.eventLog or {}
  local want = tonumber(rest) or 20
  if want < 1 then
    want = 1
  end
  if want > 200 then
    want = 200
  end
  if #log == 0 then
    ns.Print("Event log is empty.")
    return
  end
  local first = #log - want + 1
  if first < 1 then
    first = 1
  end
  ns.Print("Event log " .. first .. "-" .. #log .. " of " .. #log .. ":")
  for i = first, #log do
    local row = log[i]
    ns.Print("  " .. ns.FormatTime(row.time) .. " [" .. tostring(row.kind) .. "] " .. tostring(row.text))
  end
end

function ns.ClearEventLog()
  if not ns.db then
    ns.InitDB()
  end
  ns.db.eventLog = {}
  ns.Print("Event log cleared.")
end

-- Current time as a number, plus the name of the clock that produced it.
-- GetServerTime is the right clock when the client has it. If it is missing,
-- the addon's own computer clock (time) is used and the fallback is recorded.
function ns.Now()
  if type(GetServerTime) == "function" then
    local t = ns.SafeCall(GetServerTime)
    if type(t) == "number" and t > 0 then
      return t, "GetServerTime"
    end
  end
  return time(), "time"
end

-- Turn a stored time number into a readable date for chat.
function ns.FormatTime(stamp)
  if type(stamp) ~= "number" or stamp <= 0 then
    return "unknown time"
  end
  local ok, text = pcall(date, "%Y-%m-%d %H:%M:%S", stamp)
  if ok and type(text) == "string" then
    return text
  end
  return tostring(stamp)
end

-- Create DuelBookDB if needed, then fill in any missing default keys.
-- This runs on ADDON_LOADED, which is when the game has finished loading
-- this addon's SavedVariables (or given us a blank slate).
function ns.InitDB()
  if type(DuelBookDB) ~= "table" then
    DuelBookDB = {}
  end
  MergeDefaults(DuelBookDB, DEFAULTS)
  -- Keep a schema number so later steps can migrate data if the layout changes.
  if DuelBookDB.schemaVersion == nil then
    DuelBookDB.schemaVersion = ns.SCHEMA_VERSION
  end
  ns.db = DuelBookDB
  ns.MigrateDB()
end

-- Copy one old ratings table into a publicElo bracket table.
-- Existing publicElo rows are left alone.
local function CopySeasonRatings(src, dest)
  if type(src) ~= "table" or type(dest) ~= "table" then
    return
  end
  for name, row in pairs(src) do
    if type(row) == "table" and dest[name] == nil then
      dest[name] = {
        name = name,
        wins = row.wins or 0,
        losses = row.losses or 0,
        publicElo = row.publicElo or row.rating or 1500,
        lastDuelTime = row.lastDuelTime or 0,
      }
    end
  end
end

-- A player row has a rating. A bracket table holds those rows by name.
local function IsPlayerRatingRow(value)
  return type(value) == "table"
    and (value.publicElo ~= nil or value.rating ~= nil or value.wins ~= nil)
    and value["10"] == nil
    and value["60"] == nil
end

local function SeasonLooksLegacy(season)
  if type(season) ~= "table" then
    return false
  end
  for _, value in pairs(season) do
    if IsPlayerRatingRow(value) then
      return true
    end
  end
  return false
end

-- Old saves stored one ladder per season. Move those rows into bracket 60.
function ns.EnsureSeasonBrackets(season)
  if type(season) ~= "table" then
    season = {}
  end
  if SeasonLooksLegacy(season) then
    local old = season
    season = { ["60"] = old }
  end
  local keys = ns.BRACKET_KEYS or { 10, 20, 30, 40, 50, 60 }
  for i = 1, #keys do
    local key = tostring(keys[i])
    if type(season[key]) ~= "table" or IsPlayerRatingRow(season[key]) then
      season[key] = {}
    end
  end
  return season
end

local function ValidLadderBracket(value)
  local bracket = tonumber(value)
  if bracket == 10 or bracket == 20 or bracket == 30 or bracket == 40 or bracket == 50 or bracket == 60 then
    return bracket
  end
  return 60
end

-- Bring step 2/3 saved data up to schema 2 without deleting old keys.
function ns.MigrateDB()
  if not ns.db then
    return
  end
  if type(ns.db.publicElo) ~= "table" then
    ns.db.publicElo = { alpha = {}, release = {} }
  end
  ns.db.publicElo.alpha = ns.EnsureSeasonBrackets(ns.db.publicElo.alpha)
  ns.db.publicElo.release = ns.EnsureSeasonBrackets(ns.db.publicElo.release)
  if type(ns.db.ratedElo) ~= "table" then
    ns.db.ratedElo = { alpha = {}, release = {} }
  end
  if type(ns.db.ratedElo.alpha) ~= "table" then
    ns.db.ratedElo.alpha = {}
  end
  if type(ns.db.ratedElo.release) ~= "table" then
    ns.db.ratedElo.release = {}
  end

  -- Step 3 stored test-season rows in testRatings and left ratings empty.
  -- Those rows belong on the level 60 ladder.
  CopySeasonRatings(ns.db.testRatings, ns.db.publicElo.alpha["60"])
  CopySeasonRatings(ns.db.ratings, ns.db.publicElo.release["60"])
  ns.db.testRatings = ns.db.publicElo.alpha["60"]
  ns.db.ratings = ns.db.publicElo.release["60"]

  -- Old counted duels were all level 60. Stamp that bracket onto them.
  if type(ns.db.duels) == "table" then
    for i = 1, #ns.db.duels do
      local duel = ns.db.duels[i]
      if type(duel) == "table" and duel.bracket == nil then
        duel.bracket = 60
      end
    end
  end

  if type(ns.db.classCache) ~= "table" then
    ns.db.classCache = {}
  end
  if type(ns.db.eventLog) ~= "table" then
    ns.db.eventLog = {}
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
  if type(ns.db.ratedMatches) ~= "table" then
    ns.db.ratedMatches = {}
  end
  if type(ns.db.ratedMatchAcks) ~= "table" then
    ns.db.ratedMatchAcks = {}
  end
  if type(ns.db.ratedMatchSnapshot) ~= "table" then
    ns.db.ratedMatchSnapshot = {}
  end
  if type(ns.db.settings) ~= "table" then
    ns.db.settings = {}
  end
  if ns.db.settings.shareEnabled == nil then
    ns.db.settings.shareEnabled = true
  end
  if ns.db.settings.windowScale == nil then
    ns.db.settings.windowScale = 1
  end
  if ns.db.settings.windowLocked == nil then
    ns.db.settings.windowLocked = false
  end
  if ns.db.settings.windowOpacity == nil then
    ns.db.settings.windowOpacity = 0.98
  end
  if ns.db.settings.minimapShown == nil then
    ns.db.settings.minimapShown = true
  end
  if type(ns.db.settings.minimap) ~= "table" then
    ns.db.settings.minimap = {
      hide = ns.db.settings.minimapShown == false,
      angle = ns.db.settings.minimapAngle or 225,
    }
  end
  if ns.db.settings.minimap.angle == nil then
    ns.db.settings.minimap.angle = ns.db.settings.minimapAngle or 225
  end
  if ns.db.settings.minimap.hide == nil then
    ns.db.settings.minimap.hide = ns.db.settings.minimapShown == false
  end
  if ns.db.settings.soundOnMatch == nil then
    ns.db.settings.soundOnMatch = true
  end
  if ns.db.settings.flashOnMatch == nil then
    ns.db.settings.flashOnMatch = true
  end
  if ns.db.settings.chatVerbosity ~= "quiet" and ns.db.settings.chatVerbosity ~= "normal" and ns.db.settings.chatVerbosity ~= "verbose" then
    ns.db.settings.chatVerbosity = "normal"
  end
  if ns.db.settings.showArmour == nil then
    ns.db.settings.showArmour = true
  end
  if ns.db.settings.factionTheme ~= "auto" and ns.db.settings.factionTheme ~= "horde" and ns.db.settings.factionTheme ~= "alliance" and ns.db.settings.factionTheme ~= "neutral" then
    ns.db.settings.factionTheme = "auto"
  end
  if ns.db.settings.notifyInChat == nil then
    ns.db.settings.notifyInChat = false
  end
  ns.db.settings.ladderBracket = ValidLadderBracket(ns.db.settings.ladderBracket)
  if ns.db.settings.recentBracket ~= "all" then
    local recent = tonumber(ns.db.settings.recentBracket)
    if recent == 10 or recent == 20 or recent == 30 or recent == 40 or recent == 50 or recent == 60 then
      ns.db.settings.recentBracket = recent
    else
      ns.db.settings.recentBracket = "all"
    end
  end
  if type(ns.db.notifications) ~= "table" then
    ns.db.notifications = {}
  end
  if type(ns.db.notificationsUnread) ~= "number" then
    ns.db.notificationsUnread = 0
  end
  while #ns.db.notifications > (ns.NOTIFICATION_MAX or 100) do
    table.remove(ns.db.notifications, 1)
  end
  if type(ns.db.bugs) ~= "table" then
    ns.db.bugs = { schema = 1, nextId = 1, list = {}, reports = {} }
  end
  if type(ns.db.bugs.list) ~= "table" then
    ns.db.bugs.list = {}
  end
  if type(ns.db.bugs.reports) ~= "table" then
    ns.db.bugs.reports = {}
  end
  if type(ns.db.bugs.nextId) ~= "number" then
    ns.db.bugs.nextId = 1
  end
  ns.db.bugs.schema = 1

  if ns.db.settings.shareClassStats == nil then
    ns.db.settings.shareClassStats = true
  end
  if type(ns.db.seasonId) ~= "number" or ns.db.seasonId < 1 then
    ns.db.seasonId = ns.SEASON_ID or 1
  end
  if type(ns.db.seasons) ~= "table" then
    ns.db.seasons = {}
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
  -- Preserve lifetime game counts on existing Elo rows so seasonal resets never make players provisional.
  for _, seasonKey in ipairs({ "alpha", "release" }) do
    local seasonTbl = ns.db.publicElo and ns.db.publicElo[seasonKey]
    if type(seasonTbl) == "table" then
      for _, bracketTbl in pairs(seasonTbl) do
        if type(bracketTbl) == "table" then
          for _, row in pairs(bracketTbl) do
            if type(row) == "table" then
              local w = tonumber(row.wins) or 0
              local l = tonumber(row.losses) or 0
              if row.lifetimeWins == nil then row.lifetimeWins = w end
              if row.lifetimeLosses == nil then row.lifetimeLosses = l end
              if row.totalGames == nil then row.totalGames = (row.lifetimeWins or 0) + (row.lifetimeLosses or 0) end
            end
          end
        end
      end
    end
  end

  local version = ns.db.schemaVersion or 1
  -- 0.7.2 Elo rules start at 1500. Rebuild test-season ratings from duel history.
  if version < 9 then
    if type(ns.db.ratingsMeta) ~= "table" then
      ns.db.ratingsMeta = {}
    end
    ns.db.ratingsMeta.testBuiltFromHistory = false
    ns.db.ratingsMeta.builtFromHistory = false
    ns.db.ratingsMeta.ratedNeedsRebuild = true
  end
  if version < ns.SCHEMA_VERSION then
    ns.db.schemaVersion = ns.SCHEMA_VERSION
  end
end

-- Write a marker the persistence test can look for after /reload or a relog.
-- The marker stores a counter, the time, and how many duels were saved.
function ns.WritePersistMarker()
  if not ns.db then
    ns.InitDB()
  end
  local stamp, source = ns.Now()
  local persist = ns.db.persist
  persist.counter = (persist.counter or 0) + 1
  persist.writtenAt = stamp
  persist.timeSource = source
  persist.duelCountAtWrite = #(ns.db.duels or {})
  ns.Print("Persistence marker written.")
  ns.Print("  counter = " .. tostring(persist.counter))
  ns.Print("  time = " .. ns.FormatTime(stamp) .. " (" .. source .. ")")
  ns.Print("  saved duels = " .. tostring(persist.duelCountAtWrite))
  ns.Print("Now type /reload. After the reload, this marker should be reported as found.")
  ns.Print("Then log out fully, log back in, and check again.")
end

-- After login or /reload, say whether the last persisttest marker came back.
-- If the Forever SavedVariables bug is present, the marker will be missing
-- even though the file on disk was written.
function ns.ReportPersistence()
  if ns.persistReported then
    return
  end
  ns.persistReported = true

  if not ns.db then
    ns.InitDB()
  end

  local persist = ns.db.persist or {}
  local counter = persist.counter or 0
  local duelCount = #(ns.db.duels or {})

  ns.Notify("DuelBook loaded. Saved duels on this client: " .. tostring(duelCount) .. ".", "system")

  if counter > 0 then
    ns.Notify("Persistence check: previous marker found. Saved data survived this login or /reload.", "system")
  else
    ns.Notify("Persistence check: no marker found. That is normal until /duelbook persisttest has been run.", "system")
  end
end

-- Short command list for /duelbook and /duelbook help.
local function PrintHelp()
  ns.Print("Commands:")
  ns.Print("  /duelbook              show this help")
  ns.Print("  /duelbook debug        print duel string checks, then toggle extra debug lines")
  ns.Print("  /duelbook persisttest  write a marker to test /reload and a full relog")
  ns.Print("  /duelbook testduel     save a fake 60/60 knockout, marked TEST")
  ns.Print("  /duelbook testduel fled")
  ns.Print("  /duelbook testduel 25  fake duel in the 20-29 bracket, marked TEST")
  ns.Print("  /duelbook testduel under60   fake duel that must be ignored")
  ns.Print("  /duelbook list         show recent duels in your own bracket")
  ns.Print("  /duelbook list 20      show recent duels in the 20-29 bracket")
  ns.Print("  /duelbook skips        show recently ignored duels")
  ns.Print("  /duelbook hear <line>  run one system-chat line through the capture code")
  ns.Print("  /duelbook cleartest    delete only the TEST duels")
  ns.Print("  /duelbook show         open or close the main window")
  ns.Print("  /duelbook ratings      print the selected public ladder in chat")
  ns.Print("  /duelbook rebuildratings  rebuild ratings from saved real duels")
  ns.Print("  /duelbook resetratings confirm  clear the active ratings only")
  ns.Print("  /duelbook resettest confirm  wipe test-season duels and test ratings")
  ns.Print("  /duelbook commtest     check addon messages and a custom channel")
  ns.Print("  /duelbook pending      show duels waiting for a level")
  ns.Print("  /duelbook scale <0.7 to 1.3>  resize the window")
  ns.Print("  /duelbook share on|off turn sharing on or off")
  ns.Print("  /duelbook rated        Ranked Weekly is coming soon")
  ns.Print("  /duelbook signup       Ranked Weekly is coming soon")
  ns.Print("  /duelbook withdraw     Ranked Weekly is coming soon")
  ns.Print("  /duelbook resettime    Ranked Weekly is coming soon")
  ns.Print("  /duelbook log [n]      show the event log")
  ns.Print("  /duelbook log clear    empty the event log")
  ns.Print("  /duelbook match        Ranked Weekly is coming soon")
  ns.Print("  /duelbook options      open the options window")
  ns.Print("  /duelbook config       same as options")
  ns.Print("  /duelbook bug [text]   report a bug")
  ns.Print("  /duelbook bugs         list captured issues")
  ns.Print("  /duelbook bugs clear confirm   clear captured issues")
  ns.Print("  /duelbook debug throw  raise a test error while debug is on")
  ns.Print("  /duelbook leagues        open the Leagues tab")
  ns.Print("  /duelbook league export <name>  open CSV export for a league")
  ns.Print("  /duelbook notifications  open the Notifications tab")
  ns.Print("  /duelbook minimap      show or hide the minimap button")
  ns.Print("  /duelbook minimap reset  put the minimap button back")
  ns.Print("  /duelbook selftest     run the in-game checks")
end

-- Handle /duelbook and its subcommands.
local function OnSlash(msg)
  msg = msg or ""
  msg = string.gsub(msg, "^%s+", "")
  msg = string.gsub(msg, "%s+$", "")

  local command, rest = string.match(msg, "^(%S+)%s*(.-)$")
  command = command and string.lower(command) or ""
  rest = rest or ""

  if command == "" or command == "help" then
    PrintHelp()
    return
  end

  if command == "debug" and string.lower(rest or "") == "throw" then
    if not ns.db.settings.debug then
      ns.Print("Turn debug on first with /duelbook debug, then type /duelbook debug throw.")
      return
    end
    ns.SafeHandler("debug throw", function()
      error("DuelBook debug throw: deliberate test error")
    end)
    ns.Print("Test error captured. Open Options, Bugs, or type /duelbook bugs.")
    return
  end

  if command == "debug" then
    if ns.PrintGlobalChecks then
      ns.PrintGlobalChecks()
    end
    if ns.PrintWhoDebug then
      ns.PrintWhoDebug()
    end
    ns.Print("Version: " .. tostring(ns.VERSION or ns.ADDON_VERSION))
    if ns.PrintSaveStats then
      ns.PrintSaveStats()
    end
    ns.db.settings.debug = not ns.db.settings.debug
    if ns.db.settings.debug then
      ns.Print("Debug lines are ON. Ignored duels will explain why.")
    else
      ns.Print("Debug lines are OFF.")
    end
    return
  end

  if command == "persisttest" then
    ns.WritePersistMarker()
    return
  end

  if command == "testduel" then
    if ns.InsertTestDuel then
      ns.InsertTestDuel(rest)
    else
      ns.Print("Capture code is not loaded.")
    end
    return
  end

  if command == "list" then
    if ns.ListRecentDuels then
      ns.ListRecentDuels(rest)
    end
    return
  end

  if command == "skips" then
    if ns.ListRecentSkips then
      ns.ListRecentSkips()
    end
    return
  end

  if command == "hear" then
    if rest == "" then
      ns.Print("Usage: /duelbook hear <the exact system chat line>")
      return
    end
    if ns.OnSystemChat then
      ns.Print("Running that line through duel capture...")
      ns.OnSystemChat(rest)
    end
    return
  end

  if command == "cleartest" then
    if ns.ClearTestDuels then
      ns.ClearTestDuels()
    end
    return
  end

  if command == "show" then
    if ns.ToggleMainWindow then
      ns.ToggleMainWindow()
    else
      ns.Print("The window code is not loaded.")
    end
    return
  end

  if command == "ratings" then
    if ns.PrintLeaderboard then
      ns.PrintLeaderboard()
    end
    return
  end

  if command == "rebuildratings" then
    if ns.RebuildRatings then
      local ok = pcall(ns.RebuildRatings, false)
      if not ok and ns.RestoreLatestRatingSnapshot then
        ns.RestoreLatestRatingSnapshot()
        ns.Print("Rebuild failed. Restored the latest rating snapshot.")
      end
    end
    return
  end

  if command == "selftest" then
    if ns.RunSelfTest then
      ns.RunSelfTest()
    else
      ns.Print("The selftest code is not loaded.")
    end
    return
  end

  if command == "resetratings" then
    if ns.ResetRatings then
      ns.ResetRatings(string.lower(rest or ""))
    end
    return
  end

  if command == "resettest" then
    if ns.ResetTestSeason then
      ns.ResetTestSeason(string.lower(rest or ""))
    end
    return
  end

  if command == "commtest" then
    if ns.StartCommTest then
      ns.StartCommTest()
    else
      ns.Print("The comm test code is not loaded.")
    end
    return
  end

  if command == "pending" then
    if ns.ListPendingDuels then
      ns.ListPendingDuels()
    end
    return
  end

  if command == "scale" then
    if ns.SetWindowScale then
      ns.SetWindowScale(rest)
    else
      ns.Print("The window code is not loaded.")
    end
    return
  end

  if command == "share" then
    if ns.SetShareEnabled then
      ns.SetShareEnabled(string.lower(rest or ""))
    else
      ns.Print("The sharing code is not loaded.")
    end
    return
  end

  if command == "minimap" and string.lower(rest or ""):match("^%s*reset%s*$") and ns.ResetMinimapButton then
    ns.ResetMinimapButton()
    return
  end
  if command == "minimap" then
    if ns.ToggleMinimap then
      ns.ToggleMinimap()
    else
      ns.Print("The minimap button is not loaded.")
    end
    return
  end

  if command == "leagues" then
    if ns.ShowLeaguesTab then
      ns.ShowLeaguesTab()
    else
      ns.Print("The window code is not loaded.")
    end
    return
  end

  if command == "league" then
    local sub, arg = string.match(rest or "", "^(%S+)%s*(.-)$")
    sub = sub and string.lower(sub) or ""
    if sub == "export" then
      if ns.OpenLeagueExportByName then
        ns.OpenLeagueExportByName(arg)
      else
        ns.Print("League export is not loaded.")
      end
      return
    end
    if ns.ShowLeaguesTab then
      ns.ShowLeaguesTab()
    else
      ns.Print("The window code is not loaded.")
    end
    return
  end

  if command == "notifications" or command == "notify" then
    if ns.ShowNotificationsTab then
      ns.ShowNotificationsTab()
    else
      ns.Print("The window code is not loaded.")
    end
    return
  end

  if command == "rated" or command == "signup" or command == "withdraw" or command == "resettime" or command == "match" then
    if not ns.RankedEnabled() then
      ns.Print(ns.RankedComingSoonMessage())
      return
    end
  end

  if command == "rated" then
    if ns.ShowRatedTab then
      ns.ShowRatedTab()
    else
      ns.Print("The rated code is not loaded.")
    end
    return
  end

  if command == "signup" or command == "withdraw" or command == "resettime" or command == "match" then
    if not ns.RatedOpenQueue() then
      ns.Print(ns.RatedQueueClosedMessage())
      return
    end
  end

  if command == "signup" then
    if ns.RatedSignup then
      ns.SafeHandler("signup", ns.RatedSignup)
    end
    return
  end

  if command == "withdraw" then
    if ns.RatedWithdraw then
      ns.SafeHandler("withdraw", ns.RatedWithdraw)
    end
    return
  end

  if command == "resettime" then
    if ns.SetRatedResetTime then
      ns.SetRatedResetTime(rest)
    end
    return
  end

  if command == "match" then
    if ns.PrintMyMatch then
      ns.PrintMyMatch()
    else
      ns.Print("The matchmaking code is not loaded.")
    end
    return
  end

  if command == "options" or command == "config" then
    if ns.ShowOptions then
      ns.ShowOptions()
    else
      ns.Print("The options window is not loaded.")
    end
    return
  end

  if command == "bug" then
    if ns.OpenBugReport then
      ns.OpenBugReport(rest)
    else
      ns.Print("Bug reporting is not loaded.")
    end
    return
  end

  if command == "bugs" then
    local word = string.lower(rest or "")
    if word == "clear" then
      ns.Print("This clears captured issues and player reports. Type /duelbook bugs clear confirm.")
      return
    end
    if word == "clear confirm" then
      if ns.ClearBugs then
        ns.ClearBugs()
      end
      return
    end
    if ns.PrintBugs then
      ns.PrintBugs()
    end
    return
  end

  if command == "log" then
    if string.lower(rest or "") == "clear" then
      ns.ClearEventLog()
    else
      ns.PrintEventLog(rest)
    end
    return
  end

  ns.Print("Unknown command. Type /duelbook for the list.")
end

-- Register /duelbook. Both aliases point at the same command table.
SLASH_DUELBOOK1 = "/duelbook"
SLASH_DUELBOOK2 = "/dbook"
SlashCmdList = SlashCmdList or {}
SlashCmdList["DUELBOOK"] = function(msg)
  ns.inSlash = true
  ns.SafeHandler("slash", OnSlash, msg)
  ns.inSlash = false
end

-- One hidden frame listens for game events.
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_LOGOUT")

-- ADDON_LOADED: our saved data is ready. PLAYER_LOGIN: the player is in the world.
frame:SetScript("OnEvent", function(_, event, ...)
  ns.SafeHandler("core event", function(ev, ...)
  local arg1 = ...
  -- 0.7.8: Forever can hide an event's values from addons ("secret" values).
  -- Comparing or printing one throws "attempt to perform string conversion on a
  -- secret string value", so skip an event whose name is hidden.
  if ns.IsSecret and ns.IsSecret(ev) then
    return
  end
  if ev == "ADDON_LOADED" and ns.IsSecret and ns.IsSecret(arg1) then
    return
  end
  if ev == "ADDON_LOADED" and arg1 == addonName then
    ns.InitDB()
    if ns.InitRatings then
      ns.InitRatings()
    end
    if ns.InitLevels then
      ns.InitLevels()
    end
    if ns.InitCapture then
      ns.InitCapture()
    end
    if ns.InitComm then
      ns.InitComm()
    end
    if ns.InitRated then
      ns.InitRated()
    end
    if ns.InitMatch then
      ns.InitMatch()
    end
    if ns.InitLeagues then
      ns.InitLeagues()
    end
    if ns.InitUI then
      ns.InitUI()
    end
    if ns.InitCommTest then
      ns.InitCommTest()
    end
    if ns.InitBugs then
      ns.InitBugs()
    end
    if ns.InitOptions then
      ns.InitOptions()
    end
    if type(IsLoggedIn) == "function" and IsLoggedIn() then
      ns.ReportPersistence()
    end
  elseif ev == "PLAYER_LOGIN" then
    if not ns.db then
      ns.InitDB()
    end
    if ns.InitRatings then
      ns.InitRatings()
    end
    if ns.InitLevels then
      ns.InitLevels()
    end
    if ns.InitCapture then
      ns.InitCapture()
    end
    if ns.InitComm then
      ns.InitComm()
    end
    if ns.InitRated then
      ns.InitRated()
    end
    if ns.InitMatch then
      ns.InitMatch()
    end
    if ns.InitLeagues then
      ns.InitLeagues()
    end
    if ns.InitUI then
      ns.InitUI()
    end
    if ns.InitCommTest then
      ns.InitCommTest()
    end
    if ns.InitBugs then
      ns.InitBugs()
    end
    if ns.InitOptions then
      ns.InitOptions()
    end
    ns.ReportPersistence()
    if ns.RememberVisibleUnits then
      ns.RememberVisibleUnits()
    end
    if ns.ResetBracketFiltersToPlayer then
      ns.ResetBracketFiltersToPlayer()
    end
    if ns.OnShareLogin then
      ns.OnShareLogin()
    end
    if ns.OnRatedLogin then
      ns.SafeHandler("rated login", ns.OnRatedLogin)
    end
    if ns.OnMatchLogin then
      ns.SafeHandler("match login", ns.OnMatchLogin)
    end
    if ns.OnLeaguesLogin then
      ns.SafeHandler("leagues login", ns.OnLeaguesLogin)
    end
    if ns.CheckSeasonRollover then
      ns.SafeHandler("season rollover", ns.CheckSeasonRollover)
    end
    if ns.OnStoreLogin then
      ns.SafeHandler("store login", ns.OnStoreLogin)
    end
  elseif ev == "PLAYER_LOGOUT" then
    if ns.MarkCleanSave then
      ns.MarkCleanSave()
    end
  else
    if ns.HandleCaptureEvent then
      ns.HandleCaptureEvent(ev, arg1)
    end
    if ns.HandleLevelEvent then
      ns.HandleLevelEvent(ev, arg1)
    end
    if ns.HandleShareEvent then
      ns.HandleShareEvent(ev, ...)
    end
    if ns.HandleCommEvent then
      ns.HandleCommEvent(ev, ...)
    end
  end
  end, event, ...)
end)

ns.frame = frame
