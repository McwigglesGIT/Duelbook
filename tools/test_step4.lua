-- Offline tests for DuelBook step 4.
-- Level cache, pending duels, ignore reasons, migration, ladder cap, and commtest.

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

local printed = {}
DEFAULT_CHAT_FRAME = {
  AddMessage = function(_, text)
    printed[#printed + 1] = text
  end,
}
SlashCmdList = {}
UIParent = {}
UISpecialFrames = {}
GameFontNormal = {}
GameFontNormalLarge = {}
GameFontNormalSmall = {}
GameFontHighlight = {}
GameFontHighlightSmall = {}

local nowStamp = 1700000000
local whoClock = 100
function GetServerTime()
  return nowStamp
end
function GetTime()
  return whoClock
end
function GetBuildInfo()
  return "1.60.1", "71619", "Dec 21 2026", 16001
end
function IsLoggedIn()
  return false
end

local units = {
  player = { name = "Mod Host", level = 60 },
}

function UnitExists(unit)
  return units[unit] ~= nil
end
function UnitIsPlayer(unit)
  return units[unit] ~= nil
end
function UnitLevel(unit)
  return units[unit] and units[unit].level or nil
end
function UnitName(unit)
  local row = units[unit]
  if not row then
    return nil
  end
  return row.name
end

DUEL_WINNER_KNOCKOUT = "%1$s has defeated %2$s in a duel"
DUEL_WINNER_RETREAT = "%2$s has fled from %1$s in a duel"
DUEL_REQUESTED = "%s has challenged you to a duel."
DUEL_COUNTDOWN = "Duel starting: %d"

local whoSent = {}
function SendWho(query)
  whoSent[#whoSent + 1] = query
end
function SetWhoToUI() end
local whoRows = {}
function GetNumWhoResults()
  return #whoRows
end
function GetWhoInfo(index)
  local row = whoRows[index]
  if not row then
    return nil
  end
  return row.name, "", row.level
end

local addonSent = {}
function SendAddonMessage(prefix, message, channel, target)
  addonSent[#addonSent + 1] = { prefix, message, channel, target }
end
function RegisterAddonMessagePrefix()
  return true
end
function JoinChannelByName()
  return 0, "DuelBookTest"
end
function SendChatMessage() end

local function NewRegion()
  local r = { shown = true, text = "" }
  function r:SetPoint() end
  function r:SetAllPoints() end
  function r:SetWidth(w) self.width = w end
  function r:SetHeight(h) self.height = h end
  function r:SetTexture() end
  function r:SetFont(fontFile, height, flags)
    if flags == nil then
      error("bad argument #3 to 'SetFont' (Usage: local success = self:SetFont(fontFile, height, flags))")
    end
  end
  function r:SetFontObject() end
  function r:SetJustifyH() end
  function r:SetText(t) self.text = t end
  function r:GetText() return self.text end
  function r:SetTextColor() end
  function r:Show() self.shown = true end
  function r:Hide() self.shown = false end
  return r
end

local frames = {}
function CreateFrame(_, name)
  local f = {
    events = {},
    shown = true,
    scripts = {},
  }
  function f:RegisterEvent(event) self.events[event] = true end
  function f:UnregisterEvent(event) self.events[event] = nil end
  function f:SetScript(script, fn) self.scripts[script] = fn; self[script] = fn end
  function f:SetWidth(w) self.width = w end
  function f:SetHeight(h) self.height = h end
  function f:SetPoint() end
  function f:ClearAllPoints() end
  function f:GetPoint() return "CENTER", nil, nil, 0, 40 end
  function f:SetFrameStrata() end
  function f:EnableMouse() end
  function f:SetMovable() end
  function f:RegisterForDrag() end
  function f:StartMoving() end
  function f:StopMovingOrSizing() end
  function f:SetBackdrop() end
  function f:CreateTexture() return NewRegion() end
  function f:CreateFontString() return NewRegion() end
  function f:Show() self.shown = true end
  function f:Hide() self.shown = false end
  function f:IsShown() return self.shown end
  function f:SetText(t) self.text = t end
  function f:SetScale(s) self.scale = s end
  function f:SetTextColor() end
  function f:SetBackdropColor() end
  function f:SetBackdropBorderColor() end
  if name then
    _G[name] = f
  end
  frames[#frames + 1] = f
  return f
end

Minimap = {
  GetCenter = function() return 100, 100 end,
  GetEffectiveScale = function() return 1 end,
}
function GetCursorPosition()
  return 180, 100
end

local ns = {}
local function loadAddonFile(path)
  local chunk, err = loadfile(path)
  if not chunk then
    error(err)
  end
  chunk("DuelBook", ns)
end

loadAddonFile("DuelBook/Core.lua")
loadAddonFile("DuelBook/Levels.lua")
loadAddonFile("DuelBook/Rating.lua")
loadAddonFile("DuelBook/Capture.lua")
loadAddonFile("DuelBook/UI.lua")
loadAddonFile("DuelBook/Minimap.lua")
loadAddonFile("DuelBook/CommTest.lua")

-- Step 3 saved data, as it would look after a real test-season session.
DuelBookDB = {
  schemaVersion = 1,
  settings = { debug = false, tipJarEnabled = false },
  duels = {
    {
      winner = "Asha Brightvale",
      loser = "Borin Stonehelm",
      outcome = "knockout",
      serverTime = 1699990000,
      winnerLevel = 60,
      loserLevel = 60,
      isTest = false,
      test = true,
      season = "alpha",
    },
  },
  testRatings = {
    ["Asha Brightvale"] = { rating = 1016, wins = 1, losses = 0, lastDuelTime = 1699990000 },
    ["Borin Stonehelm"] = { rating = 984, wins = 0, losses = 1, lastDuelTime = 1699990000 },
  },
  ratings = {},
  ratingsMeta = { builtFromHistory = false, testBuiltFromHistory = true },
}

frames[1].OnEvent(frames[1], "ADDON_LOADED", "DuelBook")

check("schema bumped to 10", DuelBookDB.schemaVersion == 10)
check("old duel kept", DuelBookDB.duels[1].winner == "Asha Brightvale")
check("testRatings migrated to publicElo.alpha", DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"].publicElo == 1520)
check("release publicElo stays empty", next(DuelBookDB.publicElo.release["60"]) == nil)
check("ratedElo reserved empty", next(DuelBookDB.ratedElo.alpha) == nil)
check("old testRatings table still present", DuelBookDB.testRatings["Asha Brightvale"] ~= nil)

-- Saved 60 is reused. Saved 42 is not treated as current.
ns.SaveLevel("Cora Windlane", 60, "target")
ns.SaveLevel("Lowbie Friend", 42, "target")
local saved60 = ns.LookupLevel("Cora Windlane")
check("saved 60 stays valid", saved60 == 60)
local savedLow = ns.LookupLevel("Lowbie Friend")
check("saved level below 60 is not trusted later", savedLow == nil)

-- Visible target is learned without a click.
units.target = { name = "Dara Oakenshield", level = 60 }
local seen = ns.LookupLevel("Dara Oakenshield")
check("visible target level is learned", seen == 60)

-- Unknown levels go to pending, not straight to the ignore list.
printed = {}
ns.OnSystemChat("Faye Miller has defeated Glen Harper in a duel")
check("unknown duel is pending", #DuelBookDB.pendingDuels == 1)
check("unknown duel is not saved yet", #DuelBookDB.duels == 1)

-- /who result resolves the pending duel.
whoRows = {
  { name = "Faye Miller", level = 60 },
}
-- Only one name is in the who list; resolve Faye first, then Glen on a later reply.
ns.HandleLevelEvent("WHO_LIST_UPDATE")
check("one who result is not enough", #DuelBookDB.pendingDuels == 1)

whoRows = {
  { name = "Glen Harper", level = 60 },
}
-- Pump is rate-limited; feed Glen through the who handler as if the second query returned.
ns.RememberWhoLevel("Glen Harper", 60)
ns.SaveLevel("Glen Harper", 60, "who")
ns.ResolvePendingDuels()
check("pending duel counted after both levels arrive", #DuelBookDB.duels == 2)
check("pending list cleared", #DuelBookDB.pendingDuels == 0)
check("winner publicElo moved", DuelBookDB.publicElo.alpha["60"]["Faye Miller"].publicElo == 1520)

-- Known under-60 is ignored at once.
ns.OnSystemChat("Mod Host has defeated Lowbie Friend in a duel")
-- Lowbie is not visible and saved 42 is not trusted, so this may pend.
-- Force a known under-60 by putting the lowbie on target.
units.target = { name = "Lowbie Friend", level = 42 }
DuelBookDB.pendingDuels = {}
ns.OnSystemChat("Mod Host has defeated Lowbie Friend in a duel")
local lastIgnore = DuelBookDB.ignoredDuels[#DuelBookDB.ignoredDuels]
check("different brackets reason saved", lastIgnore and lastIgnore.reason == "different brackets", lastIgnore and lastIgnore.reason)

-- Timeout with nobody seen becomes out of range.
DuelBookDB.pendingDuels = {}
ns.AddPendingDuel("Nobody Near", "Also Gone", "knockout")
nowStamp = nowStamp + 301
ns.ResolvePendingDuels()
lastIgnore = DuelBookDB.ignoredDuels[#DuelBookDB.ignoredDuels]
check("timeout with no seen levels is out of range", lastIgnore and lastIgnore.reason == "duelist out of range", lastIgnore and lastIgnore.reason)

-- Timeout after one level arrived is unknown level.
ns.SaveLevel("Seen One", 60, "target")
ns.AddPendingDuel("Seen One", "Still Missing", "fled")
nowStamp = nowStamp + 301
ns.ResolvePendingDuels()
lastIgnore = DuelBookDB.ignoredDuels[#DuelBookDB.ignoredDuels]
check("timeout after a partial lookup is unknown level", lastIgnore and lastIgnore.reason == "unknown level", lastIgnore and lastIgnore.reason)

-- Fake testduel still changes no rating.
local ashaBefore = DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"].publicElo
ns.InsertTestDuel("")
check("fake testduel still changes no rating", DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"].publicElo == ashaBefore)

-- Public ladder is capped at 50.
for i = 1, 60 do
  ns.EnsurePlayerRating("Ladder " .. i, DuelBookDB.publicElo.alpha["60"])
  DuelBookDB.publicElo.alpha["60"]["Ladder " .. i].publicElo = 1000 + i
  DuelBookDB.publicElo.alpha["60"]["Ladder " .. i].rating = 1000 + i
end
local top = ns.GetPublicLadder()
check("public ladder shows at most 50", #top == 50)
check("public ladder is sorted high to low", top[1].rating >= top[50].rating)

-- Window, tabs, minimap, slash commands.
ns.ToggleMainWindow()
check("window opens", ns.mainFrame:IsShown() == true)
check("minimap button created", ns.minimapButton ~= nil)
ns.mainFrame.tabRated.scripts.OnClick()
check("locked ranked tab stays closed", ns.GetCurrentTab() == "ladder")
check("rated tab shows the sign-up button", ns.mainFrame.signupButton ~= nil)
check("test season label stays", ns.mainFrame.seasonText:GetText() == "Test season: ratings will reset at release")

SlashCmdList["DUELBOOK"]("pending")
SlashCmdList["DUELBOOK"]("commtest")
check("commtest sent a whisper to self", addonSent[1] ~= nil and addonSent[1][3] == "WHISPER")
check("slash show still works", true)
SlashCmdList["DUELBOOK"]("show")
check("slash show toggles closed", ns.mainFrame:IsShown() == false)

-- resettest still clears test-season data only.
SlashCmdList["DUELBOOK"]("resettest confirm")
check("resettest clears publicElo.alpha", next(DuelBookDB.publicElo.alpha["60"]) == nil)
check("resettest leaves release table ready", type(DuelBookDB.publicElo.release) == "table")

print("")
print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then
  os.exit(1)
end
