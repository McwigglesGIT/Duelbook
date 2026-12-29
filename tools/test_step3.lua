-- Offline tests for DuelBook step 3.
-- Checks Elo math, test-season tables, fake testduel isolation, reset, and UI load.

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
  function f:SetScript(script, fn) self.scripts[script] = fn; self[script] = fn end
  function f:SetWidth(w) self.width = w end
  function f:SetHeight(h) self.height = h end
  function f:SetPoint() end
  function f:ClearAllPoints() end
  function f:GetPoint() return "CENTER", nil, nil, 0, 0 end
  function f:SetFrameStrata() end
  function f:EnableMouse() end
  function f:SetMovable() end
  function f:RegisterForDrag() end
  function f:StartMoving() end
  function f:StopMovingOrSizing() end
  function f:EnableMouseWheel() end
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

function GetServerTime()
  return 1700000000
end
function GetBuildInfo()
  return "1.60.1", "71619", "Dec 21 2026", 16001
end
function IsLoggedIn()
  return false
end
function UnitExists() return false end
function UnitIsPlayer() return false end
function UnitLevel() return nil end
function UnitName() return nil end

DUEL_WINNER_KNOCKOUT = "%1$s has defeated %2$s in a duel"
DUEL_WINNER_RETREAT = "%2$s has fled from %1$s in a duel"
DUEL_REQUESTED = "%s has challenged you to a duel."
DUEL_COUNTDOWN = "Duel starting: %d"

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

DuelBookDB = nil
frames[1].OnEvent(frames[1], "ADDON_LOADED", "DuelBook")

check("TEST_SEASON flag is on", ns.TEST_SEASON == true)
check("real ratings table exists", type(DuelBookDB.ratings) == "table")
check("test ratings table exists", type(DuelBookDB.testRatings) == "table")
check("publicElo.alpha exists", type(DuelBookDB.publicElo) == "table" and type(DuelBookDB.publicElo.alpha) == "table")
check("ratedElo reserved", type(DuelBookDB.ratedElo) == "table" and type(DuelBookDB.ratedElo.alpha) == "table")
check("window created hidden", ns.mainFrame and ns.mainFrame:IsShown() == false)
check("Escape list contains the window", UISpecialFrames[1] == "DuelBookMainFrame" or UISpecialFrames[#UISpecialFrames] == "DuelBookMainFrame")

-- Elo example the owner can verify by hand.
local win, loss = ns.CalculateElo(1500, 1500)
check("1500 vs 1500 winner becomes 1520", win == 1520, tostring(win))
check("1500 vs 1500 loser becomes 1480", loss == 1480, tostring(loss))

-- Fake testduel must not change any ratings.
ns.InsertTestDuel("")
check("fake testduel saved", #DuelBookDB.duels == 1 and DuelBookDB.duels[1].isTest == true)
check("fake testduel stamped as test season", DuelBookDB.duels[1].test == true and DuelBookDB.duels[1].season == "alpha")
check("fake testduel does not touch test ratings", next(DuelBookDB.testRatings) == nil)
check("fake testduel does not touch real ratings", next(DuelBookDB.ratings) == nil)

-- Real captured duel updates test ratings only.
ns.ConsiderDuel("Asha Brightvale", "Borin Stonehelm", "knockout", 60, 60, "test", "test", false)
check("real duel stamped as test season", DuelBookDB.duels[2].test == true and DuelBookDB.duels[2].isTest == false)
check("winner test rating 1520", DuelBookDB.testRatings["Asha Brightvale"].rating == 1520)
check("loser test rating 1480", DuelBookDB.testRatings["Borin Stonehelm"].rating == 1480)
check("winner publicElo 1520", DuelBookDB.publicElo.alpha["60"]["Asha Brightvale"].publicElo == 1520)
check("loser publicElo 1480", DuelBookDB.publicElo.alpha["60"]["Borin Stonehelm"].publicElo == 1480)
check("rating delta stored on the duel", DuelBookDB.duels[2].winnerDelta == 20 and DuelBookDB.duels[2].loserDelta == -20)
check("winner has 1 win", DuelBookDB.testRatings["Asha Brightvale"].wins == 1)
check("loser has 1 loss", DuelBookDB.testRatings["Borin Stonehelm"].losses == 1)
check("real ratings still empty", next(DuelBookDB.ratings) == nil)

-- Second real duel: 1520 vs a new 1500 player.
ns.ConsiderDuel("Asha Brightvale", "Cora Windlane", "fled", 60, 60, "test", "test", false)
local board = ns.GetLeaderboard()
check("leaderboard sorted by rating desc", board[1].name == "Asha Brightvale" and board[1].rating > board[2].rating)
check("leaderboard has 3 players", #board == 3)

-- Recent duels returns newest first, max 20.
local recent = ns.GetRecentDuels(20)
check("recent duels newest first", recent[1].loser == "Cora Windlane")

-- Reset ratings confirm clears test ratings only.
ns.ResetRatings("nope")
check("reset without confirm keeps ratings", DuelBookDB.testRatings["Asha Brightvale"] ~= nil)
ns.ResetRatings("confirm")
check("reset confirm clears test ratings", next(DuelBookDB.testRatings) == nil)
check("reset confirm keeps duel history", #DuelBookDB.duels == 3)
ns.RebuildRatings(true)
check("rebuild restores test ratings", DuelBookDB.testRatings["Asha Brightvale"] ~= nil)
check("rebuild still leaves real ratings empty", next(DuelBookDB.ratings) == nil)

-- resettest confirm wipes test duels and test ratings.
ns.ResetTestSeason("nope")
check("resettest without confirm keeps duels", #DuelBookDB.duels == 3)
ns.ResetTestSeason("confirm")
check("resettest wipes test duels", #DuelBookDB.duels == 0)
check("resettest wipes test ratings", next(DuelBookDB.testRatings) == nil)
check("resettest leaves real ratings empty and ready", type(DuelBookDB.ratings) == "table" and next(DuelBookDB.ratings) == nil)

-- UI toggle and tab refresh should not error, even with more rows than fit.
for i = 1, 12 do
  ns.ConsiderDuel("Player " .. i, "Rival " .. i, "knockout", 60, 60, "test", "test", false)
end
ns.ToggleMainWindow()
check("show opens the window", ns.mainFrame:IsShown() == true)
ns.mainFrame.tabRated.scripts.OnClick()
check("locked ranked tab stays closed", ns.GetCurrentTab() == "ladder")
check("rated tab shows the sign-up button", ns.mainFrame.signupButton ~= nil)
ns.mainFrame.tabLadder.scripts.OnClick()
check("public ladder tab returns", ns.mainFrame.ladderTitle.shown == true)
ns.ToggleMainWindow()
check("show again closes the window", ns.mainFrame:IsShown() == false)

-- Slash command still exists.
check("slash handler registered", type(SlashCmdList["DUELBOOK"]) == "function")
SlashCmdList["DUELBOOK"]("show")
check("slash show opens the window", ns.mainFrame:IsShown() == true)

print("")
print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then
  os.exit(1)
end
