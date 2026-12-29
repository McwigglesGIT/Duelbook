-- DuelBook CommTest.lua
-- Capability test only. This does not share duel results.
-- /duelbook commtest checks whether addon messages and a custom channel work.

local addonName, ns = ...

local PREFIX = "DuelBookT"
local CHANNEL = "DuelBookTest"
local commReady = false
local waiting = false
local waitLeft = 0
local received = {}

local function Note(text)
  ns.Print(text)
end

local function HasPrefixRegistered()
  if type(RegisterAddonMessagePrefix) == "function" then
    local ok = pcall(RegisterAddonMessagePrefix, PREFIX)
    return ok
  end
  -- C_ChatInfo is checked later as a read-only existence test. It is not called.
  -- Older clients receive addon messages without a prefix register call.
  return type(SendAddonMessage) == "function"
end

local function SendTest(channel, target)
  local payload = "commtest"
  if type(SendAddonMessage) == "function" then
    local ok, err = pcall(SendAddonMessage, PREFIX, payload, channel, target)
    return ok, err, "SendAddonMessage"
  end
  return false, "no SendAddonMessage", "none"
end

function ns.InitCommTest()
  if commReady then
    return
  end
  commReady = true
  local frame = ns.frame
  if frame then
    pcall(frame.RegisterEvent, frame, "CHAT_MSG_ADDON")
    pcall(frame.RegisterEvent, frame, "CHAT_MSG_CHANNEL")
  end
  HasPrefixRegistered()
end

function ns.HandleCommEvent(event, prefix, message, channel, sender)
  if not waiting then
    return
  end
  if event == "CHAT_MSG_ADDON" and prefix == PREFIX then
    received.addon = true
    received.addonFrom = tostring(sender) .. " / " .. tostring(channel)
    received.addonText = tostring(message)
  elseif event == "CHAT_MSG_CHANNEL" then
    received.channel = true
  end
end

function ns.TickCommTest()
  if not waiting then
    return
  end
  waitLeft = waitLeft - 1
  if waitLeft > 0 then
    return
  end
  waiting = false
  Note("Comm test results:")
  Note("  addon message received: " .. tostring(received.addon and true or false))
  if received.addonFrom then
    Note("  addon from: " .. received.addonFrom)
  end
  Note("  custom channel message seen: " .. tostring(received.channel and true or false))
  Note("A second account can run /duelbook commtest at the same time to see a cross-client receive.")
end

function ns.StartCommTest()
  ns.InitCommTest()
  received = {}
  waiting = true
  waitLeft = 8

  Note("Comm capability test (no sharing feature):")
  Note("  SendAddonMessage exists: " .. tostring(type(SendAddonMessage) == "function"))
  local chatInfoSend = C_ChatInfo and type(C_ChatInfo.SendAddonMessage) == "function"
  local chatInfoRegister = C_ChatInfo and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function"
  Note("  C_ChatInfo.SendAddonMessage exists: " .. tostring(chatInfoSend and true or false) .. " (read-only check)")
  Note("  C_ChatInfo.RegisterAddonMessagePrefix exists: " .. tostring(chatInfoRegister and true or false) .. " (read-only check)")
  Note("  prefix register ok: " .. tostring(HasPrefixRegistered()))

  local playerName = ns.FullUnitName and ns.FullUnitName("player")
  local tries = {
    { "WHISPER", playerName },
    { "PARTY", nil },
    { "GUILD", nil },
  }
  for i = 1, #tries do
    local channel = tries[i][1]
    local target = tries[i][2]
    if channel ~= "WHISPER" or target then
      local ok, err, api = SendTest(channel, target)
      Note("  send " .. channel .. " via " .. tostring(api) .. ": " .. tostring(ok) .. (err and (not ok) and (" (" .. tostring(err) .. ")") or ""))
    end
  end

  local joined = false
  if type(JoinChannelByName) == "function" then
    local ok = pcall(JoinChannelByName, CHANNEL)
    joined = ok and true or false
  elseif type(JoinTemporaryChannel) == "function" then
    local ok = pcall(JoinTemporaryChannel, CHANNEL)
    joined = ok and true or false
  end
  Note("  join custom channel '" .. CHANNEL .. "': " .. tostring(joined))
  if joined and type(SendChatMessage) == "function" then
    pcall(SendChatMessage, "DuelBook commtest", "CHANNEL", nil, CHANNEL)
  end

  Note("Waiting a few seconds to see if a test message comes back...")
end

ns._commAddonName = addonName
