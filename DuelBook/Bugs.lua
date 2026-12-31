-- DuelBook Bugs.lua
-- Capture DuelBook errors and player bug reports.
-- Records stay in DuelBookDB.bugs so a SavedVariables file can be read later.
-- Chat is not spammed when an error is captured.

local addonName, ns = ...

local BUG_CAP = 50
local LOG_TAIL = 15
local bugsReady = false
local previousErrorHandler = nil
ns.sessionBugIds = ns.sessionBugIds or {}

local function EnsureBugs()
  if not ns.db then
    ns.InitDB()
  end
  if type(ns.db.bugs) ~= "table" then
    ns.db.bugs = { schema = 1, nextId = 1, list = {}, reports = {} }
  end
  if type(ns.db.bugs.list) ~= "table" then
    ns.db.bugs.list = {}
  end
  if type(ns.db.bugs.reports) ~= "table" then
    ns.db.bugs.reports = {}
  end
  if type(ns.db.bugs.nextId) ~= "number" then
    ns.db.bugs.nextId = 1
  end
  ns.db.bugs.schema = 1
  return ns.db.bugs
end

local function ClientBuild()
  if type(GetBuildInfo) ~= "function" then
    return "unknown"
  end
  local ok, version, build, _, toc = pcall(GetBuildInfo)
  if not ok then
    return "unknown"
  end
  return tostring(version or "?") .. " / " .. tostring(build or "?") .. " / " .. tostring(toc or "?")
end

local function TrimStack(stack)
  stack = tostring(stack or "")
  if #stack > 1200 then
    stack = string.sub(stack, 1, 1200) .. "\n..."
  end
  return stack
end

local function ReadStack()
  if type(debugstack) == "function" then
    local ok, stack = pcall(debugstack, 3, 12, 8)
    if ok and type(stack) == "string" then
      return TrimStack(stack)
    end
  end
  if debug and type(debug.traceback) == "function" then
    local ok, stack = pcall(debug.traceback, "", 3)
    if ok and type(stack) == "string" then
      return TrimStack(stack)
    end
  end
  return ""
end

local function MentionsDuelBook(text)
  text = tostring(text or "")
  if string.find(text, "DuelBook", 1, true) then
    return true
  end
  if string.find(text, "DuelBook/", 1, true) or string.find(text, "DuelBook\\", 1, true) then
    return true
  end
  return false
end

local function LocationFrom(message, stack, hint)
  local blob = tostring(stack or "") .. "\n" .. tostring(message or "")
  local file, line = string.match(blob, "(DuelBook[/\\][%w_]+%.lua):(%d+)")
  if file and line then
    return file .. ":" .. line
  end
  file, line = string.match(blob, "([%w_]+%.lua):(%d+)")
  if file and line and MentionsDuelBook(blob) then
    return file .. ":" .. line
  end
  if hint and hint ~= "" then
    return tostring(hint)
  end
  return "unknown"
end

local function RecentLog()
  local log = ns.db and ns.db.eventLog or {}
  local lines = {}
  local first = #log - LOG_TAIL + 1
  if first < 1 then
    first = 1
  end
  for i = first, #log do
    local row = log[i]
    if type(row) == "table" then
      lines[#lines + 1] = ns.FormatTime(row.time) .. " [" .. tostring(row.kind) .. "] " .. tostring(row.text)
    end
  end
  return lines
end

local function ContextSnapshot()
  local tab = "closed"
  if ns.mainFrame and ns.mainFrame.IsShown and ns.mainFrame:IsShown() then
    tab = "open"
  end
  local transport = "unknown"
  if ns.GetTransport then
    transport = ns.GetTransport()
  elseif ns.db and ns.db.settings then
    transport = ns.db.settings.transport or "unknown"
  end
  return {
    tab = tab,
    transport = transport,
    testSeason = ns.TEST_SEASON and true or false,
    version = ns.VERSION or ns.ADDON_VERSION,
  }
end

local function MarkSession(id)
  ns.sessionBugIds[id] = true
  if ns.RefreshBugIndicator then
    ns.RefreshBugIndicator()
  end
end

function ns.SessionBugCount()
  local n = 0
  for _ in pairs(ns.sessionBugIds) do
    n = n + 1
  end
  return n
end

local function CapList(list)
  while #list > BUG_CAP do
    table.remove(list, 1)
  end
end

-- Record one error. Identical message + location increases count.
function ns.CaptureBug(message, hint, kind)
  local bugs = EnsureBugs()
  message = tostring(message or "unknown error")
  local stack = ReadStack()
  local location = LocationFrom(message, stack, hint)
  local now = ns.Now()
  for i = 1, #bugs.list do
    local row = bugs.list[i]
    if row and row.message == message and row.location == location then
      row.count = (row.count or 1) + 1
      row.lastSeen = now
      row.stack = stack ~= "" and stack or row.stack
      row.log = RecentLog()
      row.context = ContextSnapshot()
      MarkSession(row.id)
      ns.LogEvent("bug", "repeat #" .. tostring(row.id) .. " x" .. tostring(row.count))
      return row
    end
  end

  local row = {
    id = bugs.nextId,
    count = 1,
    firstSeen = now,
    lastSeen = now,
    version = ns.VERSION or ns.ADDON_VERSION,
    build = ClientBuild(),
    message = message,
    location = location,
    stack = stack,
    log = RecentLog(),
    context = ContextSnapshot(),
    kind = kind or "error",
  }
  bugs.nextId = bugs.nextId + 1
  bugs.list[#bugs.list + 1] = row
  CapList(bugs.list)
  MarkSession(row.id)
  ns.LogEvent("bug", "captured #" .. tostring(row.id) .. " " .. location)
  if ns.Notify then
    ns.Notify("Issue captured. Open Options, Bugs, or type /duelbook bugs.", "warn")
  end
  return row
end

function ns.SaveBugReport(text)
  local bugs = EnsureBugs()
  text = tostring(text or "")
  text = string.gsub(text, "^%s+", "")
  text = string.gsub(text, "%s+$", "")
  if text == "" then
    ns.Notify("Write a short description first.", "warn")
    return nil
  end
  local report = {
    id = bugs.nextId,
    time = ns.Now(),
    text = text,
    version = ns.VERSION or ns.ADDON_VERSION,
    build = ClientBuild(),
    log = RecentLog(),
    context = ContextSnapshot(),
  }
  bugs.nextId = bugs.nextId + 1
  bugs.reports[#bugs.reports + 1] = report
  CapList(bugs.reports)
  ns.LogEvent("bug", "player report #" .. tostring(report.id))
  ns.Tell("Bug report saved.", "info")
  return report
end

local function Append(lines, text)
  lines[#lines + 1] = text
end

function ns.FormatBugReport(description)
  local bugs = EnsureBugs()
  local lines = {}
  Append(lines, "# DuelBook bug report")
  Append(lines, "")
  Append(lines, "- Version: " .. tostring(ns.VERSION or ns.ADDON_VERSION))
  Append(lines, "- Client: " .. ClientBuild())
  Append(lines, "- Date: " .. ns.FormatTime(ns.Now()))
  Append(lines, "- Test season: " .. tostring(ns.TEST_SEASON and true or false))
  local ctx = ContextSnapshot()
  Append(lines, "- Window: " .. tostring(ctx.tab))
  Append(lines, "- Transport: " .. tostring(ctx.transport))
  Append(lines, "")
  Append(lines, "## Description")
  Append(lines, "")
  if description and description ~= "" then
    Append(lines, description)
  elseif #bugs.reports > 0 then
    Append(lines, tostring(bugs.reports[#bugs.reports].text))
  else
    Append(lines, "(no player description)")
  end
  Append(lines, "")
  Append(lines, "## Captured errors")
  Append(lines, "")
  if #bugs.list == 0 then
    Append(lines, "None.")
  else
    for i = 1, #bugs.list do
      local row = bugs.list[i]
      Append(lines, "### Issue " .. tostring(row.id) .. " (" .. tostring(row.count or 1) .. "x)")
      Append(lines, "")
      Append(lines, "- Location: " .. tostring(row.location or "unknown"))
      Append(lines, "- First seen: " .. ns.FormatTime(row.firstSeen))
      Append(lines, "- Last seen: " .. ns.FormatTime(row.lastSeen))
      Append(lines, "- Version: " .. tostring(row.version or ""))
      Append(lines, "- Build: " .. tostring(row.build or ""))
      Append(lines, "")
      Append(lines, "```")
      Append(lines, tostring(row.message or ""))
      if row.stack and row.stack ~= "" then
        Append(lines, tostring(row.stack))
      end
      Append(lines, "```")
      Append(lines, "")
    end
  end
  Append(lines, "## Recent log")
  Append(lines, "")
  local log = RecentLog()
  if #log == 0 then
    Append(lines, "None.")
  else
    for i = 1, #log do
      Append(lines, "- " .. log[i])
    end
  end
  Append(lines, "")
  Append(lines, "Paste this at github.com/McwigglesGIT/Duelbook/issues/new")
  return table.concat(lines, "\n")
end

function ns.PrintBugs()
  local bugs = EnsureBugs()
  if #bugs.list == 0 and #bugs.reports == 0 then
    ns.Print("No captured issues.")
    return
  end
  ns.Print("Captured issues: " .. tostring(#bugs.list) .. ". Player reports: " .. tostring(#bugs.reports) .. ".")
  for i = 1, #bugs.list do
    local row = bugs.list[i]
    ns.Print("  #" .. tostring(row.id) .. " x" .. tostring(row.count or 1) .. " " .. tostring(row.location) .. " " .. tostring(row.message))
  end
end

function ns.ClearBugs()
  local bugs = EnsureBugs()
  bugs.list = {}
  bugs.reports = {}
  ns.sessionBugIds = {}
  if ns.RefreshBugIndicator then
    ns.RefreshBugIndicator()
  end
  ns.Print("Captured issues and player reports were cleared.")
end

local function Hidden(value)
  return ns.IsSecret ~= nil and ns.IsSecret(value)
end

local function OnGameError(message)
  -- A hidden (secret) error message cannot be read by addons. Pass it straight on.
  if Hidden(message) then
    if type(previousErrorHandler) == "function" then
      return previousErrorHandler(message)
    end
    return
  end
  message = tostring(message or "")
  local stack = ReadStack()
  if MentionsDuelBook(message) or MentionsDuelBook(stack) then
    ns.CaptureBug(message, "errorhandler", "error")
  end
  if type(previousErrorHandler) == "function" then
    return previousErrorHandler(message)
  end
end

local function InstallErrorHandler()
  if type(seterrorhandler) ~= "function" then
    return
  end
  if type(geterrorhandler) == "function" then
    local ok, handler = pcall(geterrorhandler)
    if ok then
      previousErrorHandler = handler
    end
  end
  pcall(seterrorhandler, OnGameError)
end

local function OnBlocked(_, event, blockedAddon, blockedFunc)
  if Hidden(blockedAddon) or Hidden(event) or Hidden(blockedFunc) then
    return
  end
  if blockedAddon ~= addonName and blockedAddon ~= "DuelBook" then
    return
  end
  ns.CaptureBug(tostring(event) .. ": " .. tostring(blockedFunc or ""), "blocked", "blocked")
end

function ns.InitBugs()
  if bugsReady then
    return
  end
  EnsureBugs()
  InstallErrorHandler()

  local frame = CreateFrame("Frame")
  if frame.RegisterEvent then
    pcall(frame.RegisterEvent, frame, "ADDON_ACTION_BLOCKED")
    pcall(frame.RegisterEvent, frame, "ADDON_ACTION_FORBIDDEN")
  end
  frame:SetScript("OnEvent", function(self, event, ...)
    ns.SafeHandler("blocked event", OnBlocked, self, event, ...)
  end)
  ns.bugFrame = frame
  bugsReady = true
end

function ns.NotifyMatchFound()
  local settings = ns.db and ns.db.settings or {}
  if settings.soundOnMatch ~= false and type(PlaySound) == "function" then
    -- Built-in ready sound. Guarded because some clients use a numeric id.
    local ok = pcall(PlaySound, "ReadyCheck")
    if not ok then
      pcall(PlaySound, 8960)
    end
  end
  if settings.flashOnMatch ~= false and type(FlashClientIcon) == "function" then
    pcall(FlashClientIcon)
  end
end

ns._bugsAddonName = addonName
