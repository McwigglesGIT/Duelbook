-- DuelBook CommTest.lua
-- /duelbook commtest detects which sharing transport this client can use.
-- It re-checks every time it is run, then stores the result.

local addonName, ns = ...

local PREFIX = "DuelBookT"
local CHANNEL = "DuelBookTest"
local commReady = false
local waiting = false
local waitLeft = 0
local received = {}
local sendOk = {
  addon = false,
  channel = false,
}

local function Note(text)
  ns.Print(text)
end

local function HasPrefixRegistered()
  if type(RegisterAddonMessagePrefix) == "function" then
    local ok = pcall(RegisterAddonMessagePrefix, PREFIX)
    return ok
  end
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
  if event == "CHAT_MSG_ADDON" and (prefix == PREFIX or prefix == (ns.SHARE_PREFIX or "DuelBook5")) then
    received.addon = true
    received.addonFrom = tostring(sender) .. " / " .. tostring(channel)
    received.addonText = tostring(message)
  elseif event == "CHAT_MSG_CHANNEL" then
    received.channel = true
  end
end

local function FinishCommTest()
  waiting = false
  local addonWorks = (type(SendAddonMessage) == "function") and (sendOk.addon or received.addon)
  local channelWorks = sendOk.channel or received.channel
  local chosen = "none"
  if addonWorks then
    chosen = "addon"
  elseif channelWorks then
    chosen = "channel"
  end
  if ns.db and ns.db.settings then
    ns.db.settings.transport = chosen
  end

  Note("Comm test results:")
  Note("  SendAddonMessage works: " .. tostring(addonWorks and true or false))
  Note("  hidden custom channel works: " .. tostring(channelWorks and true or false))
  Note("  addon message received: " .. tostring(received.addon and true or false))
  if received.addonFrom then
    Note("  addon from: " .. received.addonFrom)
  end
  Note("  custom channel message seen: " .. tostring(received.channel and true or false))
  if chosen == "addon" then
    Note("Sharing will use SendAddonMessage (party, raid, guild).")
    Note("Addon messages do not reach strangers who are not grouped or guilded.")
  elseif chosen == "channel" then
    Note("Sharing will use the hidden custom channel.")
  else
    Note("Neither transport worked. Sharing stays off. No fake sharing is built.")
  end
  Note("A second account can run /duelbook commtest at the same time to see a cross-client receive.")
end

function ns.TickCommTest()
  if not waiting then
    return
  end
  waitLeft = waitLeft - 1
  if waitLeft > 0 then
    return
  end
  FinishCommTest()
end

function ns.StartCommTest()
  ns.InitCommTest()
  received = {}
  sendOk = { addon = false, channel = false }
  waiting = true
  waitLeft = 8

  Note("Comm capability test:")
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
      if ok then
        sendOk.addon = true
      end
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
    local channelId = CHANNEL
    if type(GetChannelName) == "function" then
      local id = ns.SafeCall(GetChannelName, CHANNEL)
      if id then
        channelId = id
      end
    end
    local ok = pcall(SendChatMessage, "DuelBook commtest", "CHANNEL", nil, channelId)
    sendOk.channel = ok and true or false
    Note("  send custom channel: " .. tostring(ok))
  end

  -- Store a first guess now. FinishCommTest writes the checked result.
  if ns.DetectTransport then
    ns.DetectTransport()
  end

  Note("Waiting a few seconds to see if a test message comes back...")
end

ns._commAddonName = addonName
