-- Offline tests for DuelBook 0.7.2 level brackets and faction themes.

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
GameFontDisable = {}

local nowStamp = 1700000000
function GetServerTime() return nowStamp end
function GetTime() return 100 end
function GetBuildInfo() return "1.60.1", "71619", "Dec 21 2026", 16001 end
function IsLoggedIn() return false end
function GetZoneText() return "Tirisfal Glades" end
function UnitFactionGroup() return "Horde" end

local units = { player = { name = "Mod Host", level = 60, classFile = "MAGE" } }
function UnitExists(unit) return units[unit] ~= nil end
function UnitIsPlayer(unit) return units[unit] ~= nil end
function UnitLevel(unit) return units[unit] and units[unit].level or nil end
function UnitName(unit)
  local row = units[unit]
  return row and row.name or nil
end
function UnitClass(unit)
  local row = units[unit]
  if not row then return nil end
  return row.classFile, row.classFile
end

DUEL_WINNER_KNOCKOUT = "%1$s has defeated %2$s in a duel"
DUEL_WINNER_RETREAT = "%2$s has fled from %1$s in a duel"
DUEL_REQUESTED = "%s has challenged you to a duel."
DUEL_COUNTDOWN = "Duel starting: %d"

function SendAddonMessage() end
function RegisterAddonMessagePrefix() return true end
function JoinChannelByName() return 0, "DuelBookShare" end
function SendChatMessage() end
function GetChannelName() return 7 end
function GetNumPartyMembers() return 1 end
function GetNumRaidMembers() return 0 end
function GetGuildInfo() return "Test Guild" end

local function NewRegion()
  local r = { shown = true, text = "" }
  function r:SetPoint() end
  function r:ClearAllPoints() end
  function r:SetAllPoints() end
  function r:SetWidth(w) self.width = w end
  function r:SetHeight(h) self.height = h end
  function r:SetTexture(path) self.texture = path end
  function r:GetTexture() return self.texture end
  function r:SetColorTexture() end
  function r:SetVertexColor() end
  function r:SetAlpha() end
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
  function r:IsShown() return self.shown end
  function r:SetTexCoord() end
  return r
end

local frames = {}
function CreateFrame(_, name)
  local f = { events = {}, shown = true, scripts = {}, mouse = true }
  function f:RegisterEvent(event) self.events[event] = true end
  function f:SetScript(script, fn) self.scripts[script] = fn; self[script] = fn end
  function f:SetWidth(w) self.width = w end
  function f:SetHeight(h) self.height = h end
  function f:GetWidth() return self.width or 460 end
  function f:GetHeight() return self.height or 660 end
  function f:SetPoint() end
  function f:ClearAllPoints() end
  function f:GetPoint() return "CENTER", nil, nil, 0, 40 end
  function f:SetFrameStrata() end
  function f:SetFrameLevel(level) self.level = level end
  function f:GetFrameLevel() return self.level or 1 end
  function f:EnableMouse(flag) self.mouse = flag ~= false end
  function f:EnableMouseWheel() end
  function f:SetMovable() end
  function f:RegisterForDrag() end
  function f:StartMoving() end
  function f:StopMovingOrSizing() end
  function f:SetScale(s) self.scale = s end
  function f:CreateTexture() return NewRegion() end
  function f:CreateFontString() return NewRegion() end
  function f:Show() self.shown = true end
  function f:Hide() self.shown = false end
  function f:IsShown() return self.shown end
  function f:SetText(t) self.text = t end
  function f:GetText() return self.text or "" end
  function f:SetAutoFocus() end
  function f:SetMultiLine() end
  function f:SetTextInsets() end
  function f:HighlightText() end
  function f:SetFocus() end
  function f:ClearFocus() end
  if name then _G[name] = f end
  frames[#frames + 1] = f
  return f
end

Minimap = {
  GetCenter = function() return 100, 100 end,
  GetEffectiveScale = function() return 1 end,
}
function GetCursorPosition() return 180, 100 end

dofile("tools/client_stub.lua")

local ns = {}
local function loadAddonFile(path)
  local chunk, err = loadfile(path)
  if not chunk then error(err) end
  chunk("DuelBook", ns)
end

loadAddonFile("DuelBook/Core.lua")
loadAddonFile("DuelBook/Bugs.lua")
loadAddonFile("DuelBook/Levels.lua")
loadAddonFile("DuelBook/Rating.lua")
loadAddonFile("DuelBook/Capture.lua")
loadAddonFile("DuelBook/Comm.lua")
loadAddonFile("DuelBook/Rated.lua")
loadAddonFile("DuelBook/Match.lua")
loadAddonFile("DuelBook/UI.lua")
loadAddonFile("DuelBook/Minimap.lua")
loadAddonFile("DuelBook/Options.lua")
loadAddonFile("DuelBook/CommTest.lua")

DuelBookDB = nil
frames[1].OnEvent(frames[1], "ADDON_LOADED", "DuelBook")
frames[1].OnEvent(frames[1], "PLAYER_LOGIN")

check("version is 0.7.8", ns.VERSION == "0.7.8" and ns.ADDON_VERSION == "0.7.8")
check("schema is 9", DuelBookDB.schemaVersion == 9)
check("ladder filter defaults to the player's bracket", DuelBookDB.settings.ladderBracket == 60)
check("recent filter defaults to the player's bracket", DuelBookDB.settings.recentBracket == 60)
check("ranked feature starts off", ns.FEATURE_RANKED == false)
check("leagues feature starts off", ns.FEATURE_LEAGUES == false)

-- Bracket boundaries.
check("level 9 has no bracket", ns.BracketForLevel(9) == nil)
check("level 10 is bracket 10", ns.BracketForLevel(10) == 10)
check("level 19 is bracket 10", ns.BracketForLevel(19) == 10)
check("level 20 is bracket 20", ns.BracketForLevel(20) == 20)
check("level 59 is bracket 50", ns.BracketForLevel(59) == 50)
check("level 60 is bracket 60", ns.BracketForLevel(60) == 60)

-- Player default bracket from UnitLevel. Under 10 opens 10-19.
local defaultCases = {
  { 9, 10 },
  { 10, 10 },
  { 19, 10 },
  { 20, 20 },
  { 59, 50 },
  { 60, 60 },
}
for i = 1, #defaultCases do
  units.player.level = defaultCases[i][1]
  check("level " .. defaultCases[i][1] .. " defaults to bracket " .. defaultCases[i][2], ns.PlayerBracket() == defaultCases[i][2], tostring(ns.PlayerBracket()))
end
units.player.level = 60

local ok, reason = ns.EvaluateDuel("A", "B", "knockout", 23, 27, "t", "t")
check("23 vs 27 counts in 20-29", ok == true, reason)
ok, reason = ns.EvaluateDuel("A", "B", "knockout", 58, 60, "t", "t")
check("58 vs 60 is different brackets", ok == false and reason == "different brackets", reason)
ok, reason = ns.EvaluateDuel("A", "B", "knockout", 9, 9, "t", "t")
check("below 10 is never counted", ok == false and reason == "below level 10", reason)
ok, reason = ns.EvaluateDuel("A", "B", "knockout", 10, 19, "t", "t")
check("10 vs 19 counts in 10-19", ok == true, reason)
ok, reason = ns.EvaluateDuel("A", "B", "fled", 20, nil, "t", "missing")
check("unknown level is still rejected", ok == false, reason)

-- Same-bracket public duel updates only that ladder.
ns.ConsiderDuel("Nia Brook", "Oren Vale", "knockout", 23, 27, "test", "test", false)
check("20-29 duel stores bracket 20", DuelBookDB.duels[#DuelBookDB.duels].bracket == 20)
check("20-29 winner is on the 20 ladder", DuelBookDB.publicElo.alpha["20"]["Nia Brook"].publicElo == 1520)
check("20-29 duel does not touch the 60 ladder", DuelBookDB.publicElo.alpha["60"]["Nia Brook"] == nil)

ns.ConsiderDuel("Nia Brook", "Pia Shore", "knockout", 60, 60, "test", "test", false)
check("same player can appear on the 60 ladder", DuelBookDB.publicElo.alpha["60"]["Nia Brook"] ~= nil)
check("20 ladder rating stayed put", DuelBookDB.publicElo.alpha["20"]["Nia Brook"].publicElo == 1520)

-- Elo tuning.
check("start rating is 1500", ns.RATING_START == 1500 and ns.RATED_START == 1500)
check("equal ratings expect 0.5", math.abs(ns.ExpectedScore(1500, 1500) - 0.5) < 0.000001)
check("19 games still use K 40", ns.KFactor(1500, 19) == 40)
check("20 games use K 24", ns.KFactor(1500, 20) == 24)
check("2199 after 20 games still uses K 24", ns.KFactor(2199, 20) == 24)
check("2200 after 20 games uses K 16", ns.KFactor(2200, 20) == 16)
check("2199 with 19 games stays provisional", ns.KFactor(2199, 19) == 40)
local settledWin, settledLoss = ns.CalculateElo(1500, 1500, 20, 20)
check("settled 1500 vs 1500 moves by 12", settledWin == 1512 and settledLoss == 1488, tostring(settledWin) .. "/" .. tostring(settledLoss))
local highWin = ns.CalculateElo(2200, 2200, 20, 20)
check("2200 vs 2200 with K 16 moves by 8", highWin == 2208, tostring(highWin))
check("provisional rating shows a question mark", ns.FormatRating(1520, 1) == "1520 ?")
check("20 games drops the provisional mark", ns.FormatRating(1600, 20) == "1600")
check("public pair cap is 3", ns.PUBLIC_PAIR_CAP == 3)

-- First 3 counted duels of a pair on one server day change ratings. The 4th is recorded and skipped.
for _ = 1, 4 do
  nowStamp = nowStamp + 120
  ns.ConsiderDuel("Cap Winner", "Cap Loser", "knockout", 60, 60, "test", "test", false)
end
local skipped = 0
local countedPair = 0
for i = 1, #DuelBookDB.duels do
  local duel = DuelBookDB.duels[i]
  if duel.winner == "Cap Winner" and duel.loser == "Cap Loser" then
    if duel.ratingSkip == "daily pair cap" then
      skipped = skipped + 1
    else
      countedPair = countedPair + 1
    end
  end
end
check("four same-day pair duels are saved", countedPair + skipped == 4, tostring(countedPair) .. "+" .. tostring(skipped))
check("only the first 3 pair duels count", countedPair == 3 and skipped == 1, tostring(countedPair) .. "/" .. tostring(skipped))
check("capped pair still has 3 wins", DuelBookDB.publicElo.alpha["60"]["Cap Winner"].wins == 3)
nowStamp = nowStamp + 86400
ns.ConsiderDuel("Cap Winner", "Cap Loser", "knockout", 60, 60, "test", "test", false)
check("next server day counts the pair again", DuelBookDB.publicElo.alpha["60"]["Cap Winner"].wins == 4)
check("next-day duel is not pair-capped", DuelBookDB.duels[#DuelBookDB.duels].ratingSkip == nil)
local ratingAfterDay = DuelBookDB.publicElo.alpha["60"]["Cap Winner"].publicElo
ns.InsertTestDuel("60")
check("testduel still changes no rating", DuelBookDB.publicElo.alpha["60"]["Cap Winner"].publicElo == ratingAfterDay and DuelBookDB.duels[#DuelBookDB.duels].isTest == true)

-- Cross-bracket chat result is skipped.
units.target = { name = "High Sixty", level = 60 }
units.mouseover = { name = "Mid Fifty", level = 58 }
local before = #DuelBookDB.duels
ns.OnSystemChat("High Sixty has defeated Mid Fifty in a duel")
check("cross-bracket chat duel is not saved", #DuelBookDB.duels == before)
local lastIgnore = DuelBookDB.ignoredDuels[#DuelBookDB.ignoredDuels]
check("cross-bracket skip reason", lastIgnore and lastIgnore.reason == "different brackets", lastIgnore and lastIgnore.reason)

-- Fake testduel with a level stays a test row.
local ratingBefore = DuelBookDB.publicElo.alpha["20"]["Nia Brook"].publicElo
ns.InsertTestDuel("25")
local fake = DuelBookDB.duels[#DuelBookDB.duels]
check("testduel 25 saves a 20-29 test row", fake.isTest == true and fake.bracket == 20 and fake.winnerLevel == 25)
check("testduel 25 changes no rating", DuelBookDB.publicElo.alpha["20"]["Nia Brook"].publicElo == ratingBefore)

printed = {}
SlashCmdList["DUELBOOK"]("list 20")
local sawList = false
for i = 1, #printed do
  if string.find(printed[i], "20-29", 1, true) then
    sawList = true
  end
end
check("list 20 prints the 20-29 bracket", sawList)

printed = {}
SlashCmdList["DUELBOOK"]("list")
local sawOwn = false
local sawOther = false
for i = 1, #printed do
  if string.find(printed[i], "Level 60", 1, true) or string.find(printed[i], " in Level 60", 1, true) then
    sawOwn = true
  end
  if string.find(printed[i], "Nia Brook", 1, true) and string.find(printed[i], "20-29", 1, true) then
    sawOther = true
  end
end
check("list with no arg uses the player's own bracket", sawOwn and not sawOther, printed[1])

-- Sharing: missing bracket counts only for 60/60.
DuelBookDB.settings.shareEnabled = true
local oldSixty = "DB5|1|D|OldSixty|Share Sixty|Share Other|" .. nowStamp .. "|knockout|Share Sixty|60|60|0.7.1"
check("old 60/60 payload without bracket is accepted", ns.HandleSharePayload(oldSixty, "Share Sixty") == true)
local oldLow = "DB5|1|D|OldLow|Low One|Low Two|" .. (nowStamp + 200) .. "|knockout|Low One|25|25|0.7.1"
check("old payload without bracket is ignored below 60", ns.HandleSharePayload(oldLow, "Low One") == false)
local bracketMsg = ns.EncodeDuel({
  id = ns.MakeDuelId("Share Twenty", "Share Mate", "knockout", nowStamp + 400),
  winner = "Share Twenty",
  loser = "Share Mate",
  serverTime = nowStamp + 400,
  outcome = "knockout",
  winnerLevel = 22,
  loserLevel = 28,
  bracket = 20,
}, "Share Twenty")
check("new payload includes bracket", string.find(bracketMsg, "|20", 1, true) ~= nil, bracketMsg)
check("bracket payload is accepted", ns.HandleSharePayload(bracketMsg, "Share Twenty") == true)
check("shared 20-29 duel stored", DuelBookDB.duels[#DuelBookDB.duels].bracket == 20)

-- Migration of a 0.7.1 save.
DuelBookDB = {
  schemaVersion = 7,
  settings = { debug = false },
  duels = {
    {
      winner = "Old A",
      loser = "Old B",
      outcome = "knockout",
      serverTime = 1699990000,
      winnerLevel = 60,
      loserLevel = 60,
      isTest = false,
      test = true,
      season = "alpha",
    },
  },
  publicElo = {
    alpha = {
      ["Old A"] = { publicElo = 1016, rating = 1016, wins = 1, losses = 0, lastDuelTime = 1699990000 },
    },
    release = {},
  },
  ratingsMeta = { builtFromHistory = true, testBuiltFromHistory = true },
}
ns.InitDB()
check("migration bumps schema to 9", DuelBookDB.schemaVersion == 9)
check("old duel becomes bracket 60", DuelBookDB.duels[1].bracket == 60)
check("old ratings move under bracket 60", DuelBookDB.publicElo.alpha["60"]["Old A"].publicElo == 1016)
check("other brackets start empty", next(DuelBookDB.publicElo.alpha["20"]) == nil)
ns.InitRatings()
check("migration rebuilds onto the 1500 scale", DuelBookDB.publicElo.alpha["60"]["Old A"].publicElo == 1520)
check("migration rebuild keeps the release ladder empty", next(DuelBookDB.publicElo.release["60"]) == nil)
check("rebuilt loser starts from 1500", DuelBookDB.publicElo.alpha["60"]["Old B"].publicElo == 1480)

-- Ladder and recent filters, plus faction theme.
ns.InitUI()
ns.ToggleMainWindow()
check("ladder dropdown defaults to Level 60 (you)", ns.mainFrame.ladderBracketButton:GetText() == "Level 60 (you)")
check("ladder has no weekly toggle", ns.mainFrame.weekButton == nil and ns.mainFrame.allTimeButton == nil)
check("public ladder header stays Rating", ns.mainFrame.ladderHeader.labels[5]:GetText() == "Rating")
ns.mainFrame.ladderBracketButton.scripts.OnClick()
check("ladder dropdown opens", ns.mainFrame.bracketMenu:IsShown() == true)
check("own bracket is marked in the dropdown", ns.mainFrame.bracketMenu.buttons[6]:GetText() == "Level 60 (you)")
DuelBookDB.settings.ladderBracket = 20
ns.RefreshUI()
check("ladder dropdown can browse 20-29", ns.mainFrame.ladderBracketButton:GetText() == "Level 20-29")
ns.ToggleMainWindow()
ns.ToggleMainWindow()
check("reopening the window resets to the player's bracket", ns.mainFrame.ladderBracketButton:GetText() == "Level 60 (you)")
ns.mainFrame.tabRecent.scripts.OnClick()
check("recent dropdown defaults to the player's bracket", ns.mainFrame.recentBracketButton:GetText() == "Level 60 (you)")

units.player.level = 19
ns.ResetBracketFiltersToPlayer()
units.player.level = 20
frames[1].OnEvent(frames[1], "PLAYER_LEVEL_UP", 20)
check("level up into 20-29 switches the ladder default", DuelBookDB.settings.ladderBracket == 20)
local sawEnter = false
local notes = DuelBookDB.notifications or {}
for i = 1, #notes do
  if notes[i].text == "You've entered the 20-29 ladder." then
    sawEnter = true
  end
end
check("level up posts the new ladder notification", sawEnter)
units.player.level = 60
ns.ResetBracketFiltersToPlayer()

check("nav labels are Ladder, Ranked, Leagues, Recent, Notifications", ns.mainFrame.tabLadder:GetText() == "Ladder" and ns.mainFrame.tabRated:GetText() == "Ranked" and ns.mainFrame.tabLeagues:GetText() == "Leagues" and ns.mainFrame.tabRecent:GetText() == "Recent" and ns.mainFrame.tabNotify:GetText() == "Notifications")
check("ranked and leagues tabs are locked", ns.mainFrame.tabRated.locked == true and ns.mainFrame.tabLeagues.locked == true)
check("ranked lock mark is shown", ns.mainFrame.tabRated.soon:IsShown() == true and ns.mainFrame.tabLeagues.soon:IsShown() == true)
printed = {}
SlashCmdList["DUELBOOK"]("rated")
local sawRankedSoon = false
for i = 1, #printed do
  if string.find(printed[i], "Ranked Weekly is coming soon.", 1, true) then
    sawRankedSoon = true
  end
end
check("rated slash says ranked weekly is coming soon", sawRankedSoon)
check("rated slash does not open the ranked tab", ns.GetCurrentTab() ~= "rated" and ns.mainFrame.ratedPanel:IsShown() ~= true)

DuelBookDB.settings.factionTheme = "alliance"
ns.ApplyWindowSettings()
check("alliance theme resolves", ns.ResolveFactionTheme() == "alliance")
check("alliance theme is the active theme", ns.activeTheme == "alliance")
DuelBookDB.settings.factionTheme = "neutral"
ns.ApplyWindowSettings()
check("neutral theme hides pauldrons", ns.mainFrame.pauldronLeft:IsShown() == false and ns.mainFrame.pauldronRight:IsShown() == false)
DuelBookDB.settings.factionTheme = "horde"
DuelBookDB.settings.showArmour = false
ns.ApplyWindowSettings()
check("shoulder toggle still hides pauldrons", ns.mainFrame.pauldronLeft:IsShown() == false)

print("")
print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then
  os.exit(1)
end
