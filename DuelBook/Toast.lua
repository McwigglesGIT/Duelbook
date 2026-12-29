-- DuelBook Toast.lua
-- 0.7.5 duel result banner. Independent of the main window.
-- One toast at a time. Hover pauses it. Click opens the Ladder.
-- This file does not move gold or open a trade window.

local addonName, ns = ...

local TOAST_W = 360
local TOAST_H = 96
local FADE = 0.2
local HOLD = 4

-- Known 1.12 / classic kits. SOUNDKIT is used when the client has it.
-- Paths are from the vanilla 1.12.1 sound index.
-- Announcer files are the owner voice lines. Until those are replaced, the
-- same synthesized clips ship under the Announcer names so playback works.
-- Classic keeps the synthesized files. Length is not hardcoded.
ns.VICTORY_SOUNDS = {
  { id = "announcer", label = "DuelBook Announcer", file = "Interface\\AddOns\\DuelBook\\Media\\Announcer-Victory.ogg", classic = "Interface\\AddOns\\DuelBook\\Media\\Victory.ogg" },
  { id = "classic", label = "DuelBook Classic", file = "Interface\\AddOns\\DuelBook\\Media\\Victory.ogg" },
  { id = "quest", label = "Quest complete", kitName = "QUESTCOMPLETED", kit = 619, file = "Sound\\Interface\\iQuestComplete.wav" },
  { id = "flag", label = "Flag taken", kitName = "PVPFlagTakenMono", kit = 9431, file = "Sound\\Interface\\PVPFlagTakenMono.wav" },
  { id = "level", label = "Level up", kitName = "LEVELUP", kit = 888, file = "Sound\\Interface\\LevelUp.wav" },
  { id = "none", label = "None" },
}
ns.DEFEAT_SOUNDS = {
  { id = "announcer", label = "DuelBook Announcer", file = "Interface\\AddOns\\DuelBook\\Media\\Announcer-Defeat.ogg", classic = "Interface\\AddOns\\DuelBook\\Media\\Defeat.ogg" },
  { id = "classic", label = "DuelBook Classic", file = "Interface\\AddOns\\DuelBook\\Media\\Defeat.ogg" },
  { id = "tell", label = "Soft tone", kitName = "TellMessage", kit = 3081, file = "Sound\\Interface\\iTellMessage.wav" },
  { id = "bell", label = "Soft bell", kitName = "BellTollNightElf", kit = 6674, file = "Sound\\Doodad\\BellTollNightElf.wav" },
  { id = "fail", label = "Quiet fail", kitName = "igQuestFailed", kit = 847, file = "Sound\\Interface\\igQuestFailed.wav" },
  { id = "none", label = "None" },
}

local queue = {}
local current = nil
local toast = nil
local events = nil

local function SetSolid(tex, r, g, b, a)
  if not tex then
    return
  end
  a = a or 1
  if tex.SetColorTexture then
    local ok = pcall(tex.SetColorTexture, tex, r, g, b, a)
    if ok then
      return
    end
  end
  if tex.SetTexture then
    pcall(tex.SetTexture, tex, r, g, b, a)
  end
end

local function Accent()
  if ns.ApplyFactionColors then
    ns.ApplyFactionColors()
  end
  local theme = ns.ResolveFactionTheme and ns.ResolveFactionTheme() or "neutral"
  if theme == "horde" then
    return 0.722, 0.145, 0.125
  end
  if theme == "alliance" then
    return 0.184, 0.435, 0.839
  end
  return 0.780, 0.620, 0.320
end

local function PlayerName()
  local name = ns.FullUnitName and ns.FullUnitName("player")
  if ns.NormalizeName then
    return ns.NormalizeName(name)
  end
  return name
end

local function SameName(a, b)
  if ns.NormalizeName then
    a = ns.NormalizeName(a)
    b = ns.NormalizeName(b)
  end
  return a and b and a == b
end

function ns.FormatRatingDelta(delta)
  delta = tonumber(delta) or 0
  if delta > 0 then
    return "+" .. tostring(delta)
  end
  return tostring(delta)
end

function ns.PlayerLadderRank(bracket)
  if not ns.GetLeaderboard then
    return nil
  end
  local list = ns.GetLeaderboard(bracket) or {}
  local me = PlayerName()
  for i = 1, #list do
    if list[i] and SameName(list[i].name, me) then
      return list[i].rank, list[i].rating
    end
  end
  return nil
end

local function Catalog(kind)
  if kind == "loss" or kind == "defeat" then
    return ns.DEFEAT_SOUNDS, "defeatSound"
  end
  return ns.VICTORY_SOUNDS, "victorySound"
end

local function FindSound(list, id)
  for i = 1, #list do
    if list[i].id == id then
      return list[i], i
    end
  end
  return list[1], 1
end

function ns.ToastSoundLabel(which)
  local list, key = Catalog(which)
  local id = ns.db and ns.db.settings and ns.db.settings[key] or "announcer"
  local entry = FindSound(list, id)
  return entry.label
end

function ns.CycleToastSound(which)
  if not ns.db then
    ns.InitDB()
  end
  local list, key = Catalog(which)
  local _, index = FindSound(list, ns.db.settings[key] or "announcer")
  index = (index % #list) + 1
  ns.db.settings[key] = list[index].id
  return list[index].label
end

local function KitValue(entry)
  if type(SOUNDKIT) == "table" and entry.kitName and SOUNDKIT[entry.kitName] then
    return SOUNDKIT[entry.kitName]
  end
  return entry.kit
end

local function WillPlay(path)
  if not path or type(PlaySoundFile) ~= "function" then
    return false
  end
  local ok, willPlay = pcall(PlaySoundFile, path, "SFX")
  if ok and willPlay then
    return true
  end
  ok, willPlay = pcall(PlaySoundFile, path)
  return ok and willPlay and true or false
end

local function PlayKit(entry)
  if not entry or type(PlaySound) ~= "function" then
    return false
  end
  local kit = KitValue(entry)
  if kit then
    local ok = pcall(PlaySound, kit, "SFX")
    if ok then
      return true
    end
    ok = pcall(PlaySound, kit)
    if ok then
      return true
    end
  end
  if entry.kitName then
    local ok = pcall(PlaySound, entry.kitName)
    if ok then
      return true
    end
  end
  if entry.file and WillPlay(entry.file) then
    return true
  end
  return false
end

local function FirstBuiltIn(list)
  for i = 1, #list do
    if list[i].kit or list[i].kitName then
      return list[i]
    end
  end
  return nil
end

-- Announcer falls back to Classic, then one built-in sound, then silence.
-- PlaySoundFile's willPlay decides whether an addon file actually started.
function ns.PlayToastSound(kind, force)
  local settings = ns.db and ns.db.settings or {}
  if not force and settings.bannerSound == false then
    return nil
  end
  local list, key = Catalog(kind)
  local entry = FindSound(list, settings[key] or "announcer")
  if not entry or entry.id == "none" then
    return "none"
  end
  if entry.id == "announcer" then
    if WillPlay(entry.file) then
      return "announcer"
    end
    if WillPlay(entry.classic) then
      return "classic"
    end
    local built = FirstBuiltIn(list)
    if built and PlayKit(built) then
      return built.id
    end
    return nil
  end
  if entry.id == "classic" then
    if WillPlay(entry.file) then
      return "classic"
    end
    local built = FirstBuiltIn(list)
    if built and PlayKit(built) then
      return built.id
    end
    return nil
  end
  if PlayKit(entry) then
    return entry.id
  end
  return nil
end

function ns.PreviewToastSound(which)
  return ns.PlayToastSound(which, true)
end

function ns.ReportToastSounds()
  local lines = {}
  local function one(kind, list)
    for i = 1, #list do
      local entry = list[i]
      if entry.id ~= "none" then
        local how = "unresolved"
        if entry.file and type(PlaySoundFile) == "function" then
          how = "file " .. entry.file
        elseif type(PlaySound) == "function" and (KitValue(entry) or entry.kitName) then
          how = "kit " .. tostring(KitValue(entry) or entry.kitName)
        elseif entry.file then
          how = "catalog " .. entry.file
        end
        lines[#lines + 1] = kind .. " " .. entry.label .. ": " .. how
      end
    end
  end
  one("Victory", ns.VICTORY_SOUNDS)
  one("Defeat", ns.DEFEAT_SOUNDS)
  if type(PlaySound) ~= "function" and type(PlaySoundFile) ~= "function" then
    lines[#lines + 1] = "Playback API missing in this client."
  end
  return lines
end

local function InCombat()
  if type(UnitAffectingCombat) == "function" then
    local ok, fighting = pcall(UnitAffectingCombat, "player")
    if ok and fighting then
      return true
    end
  end
  return false
end

local function SaveToastPosition(frame)
  if not ns.db or not frame or not frame.GetPoint then
    return
  end
  local point, _, _, x, y = frame:GetPoint(1)
  if not point then
    return
  end
  ns.db.settings.toast = { point = point, x = x or 0, y = y or 0 }
end

local function RestoreToastPosition(frame)
  if not frame then
    return
  end
  frame:ClearAllPoints()
  local saved = ns.db and ns.db.settings and ns.db.settings.toast
  if saved and saved.point then
    frame:SetPoint(saved.point, UIParent, saved.point, saved.x or 0, saved.y or 0)
  else
    frame:SetPoint("TOP", UIParent, "TOP", 0, -80)
  end
end

function ns.ResetToastPosition()
  if not ns.db then
    ns.InitDB()
  end
  ns.db.settings.toast = {}
  if toast then
    RestoreToastPosition(toast)
  end
  ns.Notify("Toast position reset.", "info")
end

local function PaintToast(frame)
  local r, g, b = Accent()
  local theme = ns.ResolveFactionTheme and ns.ResolveFactionTheme() or "neutral"
  if frame.fill then
    if theme == "alliance" then
      SetSolid(frame.fill, 0.035, 0.055, 0.110, 0.96)
    elseif theme == "horde" then
      SetSolid(frame.fill, 0.110, 0.028, 0.024, 0.96)
    else
      SetSolid(frame.fill, 0.078, 0.067, 0.055, 0.96)
    end
  end
  if frame.edge then
    SetSolid(frame.edge, 0.72, 0.56, 0.22, 0.95)
  end
  if frame.ornateEdge and theme ~= "neutral" then
    local faction = theme == "alliance" and "Alliance" or "Horde"
    local path = "Interface\\AddOns\\DuelBook\\Media\\" .. faction .. "-Edge-Left"
    if frame.ornateEdge.SetTexture then
      pcall(frame.ornateEdge.SetTexture, frame.ornateEdge, path)
    end
    frame.ornateEdge:Show()
  elseif frame.ornateEdge then
    frame.ornateEdge:Hide()
  end
  if frame.bar then
    SetSolid(frame.bar, r, g, b, 0.95)
  end
  if frame.mark then
    if frame.mark.SetTextColor then
      frame.mark:SetTextColor(r, g, b)
    end
    if frame.mark.SetAlpha then
      frame.mark:SetAlpha(0.60)
    end
  end
  if frame.swords and frame.swords.SetVertexColor then
    pcall(frame.swords.SetVertexColor, frame.swords, r, g, b, 0.60)
  end
end

local function BuildToast()
  if toast then
    return toast
  end
  local frame = CreateFrame("Frame", "DuelBookToastFrame", UIParent)
  frame:SetWidth(TOAST_W)
  frame:SetHeight(TOAST_H)
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:Hide()
  RestoreToastPosition(frame)

  if frame.CreateTexture then
    frame.fill = frame:CreateTexture(nil, "BACKGROUND")
    frame.fill:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -6)
    frame.fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 6)
    frame.edge = frame:CreateTexture(nil, "BORDER")
    frame.edge:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    frame.edge:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    frame.ornateEdge = frame:CreateTexture(nil, "OVERLAY")
    frame.ornateEdge:SetWidth(10)
    frame.ornateEdge:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
    frame.ornateEdge:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 2)
    frame.ornateEdge:Hide()
    frame.bar = frame:CreateTexture(nil, "ARTWORK")
    frame.bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -6)
    frame.bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 6, 6)
    frame.bar:SetWidth(3)
    frame.swords = frame:CreateTexture(nil, "ARTWORK")
    frame.swords:SetWidth(10)
    frame.swords:SetHeight(10)
    frame.swords:SetPoint("TOP", frame, "TOP", -52, -10)
    if frame.swords.SetTexture then
      pcall(frame.swords.SetTexture, frame.swords, "Interface\\Icons\\Ability_DualWield")
    end
    frame.insignia = frame:CreateTexture(nil, "ARTWORK")
    frame.insignia:SetWidth(22)
    frame.insignia:SetHeight(22)
    frame.insignia:SetPoint("LEFT", frame, "LEFT", 16, -4)
  end

  frame.mark = frame:CreateFontString(nil, "OVERLAY")
  if frame.mark.SetFont then
    frame.mark:SetFont("Fonts\\FRIZQT__.TTF", 9, "")
  end
  frame.mark:SetPoint("TOP", frame, "TOP", 6, -10)
  frame.mark:SetText("D U E L B O O K")
  if frame.mark.SetJustifyH then
    frame.mark:SetJustifyH("CENTER")
  end

  frame.title = frame:CreateFontString(nil, "OVERLAY")
  if frame.title.SetFont then
    local ok = pcall(frame.title.SetFont, frame.title, "Fonts\\MORPHEUS.TTF", 16, "")
    if not ok then
      frame.title:SetFont("Fonts\\FRIZQT__.TTF", 16, "")
    end
  end
  frame.title:SetPoint("TOP", frame.mark, "BOTTOM", 0, -4)
  if frame.title.SetJustifyH then
    frame.title:SetJustifyH("CENTER")
  end

  frame.body = frame:CreateFontString(nil, "OVERLAY")
  if frame.body.SetFont then
    frame.body:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
  end
  frame.body:SetPoint("TOP", frame.title, "BOTTOM", 8, -4)
  if frame.body.SetWidth then
    frame.body:SetWidth(TOAST_W - 56)
  end
  if frame.body.SetJustifyH then
    frame.body:SetJustifyH("CENTER")
  end

  frame.rank = frame:CreateFontString(nil, "OVERLAY")
  if frame.rank.SetFont then
    frame.rank:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
  end
  frame.rank:SetPoint("TOP", frame.body, "BOTTOM", 0, -2)
  if frame.rank.SetJustifyH then
    frame.rank:SetJustifyH("CENTER")
  end

  frame:SetScript("OnDragStart", function(self)
    self.dragging = true
    self:StartMoving()
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self.dragging = false
    SaveToastPosition(self)
  end)
  frame:SetScript("OnEnter", function(self)
    self.paused = true
  end)
  frame:SetScript("OnLeave", function(self)
    self.paused = false
  end)
  frame:SetScript("OnMouseUp", function(self)
    if self.dragging then
      return
    end
    if ns.ShowLadderWindow then
      ns.ShowLadderWindow()
    end
  end)
  frame:SetScript("OnUpdate", function(self, elapsed)
    if not current then
      return
    end
    elapsed = elapsed or 0
    if self.paused then
      return
    end
    self.age = (self.age or 0) + elapsed
    local alpha = 1
    if self.age < FADE then
      alpha = self.age / FADE
    elseif self.age > FADE + HOLD then
      alpha = 1 - ((self.age - FADE - HOLD) / FADE)
    end
    if alpha < 0 then
      alpha = 0
    end
    if self.SetAlpha then
      self:SetAlpha(alpha)
    end
    if self.age >= FADE + HOLD + FADE then
      ns.HideDuelToast()
      ns.PumpToast()
    end
  end)

  toast = frame
  ns.toastFrame = frame
  PaintToast(frame)
  return frame
end

local function ShowPayload(payload)
  local frame = BuildToast()
  current = payload
  frame.age = 0
  frame.paused = false
  PaintToast(frame)
  local r, g, b = Accent()
  frame.mark:SetText("D U E L B O O K")
  frame.title:SetText(payload.title or "")
  frame.body:SetText(payload.body or "")
  frame.rank:SetText(payload.rankLine or "")
  if payload.kind == "win" then
    frame.title:SetTextColor(math.min(1, r + 0.25), math.min(1, g + 0.35), math.min(1, b + 0.15))
    frame.body:SetTextColor(0.96, 0.93, 0.86)
  elseif payload.kind == "loss" then
    frame.title:SetTextColor(0.72, 0.52, 0.48)
    frame.body:SetTextColor(0.78, 0.74, 0.68)
  else
    frame.title:SetTextColor(0.86, 0.82, 0.74)
    frame.body:SetTextColor(0.70, 0.64, 0.52)
  end
  if frame.rank.SetTextColor then
    frame.rank:SetTextColor(0.86, 0.74, 0.40)
  end
  if frame.insignia then
    local badge = payload.badge or 3
    local path = string.format("Interface\\PvPRankBadges\\PvPRank%02d", badge)
    local loaded = false
    if frame.insignia.SetTexture then
      local ok = pcall(frame.insignia.SetTexture, frame.insignia, path)
      loaded = ok and frame.insignia.GetTexture and frame.insignia:GetTexture() ~= nil
    end
    if loaded then
      frame.insignia:Show()
    else
      SetSolid(frame.insignia, r, g, b, 0.7)
      frame.insignia:Show()
    end
  end
  if frame.SetAlpha then
    frame:SetAlpha(0)
  end
  frame:Show()
  if payload.sound and not payload.silent then
    ns.PlayToastSound(payload.kind == "loss" and "loss" or "win")
  end
end

function ns.HideDuelToast()
  current = nil
  if toast then
    toast:Hide()
  end
end

function ns.ToastIsShowing()
  return current ~= nil and toast and toast.IsShown and toast:IsShown()
end

function ns.ToastQueueCount()
  return #queue
end

function ns.PumpToast()
  if current then
    return
  end
  local settings = ns.db and ns.db.settings or {}
  if settings.showDuelBanner == false then
    queue = {}
    return
  end
  if #queue == 0 then
    return
  end
  local payload = table.remove(queue, 1)
  local result = payload.kind == "win" or payload.kind == "loss" or payload.kind == "test"
  if payload.kind == "skip" and InCombat() and not result then
    table.insert(queue, 1, payload)
    return
  end
  ShowPayload(payload)
end

function ns.QueueDuelToast(payload)
  if type(payload) ~= "table" then
    return
  end
  local settings = ns.db and ns.db.settings or {}
  if settings.showDuelBanner == false and not payload.force then
    return
  end
  queue[#queue + 1] = payload
  ns.PumpToast()
end

local function NotifyToast(payload)
  local text = tostring(payload.title or "")
  if payload.body and payload.body ~= "" then
    text = text .. " " .. payload.body
  end
  if payload.rankLine and payload.rankLine ~= "" then
    text = text .. " " .. payload.rankLine
  end
  if ns.Notify then
    ns.Notify(text, payload.kind == "skip" and "warn" or "duel")
  end
end

local function SkipBody(reason)
  reason = tostring(reason or "")
  if string.find(reason, "different brackets", 1, true) then
    return "You were in different level brackets."
  end
  if string.find(reason, "daily pair cap", 1, true) then
    return "You already counted three duels with them today."
  end
  if string.find(reason, "unknown level", 1, true) or string.find(reason, "out of range", 1, true) then
    return "A level was still unknown."
  end
  if string.find(reason, "below level 10", 1, true) then
    return "A duelist was below level 10."
  end
  if string.find(reason, "witness", 1, true) then
    return "This duel was not witnessed, so ratings stayed put."
  end
  return "This duel did not count."
end

function ns.AnnounceSkippedDuel(winner, loser, reason)
  local me = PlayerName()
  if not me or (not SameName(winner, me) and not SameName(loser, me)) then
    return
  end
  local payload = {
    kind = "skip",
    title = "Not counted",
    body = SkipBody(reason),
    sound = false,
  }
  NotifyToast(payload)
  ns.QueueDuelToast(payload)
end

function ns.AnnounceRecordedDuel(record, rankBefore)
  if type(record) ~= "table" then
    return
  end
  local me = PlayerName()
  local mine = me and (SameName(record.winner, me) or SameName(record.loser, me))
  if record.isTest then
    -- Fake testduel rows are the player's own test, even when the names are placeholders.
    local payload = {
      kind = "test",
      title = "Test duel recorded.",
      body = "No rating change.",
      sound = false,
    }
    NotifyToast(payload)
    ns.QueueDuelToast(payload)
    return
  end
  if not mine then
    return
  end
  if record.ratingSkip then
    ns.AnnounceSkippedDuel(record.winner, record.loser, record.ratingSkip)
    return
  end
  if ns.ShouldCountDuelForLadder and not ns.ShouldCountDuelForLadder(record) then
    ns.AnnounceSkippedDuel(record.winner, record.loser, "not witnessed")
    return
  end

  local won = SameName(record.winner, me)
  local other = won and record.loser or record.winner
  local delta = won and record.winnerDelta or record.loserDelta
  local rating = won and record.winnerElo or record.loserElo
  if rating == nil and ns.GetLeaderboard then
    local _, nowRating = ns.PlayerLadderRank(record.bracket)
    rating = nowRating
  end
  local payload = {
    kind = won and "win" or "loss",
    sound = true,
  }
  if won then
    payload.title = "Victory!"
    payload.body = "You beat " .. tostring(other) .. ". " .. ns.FormatRatingDelta(delta) .. " rating (" .. tostring(rating or "") .. ")"
  else
    payload.title = "Aww, tough one."
    payload.body = tostring(other) .. " took this one. " .. ns.FormatRatingDelta(delta) .. " rating (" .. tostring(rating or "") .. ")"
  end
  local rankAfter = ns.PlayerLadderRank(record.bracket)
  if rankAfter and rankBefore and rankAfter < rankBefore then
    local label = ns.BracketLabel and ns.BracketLabel(record.bracket) or tostring(record.bracket)
    if record.bracket and record.bracket ~= 60 then
      label = "Level " .. label
    elseif record.bracket == 60 then
      label = "Level 60"
    end
    payload.rankLine = "New rank: #" .. tostring(rankAfter) .. " on the " .. label .. " ladder"
  end
  if ns.GetRankBand and rating then
    local _, badge = ns.GetRankBand(rating)
    payload.badge = badge
  end
  NotifyToast(payload)
  ns.QueueDuelToast(payload)
end

function ns.ShowTestToast()
  ns.QueueDuelToast({
    kind = "test",
    title = "Test duel recorded.",
    body = "No rating change.",
    silent = true,
    force = true,
  })
end

local function EnsureEvents()
  if events then
    return
  end
  events = CreateFrame("Frame")
  if events.RegisterEvent then
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
  end
  events:SetScript("OnEvent", function()
    ns.PumpToast()
  end)
end

EnsureEvents()

ns._toastAddonName = addonName
