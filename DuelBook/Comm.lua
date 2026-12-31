-- DuelBook Comm.lua
-- Step 5: share levels and duel results with other DuelBook users.
--
-- Transport is chosen at runtime:
--   1. SendAddonMessage (party / raid / guild)
--   2. a hidden custom channel
--   3. none, and sharing stays off
--
-- Messages are compact, versioned, throttled, and checked on receive.
-- This file does not move gold or open a trade window.

local addonName, ns = ...

ns.SHARE_VERSION = 1
ns.SHARE_PREFIX = "DuelBook5"
ns.SHARE_CHANNEL = "DuelBookShare"
ns.SHARE_MAX_LEN = 200
ns.SHARE_SEND_LIMIT = 4
ns.SHARE_SEND_WINDOW = 10
ns.SHARE_RECV_LIMIT = 8
ns.SHARE_RECV_PER_MINUTE = 30
ns.SEEN_SHARE_SECONDS = 600
ns.DUEL_ID_WINDOW = 60
ns.DUEL_MATCH_SECONDS = 90

local commReady = false
local sendTimes = {}
local sendQueue = {}
local recvTimes = {}
local recvMinute = {}
local lastAnnounceAt = 0
local channelId = nil
local channelFilterOn = false

-- True when the client hid this value from addons (a "secret" value).
local function Hidden(value)
  return ns.IsSecret ~= nil and ns.IsSecret(value)
end


local CLASS_FILES = {
  WARRIOR = true, MAGE = true, ROGUE = true, DRUID = true, HUNTER = true,
  SHAMAN = true, PRIEST = true, WARLOCK = true, PALADIN = true,
}

local CLASS_FROM_NAME = {
  Warrior = "WARRIOR", Mage = "MAGE", Rogue = "ROGUE", Druid = "DRUID",
  Hunter = "HUNTER", Shaman = "SHAMAN", Priest = "PRIEST", Warlock = "WARLOCK",
  Paladin = "PALADIN",
}

local function NowClock()
  if type(GetTime) == "function" then
    local t = ns.SafeCall(GetTime)
    if type(t) == "number" then
      return t
    end
  end
  return ns.Now()
end

local function PlayerName()
  return ns.FullUnitName and ns.FullUnitName("player") or nil
end

local function NamesMatch(a, b)
  a = ns.NormalizeName and ns.NormalizeName(a) or a
  b = ns.NormalizeName and ns.NormalizeName(b) or b
  return a and b and a == b
end

function ns.SaveClass(name, classFile)
  name = ns.NormalizeName and ns.NormalizeName(name) or name
  if not name or type(classFile) ~= "string" or classFile == "" then
    return
  end
  local file = CLASS_FROM_NAME[classFile] or string.upper(classFile)
  if not CLASS_FILES[file] then
    file = classFile
  end
  if not ns.db then
    ns.InitDB()
  end
  if type(ns.db.classCache) ~= "table" then
    ns.db.classCache = {}
  end
  ns.db.classCache[name] = file
end

function ns.GetClass(name)
  name = ns.NormalizeName and ns.NormalizeName(name) or name
  if not name or not ns.db or type(ns.db.classCache) ~= "table" then
    return nil
  end
  return ns.db.classCache[name]
end

-- Deterministic id so both duelists' reports of the same fight collide.
function ns.MakeDuelId(winner, loser, outcome, stamp)
  winner = ns.NormalizeName and ns.NormalizeName(winner) or winner
  loser = ns.NormalizeName and ns.NormalizeName(loser) or loser
  local window = math.floor((tonumber(stamp) or 0) / ns.DUEL_ID_WINDOW)
  -- Use ~ so the id can sit inside a pipe-separated share message.
  return tostring(winner) .. "~" .. tostring(loser) .. "~" .. tostring(outcome or "") .. "~" .. tostring(window)
end

function ns.FindMatchingDuel(winner, loser, outcome, stamp)
  if not ns.db or type(ns.db.duels) ~= "table" then
    return nil
  end
  winner = ns.NormalizeName and ns.NormalizeName(winner) or winner
  loser = ns.NormalizeName and ns.NormalizeName(loser) or loser
  local wantId = ns.MakeDuelId(winner, loser, outcome, stamp)
  for i = 1, #ns.db.duels do
    local duel = ns.db.duels[i]
    if duel and not duel.isTest then
      if duel.id and duel.id == wantId then
        return duel
      end
      if duel.winner == winner and duel.loser == loser and duel.outcome == outcome then
        local diff = math.abs((duel.serverTime or 0) - (stamp or 0))
        if diff <= ns.DUEL_MATCH_SECONDS then
          return duel
        end
      end
    end
  end
  return nil
end

local function EnsureReporters(duel)
  if type(duel.reporters) ~= "table" then
    duel.reporters = {}
  end
  return duel.reporters
end

local function RefreshConfirm(duel)
  local reporters = EnsureReporters(duel)
  local winnerReported = reporters[duel.winner] and true or false
  local loserReported = reporters[duel.loser] and true or false
  if winnerReported and loserReported then
    duel.confirm = "confirmed"
  elseif duel.localSeen then
    duel.confirm = duel.confirm == "confirmed" and "confirmed" or "local"
  elseif duel.reported then
    duel.confirm = "unconfirmed"
  end
  local witnessed = false
  for name in pairs(reporters) do
    if name ~= duel.winner and name ~= duel.loser then
      witnessed = true
      break
    end
  end
  duel.witnessed = witnessed
end

function ns.MarkLocalDuel(duel)
  if not duel then
    return
  end
  duel.localSeen = true
  local me = PlayerName()
  if me and (me == duel.winner or me == duel.loser) then
    EnsureReporters(duel)[me] = true
  end
  RefreshConfirm(duel)
  if ns.RebuildRatings then
    ns.RebuildRatings(true)
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
end

-- Encode / decode ----------------------------------------------------------

-- Compare dotted versions such as 0.7.1. Returns -1, 0, or 1.
-- A missing or malformed version returns nil.
function ns.ParseSemVer(text)
  if type(text) ~= "string" then
    return nil
  end
  local major, minor, patch = string.match(text, "^(%d+)%.(%d+)%.(%d+)$")
  if not major then
    return nil
  end
  return tonumber(major), tonumber(minor), tonumber(patch)
end

function ns.CompareVersions(left, right)
  local a1, b1, c1 = ns.ParseSemVer(left)
  local a2, b2, c2 = ns.ParseSemVer(right)
  if not a1 or not a2 then
    return nil
  end
  if a1 ~= a2 then
    return a1 < a2 and -1 or 1
  end
  if b1 ~= b2 then
    return b1 < b2 and -1 or 1
  end
  if c1 ~= c2 then
    return c1 < c2 and -1 or 1
  end
  return 0
end

function ns.VersionIsAbsurd(text)
  local major = ns.ParseSemVer(text)
  if not major then
    return true
  end
  local current = ns.ParseSemVer(ns.VERSION or ns.ADDON_VERSION or "0.0.0") or 0
  return major > (current + 1)
end

function ns.NotePeerVersion(peerVersion, sender)
  if type(peerVersion) ~= "string" or peerVersion == "" then
    return false
  end
  if ns.VersionIsAbsurd(peerVersion) then
    ns.LogEvent("version", "ignored absurd version " .. tostring(peerVersion) .. " from " .. tostring(sender or "?"))
    return false
  end
  local cmp = ns.CompareVersions(peerVersion, ns.VERSION or ns.ADDON_VERSION)
  if cmp ~= 1 then
    return false
  end
  ns.newerVersion = peerVersion
  ns.LogEvent("version", "newer DuelBook " .. peerVersion .. " reported by " .. tostring(sender or "?"))
  if not ns.newerVersionTold then
    ns.newerVersionTold = true
    if ns.Notify then
      ns.Notify("A newer DuelBook (" .. peerVersion .. ") is available.", "system")
    end
  end
  if ns.RefreshUI then
    ns.RefreshUI()
  end
  return true
end

function ns.ShareClassStatsEnabled()
  if ns.db and ns.db.settings and ns.db.settings.shareClassStats == false then
    return false
  end
  return true
end

function ns.EncodeAnnounce(name, level, classFile)
  local seasonId = ns.GetCurrentSeasonId and ns.GetCurrentSeasonId() or (ns.SEASON_ID or 1)
  return table.concat({
    "DB5",
    tostring(ns.SHARE_VERSION),
    "A",
    tostring(name or ""),
    tostring(level or 0),
    tostring(classFile or ""),
    tostring(ns.VERSION or ns.ADDON_VERSION or ""),
    tostring(seasonId),
  }, "|")
end

function ns.EncodeDuel(duel, reporter)
  local fields = {
    "DB5",
    tostring(ns.SHARE_VERSION),
    "D",
    tostring(duel.id or ""),
    tostring(duel.winner or ""),
    tostring(duel.loser or ""),
    tostring(duel.serverTime or 0),
    tostring(duel.outcome or ""),
    tostring(reporter or ""),
    tostring(duel.winnerLevel or 60),
    tostring(duel.loserLevel or 60),
    tostring(ns.VERSION or ns.ADDON_VERSION or ""),
    tostring(duel.bracket or (ns.DuelBracket and ns.DuelBracket(duel)) or 60),
  }
  if ns.ShareClassStatsEnabled() then
    local wClass = ns.ValidateClassToken and ns.ValidateClassToken(duel.winnerClass) or nil
    local lClass = ns.ValidateClassToken and ns.ValidateClassToken(duel.loserClass) or nil
    if wClass or lClass then
      fields[#fields + 1] = wClass or ""
      fields[#fields + 1] = lClass or ""
    end
  end
  return table.concat(fields, "|")
end

-- Split on | without string.split.
local function SplitPipe(text)
  local parts = {}
  local start = 1
  while true do
    local pos = string.find(text, "|", start, true)
    if not pos then
      parts[#parts + 1] = string.sub(text, start)
      break
    end
    parts[#parts + 1] = string.sub(text, start, pos - 1)
    start = pos + 1
  end
  return parts
end

function ns.DecodeShareMessage(text)
  if type(text) ~= "string" then
    return nil, "not text"
  end
  if string.len(text) > ns.SHARE_MAX_LEN then
    return nil, "oversized"
  end
  local parts = SplitPipe(text)
  if parts[1] ~= "DB5" then
    return nil, "not a DuelBook message"
  end
  local version = tonumber(parts[2])
  if version ~= ns.SHARE_VERSION then
    return nil, "wrong version"
  end
  local kind = parts[3]
  if kind == "A" then
    return {
      kind = "A",
      version = version,
      name = parts[4],
      level = tonumber(parts[5]),
      classFile = parts[6],
      addonVersion = parts[7],
      seasonId = tonumber(parts[8]),
    }
  end
  if kind == "D" then
    return {
      kind = "D",
      version = version,
      id = parts[4],
      winner = parts[5],
      loser = parts[6],
      stamp = tonumber(parts[7]),
      outcome = parts[8],
      reporter = parts[9],
      winnerLevel = tonumber(parts[10]),
      loserLevel = tonumber(parts[11]),
      addonVersion = parts[12],
      bracket = tonumber(parts[13]),
      winnerClass = parts[14],
      loserClass = parts[15],
    }
  end
  if kind == "LS" then
    return {
      kind = "LS",
      version = version,
      leagueId = parts[4],
      seq = tonumber(parts[5]),
      part = tonumber(parts[6]),
      total = tonumber(parts[7]),
      creator = parts[8],
      chunk = parts[9],
    }
  end
  if kind == "LH" then
    return {
      kind = "LH",
      version = version,
      leagueId = parts[4],
      seq = tonumber(parts[5]),
      part = tonumber(parts[6]),
      total = tonumber(parts[7]),
      creator = parts[8],
      chunk = parts[9],
    }
  end
  if kind == "LR" then
    return {
      kind = "LR",
      version = version,
      leagueId = parts[4],
      round = tonumber(parts[5]),
      match = tonumber(parts[6]),
      winner = parts[7],
      loser = parts[8],
      outcome = parts[9],
      stamp = tonumber(parts[10]),
      reporter = parts[11],
    }
  end
  if kind == "S" then
    return {
      kind = "S",
      version = version,
      name = parts[4],
      level = tonumber(parts[5]),
      rating = tonumber(parts[6]),
      stamp = tonumber(parts[7]),
      ratedVersion = tonumber(parts[8]),
    }
  end
  if kind == "W" then
    return {
      kind = "W",
      version = version,
      name = parts[4],
      stamp = tonumber(parts[5]),
      ratedVersion = tonumber(parts[6]),
    }
  end
  if kind == "C" or kind == "Y" or kind == "N" then
    return {
      kind = kind,
      version = version,
      fromName = parts[4],
      toName = parts[5],
      stamp = tonumber(parts[6]),
      ratedVersion = tonumber(parts[7]),
    }
  end
  if kind == "R" then
    return {
      kind = "R",
      version = version,
      id = parts[4],
      winner = parts[5],
      loser = parts[6],
      stamp = tonumber(parts[7]),
      outcome = parts[8],
      reporter = parts[9],
      winnerLevel = tonumber(parts[10]),
      loserLevel = tonumber(parts[11]),
    }
  end
  if kind == "M" or kind == "X" then
    return {
      kind = kind,
      version = version,
      roundId = tonumber(parts[4]),
      nameA = parts[5],
      nameB = parts[6],
      stamp = tonumber(parts[7]),
      ratedVersion = tonumber(parts[8]),
    }
  end
  return nil, "unknown kind"
end

local function NameOk(name)
  name = ns.NormalizeName and ns.NormalizeName(name) or name
  if type(name) ~= "string" then
    return nil
  end
  local len = string.len(name)
  if len < 2 or len > 48 then
    return nil
  end
  if string.find(name, "|", 1, true) then
    return nil
  end
  -- Realm names are one to three words of letters, with an optional apostrophe.
  if not string.match(name, "^%a[%a']*$")
    and not string.match(name, "^%a[%a']* %a[%a']*$")
    and not string.match(name, "^%a[%a']* %a[%a']* %a[%a']*$") then
    return nil
  end
  return name
end

local function LevelOk(level)
  return type(level) == "number" and level >= 1 and level <= 60
end

local function StampOk(stamp)
  if type(stamp) ~= "number" or stamp <= 0 then
    return false
  end
  local now = ns.Now()
  if stamp > now + 600 then
    return false
  end
  if stamp < now - (14 * 86400) then
    return false
  end
  return true
end

-- Transport ----------------------------------------------------------------

local function AddonAvailable()
  return type(SendAddonMessage) == "function"
end

local function ChannelAvailable()
  return type(JoinChannelByName) == "function" and type(SendChatMessage) == "function"
end

function ns.DetectTransport()
  local chosen = "none"
  if AddonAvailable() then
    chosen = "addon"
  elseif ChannelAvailable() then
    chosen = "channel"
  end
  if ns.db and ns.db.settings then
    ns.db.settings.transport = chosen
  end
  return chosen
end

function ns.GetTransport()
  if ns.db and ns.db.settings and ns.db.settings.transport and ns.db.settings.transport ~= "" then
    return ns.db.settings.transport
  end
  return ns.DetectTransport()
end

local function ChannelChatFilter(_, _, message, _, _, _, _, _, _, channelName)
  if not channelFilterOn then
    return false
  end
  if Hidden(message) or Hidden(channelName) then
    return false
  end
  if type(channelName) == "string" and string.find(channelName, ns.SHARE_CHANNEL, 1, true) then
    return true
  end
  if type(message) == "string" and string.sub(message, 1, 4) == "DB5|" then
    return true
  end
  return false
end

local function HideShareChannel()
  channelFilterOn = true
  if type(ChatFrame_AddMessageEventFilter) == "function" then
    pcall(ChatFrame_AddMessageEventFilter, "CHAT_MSG_CHANNEL", ChannelChatFilter)
  end
  local windows = NUM_CHAT_WINDOWS or 10
  for i = 1, windows do
    local frame = _G and _G["ChatFrame" .. i]
    if frame and type(ChatFrame_RemoveChannel) == "function" then
      pcall(ChatFrame_RemoveChannel, frame, ns.SHARE_CHANNEL)
    end
  end
end

local function JoinShareChannel()
  if not ChannelAvailable() then
    return false
  end
  local ok = pcall(JoinChannelByName, ns.SHARE_CHANNEL)
  if not ok then
    return false
  end
  if type(GetChannelName) == "function" then
    local id = ns.SafeCall(GetChannelName, ns.SHARE_CHANNEL)
    if type(id) == "number" and id > 0 then
      channelId = id
    end
  end
  HideShareChannel()
  return true
end

local function PruneTimes(list, window)
  local now = NowClock()
  local kept = {}
  for i = 1, #list do
    if (now - list[i]) < window then
      kept[#kept + 1] = list[i]
    end
  end
  return kept
end

local function CanSendNow()
  sendTimes = PruneTimes(sendTimes, ns.SHARE_SEND_WINDOW)
  return #sendTimes < ns.SHARE_SEND_LIMIT
end

local function NoteSend()
  sendTimes[#sendTimes + 1] = NowClock()
end

local function SenderAllowed(sender)
  sender = tostring(sender or "")
  if sender == "" then
    return false
  end
  local bucket = recvTimes[sender] or {}
  bucket = PruneTimes(bucket, ns.SHARE_SEND_WINDOW)
  if #bucket >= ns.SHARE_RECV_LIMIT then
    recvTimes[sender] = bucket
    return false
  end
  local minute = recvMinute[sender] or {}
  minute = PruneTimes(minute, 60)
  if #minute >= (ns.SHARE_RECV_PER_MINUTE or 30) then
    recvMinute[sender] = minute
    return false
  end
  bucket[#bucket + 1] = NowClock()
  minute[#minute + 1] = NowClock()
  recvTimes[sender] = bucket
  recvMinute[sender] = minute
  return true
end

local function SeenShareBefore(sender, text)
  if not ns.db then
    return false
  end
  if type(ns.db.seenShare) ~= "table" then
    ns.db.seenShare = {}
  end
  local key = tostring(sender or "") .. "\t" .. tostring(text or "")
  local stamp = tonumber(ns.db.seenShare[key])
  local now = ns.Now()
  if stamp and (now - stamp) < (ns.SEEN_SHARE_SECONDS or 600) then
    return true
  end
  ns.db.seenShare[key] = now
  return false
end

local function SendRaw(payload)
  local transport = ns.GetTransport()
  if transport == "addon" and AddonAvailable() then
    if type(IsInGuild) == "function" and ns.SafeCall(IsInGuild) then
      pcall(SendAddonMessage, ns.SHARE_PREFIX, payload, "GUILD")
    elseif type(GetGuildInfo) == "function" and ns.SafeCall(GetGuildInfo, "player") then
      pcall(SendAddonMessage, ns.SHARE_PREFIX, payload, "GUILD")
    end
    local raid = 0
    if type(GetNumRaidMembers) == "function" then
      raid = ns.SafeCall(GetNumRaidMembers) or 0
    end
    if type(raid) == "number" and raid > 0 then
      pcall(SendAddonMessage, ns.SHARE_PREFIX, payload, "RAID")
    else
      local party = 0
      if type(GetNumPartyMembers) == "function" then
        party = ns.SafeCall(GetNumPartyMembers) or 0
      end
      if type(party) == "number" and party > 0 then
        pcall(SendAddonMessage, ns.SHARE_PREFIX, payload, "PARTY")
      end
    end
    return true
  end
  if transport == "channel" and ChannelAvailable() then
    JoinShareChannel()
    local target = channelId
    if not target and type(GetChannelName) == "function" then
      target = ns.SafeCall(GetChannelName, ns.SHARE_CHANNEL)
    end
    if target then
      pcall(SendChatMessage, payload, "CHANNEL", nil, target)
      return true
    end
  end
  return false
end

local function RatedQueueKind(payload)
  if type(payload) ~= "string" then
    return nil
  end
  local kind = string.match(payload, "^DB5|[^|]+|([^|]+)")
  if kind == "S" or kind == "W" or kind == "C" or kind == "Y" or kind == "N" or kind == "R" or kind == "M" or kind == "X" then
    return kind
  end
  return nil
end

function ns.QueueShare(payload)
  if not ns.db or not ns.db.settings or ns.db.settings.shareEnabled == false then
    return false
  end
  if RatedQueueKind(payload) and not (ns.RatedOpenQueue and ns.RatedOpenQueue()) then
    return false
  end
  if ns.GetTransport() == "none" then
    return false
  end
  if type(payload) ~= "string" or string.len(payload) > ns.SHARE_MAX_LEN then
    return false
  end
  if CanSendNow() then
    NoteSend()
    return SendRaw(payload)
  end
  sendQueue[#sendQueue + 1] = payload
  return false
end

function ns.TickShare()
  if #sendQueue == 0 then
    return
  end
  if not CanSendNow() then
    return
  end
  local payload = table.remove(sendQueue, 1)
  if payload then
    NoteSend()
    SendRaw(payload)
  end
end

function ns.AnnounceSelf()
  if not ns.db or not ns.db.settings or ns.db.settings.shareEnabled == false then
    return
  end
  local now = NowClock()
  if (now - lastAnnounceAt) < 10 then
    return
  end
  local name = PlayerName()
  local level = ns.ReadUnitLevel and ns.ReadUnitLevel("player")
  if not name or not level then
    return
  end
  local classFile = ""
  if type(UnitClass) == "function" then
    local _, file = ns.SafeCall(UnitClass, "player")
    if type(file) == "string" then
      classFile = file
      ns.SaveClass(name, file)
    end
  end
  lastAnnounceAt = now
  ns.QueueShare(ns.EncodeAnnounce(name, level, classFile))
end

function ns.BroadcastDuel(duel)
  if not duel or duel.isTest then
    return
  end
  if not duel.id and ns.MakeDuelId then
    duel.id = ns.MakeDuelId(duel.winner, duel.loser, duel.outcome, duel.serverTime)
  end
  local reporter = PlayerName() or ""
  ns.QueueShare(ns.EncodeDuel(duel, reporter))
end

-- Receive ------------------------------------------------------------------

local function AcceptAnnounce(msg, sender)
  local name = NameOk(msg.name)
  if not name or not LevelOk(msg.level) then
    return false
  end
  -- Cache the announced level so lookup does not need a target.
  if ns.SaveLevel then
    ns.SaveLevel(name, msg.level, "share")
  end
  if ns.RememberWhoLevel then
    ns.RememberWhoLevel(name, msg.level)
  end
  if msg.classFile and msg.classFile ~= "" then
    ns.SaveClass(name, msg.classFile)
  end
  if ns.ResolvePendingDuels then
    ns.ResolvePendingDuels()
  end
  -- Peers without a version field are left alone.
  if msg.addonVersion and msg.addonVersion ~= "" and type(msg.addonVersion) == "string" and string.len(msg.addonVersion) <= 16 then
    ns.NotePeerVersion(msg.addonVersion, sender or name)
  end
  if msg.seasonId and ns.HandlePeerSeason then
    ns.SafeHandler("peer season", ns.HandlePeerSeason, msg.seasonId, sender or name)
  end
  ns.Debug("Shared level: " .. name .. " = " .. tostring(msg.level) .. " from " .. tostring(sender))
  return true
end

local function AcceptDuel(msg, sender)
  local winner = NameOk(msg.winner)
  local loser = NameOk(msg.loser)
  local reporter = NameOk(msg.reporter) or NameOk(sender)
  if not winner or not loser or winner == loser then
    return false
  end
  if not LevelOk(msg.winnerLevel) or not LevelOk(msg.loserLevel) then
    return false
  end
  if msg.addonVersion and msg.addonVersion ~= "" then
    ns.NotePeerVersion(msg.addonVersion, sender)
  end
  local bracket
  if msg.bracket then
    local same = ns.SameBracket and ns.SameBracket(msg.winnerLevel, msg.loserLevel)
    if not same or same ~= msg.bracket then
      return false
    end
    bracket = same
  elseif msg.winnerLevel == ns.REQUIRED_LEVEL and msg.loserLevel == ns.REQUIRED_LEVEL then
    -- Older payloads have no bracket. Count them only when both levels are 60.
    bracket = 60
  else
    return false
  end
  if msg.outcome ~= "knockout" and msg.outcome ~= "fled" then
    return false
  end
  if not StampOk(msg.stamp) then
    return false
  end

  local wClass = ns.ValidateClassToken and ns.ValidateClassToken(msg.winnerClass) or nil
  local lClass = ns.ValidateClassToken and ns.ValidateClassToken(msg.loserClass) or nil
  if wClass then
    ns.SaveClass(winner, wClass)
  end
  if lClass then
    ns.SaveClass(loser, lClass)
  end

  local existing = ns.FindMatchingDuel(winner, loser, msg.outcome, msg.stamp)
  if existing then
    existing.reported = true
    if not existing.winnerClass and wClass then
      existing.winnerClass = wClass
    end
    if not existing.loserClass and lClass then
      existing.loserClass = lClass
    end
    if reporter then
      EnsureReporters(existing)[reporter] = true
    end
    if sender then
      local senderName = NameOk(sender)
      if senderName then
        EnsureReporters(existing)[senderName] = true
      end
    end
    RefreshConfirm(existing)
    if ns.RebuildRatings then
      ns.RebuildRatings(true)
    end
    if ns.RefreshUI then
      ns.RefreshUI()
    end
    return true
  end

  local record = {
    winner = winner,
    loser = loser,
    outcome = msg.outcome,
    serverTime = msg.stamp,
    timeSource = "share",
    winnerLevel = msg.winnerLevel,
    loserLevel = msg.loserLevel,
    winnerClass = wClass,
    loserClass = lClass,
    bracket = bracket,
    pvpSeason = ns.GetCurrentSeasonId and ns.GetCurrentSeasonId() or (ns.SEASON_ID or 1),
    isTest = false,
    test = ns.TEST_SEASON and true or false,
    season = ns.TEST_SEASON and (ns.TEST_SEASON_TAG or "alpha") or "release",
    reported = true,
    localSeen = false,
    confirm = "unconfirmed",
    reporters = {},
    id = msg.id ~= "" and msg.id or ns.MakeDuelId(winner, loser, msg.outcome, msg.stamp),
  }
  if reporter then
    record.reporters[reporter] = true
  end
  RefreshConfirm(record)
  ns.db.duels[#ns.db.duels + 1] = record
  if ns.ApplyRatedDuel then
    ns.ApplyRatedDuel(record)
  end
  ns.Notify("Reported duel: " .. winner .. " beat " .. loser .. " (" .. tostring(record.confirm) .. ").", "duel")
  return true
end

function ns.HandleSharePayload(text, sender)
  if not ns.db or not ns.db.settings or ns.db.settings.shareEnabled == false then
    return false
  end
  local me = PlayerName()
  if me and NamesMatch(sender, me) then
    return false
  end
  if not SenderAllowed(sender or "?") then
    ns.LogEvent("share", "rate limited " .. tostring(sender))
    ns.Debug("rate limited " .. tostring(sender))
    return false
  end
  if SeenShareBefore(sender, text) then
    ns.Debug("Ignored duplicate share message from " .. tostring(sender))
    return false
  end
  local msg, err = ns.DecodeShareMessage(text)
  if not msg then
    ns.Debug("Ignored share message: " .. tostring(err))
    return false
  end
  if msg.kind == "A" and (not NameOk(msg.name) or not LevelOk(msg.level)) then
    return false
  end
  if msg.kind == "D" and (not NameOk(msg.winner) or not NameOk(msg.loser) or not LevelOk(msg.winnerLevel) or not LevelOk(msg.loserLevel) or not StampOk(msg.stamp)) then
    return false
  end
  if msg.kind == "A" then
    return AcceptAnnounce(msg, sender)
  end
  if msg.kind == "D" then
    return AcceptDuel(msg, sender)
  end
  if msg.kind == "LS" and ns.HandleLeagueSnapshotChunk then
    return ns.SafeHandler("league snapshot recv", ns.HandleLeagueSnapshotChunk, msg, sender)
  end
  if msg.kind == "LH" and ns.HandleLeagueHistoryChunk then
    return ns.SafeHandler("league history recv", ns.HandleLeagueHistoryChunk, msg, sender)
  end
  if msg.kind == "LR" and ns.HandleLeagueMatchReport then
    return ns.SafeHandler("league report recv", ns.HandleLeagueMatchReport, msg, sender)
  end
  if (msg.kind == "S" or msg.kind == "W" or msg.kind == "C" or msg.kind == "Y" or msg.kind == "N" or msg.kind == "R" or msg.kind == "M" or msg.kind == "X") and not (ns.RatedOpenQueue and ns.RatedOpenQueue()) then
    return false
  end
  if msg.kind == "S" and ns.HandleRatedSignup then
    return ns.SafeHandler("rated signup recv", ns.HandleRatedSignup, msg, sender)
  end
  if msg.kind == "W" and ns.HandleRatedWithdraw then
    return ns.SafeHandler("rated withdraw recv", ns.HandleRatedWithdraw, msg, sender)
  end
  if msg.kind == "C" and ns.HandleRatedChallenge then
    return ns.SafeHandler("rated challenge recv", ns.HandleRatedChallenge, msg, sender)
  end
  if (msg.kind == "Y" or msg.kind == "N") and ns.HandleRatedChallengeReply then
    return ns.SafeHandler("rated challenge reply", ns.HandleRatedChallengeReply, msg, sender)
  end
  if msg.kind == "R" and ns.HandleRatedReport then
    return ns.SafeHandler("rated report recv", ns.HandleRatedReport, msg, sender)
  end
  if msg.kind == "M" and ns.HandleMatchAck then
    return ns.SafeHandler("match ack recv", ns.HandleMatchAck, msg, sender)
  end
  if msg.kind == "X" and ns.HandleMatchCancel then
    return ns.SafeHandler("match cancel recv", ns.HandleMatchCancel, msg, sender)
  end
  return false
end

function ns.HandleShareEvent(event, ...)
  if Hidden(event) then
    return
  end
  if event == "CHAT_MSG_ADDON" then
    local prefix, message, _, sender = ...
    if Hidden(prefix) or Hidden(message) or Hidden(sender) then
      return
    end
    if prefix == ns.SHARE_PREFIX then
      ns.HandleSharePayload(message, sender)
    end
  elseif event == "CHAT_MSG_CHANNEL" then
    local message, sender, _, channelName = ...
    if Hidden(message) or Hidden(sender) or Hidden(channelName) then
      return
    end
    if type(channelName) == "string" and string.find(channelName, ns.SHARE_CHANNEL, 1, true) then
      ns.HandleSharePayload(message, sender)
    elseif type(message) == "string" and string.sub(message, 1, 4) == "DB5|" then
      ns.HandleSharePayload(message, sender)
    end
  elseif event == "GROUP_ROSTER_UPDATE"
    or event == "PARTY_MEMBERS_CHANGED"
    or event == "RAID_ROSTER_UPDATE"
    or event == "PLAYER_GUILD_UPDATE" then
    ns.AnnounceSelf()
  elseif event == "CHAT_MSG_CHANNEL_NOTICE" then
    HideShareChannel()
  end
end

function ns.SetShareEnabled(word)
  if not ns.db then
    ns.InitDB()
  end
  if word == "on" then
    ns.db.settings.shareEnabled = true
    ns.DetectTransport()
    if ns.GetTransport() == "channel" then
      JoinShareChannel()
    end
    ns.Print("Sharing is ON. Transport: " .. ns.GetTransport() .. ".")
    ns.AnnounceSelf()
    return
  end
  if word == "off" then
    ns.db.settings.shareEnabled = false
    ns.Print("Sharing is OFF.")
    return
  end
  local state = ns.db.settings.shareEnabled and "ON" or "OFF"
  ns.Print("Sharing is " .. state .. ". Transport: " .. tostring(ns.GetTransport()) .. ".")
  ns.Print("Usage: /duelbook share on    or    /duelbook share off")
end

function ns.OnShareLogin()
  ns.DetectTransport()
  if ns.GetTransport() == "none" then
    ns.Notify("Sharing is off: this client has neither SendAddonMessage nor a custom channel.", "warn")
    return
  end
  if ns.db.settings.shareEnabled == false then
    return
  end
  if ns.GetTransport() == "channel" then
    JoinShareChannel()
  end
  if type(RegisterAddonMessagePrefix) == "function" then
    pcall(RegisterAddonMessagePrefix, ns.SHARE_PREFIX)
  end
  ns.AnnounceSelf()
end

function ns.InitComm()
  if commReady then
    return
  end
  commReady = true
  local frame = ns.frame
  if not frame then
    return
  end
  local function Listen(event)
    pcall(frame.RegisterEvent, frame, event)
  end
  Listen("CHAT_MSG_ADDON")
  Listen("CHAT_MSG_CHANNEL")
  Listen("CHAT_MSG_CHANNEL_NOTICE")
  Listen("PLAYER_GUILD_UPDATE")
  Listen("GROUP_ROSTER_UPDATE")
  Listen("PARTY_MEMBERS_CHANGED")
  Listen("RAID_ROSTER_UPDATE")
  if type(RegisterAddonMessagePrefix) == "function" then
    pcall(RegisterAddonMessagePrefix, ns.SHARE_PREFIX)
  end
end

-- Test helpers: inspect throttle state without sending.
function ns._ShareQueueLength()
  return #sendQueue
end

function ns._ShareSendCount()
  sendTimes = PruneTimes(sendTimes, ns.SHARE_SEND_WINDOW)
  return #sendTimes
end

ns._shareAddonName = addonName
