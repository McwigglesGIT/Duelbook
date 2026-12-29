-- DuelBook Core.lua
-- Step 1: start the addon, prepare saved data, and register /duelbook.
-- Step 2: hand chat, login, and slash commands to the capture code.
-- Step 3: start ratings and the main window, and add /duelbook show.
--
-- This file does not move gold or open a trade window.

-- The game passes two hidden values into every addon file:
--   addonName = "DuelBook"
--   ns        = a table shared by every file in this addon
local addonName, ns = ...

ns.addonName = addonName
ns.ADDON_VERSION = "0.3.0-step3"
ns.SCHEMA_VERSION = 1
ns.REQUIRED_LEVEL = 60

-- Test season is on until the full release.
-- Flip this to false for the full release. While it is true, every saved duel
-- is stamped as a test-season duel, and Elo updates go to the test ratings
-- table only. The real ratings table stays empty and ready.
ns.TEST_SEASON = true
ns.TEST_SEASON_TAG = "alpha"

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
  },
  -- Counted level-60 duels, oldest first.
  duels = {},
  -- Persistence-test marker. Written only by /duelbook persisttest.
  persist = {
    counter = 0,
    writtenAt = 0,
    timeSource = "",
    duelCountAtWrite = 0,
  },
  -- Real Elo rows. Left empty during the test season.
  ratings = {},
  -- Test-season Elo rows. The leaderboard reads this table while TEST_SEASON is true.
  testRatings = {},
  -- Tracks whether ratings have already been built from saved duel history.
  ratingsMeta = {
    builtFromHistory = false,
    testBuiltFromHistory = false,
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

-- Print one line to the default chat window.
function ns.Print(text)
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

  ns.Print("Loaded. Saved duels on this client: " .. tostring(duelCount) .. ".")

  if counter > 0 then
    ns.Print("Persistence check: previous marker FOUND.")
    ns.Print("  counter = " .. tostring(counter))
    ns.Print("  written at " .. ns.FormatTime(persist.writtenAt) .. " (" .. tostring(persist.timeSource or "?") .. ")")
    ns.Print("  duels saved when the marker was written: " .. tostring(persist.duelCountAtWrite or 0))
    ns.Print("Saved data survived this login or /reload.")
  else
    ns.Print("Persistence check: no marker found.")
    ns.Print("If you have not run /duelbook persisttest yet, this is normal.")
    ns.Print("If you DID run it and then /reload or relogged, saved data did NOT load.")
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
  ns.Print("  /duelbook testduel under60   fake duel that must be ignored")
  ns.Print("  /duelbook list         show recent saved duels")
  ns.Print("  /duelbook skips        show recently ignored duels")
  ns.Print("  /duelbook hear <line>  run one system-chat line through the capture code")
  ns.Print("  /duelbook cleartest    delete only the TEST duels")
  ns.Print("  /duelbook show         open or close the main window")
  ns.Print("  /duelbook ratings      print the leaderboard in chat")
  ns.Print("  /duelbook rebuildratings  rebuild ratings from saved real duels")
  ns.Print("  /duelbook resetratings confirm  clear the active ratings only")
  ns.Print("  /duelbook resettest confirm  wipe test-season duels and test ratings")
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

  if command == "debug" then
    if ns.PrintGlobalChecks then
      ns.PrintGlobalChecks()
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
      ns.RebuildRatings(false)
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

  ns.Print("Unknown command. Type /duelbook for the list.")
end

-- Register /duelbook. Both aliases point at the same command table.
SLASH_DUELBOOK1 = "/duelbook"
SLASH_DUELBOOK2 = "/dbook"
SlashCmdList = SlashCmdList or {}
SlashCmdList["DUELBOOK"] = OnSlash

-- One hidden frame listens for game events.
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")

-- ADDON_LOADED: our saved data is ready. PLAYER_LOGIN: the player is in the world.
frame:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 == addonName then
    ns.InitDB()
    if ns.InitRatings then
      ns.InitRatings()
    end
    if ns.InitCapture then
      ns.InitCapture()
    end
    if ns.InitUI then
      ns.InitUI()
    end
    -- After /reload, PLAYER_LOGIN may already have fired. Report then too.
    if type(IsLoggedIn) == "function" and IsLoggedIn() then
      ns.ReportPersistence()
    end
  elseif event == "PLAYER_LOGIN" then
    if not ns.db then
      ns.InitDB()
    end
    if ns.InitRatings then
      ns.InitRatings()
    end
    if ns.InitCapture then
      ns.InitCapture()
    end
    if ns.InitUI then
      ns.InitUI()
    end
    ns.ReportPersistence()
    if ns.RememberVisibleUnits then
      ns.RememberVisibleUnits()
    end
  elseif ns.HandleCaptureEvent then
    -- Chat, targeting, and duel events are handled by Capture.lua.
    ns.HandleCaptureEvent(event, arg1)
  end
end)

ns.frame = frame
