local LP = LuaPad
local CE = LP.CodeEditor

local BIG_TEXT = 6000

local lazyAt

function CE.Tick()
  local assist = LP.CodeAssist
  if assist and CE.area and CE.area:IsVisible() then assist.Tick() end
  if not lazyAt or GetTime() < lazyAt then return end
  lazyAt = nil
  local raw = CE.edit:GetText()
  local _, pos = LP.Strip(raw, CE.edit:GetCursorPosition())
  local colored = LP.Colorize(CE.lastPlain)
  if colored ~= raw then
    CE.applying = true
    CE.edit:SetText(colored)
    CE.edit:SetCursorPosition(LP.MapToColored(colored, pos))
    CE.applying = false
  end
  CE.Relayout()
end

local follow

function CE.ScrollToCursor()
  if not follow then return end
  follow = false
  local vs, vh = CE.scroll:GetVerticalScroll(), CE.scroll:GetHeight()
  if CE.curY < vs then
    CE.scroll:SetVerticalScroll(math.max(0, CE.curY - 4))
  elseif CE.curY + CE.curH > vs + vh then
    CE.scroll:SetVerticalScroll(CE.curY + CE.curH - vh + 4)
  end
  local hs, vw = CE.scroll:GetHorizontalScroll(), CE.scroll:GetWidth()
  if CE.curX < hs then
    CE.scroll:SetHorizontalScroll(math.max(0, CE.curX - 24))
  elseif CE.curX + 24 > hs + vw then
    CE.scroll:SetHorizontalScroll(CE.curX + 24 - vw)
  end
end

local function OnTextChanged(self)
  if CE.applying then return end
  if CE.readOnly and not CE.loading then
    local pos = self:GetCursorPosition()
    CE.loading = true
    self:SetText(LP.Colorize(CE.lastPlain))
    pcall(self.SetCursorPosition, self, math.min(pos, #self:GetText()))
    CE.loading = false
    return
  end
  local raw = self:GetText()
  local plain, pos = LP.Strip(raw, self:GetCursorPosition())
  local typed = plain
  if plain:find("[\t\r]") then
    local spaces = (" "):rep(LP.Setting("tabWidth"))
    plain = plain:gsub("\r", ""):gsub("\t", spaces)
    pos = #(typed:sub(1, pos):gsub("\r", ""):gsub("\t", spaces))
  elseif not CE.loading then
    plain, pos = LP.AutoFormat(CE.lastPlain, plain, pos)
    if plain == typed and LP.EditorExtras then plain, pos = LP.EditorExtras.AutoClose(CE.lastPlain, plain, pos) end
  end
  if not CE.loading and plain ~= CE.lastPlain then
    local snippet = LP.Current()
    if snippet then CE.Record(snippet.id, CE.lastPlain, plain) end
  end
  local prevPlain = CE.lastPlain
  CE.lastPlain = plain
  if plain ~= prevPlain then CE.ForgetMatch() end
  local lazy = not CE.loading and #plain > BIG_TEXT and plain == typed
  if lazy then
    lazyAt = GetTime() + 0.4
  else
    lazyAt = nil
    local colored = LP.Colorize(plain)
    if colored ~= raw then
      CE.applying = true
      self:SetText(colored)
      self:SetCursorPosition(LP.MapToColored(colored, pos))
      CE.applying = false
    end
  end
  CE.Relayout(lazy)
  if CE.loading then return end
  if LP.CodeAssist then LP.CodeAssist.OnTyped(plain, pos, prevPlain) end
  if CE.OnEdited then CE.OnEdited(CE.Full(plain), 0.35) end
end

local function FindAll() if CE.OnFindAll then CE.OnFindAll(CE.findEdit and CE.findEdit:GetText() or "") end end
local function TidyUp() if CE.Tidy() and CE.OnTidied then CE.OnTidied() end end

function CE.KeyAction(key)
  if key == "F1" then return CE.OnHelpKey end
  if not IsControlKeyDown() then return nil end
  local shift = IsShiftKeyDown()
  if key == "S" then return CE.OnSave end
  if key == "Z" then return shift and CE.Redo or CE.Undo end
  if key == "Y" then return CE.Redo end
  if key == "F" and shift then return FindAll end
  if key == "I" and shift then return TidyUp end
  if key == "F" or key == "H" then return CE.OpenFind end
end

function CE.BuildEditBox()
  CE.scroll = CreateFrame("ScrollFrame", nil, CE.area)
  CE.scroll:SetPoint("TOPLEFT", CE.area, "TOPLEFT", CE.GUTTER_W, -CE.TOP)
  CE.scroll:SetPoint("BOTTOMRIGHT", CE.inner, "BOTTOMRIGHT", -(LP.Look.BAR + 1), LP.Look.BAR + 1)
  CE.content = CreateFrame("Frame", nil, CE.scroll)
  CE.content:SetSize(10, 10)
  CE.scroll:SetScrollChild(CE.content)

  CE.BuildMarks()

  CE.overlay = CE.content:CreateFontString(nil, "ARTWORK")
  CE.overlay:SetFontObject(CE.Font)
  CE.overlay:SetPoint("TOPLEFT", CE.content, "TOPLEFT", 8, -6)
  CE.overlay:SetJustifyH("LEFT")
  CE.overlay:SetJustifyV("TOP")
  CE.overlay:SetSpacing(0)
  CE.overlay:SetWordWrap(false)
  CE.overlay:SetAlpha(0)

  CE.edit = CreateFrame("EditBox", nil, CE.content)
  CE.edit:SetAllPoints(CE.content)
  CE.edit:SetMultiLine(true)
  CE.edit:SetAutoFocus(false)
  CE.edit:SetFontObject(CE.Font)
  CE.edit:SetTextInsets(8, 8, 6, 6)
  CE.edit:SetSpacing(0)
  CE.edit:SetMaxLetters(0)

  CE.edit:SetScript("OnTextChanged", OnTextChanged)
  CE.edit:SetScript("OnCursorChanged", function(_, x, y, _, h)
    CE.curX, CE.curY, CE.curH, follow = x, -y, h, true
    CE.curLine = nil
    CE.PlaceCurLine()
    CE.UpdateBrackets()
  end)
  CE.edit:SetScript("OnTabPressed", function(self)
    if CE.OnTabHook and CE.OnTabHook() then return end
    if IsControlKeyDown() then return end
    if LP.CodeAssist and LP.CodeAssist.OnTab() then return end
    if IsShiftKeyDown() then CE.Dedent() else self:Insert((" "):rep(LP.Setting("tabWidth"))) end
  end)
  CE.edit:SetScript("OnEscapePressed", function(self)
    if CE.OnEscHook and CE.OnEscHook() then return end
    if LP.CodeAssist and LP.CodeAssist.OnEscape() then return end
    if CE.findBar and CE.findBar:IsShown() then CE.CloseFind() return end
    self:ClearFocus()
  end)
  local function HideAssist() if LP.CodeAssist then LP.CodeAssist.Hide() end end
  CE.edit:SetScript("OnArrowPressed", function(self, key)
    local back = (key == "UP" or key == "DOWN") and CE.OnArrowHook and CE.OnArrowHook(key)
    if back then
      C_Timer.After(0, function() pcall(self.SetCursorPosition, self, back) if CE.OnArrowDone then CE.OnArrowDone() end end)
      return
    end
    HideAssist()
  end)
  CE.edit:HookScript("OnMouseDown", HideAssist)
  CE.edit:SetScript("OnKeyDown", function(_, key)
    local act = CE.KeyAction(key)
    if act then act()
    elseif LP.Screen and LP.Screen.CtrlKey then -- the edit box keeps the keys: Ctrl K, L, / and Tab are the window's
      LP.Screen.CtrlKey(key)
    end
  end)
  CE.edit:SetScript("OnEditFocusLost", function()
    CE.HideMarks()
    -- Clicking a suggestion briefly takes focus; let that click through before hiding.
    C_Timer.After(0.2, function()
      if not CE.edit:HasFocus() and LP.CodeAssist then LP.CodeAssist.Hide() end
    end)
  end)
end
