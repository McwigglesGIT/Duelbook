-- DuelBook Minimap.lua
-- Round minimap button. No external libraries.
-- Left-click toggles the main window. Right-click opens Options.
-- The button sits on a circle around the minimap, including square minimap addons.
-- 0.7.8: a click or show never repositions the button, and it is left alone while
-- another addon has moved it off the minimap.

local addonName, ns = ...

local function MinimapSettings()
  if not ns.db then
    ns.InitDB()
  end
  if type(ns.db.settings.minimap) ~= "table" then
    ns.db.settings.minimap = { hide = false, angle = 225 }
  end
  if ns.db.settings.minimap.angle == nil then
    ns.db.settings.minimap.angle = 225
  end
  if ns.db.settings.minimap.hide == nil then
    ns.db.settings.minimap.hide = false
  end
  return ns.db.settings.minimap
end

function ns.MinimapHidden()
  return MinimapSettings().hide and true or false
end

function ns.SetMinimapHidden(hide)
  local settings = MinimapSettings()
  settings.hide = hide and true or false
  -- Keep the older flag in step with the new table.
  ns.db.settings.minimapShown = not settings.hide
  if ns.ApplyWindowSettings then
    ns.ApplyWindowSettings()
  end
end

function ns.ToggleMinimap()
  local hide = not ns.MinimapHidden()
  ns.SetMinimapHidden(hide)
  if hide then
    ns.Print("Minimap button hidden.")
  else
    ns.Print("Minimap button shown.")
  end
end

local function Radius()
  local width = 140
  if Minimap and Minimap.GetWidth then
    local ok, value = pcall(Minimap.GetWidth, Minimap)
    if ok and type(value) == "number" and value > 0 then
      width = value
    end
  end
  return (width / 2) + 6
end

-- True when another addon (a minimap button bar such as EllesmereUI) has moved
-- the button off the minimap. While that is so, DuelBook leaves its position alone.
local function OwnedByOtherAddon(button)
  if not button or not Minimap or type(button.GetParent) ~= "function" then
    return false
  end
  local ok, parent = pcall(button.GetParent, button)
  if not ok then
    return false
  end
  return parent ~= Minimap
end

local function PlaceButton(button, angle)
  if not button or not Minimap then
    return
  end
  if OwnedByOtherAddon(button) then
    return
  end
  local rad = math.rad(angle or 225)
  local radius = Radius()
  local x = math.cos(rad) * radius
  local y = math.sin(rad) * radius
  if button.ClearAllPoints then
    button:ClearAllPoints()
  end
  button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function ShowButtonTip(button)
  if not GameTooltip or not GameTooltip.SetOwner then
    return
  end
  GameTooltip:SetOwner(button, "ANCHOR_LEFT")
  if GameTooltip.SetText then
    GameTooltip:SetText("DuelBook", 1, 1, 1)
  end
  if GameTooltip.AddLine then
    GameTooltip:AddLine("Left-click: open  Right-click: options", 1, 1, 1)
  end
  if GameTooltip.Show then
    GameTooltip:Show()
  end
end

local function HideButtonTip()
  if GameTooltip and GameTooltip.Hide then
    GameTooltip:Hide()
  end
end

function ns.InitMinimapButton()
  if ns.minimapButton or not Minimap then
    return ns.minimapButton
  end

  local button = CreateFrame("Button", "DuelBookMinimapButton", Minimap)
  button:SetWidth(32)
  button:SetHeight(32)
  button._layoutW = 32
  button._layoutH = 32
  if button.SetFrameStrata then
    button:SetFrameStrata("MEDIUM")
  end
  if button.EnableMouse then
    button:EnableMouse(true)
  end
  if button.RegisterForClicks then
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  end
  if button.RegisterForDrag then
    button:RegisterForDrag("LeftButton")
  end
  if button.SetMovable then
    button:SetMovable(true)
  end

  if button.CreateTexture then
    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetWidth(20)
    back:SetHeight(20)
    back:SetPoint("CENTER", button, "CENTER", 0, 1)
    if back.SetTexture then
      pcall(back.SetTexture, back, "Interface\\Minimap\\UI-Minimap-Background")
    end

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetWidth(18)
    icon:SetHeight(18)
    icon:SetPoint("CENTER", button, "CENTER", 0, 1)
    if icon.SetTexture then
      local ok = pcall(icon.SetTexture, icon, "Interface\\Icons\\Ability_DualWield")
      if not ok then
        pcall(icon.SetTexture, icon, "Interface\\Icons\\INV_Sword_04")
      end
    end
    button.icon = icon

    -- Standard round minimap border.
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetWidth(54)
    border:SetHeight(54)
    border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    if border.SetTexture then
      pcall(border.SetTexture, border, "Interface\\Minimap\\MiniMap-TrackingBorder")
    end
    button.border = border

    button.noteDot = button:CreateTexture(nil, "OVERLAY")
    button.noteDot:SetWidth(14)
    button.noteDot:SetHeight(14)
    button.noteDot:SetPoint("TOPRIGHT", button, "TOPRIGHT", 2, 2)
    if button.noteDot.SetTexture then
      pcall(button.noteDot.SetTexture, button.noteDot, 0.86, 0.16, 0.14, 1)
    end
    button.noteDot:Hide()
    button.noteCount = button:CreateFontString(nil, "OVERLAY")
    if button.noteCount.SetFont then
      button.noteCount:SetFont("Fonts\\FRIZQT__.TTF", 9, "")
    end
    button.noteCount:SetPoint("CENTER", button.noteDot, "CENTER", 0, 0)
    if button.noteCount.SetText then
      button.noteCount:SetText("")
    end
  end

  button:SetScript("OnClick", function(_, mouseButton)
    if ns.RunQueuedWhoFromClick then
      ns.RunQueuedWhoFromClick()
    end
    if mouseButton == "RightButton" then
      if ns.ShowOptions then
        ns.ShowOptions()
      elseif ns.ToggleOptions then
        ns.ToggleOptions()
      end
      return
    end
    if ns.ToggleMainWindow then
      ns.ToggleMainWindow()
    end
  end)
  button:SetScript("OnEnter", ShowButtonTip)
  button:SetScript("OnLeave", HideButtonTip)

  -- Dragging: only moves while the left button is physically held down.
  -- If the client ever misses OnDragStop (for example when a click opens the
  -- main window), the OnUpdate stops itself instead of chasing the cursor.
  local function StopDrag(self)
    self.isDragging = false
    self:SetScript("OnUpdate", nil)
  end
  local function DragUpdate(self)
    if type(IsMouseButtonDown) == "function" and not IsMouseButtonDown("LeftButton") then
      StopDrag(self)
      return
    end
    if not Minimap or not Minimap.GetCenter or type(GetCursorPosition) ~= "function" then
      return
    end
    if OwnedByOtherAddon(self) then
      StopDrag(self)
      return
    end
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    if type(mx) ~= "number" or type(my) ~= "number" or type(px) ~= "number" or type(py) ~= "number" then
      return
    end
    local scale = 1
    if Minimap.GetEffectiveScale then
      scale = Minimap:GetEffectiveScale() or 1
    end
    if scale == 0 then
      scale = 1
    end
    px = px / scale
    py = py / scale
    local dx, dy = px - mx, py - my
    -- Ignore tiny wobbles from a normal click.
    if (dx * dx + dy * dy) < 1 then
      return
    end
    local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
    local angle = math.deg(atan2(dy, dx))
    if angle ~= angle then
      return
    end
    MinimapSettings().angle = angle
    ns.db.settings.minimapAngle = angle
    PlaceButton(self, angle)
  end
  button:SetScript("OnDragStart", function(self)
    -- Only drag the button around the minimap while it still belongs to the minimap.
    if OwnedByOtherAddon(self) then
      return
    end
    self.isDragging = true
    HideButtonTip()
    self:SetScript("OnUpdate", DragUpdate)
  end)
  button:SetScript("OnDragStop", StopDrag)
  button:SetScript("OnMouseUp", StopDrag)
  button:SetScript("OnHide", StopDrag)

  PlaceButton(button, MinimapSettings().angle)
  ns.minimapButton = button
  if ns.RefreshNotifyBadge then
    ns.RefreshNotifyBadge()
  end
  return button
end

function ns.RefreshMinimapButton()
  local button = ns.minimapButton
  if not button then
    if not ns.MinimapHidden() then
      ns.InitMinimapButton()
    end
    return
  end
  if ns.MinimapHidden() then
    button:Hide()
  else
    -- Showing or refreshing the button never moves it. Opening the window from a
    -- click used to re-anchor it on the minimap, which pulled it out of a button bar.
    -- Only a drag (or the explicit reset) changes its position.
    button:Show()
  end
end

-- Put the button back at its default spot (bottom-left of the minimap).
function ns.ResetMinimapButton()
  local settings = MinimapSettings()
  settings.angle = 225
  settings.hide = false
  ns.db.settings.minimapAngle = 225
  ns.db.settings.minimapShown = true
  if ns.minimapButton then
    ns.minimapButton.isDragging = false
    ns.minimapButton:SetScript("OnUpdate", nil)
  end
  ns.RefreshMinimapButton()
  ns.Print("Minimap button moved back to its default spot.")
end

ns._minimapAddonName = addonName
