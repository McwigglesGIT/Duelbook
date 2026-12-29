-- Tighten an offline WoW stub so it rejects what client 1.60.1 rejects.
-- Load this after a test defines CreateFrame, and before the addon files load.

local SCRIPT_NAMES = {
  OnClick = true, OnEnter = true, OnLeave = true, OnUpdate = true,
  OnEvent = true, OnShow = true, OnHide = true, OnDragStart = true,
  OnDragStop = true, OnMouseUp = true, OnMouseDown = true, OnMouseWheel = true,
  OnEscapePressed = true, OnEditFocusGained = true, OnEditFocusLost = true,
  OnEnterPressed = true, OnTextChanged = true, OnValueChanged = true,
  OnChar = true, OnKeyDown = true, OnReceiveDrag = true,
}

local SECRET = { secret = true }

function issecretvalue(value)
  return value == SECRET
end

_G.DUELBOOK_SECRET = SECRET

local function need(cond, message)
  if not cond then
    error(message, 3)
  end
end

local function hardenRegion(region)
  if type(region) ~= "table" or region._duelbookHardened then
    return region
  end
  region._duelbookHardened = true

  local rawPoint = region.SetPoint
  function region:SetPoint(point, a, b, c, d)
    need(type(point) == "string", "SetPoint: point must be a string")
    if type(a) == "number" then
      need(type(b) == "number" or b == nil, "SetPoint: offset must be a number")
    elseif a ~= nil then
      need(type(a) == "string" or type(a) == "table", "SetPoint: relative target is invalid")
    end
    if rawPoint then
      return rawPoint(self, point, a, b, c, d)
    end
  end

  local rawAll = region.SetAllPoints
  function region:SetAllPoints(target)
    need(target == nil or type(target) == "table", "SetAllPoints: target must be a frame")
    if rawAll then
      return rawAll(self, target)
    end
  end

  function region:SetWidth(width)
    need(type(width) == "number", "SetWidth: width must be a number")
    self.width = width
  end
  function region:SetHeight(height)
    need(type(height) == "number", "SetHeight: height must be a number")
    self.height = height
  end
  function region:SetSize(width, height)
    need(type(width) == "number" and type(height) == "number", "SetSize: width and height must be numbers")
    self.width = width
    self.height = height
  end

  local rawText = region.SetText
  function region:SetText(text)
    need(text == nil or type(text) == "string" or type(text) == "number", "SetText: text must be a string")
    if rawText then
      return rawText(self, text)
    end
    self.text = text
  end

  local rawTexture = region.SetTexture
  function region:SetTexture(path, ...)
    -- Numeric SetTexture(r, g, b, a) does nothing on this client.
    if type(path) == "number" then
      return
    end
    need(path == nil or type(path) == "string", "SetTexture: path must be a string")
    if rawTexture then
      return rawTexture(self, path, ...)
    end
    self.texture = path
  end

  function region:SetColorTexture(r, g, b, a)
    need(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetColorTexture: color must be numbers")
    need(a == nil or type(a) == "number", "SetColorTexture: alpha must be a number")
    self.color = { r, g, b, a or 1 }
  end

  function region:SetFont(fontFile, height, flags)
    need(type(fontFile) == "string", "SetFont: fontFile must be a string")
    need(type(height) == "number", "SetFont: height must be a number")
    need(type(flags) == "string", "bad argument #3 to 'SetFont' (Usage: local success = self:SetFont(fontFile, height, flags))")
    self.font = { fontFile, height, flags }
  end

  return region
end

local function hardenFrame(frame)
  if type(frame) ~= "table" or frame._duelbookHardened then
    return frame
  end
  hardenRegion(frame)
  -- Plain frames on this client have no SetBackdrop.
  frame.SetBackdrop = nil
  frame.SetBackdropColor = nil
  frame.SetBackdropBorderColor = nil

  local rawScript = frame.SetScript
  function frame:SetScript(script, fn)
    need(type(script) == "string" and SCRIPT_NAMES[script], "SetScript: unknown script " .. tostring(script))
    need(fn == nil or type(fn) == "function", "SetScript: handler must be a function")
    if rawScript then
      return rawScript(self, script, fn)
    end
    self.scripts = self.scripts or {}
    self.scripts[script] = fn
    self[script] = fn
  end

  local rawTexture = frame.CreateTexture
  if rawTexture then
    function frame:CreateTexture(...)
      return hardenRegion(rawTexture(self, ...))
    end
  end
  local rawFont = frame.CreateFontString
  if rawFont then
    function frame:CreateFontString(...)
      return hardenRegion(rawFont(self, ...))
    end
  end
  return frame
end

local rawCreateFrame = CreateFrame
function CreateFrame(frameType, name, parent, template)
  need(template == nil or template == "", "CreateFrame: BackdropTemplate is not used")
  local frame = rawCreateFrame(frameType, name, parent, template)
  return hardenFrame(frame)
end

if type(InCombatLockdown) ~= "function" then
  function InCombatLockdown()
    return false
  end
end
if type(UnitAffectingCombat) ~= "function" then
  function UnitAffectingCombat()
    return false
  end
end
