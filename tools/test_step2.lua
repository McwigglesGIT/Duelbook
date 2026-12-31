-- Offline tests for DuelBook step 2.
-- These run with stock Lua 5.1. They do not start World of Warcraft.
-- They check pattern building, name parsing, the level-60 rule, and default merging.

local failed = 0
local passed = 0

local function check(name, cond, detail)
  if cond then
    passed = passed + 1
    print("PASS  " .. name)
  else
    failed = failed + 1
    print("FAIL  " .. name .. (detail and ("  -- " .. detail) or ""))
  end
end

-- Minimal WoW stand-ins so the addon files can load.
local printed = {}
DEFAULT_CHAT_FRAME = {
  AddMessage = function(_, text)
    printed[#printed + 1] = text
  end,
}
SlashCmdList = {}
local frames = {}
function CreateFrame()
  local f = {
    events = {},
    RegisterEvent = function(self, event)
      self.events[event] = true
    end,
    SetScript = function(self, script, fn)
      self[script] = fn
    end,
  }
  frames[#frames + 1] = f
  return f
end
function GetServerTime()
  return 1700000000
end
function GetBuildInfo()
  return "1.60.1", "71619", "Dec 21 2026", 16001
end
function IsLoggedIn()
  return false
end
function UnitExists()
  return false
end
function UnitIsPlayer()
  return false
end
function UnitLevel()
  return nil
end
function UnitName()
  return nil
end

DUEL_WINNER_KNOCKOUT = "%1$s has defeated %2$s in a duel"
DUEL_WINNER_RETREAT = "%2$s has fled from %1$s in a duel"
DUEL_REQUESTED = "%s has challenged you to a duel."
DUEL_COUNTDOWN = "Duel starting: %d"
-- The misspelled name from the original notes is left unset on purpose.

local ns = {}
local function loadAddonFile(path)
  local chunk, err = loadfile(path)
  if not chunk then
    error(err)
  end
  chunk("DuelBook", ns)
end

loadAddonFile("DuelBook/Core.lua")
loadAddonFile("DuelBook/Capture.lua")

-- ADDON_LOADED must create and fill DuelBookDB.
DuelBookDB = nil
frames[1].OnEvent(frames[1], "ADDON_LOADED", "DuelBook")
check("db created", type(DuelBookDB) == "table")
check("tipJarEnabled reserved false", DuelBookDB.settings.tipJarEnabled == false)
check("tipWindows reserved", type(DuelBookDB.tipWindows) == "table")
check("tipEntries reserved", type(DuelBookDB.tipEntries) == "table")
check("duels list reserved", type(DuelBookDB.duels) == "table")
check("schema version set", DuelBookDB.schemaVersion == 10)

-- Existing data must survive a second merge.
DuelBookDB.duels = { { winner = "Keep Me" } }
DuelBookDB.settings.tipJarEnabled = false
DuelBookDB.customKeep = 42
ns.InitDB()
check("existing duel kept", DuelBookDB.duels[1].winner == "Keep Me")
check("unknown existing key kept", DuelBookDB.customKeep == 42)
DuelBookDB.duels = {}

-- Pattern builder: positional args and magic characters.
local pattern, roles = ns.GlobalStringToPattern("%1$s has defeated %2$s in a duel")
check("knockout pattern built", pattern == "^(.+) has defeated (.+) in a duel$", pattern)
check("knockout arg order", roles[1] == 1 and roles[2] == 2)

pattern, roles = ns.GlobalStringToPattern("%2$s has fled from %1$s in a duel")
check("retreat pattern built", pattern == "^(.+) has fled from (.+) in a duel$", pattern)
check("retreat arg order is swapped", roles[1] == 2 and roles[2] == 1)

pattern = ns.GlobalStringToPattern("Winner: %1$s (vs. %2$s)!")
check("magic chars escaped", pattern == "^Winner: (.+) %(vs%. (.+)%)!$", pattern)

-- Parse real Forever/classic English lines, including surnames with spaces.
ns.BuildDuelPatterns()
local w, l, o = ns.ParseDuelMessage("Asha Brightvale has defeated Borin Stonehelm in a duel")
check("parse knockout surnames", w == "Asha Brightvale" and l == "Borin Stonehelm" and o == "knockout",
  tostring(w) .. " / " .. tostring(l) .. " / " .. tostring(o))

w, l, o = ns.ParseDuelMessage("Borin Stonehelm has fled from Asha Brightvale in a duel")
check("parse fled surnames, winner is the one who stayed",
  w == "Asha Brightvale" and l == "Borin Stonehelm" and o == "fled",
  tostring(w) .. " / " .. tostring(l) .. " / " .. tostring(o))

w, l, o = ns.ParseDuelMessage("|Hplayer:Asha Brightvale|h[Asha Brightvale]|h has defeated Borin Stonehelm in a duel")
check("parse knockout with player link", w == "Asha Brightvale" and l == "Borin Stonehelm" and o == "knockout",
  tostring(w) .. " / " .. tostring(l))

w = ns.ParseDuelMessage("Asha Brightvale has come online.")
check("unrelated system line is ignored", w == nil)

-- Level rule.
local ok, reason = ns.EvaluateDuel("A", "B", "knockout", 60, 60, "t", "t")
check("60/60 is counted", ok == true, reason)
ok, reason = ns.EvaluateDuel("A", "B", "knockout", 60, 42, "t", "t")
check("60/42 is rejected", ok == false, reason)
ok, reason = ns.EvaluateDuel("A", "B", "fled", 60, nil, "t", "missing")
check("unknown level is rejected", ok == false, reason)

-- Fake test duel path.
printed = {}
ns.InsertTestDuel("")
check("testduel saved one row", #DuelBookDB.duels == 1 and DuelBookDB.duels[1].isTest == true)
check("testduel is knockout 60/60",
  DuelBookDB.duels[1].outcome == "knockout"
    and DuelBookDB.duels[1].winnerLevel == 60
    and DuelBookDB.duels[1].loserLevel == 60)

ns.InsertTestDuel("fled")
check("testduel fled saved", #DuelBookDB.duels == 2 and DuelBookDB.duels[2].outcome == "fled")

ns.InsertTestDuel("under60")
check("under60 test is not saved", #DuelBookDB.duels == 2)

-- Persistence marker.
ns.WritePersistMarker()
check("persist counter starts at 1", DuelBookDB.persist.counter == 1)
check("persist time uses GetServerTime", DuelBookDB.persist.timeSource == "GetServerTime")
ns.persistReported = false
printed = {}
ns.ReportPersistence()
local found = false
local notes = DuelBookDB.notifications or {}
for i = 1, #notes do
  if string.find(notes[i].text or "", "marker found", 1, true) then
    found = true
  end
end
local chatQuiet = true
for i = 1, #printed do
  if string.find(printed[i], "Loaded.", 1, true) or string.find(printed[i], "marker", 1, true) then
    chatQuiet = false
  end
end
check("persist report finds marker", found)
check("login persistence stays out of chat", chatQuiet)

-- Missing knockout global must be reported by name.
check("KNOCKED_OUT is absent in this mock, matching research", DUEL_WINNER_KNOCKED_OUT == nil)
check("KNOCKOUT is present", type(DUEL_WINNER_KNOCKOUT) == "string")

print("")
print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then
  os.exit(1)
end
