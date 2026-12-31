-- Offline tests for DuelBook 0.7.7 hardening, toast queue, and sound fallback.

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
function UnitAffectingCombat() return false end
function InCombatLockdown() return false end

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

local playedFiles = {}
function PlaySoundFile(path)
  playedFiles[#playedFiles + 1] = path
  if type(path) == "string" and string.find(path, "Announcer", 1, true) then
    return false
  end
  return true
end
function PlaySound()
  return true
end

local function NewRegion()
  local r = { shown = true, text = "" }
  function r:SetPoint() end
  function r:ClearAllPoints() end
  function r:SetAllPoints() end
  function r:SetWidth(w) self.width = w end
  function r:SetHeight(h) self.height = h end
  function r:GetWidth() return self.width or 0 end
  function r:SetTexture(path) self.texture = path end
  function r:GetTexture() return self.texture end
  function r:SetColorTexture() end
  function r:SetVertexColor() end
  function r:SetAlpha(a) self.alpha = a end
  function r:SetFont(fontFile, height, flags)
    if flags == nil then
      error("bad argument #3 to 'SetFont'")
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
  function f:GetHeight() return self.height or 488 end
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
  function f:SetAlpha(a) self.alpha = a end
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
function IsMouseButtonDown() return false end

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
loadAddonFile("DuelBook/Store.lua")
loadAddonFile("DuelBook/Capture.lua")
loadAddonFile("DuelBook/Comm.lua")
loadAddonFile("DuelBook/Rated.lua")
loadAddonFile("DuelBook/Match.lua")
loadAddonFile("DuelBook/Leagues.lua")
loadAddonFile("DuelBook/UI.lua")
loadAddonFile("DuelBook/Toast.lua")
loadAddonFile("DuelBook/Minimap.lua")
loadAddonFile("DuelBook/Options.lua")
loadAddonFile("DuelBook/SelfTest.lua")
loadAddonFile("DuelBook/CommTest.lua")

DuelBookDB = nil
frames[1].OnEvent(frames[1], "ADDON_LOADED", "DuelBook")
frames[1].OnEvent(frames[1], "PLAYER_LOGIN")

check("version is 0.9.1", ns.VERSION == "0.9.1")
check("victory sound defaults to announcer", DuelBookDB.settings.victorySound == "announcer")
check("defeat sound defaults to announcer", DuelBookDB.settings.defeatSound == "announcer")
check("banner starts on", DuelBookDB.settings.showDuelBanner ~= false)
check("banner sound starts on", DuelBookDB.settings.bannerSound ~= false)
check("positive delta keeps a plus", ns.FormatRatingDelta(18) == "+18")
check("negative delta keeps a minus", ns.FormatRatingDelta(-16) == "-16")
check("zero delta stays zero", ns.FormatRatingDelta(0) == "0")

ns.HideDuelToast()
ns.QueueDuelToast({ kind = "test", title = "One", body = "first", silent = true, force = true })
ns.QueueDuelToast({ kind = "test", title = "Two", body = "second", silent = true, force = true })
check("first toast is showing", ns.ToastIsShowing() == true)
check("second toast waits in the queue", ns.ToastQueueCount() == 1)
check("showing toast carries the wordmark", ns.toastFrame and ns.toastFrame.mark and string.find(ns.toastFrame.mark:GetText() or "", "D U E L", 1, true) ~= nil)
ns.HideDuelToast()
ns.PumpToast()
check("queue shows the next toast", ns.ToastIsShowing() == true and ns.toastFrame.title:GetText() == "Two")
ns.HideDuelToast()
check("hide clears the toast", ns.ToastIsShowing() ~= true)

playedFiles = {}
DuelBookDB.settings.victorySound = "announcer"
local used = ns.PlayToastSound("win", true)
check("failed announcer file falls back to classic", used == "classic", tostring(used))
local sawClassic = false
for i = 1, #playedFiles do
  if playedFiles[i] == "Interface\\AddOns\\DuelBook\\Media\\Victory.ogg" then
    sawClassic = true
  end
end
check("classic victory file was the fallback", sawClassic)

DuelBookDB.settings.victorySound = "none"
check("none plays silence", ns.PlayToastSound("win", true) == "none")
DuelBookDB.settings.victorySound = "announcer"

-- Ratings stay the same after old rows are folded into the base.
local function RatingOf(name)
  local row = DuelBookDB.publicElo.alpha["60"][name]
  return row and (row.publicElo or row.rating) or nil
end
for i = 1, 6 do
  ns.ConsiderDuel("Winner " .. i, "Loser " .. i, "knockout", 60, 60, "test", "test", false)
  nowStamp = nowStamp + 10
end
ns.RebuildRatings(true)
local before = RatingOf("Winner 1")
local keep = ns.MAX_DUELS
ns.MAX_DUELS = 3
ns.PruneSavedData("test")
check("prune drops rows past the cap", #DuelBookDB.duels <= 3, tostring(#DuelBookDB.duels))
check("prune keeps the folded rating", RatingOf("Winner 1") == before, tostring(RatingOf("Winner 1")) .. " vs " .. tostring(before))
ns.RebuildRatings(true)
check("rebuild after prune matches the folded rating", RatingOf("Winner 1") == before)
ns.MAX_DUELS = keep

DuelBookDB.settings.countOnlyWitnessed = true
local ratingBefore = RatingOf("Mod Host")
ns.ConsiderDuel("Mod Host", "Quiet Rival", "knockout", 60, 60, "test", "test", false)
check("unwitnessed duel does not move rating when the setting is on", RatingOf("Mod Host") == ratingBefore)
DuelBookDB.settings.countOnlyWitnessed = false

local sender = "Rate Limit"
local blocked = false
for i = 1, 40 do
  local payload = ns.EncodeAnnounce("Flood" .. string.char(65 + ((i - 1) % 26)), 60, "MAGE")
  ns.HandleSharePayload(payload, sender)
end
for i = 1, #(DuelBookDB.eventLog or {}) do
  local row = DuelBookDB.eventLog[i]
  local text = row and (row.text or row.message or row.detail) or ""
  if string.find(tostring(text), "rate limited", 1, true) then
    blocked = true
  end
end
check("share flood is rate limited", blocked)

DuelBookDB.sessionOpen = true
local notesBefore = #(DuelBookDB.notifications or {})
ns.CheckCleanSession()
local sawUnclean = false
for i = notesBefore + 1, #(DuelBookDB.notifications or {}) do
  if string.find(DuelBookDB.notifications[i].text or "", "did not end cleanly", 1, true) then
    sawUnclean = true
  end
end
check("unclean session posts a notice", sawUnclean)

local ok, _, fails = ns.RunSelfTest()
check("offline selftest passes", ok == true and fails == 0, tostring(fails))

print("")
print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then
  os.exit(1)
end
