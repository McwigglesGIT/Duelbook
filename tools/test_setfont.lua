-- Offline check that every addon :SetFont( call passes the flags string.
-- This client requires fontFile, height, and flags.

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

local addonFiles = {
  "DuelBook/Core.lua",
  "DuelBook/Bugs.lua",
  "DuelBook/Levels.lua",
  "DuelBook/Rating.lua",
  "DuelBook/Capture.lua",
  "DuelBook/Comm.lua",
  "DuelBook/Rated.lua",
  "DuelBook/Match.lua",
  "DuelBook/Leagues.lua",
  "DuelBook/UI.lua",
  "DuelBook/Minimap.lua",
  "DuelBook/Options.lua",
  "DuelBook/CommTest.lua",
}

local function readFile(path)
  local file = io.open(path, "rb")
  if not file then
    return nil
  end
  local text = file:read("*a")
  file:close()
  return text
end

-- Count top-level arguments in a SetFont( ... ) call. Strings and nested
-- parentheses do not start a new argument.
local function argCount(src, openAt)
  local i = openAt + 1
  local depth = 0
  local args = 1
  local saw = false
  local quote = nil
  while i <= #src do
    local c = string.sub(src, i, i)
    if quote then
      if c == "\\" then
        i = i + 2
      elseif c == quote then
        quote = nil
        i = i + 1
      else
        i = i + 1
      end
    elseif c == "\"" or c == "'" then
      quote = c
      saw = true
      i = i + 1
    elseif c == "(" or c == "{" or c == "[" then
      depth = depth + 1
      saw = true
      i = i + 1
    elseif c == ")" then
      if depth == 0 then
        if not saw then
          return 0
        end
        return args
      end
      depth = depth - 1
      i = i + 1
    elseif c == "}" or c == "]" then
      depth = depth - 1
      i = i + 1
    elseif c == "," and depth == 0 then
      args = args + 1
      i = i + 1
    elseif string.find(c, "%s") then
      i = i + 1
    else
      saw = true
      i = i + 1
    end
  end
  return nil
end

local function stripLineComment(line)
  local i = 1
  local quote = nil
  while i <= #line do
    local c = string.sub(line, i, i)
    if quote then
      if c == "\\" then
        i = i + 2
      elseif c == quote then
        quote = nil
        i = i + 1
      else
        i = i + 1
      end
    elseif c == "\"" or c == "'" then
      quote = c
      i = i + 1
    elseif c == "-" and string.sub(line, i + 1, i + 1) == "-" then
      return string.sub(line, 1, i - 1)
    else
      i = i + 1
    end
  end
  return line
end

local calls = 0
local short = {}

for f = 1, #addonFiles do
  local path = addonFiles[f]
  local text = readFile(path)
  check("read " .. path, text ~= nil)
  if text then
    local lineNo = 1
    local start = 1
    while start <= #text + 1 do
      local nl = string.find(text, "\n", start, true)
      local line
      if nl then
        line = string.sub(text, start, nl - 1)
      else
        line = string.sub(text, start)
      end
      local code = stripLineComment(line)
      local from = 1
      while true do
        local at = string.find(code, ":SetFont%s*%(", from)
        if not at then
          break
        end
        local openAt = string.find(code, "(", at, true)
        local count = argCount(code, openAt)
        calls = calls + 1
        if count == nil or count < 3 then
          short[#short + 1] = path .. ":" .. tostring(lineNo) .. " has " .. tostring(count) .. " args"
        end
        from = at + 1
      end
      if not nl then
        break
      end
      start = nl + 1
      lineNo = lineNo + 1
    end
  end
end

check("found SetFont calls", calls > 0, "calls=" .. tostring(calls))
check("every :SetFont( call has at least 3 args", #short == 0, table.concat(short, "; "))

-- The offline stub must reject a missing flags string, matching the client.
local stub = {}
function stub.SetFont(self, fontFile, height, flags)
  if flags == nil then
    error("bad argument #3 to 'SetFont' (Usage: local success = self:SetFont(fontFile, height, flags))")
  end
  return self, fontFile, height, flags
end
local missingOk, missingErr = pcall(function()
  stub.SetFont(stub, "Fonts\\FRIZQT__.TTF", 12)
end)
check("stub SetFont errors when flags is nil", missingOk == false and string.find(tostring(missingErr), "bad argument #3 to 'SetFont'", 1, true) ~= nil, tostring(missingErr))
local emptyOk = pcall(function()
  stub.SetFont(stub, "Fonts\\FRIZQT__.TTF", 12, "")
end)
check("stub SetFont accepts an empty flags string", emptyOk == true)

print("")
print(tostring(passed) .. " passed, " .. tostring(failed) .. " failed")
if failed > 0 then
  os.exit(1)
end
