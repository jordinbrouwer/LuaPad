LuaPad.Extensions.Add("LuaPad_EventSpy", function()
  local LP = LuaPad

  local Spy = {}
  LP.EventSpy = Spy

  local MAX_PER_SECOND = 40

  local NOISY = {
    COMBAT_LOG_EVENT_UNFILTERED = true, COMBAT_LOG_EVENT = true, UNIT_POWER_FREQUENT = true,
    UNIT_POWER_UPDATE = true, UNIT_AURA = true, UNIT_HEALTH = true, UNIT_COMBAT = true,
    UNIT_ABSORB_AMOUNT_CHANGED = true, UNIT_HEAL_PREDICTION = true, UNIT_THREAT_LIST_UPDATE = true,
    UNIT_THREAT_SITUATION_UPDATE = true, CHAT_MSG_ADDON = true, CHAT_MSG_ADDON_LOGGED = true,
    CURSOR_CHANGED = true, UPDATE_MOUSEOVER_UNIT = true, SPELL_UPDATE_COOLDOWN = true,
    SPELL_UPDATE_USABLE = true, ACTIONBAR_UPDATE_COOLDOWN = true, ACTIONBAR_UPDATE_USABLE = true,
    ACTIONBAR_UPDATE_STATE = true, BAG_UPDATE_COOLDOWN = true, UNIT_SPELLCAST_FAILED_QUIET = true,
    NAME_PLATE_UNIT_ADDED = true, NAME_PLATE_UNIT_REMOVED = true, UNIT_FLAGS = true,
    UNIT_PORTRAIT_UPDATE = true, UNIT_MODEL_CHANGED = true, PLAYER_STARTED_MOVING = true,
    PLAYER_STOPPED_MOVING = true, WORLD_CURSOR_TOOLTIP_UPDATE = true, MODIFIER_STATE_CHANGED = true,
    GLOBAL_MOUSE_DOWN = true, GLOBAL_MOUSE_UP = true, UNIT_SPELL_HASTE = true, UNIT_STATS = true,
    UNIT_ATTACK_SPEED = true, COMPANION_UPDATE = true, QUEST_LOG_UPDATE = true, UPDATE_UI_WIDGET = true,
  }

  local MAX_LINES, SAME_WITHIN = 500, 8

  local win, log, filterEdit, pauseBtn, pausedBar
  local paused, hideNoisy = false, true
  local second, shownThisSecond, skipped = 0, 0, 0
  local missed = 0
  local entries = {}
  local dirty = false

  local function Line(e)
    if not e.event then return e.args end
    local count = e.n > 1 and ("  " .. LP.Look.Hex("dim") .. "\195\151%d|r"):format(e.n) or ""
    return (LP.Look.Hex("lime") .. "%s|r  %s%s"):format(e.event, e.args, count)
  end

  local function Redraw()
    dirty = false
    log:SetCount(#entries)
  end

  local function Add(event, args)
    for i = #entries, math.max(1, #entries - SAME_WITHIN + 1), -1 do
      local e = entries[i]
      if e.event == event and e.args == args then
        table.remove(entries, i)
        e.n = e.n + 1
        entries[#entries + 1] = e
        dirty = true
        return false
      end
    end
    entries[#entries + 1] = { event = event, args = args, n = 1 }
    if #entries > MAX_LINES then table.remove(entries, 1) end
    dirty = true
    return true
  end
  Spy.Add, Spy.Redraw = Add, Redraw

  local function ShowPaused()
    pausedBar:SetShown(paused)
    pausedBar.msg = ("Paused \194\183 %d new event%s waiting"):format(missed, missed == 1 and "" or "s")
    pausedBar.text:SetText(pausedBar.msg)
    log:SetPoint("TOPLEFT", win, "TOPLEFT", -6, paused and -96 or -62)
  end

  local function Arg(v)
    if issecretvalue and issecretvalue(v) then return LP.Look.Hex("dim") .. "(secret)|r" end
    local t = type(v)
    if t == "string" then
      v = v:gsub("|", "||")
      if #v > 24 then v = v:sub(1, 24) .. "..." end
      return '|cffb5d98a"' .. v .. '"|r'
    elseif t == "number" or t == "boolean" or t == "nil" then
      return LP.Look.Hex("dim") .. tostring(v) .. "|r"
    end
    return LP.Look.Hex("dim") .. t .. "|r"
  end

  local seen = {}
  LP.EventSpySeen = seen

  local function OnEvent(_, event, ...)
    seen[event] = true
    if hideNoisy and NOISY[event] then return end
    local filter = filterEdit:GetText():upper()
    if filter ~= "" and not event:find(filter, 1, true) then return end
    if paused then
      missed = missed + 1
      ShowPaused()
      return
    end
    local now = math.floor(GetTime())
    if now ~= second then
      if skipped > 0 then Add(nil, (LP.Look.Hex("dim") .. "... %d more events skipped|r"):format(skipped)) end
      second, shownThisSecond, skipped = now, 0, 0
    end
    if shownThisSecond >= MAX_PER_SECOND then
      skipped = skipped + 1
      return
    end
    local parts = {}
    local n = math.min(select("#", ...), 4)
    for i = 1, n do
      local ok, s = pcall(Arg, (select(i, ...)))
      parts[i] = ok and s or "?"
    end
    if select("#", ...) > 4 then parts[#parts + 1] = "..." end
    if Add(event, table.concat(parts, ", ")) then shownThisSecond = shownThisSecond + 1 end
  end

  local function Listen()
    if win:IsVisible() then
      win:RegisterAllEvents()
    else
      win:UnregisterAllEvents()
    end
  end

  function Spy.Build(parent)
    if win then return end
    win = parent
    local K = LP.Look
    local C = K.C

    local title = K.Text(win, "Events", "h")
    title:SetPoint("LEFT", win, "TOPLEFT", 0, -13)
    local clear = K.IconButton(win, "trash", "Clear", function() wipe(entries) missed = 0 Redraw() if paused then ShowPaused() end end, "Clear the list")
    if LP.Screen and LP.Screen.BackButton then LP.Screen.BackButton(win, function() LP.Screen.Show("settings") end, title) end
    clear:SetPoint("TOPRIGHT", -(K.HEAD_R or 0), -1)
    pauseBtn = K.IconButton(win, "play", "Pause", nil, function() return paused and "Resume" or "Pause" end)
    pauseBtn.bars = {}
    for i = 1, 2 do
      local bar = pauseBtn:CreateTexture(nil, "ARTWORK")
      bar:SetSize(3, 11)
      bar:SetPoint("CENTER", pauseBtn.icon, "CENTER", i == 1 and -3 or 3, 0)
      pauseBtn.bars[i] = bar
    end
    local arrange = pauseBtn.Arrange
    function pauseBtn:Arrange()
      arrange(self)
      local iconMode = K.LabelMode() ~= "words"
      self.icon:SetShown(iconMode and paused)
      for _, bar in ipairs(self.bars) do bar:SetShown(iconMode and not paused) bar:SetColorTexture(C.dim[1], C.dim[2], C.dim[3], 1) end
    end
    pauseBtn:SetScript("OnClick", function(self)
      paused = not paused
      self:SetText(paused and "Resume" or "Pause")
      self:SetStyle(paused and "lime" or nil)
      missed = 0
      ShowPaused()
    end)
    pauseBtn:Arrange()
    pauseBtn:SetPoint("RIGHT", clear, "LEFT", -4, 0)
    local noisy = K.IconButton(win, "filter", "Hide busy ones", function(self)
      hideNoisy = not hideNoisy
      self:SetActive(hideNoisy) self:SetBadge(hideNoisy and C.lime or nil)
    end, "Hides events that happen all the time")
    noisy:SetActive(hideNoisy) noisy:SetBadge(hideNoisy and C.lime or nil)
    noisy:SetPoint("RIGHT", pauseBtn, "LEFT", -4, 0)
    local filter = K.Input(win, 150, function() return "" end, function() end, false, "Filter")
    filter:SetPoint("RIGHT", noisy, "LEFT", -10, 0)
    filterEdit = filter.edit

    local note = K.Text(win, "Do something in the game and see it here. Click one to use it.", "body", C.dim)
    note:SetPoint("TOPLEFT", 0, -38)

    pausedBar = CreateFrame("Frame", nil, win)
    pausedBar:SetPoint("TOPLEFT", 0, -62)
    pausedBar:SetPoint("TOPRIGHT", 0, -62)
    pausedBar:SetHeight(26)
    K.Plate(pausedBar, K.R_PANEL, C.panel, K.WarnEdge())
    pausedBar.text = K.Text(pausedBar, "", "body", C.amber)
    pausedBar.text:SetPoint("LEFT", 10, 0)
    pausedBar:Hide()

    log = K.Rows(win, K.ROW_S, function(list)
      local r = CreateFrame("Button", nil, list)
      r.text = K.Text(r, "")
      r.text:SetPoint("LEFT", 6, 0)
      function r:Tip()
        if not self.event then return LP.Tooltip.Hide(self) end
        local s = LP.Current and LP.Current()
        local where = (s and s.mode ~= "simple") and ("Click to add to " .. ((s.name and s.name ~= "") and s.name or "Untitled"))
          or "Open a snippet with your own code first"
        LP.Tooltip.Show(self, "CURSOR", ('On("%s", function(event, ...) end)'):format(self.event), LP.Look.Hex("dim") .. where .. "|r")
      end
      K.Hover(r, function(self) self.over = true self:Tip() end, function(self) self.over = false LP.Tooltip.Hide(self) end)
      K.RowFill(r)
      r:SetScript("OnClick", function(self)
        if not self.event then return end
        local code = ('On("%s", function(event, ...)\n  \nend)\n'):format(self.event)
        if not LP.CodeEditor.InsertAtCursor(code) then
          if LP.Notice then LP.Notice("Open a snippet with your own code first", "Then click the event again.", "warn", 5) end
        end
      end)
      return r
    end, function(r, i)
      local e = entries[#entries + 1 - i]
      local other = r.event ~= e.event
      r.event = e.event
      if other and r.over then r:Tip() end
      r.text:SetText(Line(e))
      return r.text:GetStringWidth() + 12
    end)
    log:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, 0)
    ShowPaused()
    local ticker, since = CreateFrame("Frame", nil, win), 0
    ticker:SetScript("OnUpdate", function(_, elapsed)
      since = since + elapsed
      if dirty and since >= 0.2 then since = 0 Redraw() end
    end)
    Spy.log, Spy.pauseBtn, Spy.pausedBar, Spy.OnEvent = log, pauseBtn, pausedBar, OnEvent
    win:SetScript("OnEvent", OnEvent)
    win:SetScript("OnShow", Listen)
    win:SetScript("OnHide", Listen)
    Listen()
  end
end)
