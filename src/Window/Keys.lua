local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen

function W.Remember(s)
  local list = LuaPadDB.recent2 or {}
  LuaPadDB.recent2 = list
  for i = #list, 1, -1 do if list[i] == s.id or not LP.Get(list[i]) then table.remove(list, i) end end
  table.insert(list, 1, s.id)
  for i = #list, 21, -1 do list[i] = nil end
end

function W.Back()
  local list = LuaPadDB.recent2 or {}
  for i = 1, #list do
    if list[i] ~= LuaPadDB.selected and LP.Get(list[i]) then LP.SelectSnippet(list[i]) return true end
  end
end

local RULE_KEYS = { D = true, E = true, Z = true, Y = true }
local function InRule(box)
  while box and box ~= LP.RuleState.ui.root do box = box:GetParent() end
  return box ~= nil
end

function W.KeyAction(key)
  local typing = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  if IsControlKeyDown and IsControlKeyDown() then
    if key == "K" then return function() if W.Palette then W.Palette() end end end
    if key == "TAB" then return W.Back end
    if key == "=" or key == "+" or key == "NUMPADPLUS" then return function() W.StepScale(1) end end
    if key == "-" or key == "NUMPADMINUS" then return function() W.StepScale(-1) end end
    if key == "/" then return W.ShowKeys end
    if key == "S" and W.currentName == "rule" then return function() LP.App.Save(LP.RuleState.s) end end
    if RULE_KEYS[key] and typing and W.currentName == "rule" and InRule(typing) then
      -- Leaving the box first keeps what was typed.
      return function() typing:ClearFocus() LP.RuleState.Key(key) end
    end
    if key == "S" and W.currentName == "lua" and LP.LuaScreen.snippet and not LP.LuaScreen.IsRule() then return LP.CodeEditor.OnSave end
  end
  if typing then return nil end
  if W.currentName == "lua" and LP.LuaScreen.snippet and LP.CodeEditor.edit:IsVisible() and W.frame:IsMouseOver() then
    local act = LP.CodeEditor.KeyAction(key)
    if act then return act end
  end
  if IsControlKeyDown and IsControlKeyDown() then return nil end
  if key == "TAB" and W.frame and W.frame:IsMouseOver() then return function() return K.Focus.Step(IsShiftKeyDown() and -1 or 1) end end
  if key == "ESCAPE" and next(LP.List.picked) then return function() wipe(LP.List.picked) W.RefreshList() end end
  if key == "/" and IsShiftKeyDown and IsShiftKeyDown() and W.frame and W.frame:IsMouseOver() then return W.ShowKeys end
  -- Enter opens the chat and Space jumps, until the arrow keys chose a snippet.
  if W.ListKey and (key == "UP" or key == "DOWN" or LP.List.kb and (key == "ENTER" or key == "SPACE")) and W.list and W.list:IsVisible() and W.list:IsMouseOver() then
    return function() W.ListKey(key) end
  end
  return nil
end

function W.CtrlKey(key)
  if not (IsControlKeyDown and IsControlKeyDown()) then return false end
  return W.Key(key)
end

function W.Key(key)
  local act = W.KeyAction(key)
  if not act then return false end
  local r = act()
  if r == false then return false end
  return true
end

function W.BuildKeys(f)
  local keys = CreateFrame("Frame", nil, f)
  keys:SetAllPoints()
  keys:EnableKeyboard(true)
  if keys.SetPropagateKeyboardInput then keys:SetPropagateKeyboardInput(true) end
  keys:SetScript("OnKeyDown", function(self, key)
    local mine = W.Key(key)
    if mine and self.SetPropagateKeyboardInput then
      pcall(self.SetPropagateKeyboardInput, self, false)
      C_Timer.After(0, function() if not InCombatLockdown() then pcall(self.SetPropagateKeyboardInput, self, true) end end)
    end
  end)
end

local LEFT, UP, RIGHT, DOWN = "\226\134\144", "\226\134\145", "\226\134\146", "\226\134\147"
local UP_DOWN, SIDES, ARROWS = UP .. " " .. DOWN, LEFT .. " " .. RIGHT, table.concat({ LEFT, UP, DOWN, RIGHT }, " ")

-- Two columns.
W.KEYS = {
  {
    { head = "Window" },
    { "Search everything", "Ctrl K" }, { "Previous snippet", "Ctrl Tab" }, { "Bigger or smaller", "Ctrl + or Ctrl -" },
    { "Show these keys", "Ctrl / or ?" }, { "Close or go back a step", "Esc" }, { "Next or previous button", "Tab or Shift Tab" },
    { "Click it, or the green button", "Enter" }, { "Move a slider", SIDES }, { "Choose in a menu", UP_DOWN .. " Enter" },
    { head = "List", note = "mouse on it" },
    { "Choose", UP_DOWN }, { "Open", "Enter" }, { "On or off", "Space" }, { "Open or close every group", "Alt click" },
    { "Select more", "Ctrl Alt or Shift click" }, { "Move what you selected", "drag" }, { "Put a link in chat", "Shift click while typing" },
  },
  {
    { head = "Snippet" },
    { "Save", "Ctrl S" }, { "Make a copy", "Ctrl D" }, { "Export", "Ctrl E" }, { "Delete", "Del" },
    { "Close the options (mouse on them)", "Enter" }, { "Rename", "double click the name" }, { "Move it on your screen", ARROWS },
    { "Move it faster", "Shift " .. ARROWS }, { "Move more together", "Ctrl Alt or Shift click" }, { "Copy or delete something", "right click" },
    { head = "Own code" },
    { "Find", "Ctrl F" }, { "Find in all snippets", "Ctrl Shift F" }, { "Tidy up the code", "Ctrl Shift I" }, { "Undo or redo", "Ctrl Z or Ctrl Y" },
  },
}

local COL, BETWEEN, ROW, HEAD = 274, 33, 20, 22

local function KeyRow(parent, k)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(COL, ROW)
  row.label = K.Text(row, k[1])
  row.label:SetPoint("LEFT")
  row.keys = K.KeyCaps(row, k[2])
  row.keys:SetPoint("RIGHT")
  return row
end

local function KeyColumn(parent, list, x)
  local y = 0
  for i, k in ipairs(list) do
    if k.head then
      if i > 1 then y = y + 6 end
      local head = K.Text(parent, k.head, "head", C.lime)
      head:SetPoint("TOPLEFT", x, -y - 4)
      if k.note then K.Text(parent, k.note, "body", C.dim):SetPoint("LEFT", head, "RIGHT", 5, 0) end
      y = y + HEAD
    else
      local row = KeyRow(parent, k)
      row:SetPoint("TOPLEFT", x, -y)
      parent.rows[#parent.rows + 1] = row
      y = y + ROW
    end
  end
  return y
end

function W.ShowKeys()
  if W.Fighting(W.ShowKeys) then return end
  W.Build()
  local f = W.frame
  local p = W.keysPanel
  if not p then
    p = CreateFrame("Button", nil, f)
    p:SetAllPoints(f)
    p:SetFrameLevel(f:GetFrameLevel() + 60)
    K.Focus.Modal(p)
    K.Shade(p)
    p:SetScript("OnClick", function(self) self:Hide() end)
    K.OnEscape(p, p.Hide)
    local box = CreateFrame("Frame", nil, p)
    box:SetSize(2 * COL + BETWEEN + 33, 20)
    box:SetPoint("BOTTOMRIGHT")
    box:SetClampedToScreen(true)
    box:EnableMouse(true)
    K.Plate(box, K.R_PANEL, C.field, C.line)
    local title = K.Text(box, "Keys", "h")
    title:SetPoint("TOPLEFT", 16, -12)
    local x = K.IconButton(box, "close", "", function() p:Hide() end, "Close", "Esc")
    x.forceIcon = true x:Arrange()
    x:SetPoint("TOPRIGHT", -6, -6)
    local list = K.Scroll(box)
    list:SetPoint("TOPLEFT", 16, -40)
    list:SetPoint("BOTTOMRIGHT", -16, 9)
    local page = list.content
    page.rows = {}
    local high = math.max(KeyColumn(page, W.KEYS[1], 0), KeyColumn(page, W.KEYS[2], COL + BETWEEN))
    local line = K.Hair(page, C.line)
    line:SetPoint("TOPLEFT", COL + math.floor(BETWEEN / 2), -4)
    line:SetSize(1, high - 6)
    p.box, p.list, p.high = box, list, high
    W.keysPanel = p
    p:Hide()
  end
  p.box:SetHeight(math.min(p.high + 49, UIParent:GetHeight() / f:GetScale() - 16))
  p.list:Fit(p.high)
  p:SetShown(not p:IsVisible())
  if not f:IsShown() then f:Show() end
end
