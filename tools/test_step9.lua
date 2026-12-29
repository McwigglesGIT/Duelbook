-- Offline tests for DuelBook 0.7.1 layout cleanup and the closed rated queue.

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

function GetServerTime() return 1700000000 end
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
local cursorX, cursorY = 180, 100
local leftDown = false
function GetCursorPosition() return cursorX, cursorY end
function IsMouseButtonDown(button)
  return button == "LeftButton" and leftDown
end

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

check("version is 0.7.5", ns.VERSION == "0.7.5" and ns.ADDON_VERSION == "0.7.5")
check("open rated queue defaults off", ns.RATED_OPEN_QUEUE == false)
check("ranked tab still exists", ns.mainFrame.tabRated ~= nil and ns.mainFrame.tabRated:GetText() == "Ranked")
check("leagues tab exists", ns.mainFrame.tabLeagues ~= nil)
check("ranked and leagues start locked", ns.FEATURE_RANKED == false and ns.FEATURE_LEAGUES == false)
check("brand title is DuelBook", ns.mainFrame.brandTitle:GetText() == "DuelBook")
check("zone text is the full zone name", ns.mainFrame.header.pill.label:GetText() == "Tirisfal Glades")
check("section crest is gone", ns.mainFrame.header.crest == nil)
check("status chips stay hidden", ns.mainFrame.header.pillA.shown == false and ns.mainFrame.header.pillB.shown == false)
check("pauldron frames ignore the mouse", ns.mainFrame.pauldronLeft.mouse == false)

ns.ToggleMainWindow()
local ladderStatus = ns.mainFrame.header.sub:GetText() or ""
check("ladder status has no next-round text", string.find(ladderStatus, "Next round", 1, true) == nil, ladderStatus)
check("ladder status shows duels today", string.find(ladderStatus, "duels today", 1, true) ~= nil, ladderStatus)

ns.mainFrame.tabRecent.scripts.OnClick()
local recentStatus = ns.mainFrame.header.sub:GetText() or ""
check("recent status has no next-round text", string.find(recentStatus, "Next round", 1, true) == nil, recentStatus)

printed = {}
SlashCmdList["DUELBOOK"]("rated")
local sawSoon = false
for i = 1, #printed do
  if string.find(printed[i], "Ranked Weekly is coming soon.", 1, true) then
    sawSoon = true
  end
end
check("rated command says ranked weekly is coming soon", sawSoon)
check("rated command does not open the ranked tab", ns.mainFrame.ratedPanel:IsShown() ~= true)
local tabBefore = ns.GetCurrentTab()
ns.mainFrame.tabRated.scripts.OnClick()
check("ranked tab click does not leave the current tab", ns.GetCurrentTab() == tabBefore)
check("ranked tab tooltip is the season teaser", ns.mainFrame.tabRated.tipTitle == "Ranked Weekly" and ns.mainFrame.tabRated.tipBody == "Coming soon. Moderated weekly battles for the top spot.")
ns.mainFrame.tabLeagues.scripts.OnClick()
check("leagues tab click does not leave the current tab", ns.GetCurrentTab() == tabBefore)
check("leagues tab tooltip is the coming soon line", ns.mainFrame.tabLeagues.tipTitle == "Leagues" and ns.mainFrame.tabLeagues.tipBody == "Private March-Madness style brackets for your guild.")

local before = printed and #printed or 0
SlashCmdList["DUELBOOK"]("signup")
local sawClosed = false
for i = before + 1, #printed do
  if string.find(printed[i], "Ranked Weekly is coming soon.", 1, true) then
    sawClosed = true
  end
end
check("signup command says ranked weekly is coming soon", sawClosed)

DuelBookDB.settings.shareEnabled = true
local signupMsg = ns.EncodeRatedSignup("Asha Brightvale", 60, 1000, 1700000000, 1)
check("incoming rated signup is ignored", ns.HandleSharePayload(signupMsg, "Asha Brightvale") == false)
check("ignored signup did not create a row", DuelBookDB.ratedSignups["Asha Brightvale"] == nil)
check("rated signup is not broadcast", ns.QueueShare(signupMsg) == false)

ns.InitOptions()
ns.ShowOptions()
check("options hides the daily reset control", ns.optionsFrame.resetText:IsShown() == false)
check("notifications tab exists", ns.mainFrame.tabNotify ~= nil)
check("chat echo defaults off", DuelBookDB.settings.notifyInChat == false)
check("schema is 9", DuelBookDB.schemaVersion == 9)

local chatBefore = #printed
ns.Notify("Select a name in the rated list first.", "warn")
check("notice is stored", DuelBookDB.notifications[#DuelBookDB.notifications].text == "Select a name in the rated list first.")
check("notice stays out of chat", #printed == chatBefore)
check("unread count rises", ns.UnreadNotifications() > 0)

ns.mainFrame.tabNotify.scripts.OnClick()
check("notifications tab opens", ns.mainFrame.notifyPanel:IsShown() == true)
check("viewing the tab clears unread", ns.UnreadNotifications() == 0)
check("newest notice is shown first", ns.mainFrame.notifyRows[1].body:GetText() == "Select a name in the rated list first.")

for i = 1, 105 do
  ns.Notify("cap " .. i, "info")
end
check("notifications cap at 100", #DuelBookDB.notifications == 100)
ns.ClearNotifications()
check("clear empties notifications", #DuelBookDB.notifications == 0)

local loginChat = false
for i = 1, #printed do
  if string.find(printed[i], "DuelBook loaded", 1, true) then
    loginChat = true
  end
end
check("login message is not printed to chat", loginChat == false)

check("version compare orders patches", ns.CompareVersions("0.7.1", "0.7.2") == -1)
check("version compare orders minors", ns.CompareVersions("0.8.0", "0.7.9") == 1)
check("version compare equal", ns.CompareVersions("0.7.1", "0.7.1") == 0)
check("version compare rejects junk", ns.CompareVersions("0.7", "0.7.1") == nil)
check("absurd major is ignored", ns.VersionIsAbsurd("3.0.0") == true)
check("next major is not absurd", ns.VersionIsAbsurd("1.0.0") == false)

local oldAnnounce = "DB5|1|A|Asha Brightvale|60|MAGE"
local oldDecoded = ns.DecodeShareMessage(oldAnnounce)
check("old hello without version still decodes", oldDecoded and oldDecoded.name == "Asha Brightvale" and (oldDecoded.addonVersion == nil or oldDecoded.addonVersion == ""))
ns.newerVersionTold = false
ns.newerVersion = nil
ns.HandleSharePayload(oldAnnounce, "Asha Brightvale")
check("peer without version is ignored", ns.newerVersion == nil)

local newHello = ns.EncodeAnnounce("Borin Stonehelm", 60, "WARRIOR")
check("hello includes addon version", string.find(newHello, "0.7.5", 1, true) ~= nil, newHello)
ns.HandleSharePayload("DB5|1|A|Cora Windlane|60|PRIEST|0.7.6", "Cora Windlane")
check("newer peer sets the available version", ns.newerVersion == "0.7.6")
local sawNewer = false
for i = 1, #DuelBookDB.notifications do
  if DuelBookDB.notifications[i].text == "A newer DuelBook (0.7.6) is available." then
    sawNewer = true
  end
end
check("newer version notifies once", sawNewer)
ns.HandleSharePayload("DB5|1|A|Dara Oakenshield|60|MAGE|0.7.7", "Dara Oakenshield")
local newerCount = 0
for i = 1, #DuelBookDB.notifications do
  if string.find(DuelBookDB.notifications[i].text or "", "A newer DuelBook", 1, true) then
    newerCount = newerCount + 1
  end
end
check("newer version notice stays once per session", newerCount == 1)
ns.HandleSharePayload("DB5|1|A|Eda Moss|60|MAGE|9.0.0", "Eda Moss")
check("absurd version does not replace the notice", ns.newerVersion == "0.7.7")

check("minimap button exists", ns.minimapButton ~= nil)
check("minimap default angle is 225", DuelBookDB.settings.minimap.angle == 225)
SlashCmdList["DUELBOOK"]("minimap")
check("slash minimap hides the button", DuelBookDB.settings.minimap.hide == true)
SlashCmdList["DUELBOOK"]("minimap")
check("slash minimap shows the button again", DuelBookDB.settings.minimap.hide == false)

local button = ns.minimapButton
leftDown = true
cursorX, cursorY = 180, 100
button.scripts.OnDragStart(button)
local drag = button.scripts.OnUpdate
drag(button)
local movedAngle = DuelBookDB.settings.minimap.angle
check("drag moves the button while the mouse is down", type(movedAngle) == "number" and movedAngle ~= 225, tostring(movedAngle))
leftDown = false
cursorX, cursorY = 100, 180
drag(button)
check("drag stops when the mouse is up", button.scripts.OnUpdate == nil and button.isDragging == false)
check("drag stop leaves the angle where the mouse was released", DuelBookDB.settings.minimap.angle == movedAngle)
DuelBookDB.settings.minimap.angle = 10
DuelBookDB.settings.minimap.hide = true
SlashCmdList["DUELBOOK"]("minimap reset")
check("minimap reset restores angle 225", DuelBookDB.settings.minimap.angle == 225 and DuelBookDB.settings.minimap.hide == false)

print("")
print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then
  os.exit(1)
end
