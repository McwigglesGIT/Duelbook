-- DuelBook SelfTest.lua
-- 0.7.5 in-game self test. Each check is pcall-wrapped.
-- Selftest never writes real duels or ratings. UI state is restored afterwards.
-- This file does not move gold or open a trade window.

local addonName, ns = ...

local function CopyText(value)
  return tostring(value or "")
end

local function FillGlobal(fmt, first, second)
  local text = tostring(fmt or "")
  text = string.gsub(text, "%%1%$s", first)
  text = string.gsub(text, "%%2%$s", second)
  local n = 0
  text = string.gsub(text, "%%s", function()
    n = n + 1
    if n == 1 then
      return first
    end
    return second
  end)
  return text
end

local function SnapshotRatings()
  local season = ns.TEST_SEASON and "alpha" or "release"
  local src = ns.db and ns.db.publicElo and ns.db.publicElo[season]
  local out = {}
  if type(src) ~= "table" then
    return out
  end
  for key, rows in pairs(src) do
    out[key] = {}
    if type(rows) == "table" then
      for name, row in pairs(rows) do
        if type(row) == "table" then
          out[key][name] = {
            rating = row.publicElo or row.rating,
            wins = row.wins,
            losses = row.losses,
          }
        end
      end
    end
  end
  return out
end

local function RatingsMatch(before)
  local after = SnapshotRatings()
  for key, rows in pairs(before) do
    for name, row in pairs(rows) do
      local now = after[key] and after[key][name]
      if not now or now.rating ~= row.rating or now.wins ~= row.wins or now.losses ~= row.losses then
        return false
      end
    end
  end
  return true
end

local function SaveUi()
  local state = {
    shown = ns.mainFrame and ns.mainFrame.IsShown and ns.mainFrame:IsShown() or false,
    tab = ns.GetCurrentTab and ns.GetCurrentTab() or "ladder",
    ladder = ns.db and ns.db.settings and ns.db.settings.ladderBracket,
    recent = ns.db and ns.db.settings and ns.db.settings.recentBracket,
    options = ns.optionsFrame and ns.optionsFrame.IsShown and ns.optionsFrame:IsShown() or false,
    minimapHide = ns.MinimapHidden and ns.MinimapHidden() or false,
    notes = ns.db and ns.db.notifications,
    unread = ns.db and ns.db.notificationsUnread,
  }
  return state
end

local function RestoreUi(state)
  if not state or not ns.db then
    return
  end
  if state.ladder ~= nil then
    ns.db.settings.ladderBracket = state.ladder
  end
  if state.recent ~= nil then
    ns.db.settings.recentBracket = state.recent
  end
  if state.notes then
    ns.db.notifications = state.notes
    ns.db.notificationsUnread = state.unread or 0
  end
  if ns.RefreshNotifyBadge then
    ns.RefreshNotifyBadge()
  end
  if ns.SetMinimapHidden then
    ns.SetMinimapHidden(state.minimapHide)
  end
  if state.options and ns.ShowOptions then
    ns.ShowOptions()
  elseif ns.HideOptions then
    ns.HideOptions()
  end
  if ns.mainFrame then
    if state.tab and ns.SelectMainTab then
      ns.SelectMainTab(state.tab)
    end
    if state.shown then
      ns.mainFrame:Show()
      if ns.RefreshUI then
        ns.RefreshUI()
      end
    else
      ns.mainFrame:Hide()
    end
  end
end

function ns.RunSelfTest()
  if not ns.db then
    ns.InitDB()
  end

  local duelCount = #(ns.db.duels or {})
  local ratingsBefore = SnapshotRatings()
  local ui = SaveUi()
  local passed = 0
  local failed = 0

  local function check(name, fn)
    local ok, err = pcall(fn)
    if ok and err ~= false then
      passed = passed + 1
      ns.Print("PASS  " .. name)
      ns.LogEvent("selftest", "PASS " .. name)
    else
      failed = failed + 1
      local detail = ok and "check returned false" or CopyText(err)
      ns.Print("FAIL  " .. name .. "  -- " .. detail)
      ns.LogEvent("selftest", "FAIL " .. name .. ": " .. detail)
      if ns.CaptureBug then
        ns.CaptureBug("Selftest failed: " .. name .. ": " .. detail, "selftest", "selftest")
      end
    end
  end

  check("DB loaded with current schema", function()
    if type(ns.db) ~= "table" or type(DuelBookDB) ~= "table" then
      error("saved data is missing")
    end
    if ns.db.schemaVersion ~= ns.SCHEMA_VERSION then
      error("schema " .. tostring(ns.db.schemaVersion))
    end
    return true
  end)

  check("build the main window", function()
    if not ns.InitUI then
      error("window code missing")
    end
    local frame = ns.InitUI()
    if not frame then
      error("window was not created")
    end
    frame:Show()
    if ns.RefreshUI then
      ns.RefreshUI()
    end
    return true
  end)

  check("header controls", function()
    local frame = ns.mainFrame
    if not frame or not frame.brandTitle or frame.brandTitle:GetText() ~= "DuelBook" then
      error("brand title missing")
    end
    if not frame.headerRule then
      error("header rule missing")
    end
    if frame.headerRule.GetWidth and frame.headerRule:GetWidth() and frame.headerRule:GetWidth() > 120 then
      error("header rule is too wide")
    end
    if not frame.ladderBracketButton or not frame.ladderBracketButton.plate then
      error("bracket control is missing its button plate")
    end
    if frame.settingsButton and frame.settingsButton.bg then
      error("options button still has a tile")
    end
    if frame.closeButton and frame.closeButton.bg then
      error("close button still has a tile")
    end
    return true
  end)

  check("show and hide a test toast", function()
    if not ns.ShowTestToast or not ns.HideDuelToast then
      error("toast code missing")
    end
    ns.ShowTestToast()
    if not ns.ToastIsShowing or not ns.ToastIsShowing() then
      error("toast did not show")
    end
    if ns.toastFrame and ns.toastFrame.mark and ns.toastFrame.mark.GetText then
      local mark = ns.toastFrame.mark:GetText() or ""
      if not string.find(mark, "D", 1, true) then
        error("toast wordmark missing")
      end
    end
    ns.HideDuelToast()
    if ns.ToastIsShowing() then
      error("toast did not hide")
    end
    return true
  end)

  check("toast sounds resolve", function()
    if not ns.ReportToastSounds then
      error("sound report missing")
    end
    local lines = ns.ReportToastSounds()
    for i = 1, #lines do
      ns.Print("  " .. lines[i])
    end
    return #lines > 0
  end)

  local tabs = { "ladder", "rated", "leagues", "recent", "notifications" }
  for i = 1, #tabs do
    local tab = tabs[i]
    check("open tab " .. tab, function()
      if not ns.SelectMainTab then
        error("tab switch missing")
      end
      local before = ns.GetCurrentTab and ns.GetCurrentTab()
      ns.SelectMainTab(tab)
      if ns.RefreshUI then
        ns.RefreshUI()
      end
      if (tab == "rated" and not (ns.RankedEnabled and ns.RankedEnabled()))
        or (tab == "leagues" and not (ns.LeaguesEnabled and ns.LeaguesEnabled())) then
        if ns.GetCurrentTab() ~= before then
          error("locked tab opened")
        end
      elseif ns.GetCurrentTab() ~= tab then
        error("tab did not open")
      end
      return true
    end)
  end

  local brackets = ns.BRACKET_KEYS or { 10, 20, 30, 40, 50, 60 }
  for i = 1, #brackets do
    local bracket = brackets[i]
    check("bracket dropdown " .. tostring(bracket), function()
      if not ns.SelfTestBracketMenu then
        error("bracket menu missing")
      end
      ns.SelfTestBracketMenu("ladder", bracket)
      if ns.GetLadderBracket and ns.GetLadderBracket() ~= bracket then
        error("ladder bracket did not change")
      end
      ns.SelfTestBracketMenu("ladder", nil)
      return true
    end)
  end

  check("options window open and close", function()
    if not ns.ShowOptions or not ns.HideOptions then
      error("options code missing")
    end
    ns.ShowOptions()
    if not ns.optionsFrame or not ns.optionsFrame:IsShown() then
      error("options did not open")
    end
    ns.HideOptions()
    if ns.optionsFrame:IsShown() then
      error("options did not close")
    end
    return true
  end)

  check("minimap button exists, hide, show, reset", function()
    if not ns.minimapButton and ns.InitMinimapButton then
      ns.InitMinimapButton()
    end
    if not ns.minimapButton then
      error("minimap button missing")
    end
    ns.SetMinimapHidden(true)
    if not ns.MinimapHidden() then
      error("hide failed")
    end
    ns.SetMinimapHidden(false)
    if ns.MinimapHidden() then
      error("show failed")
    end
    ns.ResetMinimapButton()
    if ns.db.settings.minimap.angle ~= 225 then
      error("reset did not restore angle 225")
    end
    return true
  end)

  check("refreshing the minimap button does not move it", function()
    local button = ns.minimapButton
    if not button or not button.GetPoint or not ns.RefreshMinimapButton then
      return true
    end
    -- Pretend something else (a button bar) placed the button somewhere.
    local parent = button.GetParent and button:GetParent()
    if not parent then
      return true
    end
    local p1, rel1, rp1, ox1, oy1 = button:GetPoint(1)
    button:ClearAllPoints()
    button:SetPoint("CENTER", parent, "CENTER", 7, 9)
    local _, _, _, x1, y1 = button:GetPoint(1)
    ns.RefreshMinimapButton()
    local _, _, _, x2, y2 = button:GetPoint(1)
    -- Put the button back where it was before this check.
    if p1 then
      button:ClearAllPoints()
      button:SetPoint(p1, rel1, rp1, ox1, oy1)
    end
    if x1 ~= x2 or y1 ~= y2 then
      error("refresh moved the minimap button")
    end
    return true
  end)

  check("no unexpected DuelBook globals", function()
    local allowed = {
      DuelBookDB = true,
      SlashCmdList = true,
      SLASH_DUELBOOK1 = true,
      SLASH_DUELBOOK2 = true,
      UISpecialFrames = true,
      BINDING_HEADER_DUELBOOK = true,
      BINDING_NAME_DUELBOOK_TOGGLE = true,
      DuelBook_Toggle = true,
      DuelBookMinimapButton = true,
      DuelBookMainFrame = true,
      DuelBookToastFrame = true,
      DuelBookBracketMenu = true,
      DuelBookOptionsFrame = true,
      DuelBookBugReportFrame = true,
      DuelBookBugCopyFrame = true,
      DuelBookLeagueExportFrame = true,
      DUELBOOK_SECRET = true, -- only exists in the offline test stub
    }
    local extra = {}
    for key, value in pairs(_G) do
      if type(key) == "string" and not allowed[key] then
        local lower = string.lower(key)
        -- A named frame or button is a global on purpose. Anything else is a leak.
        local isFrame = type(value) == "table" and (type(value.GetObjectType) == "function" or type(value.IsObjectType) == "function" or type(value.SetPoint) == "function")
        if string.find(lower, "duelbook", 1, true) and not isFrame then
          extra[#extra + 1] = key
        end
      end
    end
    if #extra > 0 then
      error("unexpected globals: " .. table.concat(extra, ", "))
    end
    return true
  end)

  check("Notify writes and unread badge updates", function()
    local before = #(ns.db.notifications or {})
    local unread = ns.UnreadNotifications and ns.UnreadNotifications() or 0
    ns.Notify("Selftest notice.", "system")
    if #(ns.db.notifications or {}) ~= before + 1 then
      error("notification was not stored")
    end
    local viewing = ns.GetCurrentTab and ns.GetCurrentTab() == "notifications" and ns.mainFrame and ns.mainFrame:IsShown()
    if not viewing and (ns.UnreadNotifications() or 0) < unread then
      error("unread count dropped")
    end
    return true
  end)

  check("Elo math and K boundaries", function()
    local win, loss = ns.CalculateElo(1500, 1500, 0, 0)
    if win ~= 1520 or loss ~= 1480 then
      error("1500 vs 1500 gave " .. tostring(win) .. "/" .. tostring(loss))
    end
    if ns.KFactor(1500, 19) ~= 40 or ns.KFactor(1500, 20) ~= 24 or ns.KFactor(2200, 20) ~= 16 then
      error("K boundary mismatch")
    end
    return true
  end)

  check("bracket classification boundaries", function()
    if ns.BracketForLevel(9) ~= nil then error("level 9") end
    if ns.BracketForLevel(10) ~= 10 or ns.BracketForLevel(19) ~= 10 then error("10-19") end
    if ns.BracketForLevel(20) ~= 20 or ns.BracketForLevel(59) ~= 50 then error("20-59") end
    if ns.BracketForLevel(60) ~= 60 then error("60") end
    return true
  end)

  check("global-string duel parse on a scratch copy", function()
    local knockout = DUEL_WINNER_KNOCKOUT or DUEL_WINNER_KNOCKED_OUT
    local retreat = DUEL_WINNER_RETREAT
    if type(knockout) ~= "string" or type(retreat) ~= "string" then
      error("duel global strings missing")
    end
    local scratch = {
      FillGlobal(knockout, "Selftest Winner", "Selftest Loser"),
      FillGlobal(retreat, "Selftest Winner", "Selftest Loser"),
    }
    local w1, l1, o1 = ns.ParseDuelMessage(scratch[1])
    local w2, l2, o2 = ns.ParseDuelMessage(scratch[2])
    if w1 ~= "Selftest Winner" or l1 ~= "Selftest Loser" or o1 ~= "knockout" then
      error("knockout parse failed: " .. tostring(scratch[1]))
    end
    if w2 ~= "Selftest Winner" or l2 ~= "Selftest Loser" or o2 ~= "fled" then
      error("retreat parse failed: " .. tostring(scratch[2]))
    end
    if #(ns.db.duels or {}) ~= duelCount then
      error("parse wrote a real duel")
    end
    return true
  end)

  check("comm payload round trip", function()
    local announce = ns.EncodeAnnounce("Asha Brightvale", 60, "MAGE")
    local decoded = ns.DecodeShareMessage(announce)
    if not decoded or decoded.name ~= "Asha Brightvale" or decoded.level ~= 60 then
      error("announce round trip failed")
    end
    local payload = ns.EncodeDuel({
      id = "selftest",
      winner = "Asha Brightvale",
      loser = "Borin Stonehelm",
      serverTime = ns.Now(),
      outcome = "knockout",
      winnerLevel = 60,
      loserLevel = 60,
      bracket = 60,
    }, "Asha Brightvale")
    local duel = ns.DecodeShareMessage(payload)
    if not duel or duel.winner ~= "Asha Brightvale" or duel.loser ~= "Borin Stonehelm" then
      error("duel round trip failed")
    end
    if #(ns.db.duels or {}) ~= duelCount then
      error("round trip wrote a real duel")
    end
    return true
  end)


  check("provisional-opponent Elo scaling and season soft reset math", function()
    if ns.OpponentScaleFactor(20, 0) ~= 0.25 then
      error("expected 0.25 scale for 20 vs 0")
    end
    if ns.OpponentScaleFactor(20, 10) ~= 0.5 then
      error("expected 0.5 scale for 20 vs 10")
    end
    if ns.OpponentScaleFactor(5, 0) ~= 1 then
      error("provisional player must not be scaled")
    end
    local w, l = ns.CalculateElo(1500, 1500, 20, 0)
    if w ~= 1503 or l ~= 1480 then
      error("20 vs 0 gave " .. tostring(w) .. "/" .. tostring(l))
    end
    if ns.SoftResetRating(1700) ~= 1600 or ns.SoftResetRating(1300) ~= 1400 then
      error("soft reset math mismatch")
    end
    return true
  end)

  check("class token validation", function()
    if ns.ValidateClassToken("WARRIOR") ~= "WARRIOR" then
      error("valid class token rejected")
    end
    if ns.ValidateClassToken("FAKECLASS") ~= nil then
      error("invalid class token accepted")
    end
    return true
  end)

  check("leagues bracket, auto-advance, and CSV export", function()
    if not ns.CreateLeague or not ns.StartLeague or not ns.OnCapturedLeagueDuel or not ns.ExportLeagueCSV then
      error("league functions missing")
    end
    local lg, err = ns.CreateLeague("Selftest Bracket", { "Alpha", "Beta", "Gamma" })
    if not lg then
      error("create failed: " .. tostring(err))
    end
    local okStart, sErr = ns.StartLeague(lg.id)
    if not okStart then
      ns.DeleteLeague(lg.id)
      error("start failed: " .. tostring(sErr))
    end
    -- Round 1 has 1 bye (Alpha) and 1 real match (Beta vs Gamma).
    local matched1 = ns.OnCapturedLeagueDuel("Beta", "Gamma", "knockout")
    local matched2 = ns.OnCapturedLeagueDuel("Alpha", "Beta", "fled")
    local csv = ns.ExportLeagueCSV(lg.id)
    local champ = lg.champion
    local status = lg.status
    ns.DeleteLeague(lg.id)
    if not matched1 or not matched2 then
      error("league duels did not advance")
    end
    if status ~= "finished" or champ ~= "Alpha" then
      error("expected finished with Alpha champion, got " .. tostring(status) .. "/" .. tostring(champ))
    end
    if not csv or not string.find(csv, "league,round,match,player1,player2,winner,result_type,decided_at_server_time", 1, true) then
      error("CSV export header missing")
    end
    if not RatingsMatch(ratingsBefore) then
      error("league duels modified ratings")
    end
    return true
  end)

  check("persistence marker", function()
    if type(ns.db.selftest) ~= "table" then
      ns.db.selftest = {}
    end
    local previous = ns.db.selftest.lastRun
    ns.db.selftest.lastRun = ns.Now()
    if previous then
      ns.Print("Previous selftest marker: " .. tostring(previous))
    else
      ns.Print("Previous selftest marker: none")
    end
    return true
  end)

  if #(ns.db.duels or {}) ~= duelCount or not RatingsMatch(ratingsBefore) then
    failed = failed + 1
    ns.Print("FAIL  selftest left duels or ratings changed")
    ns.LogEvent("selftest", "FAIL selftest changed real duels or ratings")
    if ns.CaptureBug then
      ns.CaptureBug("Selftest changed real duels or ratings", "selftest", "selftest")
    end
  end

  RestoreUi(ui)

  local summary = "Selftest: " .. tostring(passed) .. " passed, " .. tostring(failed) .. " failed"
  ns.Print(summary)
  ns.LogEvent("selftest", summary)
  return failed == 0, passed, failed
end

ns._selftestAddonName = addonName
