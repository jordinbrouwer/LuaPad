local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local F = LP.Fields
local B = LP.Builder
local App = LP.App
local R = LP.RuleState
local Parts = LP.Parts
local ui = LP.RuleState.ui

R.OPT_LABEL_W = 130
R.SUB_W = 148

local function Todo()
  if not (B.Problem and B.Problem(R.cfg)) then return nil end
  local t = B.Next and B.Next(R.cfg, R.s).todo[1]
  if not t then return { text = B.Problem(R.cfg), card = "when" } end
  if not R.STEP_NAME[t.card] then t.card = t.card == "settings" and "only" or "when" end
  return t
end

function R.Used(key)
  local cfg = R.cfg
  if key == "when" then return true end
  if key == "show" then return cfg.kind ~= "none" or R.open == "show" end
  if key == "change" then return cfg.conditions and #cfg.conditions > 0 end
  if key == "also" then
    for _, list in pairs(cfg.actions or {}) do if type(list) == "table" and #list > 0 then return true end end
    return false
  end
  if key == "only" then return (B.CardLine(cfg, R.s, "only") or "") ~= "" end
end

local function AddItems(label, key, rows)
  for n, row in ipairs(rows) do
    local open = R.open == key and R.openItem == row.i and R.openPhase == row.phase
    R.AddLine(n == 1 and label or "", row.miss and "\226\128\162 " .. row.miss or row.text, function()
      R.open, R.openPhase, R.openItem = not open and key or nil, row.phase, row.i
      W.current.Layout()
    end, { lime = open, color = row.miss and C.amber or nil, test = row.test, dots = row.dots or function(self) R.ItemMenu(self, row.list, row.i, row.test) end })
    if open then R.OpenBox(key) end
  end
end

-- "Show action 1: pick a sound." becomes "Pick a sound".
local function Missing(problem)
  if not problem then return nil end
  local text = problem:gsub("^[^:]-%d+[^:]*: ", ""):gsub("%.$", "")
  return text:sub(1, 1):upper() .. text:sub(2)
end

local function Changes()
  local rows = {}
  for i, c in ipairs(R.cfg.conditions or {}) do rows[i] = { i = i, list = R.cfg.conditions, text = Parts.ConditionLine(c), miss = Missing(B.ConditionProblem(c, i, R.cfg.triggers or {})) } end
  return rows
end

local function Actions()
  local rows = {}
  for _, row in ipairs(Parts.AlsoRows(R.cfg)) do
    if not row.head then
      row.list = R.cfg.actions[row.phase]
      row.test = Parts.CanTest(row.a) and function() R.TestAction(row.a) end or nil
      if row.phase ~= "show" then row.text = row.text .. K.Hex("dim") .. " " .. Parts.PHASE_WORD[row.phase] .. "|r" end
      row.miss = Missing(B.ActionProblem(row.a, "Action 1"))
      rows[#rows + 1] = row
    end
  end
  return rows
end

local function Texts()
  local rows = Parts.TextRows(R.cfg)
  for _, row in ipairs(rows) do
    row.dots = function(self) LP.Canvas.Menu(self, R.s, nil, row.i) end
  end
  return rows
end

-- A line with several things under it always has one of them open.
local function OpenOne()
  local list = R.open == "change" and Changes or R.open == "also" and Actions or R.open == "text" and Texts
  if not list then return end
  local rows = list()
  for _, row in ipairs(rows) do if row.i == R.openItem and row.phase == R.openPhase then return end end
  R.openItem, R.openPhase = rows[1] and rows[1].i, rows[1] and rows[1].phase
  if not rows[1] then R.open = nil end
end

-- Scrolls to the options you just opened, with the line above them.
local function ShowBox()
  local key = R.open and table.concat({ R.s.id, R.open, tostring(R.openPhase), tostring(R.openItem) }, ":") or nil
  if key == ui.boxOf then return end
  ui.boxOf = key
  if not key or not ui.box:IsShown() then return end
  local top, view, at = ui.box.top, ui.scroll:GetHeight(), ui.scroll:GetVerticalScroll() or 0
  local down = top + ui.box:GetHeight() + 6 - view
  ui.scroll:SetVerticalScroll(math.max(0, math.min(top - K.LINE_H, math.max(at, down))))
end

function R.Layout()
  if not R.cfg or not ui.root:IsShown() then return end
  W.PlaceWindow()
  ui.formsUsed = {}
  R.DropBlank()
  OpenOne()
  R.RefreshHead()
  R.UpdateNow()
  local top, todo = -(ui.head:GetHeight() + 10), Todo()
  ui.scroll:ClearAllPoints()
  ui.scroll:SetPoint("TOPLEFT", -R.PAD, top) ui.scroll:SetPoint("BOTTOMRIGHT", 0, R.Bottom())
  ui.width = ui.root:GetWidth() + R.PAD
  ui.content:SetWidth(ui.width)

  ui.nLines, ui.y, ui.wide = 0, 0, 0
  ui.box:Hide()
  if ui.foot then ui.foot:Hide() end
  for _, c in ipairs(ui.crumbs) do c:Hide() c.sep:Hide() end
  ui.optSearch:Hide() ui.optSep:Hide() ui.nav:Hide() ui.navMore:Hide()
  for _, b in ipairs(ui.subItems) do b:Hide() end
  if R.opt then
    R.LayoutOptions(top)
  else
    for _, st in ipairs(R.STEPS) do
      local key = st[1]
      local miss = todo and todo.card == key
      if key == "change" and R.Used(key) then AddItems(st[2], key, Changes())
      elseif key == "also" and R.Used(key) then AddItems(st[2], key, Actions())
      elseif R.Used(key) or miss or R.open == key then
        local open, text = R.open == key, B.CardLine(R.cfg, R.s, key) or ""
        if miss then text = "\226\128\162 " .. tostring(todo.text):gsub("%.$", "")
        elseif key == "show" and R.cfg.kind == "none" then text = "Nothing" end
        R.AddLine(st[2], text ~= "" and text or "Pick something", miss and not open and R.FillIn or function() R.Open(key) end,
          { lime = open, color = (miss or text == "") and C.amber or nil,
            menu = key == "show" and R.cfg.kind ~= "none" and function(self) LP.Canvas.Menu(self, R.s) end or nil })
        if open then R.OpenBox(key) end
      end
      if key == "show" then AddItems("", "text", Texts()) end
    end
    if not R.open and ui.lines[1] and ui.lines[1]:IsShown() then K.FirstTip(ui.lines[1], "ruleStep", "Click a line to change it.") end
  end
  R.LayoutAdd()
  for i = ui.nLines + 1, #ui.lines do ui.lines[i]:Hide() end
  for _, form in pairs(ui.forms) do if not ui.formsUsed[form] then form:Hide() end end
  ui.scroll:Fit(-ui.y + 4, nil, ui.wide)
  ShowBox()
  ui.scroll:Update()
  LuaPadDB.ruleView = { id = R.s.id, open = R.open, opt = R.opt, part = R.optPart, item = R.openItem, phase = R.openPhase }
  LP.Canvas.Refresh()
end

function R.FillIn()
  local t = Todo()
  if not t then return end
  R.opt, R.open, R.openItem, R.openPhase = nil, t.card, nil, nil
  if t.card == "change" and tonumber(t.field) and R.cfg.conditions[tonumber(t.field)] then R.openItem = tonumber(t.field) end
  W.current.Layout()
  for form in pairs(ui.formsUsed) do
    for _, row in ipairs(form.rows) do
      local e = row:IsShown() and row.control.edit
      if e and e.SetFocus and (e:GetText() or "") == "" then e:SetFocus() return end
    end
  end
end

function R.Key(key)
  local ctrl = IsControlKeyDown and IsControlKeyDown()
  if key == "ESCAPE" then
    if R.opt then R.opt = nil
    elseif R.open then R.openItem, R.open = nil, nil
    else App.Done(R.s) return true end
    W.current.Layout()
  elseif key == "ENTER" then
    if R.opt then return false end
    if not R.open or not ui.root:IsMouseOver() then return false end
    R.openItem, R.open = nil, nil
    W.current.Layout()
  elseif ctrl and key == "Z" then R.Undo()
  elseif ctrl and key == "Y" then R.Redo()
  elseif ctrl and key == "D" then R.Duplicate()
  elseif ctrl and key == "E" then R.Export()
  elseif key == "DELETE" and not R.open and not R.opt then App.Delete(R.s)
  else return false end
  return true
end

function R.Open(key)
  K.TipDone("ruleStep")
  if R.open == key then R.open = nil else R.open = key end
  R.openItem, R.openPhase, R.opt = nil, nil, nil
  W.current.Layout()
end

function R.Options(key, part)
  R.opt, R.optPart, R.optSearch = key, part, ""
  ui.scroll:SetVerticalScroll(0)
  ui.optSearch:Refresh()
  W.current.Layout()
end
-- Going to something else keeps what you changed, as Done does. What isn't finished stays unsaved.
local function Leave()
  local s = R.s
  if not s then return end
  R.DropBlank(true)
  LP.Canvas.Stop()
  if LP.Get(s.id) == s and App.IsDirty(s) and not (s.enabled and LP.Incomplete(s)) then App.Save(s) end
end

W.Register("rule", {
  mode = function() return R.opt and "wide" or "low" end,
  Build = function(frame)
    ui.root = frame
    R.BuildHead(frame)
    ui.scroll = K.Scroll(frame)
    ui.content = ui.scroll.content
    ui.box = CreateFrame("Frame", nil, ui.content)
    ui.box:SetFrameLevel(ui.content:GetFrameLevel())
    K.Plate(ui.box, K.R_PANEL, C.field, C.line)
    ui.nav = K.Scroll(frame)
    ui.nav:Hide()
    ui.nav:SetScript("OnMouseWheel", function(self, d)
      local at = self:GetVerticalScroll() or 0
      if d > 0 then R.NavTo(at - K.ROW_S) else for _, r in ipairs(self.rows) do if r[1] > at + 1 then R.NavTo(r[1]) break end end end
    end)
    ui.nav.bar:SetScript("OnValueChanged", function(_, v) R.NavTo(v) end)
    ui.navMore = CreateFrame("Button", nil, frame)
    ui.navMore:SetSize(R.SUB_W - 8, K.ROW_S)
    ui.navMore:SetPoint("BOTTOMLEFT", 0, 0)
    ui.navMore.icon = K.LineIcon(ui.navMore, "chevd", 12)
    ui.navMore.icon:SetPoint("LEFT", R.PAD, 0)
    ui.navMore.text = K.Text(ui.navMore, "", "body", C.dim)
    ui.navMore.text:SetPoint("LEFT", R.PAD + 18, 0)
    ui.navMore:SetScript("OnClick", function() R.NavTo(ui.nav.maxS) end)
    local go = {
      function() R.opt, R.open, R.openItem = nil, nil, nil W.current.Layout() end,
      function() R.opt = nil W.current.Layout() end,
      function(self) if self.down:IsShown() then R.PartMenu(self) end end,
    }
    for i = 1, 3 do
      ui.crumbs[i] = K.Button(frame, "", go[i], "quiet")
      ui.crumbs[i].sep = K.Text(frame, "\226\128\186", "body", C.dim)
    end
    ui.crumbs[3].down = K.Glyph(ui.crumbs[3], "down", C.lime)
    ui.crumbs[3].down:SetPoint("LEFT", ui.crumbs[3], "RIGHT", 4, 0)
    local keys = CreateFrame("Frame", nil, frame)
    keys:SetAllPoints()
    keys:EnableKeyboard(true)
    if keys.SetPropagateKeyboardInput then keys:SetPropagateKeyboardInput(true) end
    keys:SetScript("OnKeyDown", function(self, key)
      local mine = R.s ~= nil and R.Key(key)
      if self.SetPropagateKeyboardInput then
        pcall(self.SetPropagateKeyboardInput, self, not mine)
        if mine and C_Timer then C_Timer.After(0, function() if not InCombatLockdown() then pcall(self.SetPropagateKeyboardInput, self, true) end end) end
      end
    end)
    ui.optSearch = K.Input(frame, 150, function() return R.optSearch end, function(v) R.optSearch = v W.current.Layout() end, false, "Search")
    ui.optSearch.edit:HookScript("OnTextChanged", function(self, user)
      if user then R.optSearch = self:GetText() W.current.Layout() end
    end)
    ui.optSep = K.Hair(frame, C.line)
    ui.optSep:SetWidth(1)
  end,
  Show = function(s)
    if R.s ~= s then
      Leave()
      R.open, R.opt, R.openItem, R.openPhase = nil, nil, nil, nil
      local v = LuaPadDB.ruleView
      if type(v) == "table" and v.id == s.id then
        R.open, R.opt, R.optPart, R.openItem, R.openPhase = v.open, v.opt, v.part, v.item, v.phase
        R.optSearch = ""
      end
      ui.nav:SetVerticalScroll(0)
      ui.head.rename:Hide()
      ui.scroll:SetVerticalScroll(0)
      if ui.copyPop then ui.copyPop:Hide() end
    end
    local fresh = R.s ~= s or R.cfg ~= s.cfg
    R.s, R.cfg = s, s.cfg
    if fresh then R.ResetUndo() end
    F.changed = R.Commit
    F.baseline = function(fn)
      local real = R.cfg
      local base = B.DefaultCfg(real.kind)
      for i, t in ipairs(real.triggers or {}) do
        if type(t) == "table" and t.type then base.triggers[i] = B.NewTrigger(t.type) end
      end
      R.cfg = base
      local ok, v = pcall(fn)
      R.cfg = real
      if ok then return v end
    end
  end,
  Hide = function()
    Leave()
    F.baseline = nil
  end,
  Layout = function() R.Layout() end,
  Refresh = function() R.Layout() end,
  Rename = function() R.Rename() end,
})
