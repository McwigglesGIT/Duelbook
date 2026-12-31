-- DuelBook Options.lua
-- Options window in the 0.6.1 charcoal and gold style.
-- Also hosts the bug report dialog and the copy box.

local addonName, ns = ...

local OPTIONS_NAME = "DuelBookOptionsFrame"
local REPORT_NAME = "DuelBookBugReportFrame"
local COPY_NAME = "DuelBookBugCopyFrame"

local C_PANEL = { 0.078, 0.067, 0.055 }
local C_CARD = { 0.125, 0.106, 0.082 }
local C_LINE = { 0.380, 0.300, 0.160 }
local C_MUTED = { 0.700, 0.640, 0.520 }
local C_TEXT = { 0.960, 0.930, 0.860 }
local C_ACCENT = { 0.961, 0.773, 0.259 }

local optionsReady = false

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

local function Paint(frame, w, h)
  frame:SetWidth(w)
  frame:SetHeight(h)
  frame._layoutW = w
  frame._layoutH = h
  if frame.CreateTexture and not frame.fallbackBg then
    frame.fallbackBg = frame:CreateTexture(nil, "BACKGROUND")
    frame.fallbackBg:SetAllPoints(frame)
  end
  SetSolid(frame.fallbackBg, C_PANEL[1], C_PANEL[2], C_PANEL[3], 0.98)
  if frame.CreateTexture and not frame.edge then
    frame.edge = frame:CreateTexture(nil, "BORDER")
    frame.edge:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    frame.edge:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    frame.edge:SetHeight(1)
    SetSolid(frame.edge, C_LINE[1], C_LINE[2], C_LINE[3], 1)
  end
end

local function Call(obj, method, ...)
  if obj and type(obj[method]) == "function" then
    return obj[method](obj, ...)
  end
end

local function Label(parent, text, size)
  local label = parent:CreateFontString(nil, "OVERLAY")
  if label.SetFontObject and GameFontNormal then
    label:SetFontObject(GameFontNormal)
  elseif label.SetFont then
    label:SetFont("Fonts\\FRIZQT__.TTF", size or 12, "")
  end
  if label.SetText then
    label:SetText(text or "")
  end
  if label.SetTextColor then
    label:SetTextColor(C_TEXT[1], C_TEXT[2], C_TEXT[3])
  end
  return label
end

local function Button(parent, text, w, h, primary)
  local button = CreateFrame("Button", nil, parent)
  button:SetWidth(w)
  button:SetHeight(h)
  button.primary = primary and true or false
  if button.CreateTexture then
    button.bg = button:CreateTexture(nil, "BACKGROUND")
    button.bg:SetAllPoints(button)
    if primary then
      SetSolid(button.bg, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
    else
      SetSolid(button.bg, C_CARD[1], C_CARD[2], C_CARD[3], 1)
    end
    local function edge(p1, p2, horizontal)
      local tex = button:CreateTexture(nil, "BORDER")
      tex:SetPoint(p1, button, p1, 0, 0)
      tex:SetPoint(p2, button, p2, 0, 0)
      if horizontal then tex:SetHeight(1) else tex:SetWidth(1) end
      SetSolid(tex, 0.910, 0.765, 0.416, 0.75)
      return tex
    end
    button.edgeTop = edge("TOPLEFT", "TOPRIGHT", true)
    button.edgeBot = edge("BOTTOMLEFT", "BOTTOMRIGHT", true)
    button.edgeLeft = edge("TOPLEFT", "BOTTOMLEFT", false)
    button.edgeRight = edge("TOPRIGHT", "BOTTOMRIGHT", false)
  end
  button:SetScript("OnEnter", function(self)
    if not self.bg then return end
    if self.active then return end
    SetSolid(self.bg, C_CARD[1] + 0.06, C_CARD[2] + 0.05, C_CARD[3] + 0.03, 1)
  end)
  button:SetScript("OnLeave", function(self)
    if not self.bg or self.active then return end
    if self.primary then
      SetSolid(self.bg, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
    else
      SetSolid(self.bg, C_CARD[1], C_CARD[2], C_CARD[3], 1)
    end
  end)
  button:SetScript("OnMouseDown", function(self)
    if self.bg then
      SetSolid(self.bg, C_CARD[1] * 0.7, C_CARD[2] * 0.7, C_CARD[3] * 0.7, 1)
    end
    if self.label and self.label.SetPoint then
      self.label:SetPoint("CENTER", self, "CENTER", 0, -1)
    end
  end)
  button:SetScript("OnMouseUp", function(self)
    if self.label and self.label.SetPoint then
      self.label:SetPoint("CENTER", self, "CENTER", 0, 0)
    end
  end)
  button.label = Label(button, text, 12)
  button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
  if primary and button.label.SetTextColor then
    button.label:SetTextColor(C_PANEL[1], C_PANEL[2], C_PANEL[3])
  end
  function button:SetText(value)
    self.label:SetText(value or "")
  end
  return button
end

local function Setting()
  if not ns.db then
    ns.InitDB()
  end
  return ns.db.settings
end

-- Escape should close the top DuelBook dialog first.
-- UISpecialFrames hides every listed shown frame, so only the top one is listed.
function ns.SyncEscapeFrames()
  if type(UISpecialFrames) ~= "table" then
    UISpecialFrames = {}
  end
  local keep = {}
  for i = 1, #UISpecialFrames do
    local name = UISpecialFrames[i]
    if name ~= "DuelBookMainFrame" and name ~= OPTIONS_NAME and name ~= REPORT_NAME and name ~= COPY_NAME then
      keep[#keep + 1] = name
    end
  end
  local top = "DuelBookMainFrame"
  if ns.copyFrame and ns.copyFrame.IsShown and ns.copyFrame:IsShown() then
    top = COPY_NAME
  elseif ns.reportFrame and ns.reportFrame.IsShown and ns.reportFrame:IsShown() then
    top = REPORT_NAME
  elseif ns.optionsFrame and ns.optionsFrame.IsShown and ns.optionsFrame:IsShown() then
    top = OPTIONS_NAME
  end
  keep[#keep + 1] = top
  for i = 1, #keep do
    -- 0.7.8: only write a slot that actually changes. Writing a name back
    -- unchanged would still mark that Blizzard entry as coming from DuelBook.
    if UISpecialFrames[i] ~= keep[i] then
      UISpecialFrames[i] = keep[i]
    end
  end
  for i = #UISpecialFrames, #keep + 1, -1 do
    UISpecialFrames[i] = nil
  end
end

local function ShowSection(frame, name)
  local sections = { "window", "alerts", "share", "bugs", "about" }
  for i = 1, #sections do
    local key = sections[i]
    if frame.panels[key] then
      if key == name then
        local wasShown = frame.panels[key].IsShown and frame.panels[key]:IsShown()
        frame.panels[key]:Show()
        if not wasShown and ns.FadeInUI then
          ns.FadeInUI(frame.panels[key])
        end
      else
        frame.panels[key]:Hide()
      end
    end
  end
  frame.activeSection = name
  if ns.RefreshOptions then
    ns.RefreshOptions()
  end
end

local function MakeCheck(parent, text, x, y, getter, setter)
  local row = Button(parent, "", 280, 22, false)
  row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  Call(row.label, "ClearAllPoints")
  row.label:SetPoint("LEFT", row, "LEFT", 28, 0)
  row.label:SetText(text)
  if row.CreateTexture then
    row.box = row:CreateTexture(nil, "BORDER")
    row.box:SetWidth(16)
    row.box:SetHeight(16)
    row.box:SetPoint("LEFT", row, "LEFT", 8, 0)
    SetSolid(row.box, 0.910, 0.765, 0.416, 0.9)
    row.check = row:CreateTexture(nil, "ARTWORK")
    row.check:SetWidth(10)
    row.check:SetHeight(10)
    row.check:SetPoint("CENTER", row.box, "CENTER", 0, 0)
    SetSolid(row.check, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
  end
  row:SetScript("OnClick", function()
    setter(not getter())
    if ns.RefreshOptions then
      ns.RefreshOptions()
    end
  end)
  row.getter = getter
  return row
end

local function PaintCheck(row)
  if not row or not row.box then
    return
  end
  if row.check then
    if row.getter and row.getter() then
      SetSolid(row.check, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
      row.check:Show()
    else
      row.check:Hide()
    end
  end
  if row.box then
    SetSolid(row.box, 0.910, 0.765, 0.416, 0.9)
  end
end

local function MakeSlider(parent, x, y, minV, maxV, getter, setter)
  local slider = CreateFrame("Button", nil, parent)
  slider:SetWidth(220)
  slider:SetHeight(16)
  slider:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  slider:EnableMouse(true)
  if slider.CreateTexture then
    slider.track = slider:CreateTexture(nil, "BACKGROUND")
    slider.track:SetPoint("LEFT", slider, "LEFT", 0, 0)
    slider.track:SetPoint("RIGHT", slider, "RIGHT", 0, 0)
    slider.track:SetHeight(4)
    SetSolid(slider.track, 0.05, 0.04, 0.03, 1)
    slider.fill = slider:CreateTexture(nil, "ARTWORK")
    slider.fill:SetPoint("LEFT", slider, "LEFT", 0, 0)
    slider.fill:SetHeight(4)
    slider.fill:SetWidth(1)
    SetSolid(slider.fill, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
    slider.thumb = slider:CreateTexture(nil, "OVERLAY")
    slider.thumb:SetWidth(12)
    slider.thumb:SetHeight(16)
    slider.thumb:SetPoint("LEFT", slider, "LEFT", 0, 0)
    SetSolid(slider.thumb, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
    slider.thumbEdge = slider:CreateTexture(nil, "ARTWORK")
    slider.thumbEdge:SetWidth(14)
    slider.thumbEdge:SetHeight(18)
    slider.thumbEdge:SetPoint("CENTER", slider.thumb, "CENTER", 0, 0)
    SetSolid(slider.thumbEdge, 0.910, 0.765, 0.416, 0.9)
  end
  local function ApplyFromCursor()
    if type(GetCursorPosition) ~= "function" or not slider.GetLeft then
      return
    end
    local scale = 1
    if slider.GetEffectiveScale then
      scale = slider:GetEffectiveScale() or 1
    end
    local cx = GetCursorPosition()
    local left = slider:GetLeft() or 0
    local width = 220
    if slider.GetWidth then
      width = slider:GetWidth() or 220
    end
    local pct = (cx / scale - left) / width
    if pct < 0 then pct = 0 end
    if pct > 1 then pct = 1 end
    local value = minV + (maxV - minV) * pct
    setter(value)
    if ns.RefreshOptions then
      ns.RefreshOptions()
    end
  end
  slider:SetScript("OnMouseDown", function(self)
    ApplyFromCursor()
    self:SetScript("OnUpdate", ApplyFromCursor)
  end)
  slider:SetScript("OnMouseUp", function(self)
    self:SetScript("OnUpdate", nil)
  end)
  slider.getter = getter
  slider.minV = minV
  slider.maxV = maxV
  return slider
end

local function PaintSlider(slider)
  if not slider or not slider.thumb or not slider.getter then
    return
  end
  local value = slider.getter() or slider.minV
  local pct = (value - slider.minV) / (slider.maxV - slider.minV)
  if pct < 0 then pct = 0 end
  if pct > 1 then pct = 1 end
  Call(slider.thumb, "ClearAllPoints")
  local x = math.floor(pct * 208)
  slider.thumb:SetPoint("LEFT", slider, "LEFT", x, 0)
  if slider.fill then
    slider.fill:SetWidth(math.max(1, x + 6))
    SetSolid(slider.fill, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 1)
  end
end

local function MakeEdit(parent, w, h)
  local edit = CreateFrame("EditBox", nil, parent)
  edit:SetWidth(w)
  edit:SetHeight(h)
  Call(edit, "SetAutoFocus", false)
  Call(edit, "SetMultiLine", h > 24)
  if edit.SetFontObject and GameFontHighlightSmall then
    edit:SetFontObject(GameFontHighlightSmall)
  elseif edit.SetFont then
    edit:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
  end
  if edit.SetTextInsets then
    edit:SetTextInsets(6, 6, 4, 4)
  end
  if edit.CreateTexture then
    edit.bg = edit:CreateTexture(nil, "BACKGROUND")
    edit.bg:SetAllPoints(edit)
    SetSolid(edit.bg, C_CARD[1], C_CARD[2], C_CARD[3], 1)
  end
  edit:SetScript("OnEscapePressed", function(self)
    if self.ClearFocus then
      self:ClearFocus()
    end
  end)
  return edit
end

local function PaintOptionsChrome(frame)
  if not frame then
    return
  end
  local theme = ns.ResolveFactionTheme and ns.ResolveFactionTheme() or "neutral"
  if theme == "horde" then
    C_ACCENT[1], C_ACCENT[2], C_ACCENT[3] = 0.722, 0.145, 0.125
  elseif theme == "alliance" then
    C_ACCENT[1], C_ACCENT[2], C_ACCENT[3] = 0.184, 0.435, 0.839
  else
    C_ACCENT[1], C_ACCENT[2], C_ACCENT[3] = 0.780, 0.620, 0.320
  end
  local r, g, b = C_PANEL[1], C_PANEL[2], C_PANEL[3]
  if theme == "alliance" then
    r, g, b = 0.035, 0.055, 0.110
  elseif theme == "horde" then
    r, g, b = 0.110, 0.028, 0.024
  end
  SetSolid(frame.fallbackBg, r, g, b, 0.98)
  if frame.CreateTexture and not frame.ornateEdge then
    frame.ornateEdge = frame:CreateTexture(nil, "OVERLAY")
    frame.ornateEdge:SetWidth(12)
    frame.ornateEdge:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
    frame.ornateEdge:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 2)
    frame.ornateBottom = frame:CreateTexture(nil, "OVERLAY")
    frame.ornateBottom:SetHeight(28)
    frame.ornateBottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 4, -8)
    frame.ornateBottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, -8)
  end
  if frame.ornateEdge and theme ~= "neutral" then
    local faction = theme == "alliance" and "Alliance" or "Horde"
    if frame.ornateEdge.SetTexture then
      pcall(frame.ornateEdge.SetTexture, frame.ornateEdge, "Interface\\AddOns\\DuelBook\\Media\\" .. faction .. "-Edge-Left")
      pcall(frame.ornateBottom.SetTexture, frame.ornateBottom, "Interface\\AddOns\\DuelBook\\Media\\" .. faction .. "-Bottom")
    end
    frame.ornateEdge:Show()
    frame.ornateBottom:Show()
  elseif frame.ornateEdge then
    frame.ornateEdge:Hide()
    frame.ornateBottom:Hide()
  end
  if frame.title and frame.title.SetFont then
    pcall(frame.title.SetFont, frame.title, "Fonts\\MORPHEUS.TTF", 20, "")
  end
  if frame.title and frame.title.SetTextColor then
    frame.title:SetTextColor(0.910, 0.765, 0.416)
  end
  if frame.CreateTexture and not frame.goldRule then
    frame.goldRule = frame:CreateTexture(nil, "ARTWORK")
    frame.goldRule:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -80)
    frame.goldRule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -80)
    frame.goldRule:SetHeight(1)
  end
  if frame.goldRule then
    SetSolid(frame.goldRule, 0.910, 0.765, 0.416, 0.85)
  end
  if frame.CreateTexture and not frame.outerTop then
    local function line()
      local tex = frame:CreateTexture(nil, "OVERLAY")
      SetSolid(tex, 0.910, 0.765, 0.416, 0.8)
      return tex
    end
    frame.outerTop = line()
    frame.outerTop:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    frame.outerTop:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    frame.outerTop:SetHeight(1)
    frame.outerBot = line()
    frame.outerBot:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    frame.outerBot:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    frame.outerBot:SetHeight(1)
    frame.outerLeft = line()
    frame.outerLeft:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    frame.outerLeft:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    frame.outerLeft:SetWidth(1)
    frame.outerRight = line()
    frame.outerRight:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    frame.outerRight:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    frame.outerRight:SetWidth(1)
  end

end

function ns.RefreshOptions()
  local frame = ns.optionsFrame
  if not frame then
    return
  end
  PaintOptionsChrome(frame)
  if frame.optionTabs then
    for key, tab in pairs(frame.optionTabs) do
      local on = key == (frame.activeSection or "window")
      tab.active = on
      if tab.bg then
        if on then
          SetSolid(tab.bg, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 0.95)
        else
          SetSolid(tab.bg, C_CARD[1], C_CARD[2], C_CARD[3], 1)
        end
      end
      if tab.label and tab.label.SetTextColor then
        if on then
          tab.label:SetTextColor(0.98, 0.94, 0.82)
        else
          tab.label:SetTextColor(C_MUTED[1], C_MUTED[2], C_MUTED[3])
        end
      end
    end
  end
  if frame.factionButtons then
    local chosen = Setting().factionTheme or "auto"
    for word, b in pairs(frame.factionButtons) do
      local on = word == chosen
      b.active = on
      if b.bg then
        if on then
          SetSolid(b.bg, C_ACCENT[1], C_ACCENT[2], C_ACCENT[3], 0.95)
        else
          SetSolid(b.bg, C_CARD[1], C_CARD[2], C_CARD[3], 1)
        end
      end
    end
  end
  local s = Setting()
  if frame.scaleValue then
    frame.scaleValue:SetText(string.format("%.2f", s.windowScale or 1))
  end
  if frame.opacityValue then
    frame.opacityValue:SetText(string.format("%.2f", s.windowOpacity or 0.98))
  end
  PaintSlider(frame.scaleSlider)
  PaintSlider(frame.opacitySlider)
  PaintCheck(frame.lockCheck)
  PaintCheck(frame.minimapCheck)
  PaintCheck(frame.soundCheck)
  PaintCheck(frame.flashCheck)
  PaintCheck(frame.debugCheck)
  PaintCheck(frame.armourCheck)
  PaintCheck(frame.notifyCheck)
  PaintCheck(frame.witnessCheck)
  PaintCheck(frame.shareClassCheck)
  PaintCheck(frame.bannerCheck)
  PaintCheck(frame.bannerSoundCheck)
  if frame.victoryPick and ns.ToastSoundLabel then
    frame.victoryPick:SetText(ns.ToastSoundLabel("win"))
  end
  if frame.defeatPick and ns.ToastSoundLabel then
    frame.defeatPick:SetText(ns.ToastSoundLabel("loss"))
  end
  if frame.factionText then
    local resolved = ns.ResolveFactionTheme and ns.ResolveFactionTheme() or "neutral"
    frame.factionText:SetText("Theme: " .. tostring(s.factionTheme or "auto") .. " (" .. tostring(resolved) .. ")")
  end
  if frame.shareText then
    local transport = ns.GetTransport and ns.GetTransport() or (s.transport or "unknown")
    local state = s.shareEnabled == false and "off" or "on"
    frame.shareText:SetText("Sharing is " .. state .. ". Transport: " .. tostring(transport) .. ".")
  end
  local openQueue = ns.RatedOpenQueue and ns.RatedOpenQueue()
  if frame.resetText then
    if openQueue then
      if frame.resetText.Show then frame.resetText:Show() end
      frame.resetText:SetText(string.format("Daily reset: %02d:%02d", s.ratedResetHour or 18, s.ratedResetMinute or 0))
    else
      frame.resetText:Hide()
    end
  end
  if frame.resetEdit then
    if openQueue then frame.resetEdit:Show() else frame.resetEdit:Hide() end
  end
  if frame.resetSave then
    if openQueue then frame.resetSave:Show() else frame.resetSave:Hide() end
  end
  if frame.ratedStatus then
    if openQueue and ns.GetRatedStatusStrip then
      frame.ratedStatus:Show()
      frame.ratedStatus:SetText(ns.GetRatedStatusStrip())
    else
      frame.ratedStatus:Hide()
    end
  end
  if frame.verbosityText then
    frame.verbosityText:SetText("Chat: " .. tostring(s.chatVerbosity or "normal"))
  end
  if frame.bugCount then
    local bugs = ns.db and ns.db.bugs or { list = {}, reports = {} }
    frame.bugCount:SetText("Captured issues: " .. tostring(#(bugs.list or {})) .. "   Reports: " .. tostring(#(bugs.reports or {})))
  end
  if frame.aboutText then
    local season = ns.TEST_SEASON and "Test season is on. Ratings will reset at release." or "Full release ratings are active."
    frame.aboutText:SetText("DuelBook " .. tostring(ns.VERSION) .. "\n" .. season)
  end
end

local function BuildOptions()
  local frame = CreateFrame("Frame", OPTIONS_NAME, UIParent)
  Paint(frame, 440, 640)
  frame:SetFrameStrata("DIALOG")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
  frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  frame:SetScript("OnHide", function()
    ns.SyncEscapeFrames()
  end)
  frame:SetScript("OnShow", function()
    ns.SyncEscapeFrames()
    if ns.FadeInUI then
      ns.FadeInUI(frame)
    end
  end)
  frame:SetScript("OnUpdate", function(self, elapsed)
    if ns.StepFadeUI then
      ns.StepFadeUI(self, elapsed)
    end
  end)
  frame:Hide()

  if ns.mainFrame then
    frame:SetPoint("TOPLEFT", ns.mainFrame, "TOPRIGHT", 0, 0)
    if ns.mainFrame.GetHeight and frame.SetHeight then
      frame:SetHeight(ns.mainFrame:GetHeight() or 640)
    end
  else
    frame:SetPoint("CENTER", UIParent, "CENTER", 280, 40)
  end

  frame.title = Label(frame, "Options", 16)
  frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -14)
  if frame.title.SetTextColor then
    frame.title:SetTextColor(C_ACCENT[1], C_ACCENT[2], C_ACCENT[3])
  end

  frame.close = Button(frame, "Back", 64, 22, false)
  frame.close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -12)
  frame.close:SetScript("OnClick", function()
    if ns.FadeUI then
      ns.FadeUI(frame, 0, 0.15, true)
    else
      frame:Hide()
    end
  end)

  local tabs = {
    { "window", "Window" },
    { "alerts", "Alerts" },
    { "share", "Share" },
    { "bugs", "Bugs" },
    { "about", "About" },
  }
  frame.panels = {}
  frame.optionTabs = {}
  for i = 1, #tabs do
    local key, title = tabs[i][1], tabs[i][2]
    local tab = Button(frame, title, 72, 24, false)
    tab:SetPoint("TOPLEFT", frame, "TOPLEFT", 16 + (i - 1) * 80, -48)
    tab.section = key
    frame.optionTabs[key] = tab
    tab:SetScript("OnClick", function()
      ShowSection(frame, key)
    end)
    local panel = CreateFrame("Frame", nil, frame)
    panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -88)
    panel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 16)
    panel:Hide()
    frame.panels[key] = panel
  end

  local window = frame.panels.window
  frame.scaleLabel = Label(window, "Window scale", 12)
  frame.scaleLabel:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 0)
  frame.scaleValue = Label(window, "1.00", 12)
  frame.scaleValue:SetPoint("LEFT", frame.scaleLabel, "RIGHT", 12, 0)
  frame.scaleSlider = MakeSlider(window, 0, -24, 0.7, 1.3, function()
    return Setting().windowScale or 1
  end, function(value)
    if ns.SetWindowScale then
      ns.SetWindowScale(string.format("%.2f", value), true)
    end
  end)

  frame.opacityLabel = Label(window, "Background opacity", 12)
  frame.opacityLabel:SetPoint("TOPLEFT", window, "TOPLEFT", 0, -56)
  frame.opacityValue = Label(window, "0.98", 12)
  frame.opacityValue:SetPoint("LEFT", frame.opacityLabel, "RIGHT", 12, 0)
  frame.opacitySlider = MakeSlider(window, 0, -80, 0.4, 1.0, function()
    return Setting().windowOpacity or 0.98
  end, function(value)
    Setting().windowOpacity = math.floor(value * 100 + 0.5) / 100
    if ns.ApplyWindowSettings then
      ns.ApplyWindowSettings()
    end
  end)

  frame.lockCheck = MakeCheck(window, "Lock window position", 0, -116, function()
    return Setting().windowLocked and true or false
  end, function(value)
    Setting().windowLocked = value and true or false
  end)

  frame.resetPos = Button(window, "Reset window position", 180, 22, false)
  frame.resetPos:SetPoint("TOPLEFT", window, "TOPLEFT", 0, -148)
  frame.resetPos:SetScript("OnClick", function()
    if ns.ResetWindowPosition then
      ns.ResetWindowPosition()
    end
  end)

  frame.minimapCheck = MakeCheck(window, "Show minimap button", 0, -184, function()
    if ns.MinimapHidden then
      return not ns.MinimapHidden()
    end
    return Setting().minimapShown ~= false
  end, function(value)
    if ns.SetMinimapHidden then
      ns.SetMinimapHidden(not value)
    else
      Setting().minimapShown = value and true or false
    end
    if ns.ApplyWindowSettings then
      ns.ApplyWindowSettings()
    end
  end)

  frame.resetToast = Button(window, "Reset toast position", 180, 22, false)
  frame.resetToast:SetPoint("TOPLEFT", window, "TOPLEFT", 0, -340)
  frame.resetToast:SetScript("OnClick", function()
    if ns.ResetToastPosition then
      ns.ResetToastPosition()
    end
  end)

  frame.armourCheck = MakeCheck(window, "Shoulder armor", 0, -216, function()
    return Setting().showArmour ~= false
  end, function(value)
    Setting().showArmour = value and true or false
    if ns.ApplyWindowSettings then
      ns.ApplyWindowSettings()
    end
  end)

  frame.factionLabel = Label(window, "Faction theme", 12)
  frame.factionLabel:SetPoint("TOPLEFT", window, "TOPLEFT", 0, -250)
  local themes = { "auto", "horde", "alliance", "neutral" }
  for i = 1, #themes do
    local word = themes[i]
    local b = Button(window, word, 80, 24, false)
    b:SetPoint("TOPLEFT", window, "TOPLEFT", (i - 1) * 88, -272)
    frame.factionButtons = frame.factionButtons or {}
    frame.factionButtons[word] = b
    b:SetScript("OnClick", function()
      Setting().factionTheme = word
      if ns.ApplyWindowSettings then
        ns.ApplyWindowSettings()
      end
      ns.RefreshOptions()
    end)
  end
  frame.factionText = Label(window, "Theme: auto", 12)
  frame.factionText:SetPoint("TOPLEFT", window, "TOPLEFT", 0, -306)

  local alerts = frame.panels.alerts
  frame.soundCheck = MakeCheck(alerts, "Sound on match found", 0, 0, function()
    return Setting().soundOnMatch ~= false
  end, function(value)
    Setting().soundOnMatch = value and true or false
  end)
  frame.flashCheck = MakeCheck(alerts, "Flash taskbar on match found", 0, -32, function()
    return Setting().flashOnMatch ~= false
  end, function(value)
    Setting().flashOnMatch = value and true or false
  end)
  frame.notifyCheck = MakeCheck(alerts, "Also show notifications in chat", 0, -64, function()
    return Setting().notifyInChat and true or false
  end, function(value)
    Setting().notifyInChat = value and true or false
  end)
  frame.verbosityText = Label(alerts, "Chat: normal", 12)
  frame.verbosityText:SetPoint("TOPLEFT", alerts, "TOPLEFT", 0, -100)
  local verbs = { "quiet", "normal", "verbose" }
  for i = 1, #verbs do
    local word = verbs[i]
    local b = Button(alerts, word, 80, 22, false)
    b:SetPoint("TOPLEFT", alerts, "TOPLEFT", (i - 1) * 88, -124)
    b:SetScript("OnClick", function()
      Setting().chatVerbosity = word
      ns.RefreshOptions()
    end)
  end

  frame.bannerCheck = MakeCheck(alerts, "Show duel result banner", 0, -164, function()
    return Setting().showDuelBanner ~= false
  end, function(value)
    Setting().showDuelBanner = value and true or false
  end)
  frame.bannerSoundCheck = MakeCheck(alerts, "Banner sound", 0, -196, function()
    return Setting().bannerSound ~= false
  end, function(value)
    Setting().bannerSound = value and true or false
  end)
  frame.victoryLabel = Label(alerts, "Victory sound", 12)
  frame.victoryLabel:SetPoint("TOPLEFT", alerts, "TOPLEFT", 0, -232)
  frame.victoryPick = Button(alerts, "DuelBook Announcer", 170, 22, false)
  frame.victoryPick:SetPoint("TOPLEFT", alerts, "TOPLEFT", 0, -254)
  frame.victoryPick:SetScript("OnClick", function()
    if ns.CycleToastSound then
      ns.CycleToastSound("win")
    end
    ns.RefreshOptions()
  end)
  frame.victoryPreview = Button(alerts, "Preview", 72, 22, false)
  frame.victoryPreview:SetPoint("LEFT", frame.victoryPick, "RIGHT", 8, 0)
  frame.victoryPreview:SetScript("OnClick", function()
    if ns.PreviewToastSound then
      ns.PreviewToastSound("win")
    end
  end)
  frame.defeatLabel = Label(alerts, "Defeat sound", 12)
  frame.defeatLabel:SetPoint("TOPLEFT", alerts, "TOPLEFT", 0, -286)
  frame.defeatPick = Button(alerts, "DuelBook Announcer", 170, 22, false)
  frame.defeatPick:SetPoint("TOPLEFT", alerts, "TOPLEFT", 0, -308)
  frame.defeatPick:SetScript("OnClick", function()
    if ns.CycleToastSound then
      ns.CycleToastSound("loss")
    end
    ns.RefreshOptions()
  end)
  frame.defeatPreview = Button(alerts, "Preview", 72, 22, false)
  frame.defeatPreview:SetPoint("LEFT", frame.defeatPick, "RIGHT", 8, 0)
  frame.defeatPreview:SetScript("OnClick", function()
    if ns.PreviewToastSound then
      ns.PreviewToastSound("loss")
    end
  end)

  local share = frame.panels.share
  frame.shareText = Label(share, "Sharing", 12)
  frame.shareText:SetPoint("TOPLEFT", share, "TOPLEFT", 0, 0)
  frame.shareOn = Button(share, "Share on", 90, 22, true)
  frame.shareOn:SetPoint("TOPLEFT", share, "TOPLEFT", 0, -28)
  frame.shareOn:SetScript("OnClick", function()
    if ns.SetShareEnabled then
      ns.SetShareEnabled("on")
    end
    ns.RefreshOptions()
  end)
  frame.shareOff = Button(share, "Share off", 90, 22, false)
  frame.shareOff:SetPoint("LEFT", frame.shareOn, "RIGHT", 8, 0)
  frame.shareOff:SetScript("OnClick", function()
    if ns.SetShareEnabled then
      ns.SetShareEnabled("off")
    end
    ns.RefreshOptions()
  end)
  frame.resetText = Label(share, "Daily reset: 18:00", 12)
  frame.resetText:SetPoint("TOPLEFT", share, "TOPLEFT", 0, -68)
  frame.resetEdit = MakeEdit(share, 80, 22)
  frame.resetEdit:SetPoint("TOPLEFT", share, "TOPLEFT", 0, -92)
  frame.resetSave = Button(share, "Save reset time", 130, 22, false)
  frame.resetSave:SetPoint("LEFT", frame.resetEdit, "RIGHT", 8, 0)
  frame.resetSave:SetScript("OnClick", function()
    local text = frame.resetEdit.GetText and frame.resetEdit:GetText() or ""
    if ns.SetRatedResetTime then
      ns.SetRatedResetTime(text)
    end
    ns.RefreshOptions()
  end)
  frame.witnessCheck = MakeCheck(share, "Count only witnessed duels", 0, -68, function()
    return ns.CountOnlyWitnessed and ns.CountOnlyWitnessed() or false
  end, function(value)
    if ns.SetCountOnlyWitnessed then
      ns.SetCountOnlyWitnessed(value)
    end
  end)
  frame.witnessNote = Label(share, "Off during the test season. Turns on at official release.", 11)
  frame.witnessNote:SetPoint("TOPLEFT", share, "TOPLEFT", 0, -96)
  if frame.witnessNote.SetWidth then
    frame.witnessNote:SetWidth(390)
  end
  if frame.witnessNote.SetTextColor then
    frame.witnessNote:SetTextColor(C_MUTED[1], C_MUTED[2], C_MUTED[3])
  end

  frame.shareClassCheck = MakeCheck(share, "Share class stats with other DuelBook users", 0, -124, function()
    return Setting().shareClassStats ~= false
  end, function(value)
    Setting().shareClassStats = value and true or false
  end)
  frame.shareClassNote = Label(share, "Includes class and level on shared duel results. Nothing personal is shared.", 11)
  frame.shareClassNote:SetPoint("TOPLEFT", share, "TOPLEFT", 0, -150)
  if frame.shareClassNote.SetWidth then
    frame.shareClassNote:SetWidth(390)
  end
  if frame.shareClassNote.SetTextColor then
    frame.shareClassNote:SetTextColor(C_MUTED[1], C_MUTED[2], C_MUTED[3])
  end

  frame.ratedStatus = Label(share, "", 12)
  frame.ratedStatus:SetPoint("TOPLEFT", share, "TOPLEFT", 0, -180)
  if frame.ratedStatus.SetWidth then
    frame.ratedStatus:SetWidth(390)
  end

  local bugs = frame.panels.bugs
  frame.debugCheck = MakeCheck(bugs, "Debug mode", 0, 0, function()
    return Setting().debug and true or false
  end, function(value)
    Setting().debug = value and true or false
  end)
  frame.bugCount = Label(bugs, "Captured issues: 0", 12)
  frame.bugCount:SetPoint("TOPLEFT", bugs, "TOPLEFT", 0, -36)
  frame.reportButton = Button(bugs, "Report a bug", 140, 26, true)
  frame.reportButton:SetPoint("TOPLEFT", bugs, "TOPLEFT", 0, -68)
  frame.reportButton:SetScript("OnClick", function()
    ns.OpenBugReport("")
  end)
  frame.copyButton = Button(bugs, "Copy bug report", 150, 26, false)
  frame.copyButton:SetPoint("LEFT", frame.reportButton, "RIGHT", 8, 0)
  frame.copyButton:SetScript("OnClick", function()
    ns.ShowBugCopy()
  end)
  frame.clearButton = Button(bugs, "Clear issues", 120, 22, false)
  frame.clearButton:SetPoint("TOPLEFT", bugs, "TOPLEFT", 0, -108)
  frame.clearButton:SetScript("OnClick", function()
    ns.Notify("Type /duelbook bugs clear confirm to clear captured issues.", "info")
  end)

  local about = frame.panels.about
  frame.aboutText = Label(about, "DuelBook", 12)
  frame.aboutText:SetPoint("TOPLEFT", about, "TOPLEFT", 0, 0)
  if frame.aboutText.SetWidth then
    frame.aboutText:SetWidth(390)
  end
  frame.repoLabel = Label(about, "GitHub repo (copy this text):", 12)
  frame.repoLabel:SetPoint("TOPLEFT", about, "TOPLEFT", 0, -56)
  frame.repoEdit = MakeEdit(about, 390, 24)
  frame.repoEdit:SetPoint("TOPLEFT", about, "TOPLEFT", 0, -80)
  if frame.repoEdit.SetText then
    frame.repoEdit:SetText("https://github.com/McwigglesGIT/Duelbook")
  end
  frame.repoEdit:SetScript("OnEditFocusGained", function(self)
    if self.HighlightText then
      self:HighlightText()
    end
  end)

  ns.optionsFrame = frame
  ShowSection(frame, "window")
  return frame
end

local function BuildReport()
  local frame = CreateFrame("Frame", REPORT_NAME, UIParent)
  Paint(frame, 420, 260)
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:EnableMouse(true)
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  frame:Hide()
  frame:SetScript("OnShow", function() ns.SyncEscapeFrames() end)
  frame:SetScript("OnHide", function() ns.SyncEscapeFrames() end)

  frame.title = Label(frame, "Report a bug", 14)
  frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -14)
  frame.edit = MakeEdit(frame, 388, 140)
  frame.edit:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -44)
  frame.save = Button(frame, "Save report", 120, 26, true)
  frame.save:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 16)
  frame.save:SetScript("OnClick", function()
    local text = frame.edit.GetText and frame.edit:GetText() or ""
    local saved = ns.SaveBugReport and ns.SaveBugReport(text)
    if saved then
      frame:Hide()
      ns.ShowBugCopy(text)
    end
  end)
  frame.cancel = Button(frame, "Cancel", 90, 26, false)
  frame.cancel:SetPoint("LEFT", frame.save, "RIGHT", 8, 0)
  frame.cancel:SetScript("OnClick", function()
    frame:Hide()
  end)
  ns.reportFrame = frame
  return frame
end

local function BuildCopy()
  local frame = CreateFrame("Frame", COPY_NAME, UIParent)
  Paint(frame, 520, 420)
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:EnableMouse(true)
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
  frame:Hide()
  frame:SetScript("OnShow", function() ns.SyncEscapeFrames() end)
  frame:SetScript("OnHide", function() ns.SyncEscapeFrames() end)

  frame.title = Label(frame, "Copy bug report", 14)
  frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -14)
  frame.hint = Label(frame, "Paste this at github.com/McwigglesGIT/Duelbook/issues/new", 11)
  frame.hint:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -36)
  if frame.hint.SetTextColor then
    frame.hint:SetTextColor(C_MUTED[1], C_MUTED[2], C_MUTED[3])
  end
  frame.edit = MakeEdit(frame, 488, 320)
  frame.edit:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -58)
  if frame.edit.SetMultiLine then
    frame.edit:SetMultiLine(true)
  end
  frame.close = Button(frame, "Close", 80, 24, false)
  frame.close:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 12)
  frame.close:SetScript("OnClick", function()
    frame:Hide()
  end)
  ns.copyFrame = frame
  return frame
end

function ns.InitOptions()
  if optionsReady and ns.optionsFrame then
    return ns.optionsFrame
  end
  if ns.InitUI then
    ns.InitUI()
  end
  BuildOptions()
  BuildReport()
  BuildCopy()
  optionsReady = true
  ns.SyncEscapeFrames()
  return ns.optionsFrame
end

function ns.ShowOptions()
  local frame = ns.InitOptions()
  if ns.mainFrame and frame.ClearAllPoints then
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", ns.mainFrame, "TOPRIGHT", 0, 0)
  end
  ns.RefreshOptions()
  frame:Show()
  ns.SyncEscapeFrames()
end

function ns.ToggleOptions()
  local frame = ns.InitOptions()
  if frame:IsShown() then
    frame:Hide()
  else
    ns.ShowOptions()
  end
end

function ns.HideOptions()
  if ns.copyFrame then ns.copyFrame:Hide() end
  if ns.reportFrame then ns.reportFrame:Hide() end
  if ns.optionsFrame then ns.optionsFrame:Hide() end
  ns.SyncEscapeFrames()
end

function ns.OpenBugReport(text)
  ns.InitOptions()
  text = tostring(text or "")
  if text ~= "" and ns.SaveBugReport then
    local saved = ns.SaveBugReport(text)
    if saved then
      ns.ShowBugCopy(text)
    end
    return
  end
  if ns.reportFrame.edit and ns.reportFrame.edit.SetText then
    ns.reportFrame.edit:SetText("")
  end
  ns.reportFrame:Show()
  ns.SyncEscapeFrames()
end

function ns.ShowBugCopy(description)
  ns.InitOptions()
  local report = ns.FormatBugReport and ns.FormatBugReport(description) or ""
  if ns.copyFrame.edit and ns.copyFrame.edit.SetText then
    ns.copyFrame.edit:SetText(report)
  end
  if ns.copyFrame.edit and ns.copyFrame.edit.HighlightText then
    ns.copyFrame.edit:HighlightText()
  end
  if ns.copyFrame.edit and ns.copyFrame.edit.SetFocus then
    ns.copyFrame.edit:SetFocus()
  end
  ns.copyFrame:Show()
  ns.SyncEscapeFrames()
end

ns._optionsAddonName = addonName
