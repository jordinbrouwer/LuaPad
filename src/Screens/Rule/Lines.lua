local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local F = LP.Fields
local B = LP.Builder
local R = LP.RuleState
local Parts = LP.Parts
local ui = LP.RuleState.ui

R.PAD = 8
R.LABEL_W = 78
local FOOT_H = 40

local function Line(i)
  local l = ui.lines[i]
  if l then return l end
  l = CreateFrame("Button", nil, ui.content)
  l:SetHeight(K.LINE_H)
  l.key = K.Text(l, "", "body", C.dim)
  l.key:SetPoint("LEFT", R.PAD, 0)
  l.key:SetWidth(R.LABEL_W - 6)
  l.text = K.Text(l, "")
  l.dots = K.Dots(l)
  l.dots:SetPoint("RIGHT", -2, 0)
  l.test = K.TestButton(l, function() if l.testFn then l.testFn() end end)
  l.test:SetPoint("RIGHT", l.dots, "LEFT", -8, 0)
  l.swap = K.Button(l, "", function() l.swapFn() end, "lime")
  l.swap:SetPoint("LEFT", R.PAD - 2, 0)
  K.Tip(l.swap, function() return l.swapTip end)
  local function Extras(on)
    l.dots:SetShown(on and l.hasDots) l.test:SetShown(on and l.testFn ~= nil)
  end
  K.RowFill(l, true)
  local function Left() if not l:IsMouseOver() then Extras(false) l:Hot(false) end end
  l.dots:HookScript("OnLeave", Left) l.test:HookScript("OnLeave", Left) l.swap:HookScript("OnLeave", Left)
  l:SetScript("OnEnter", function(self)
    Extras(true)
    if self.text.IsTruncated and self.text:IsTruncated() then LP.Tooltip.Show(self.text, "TOP", nil, self.text:GetText()) end
    self:Hot(self.onClick)
  end)
  l:SetScript("OnLeave", function() Left() LP.Tooltip.Hide(l.text) end)
  l:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  l:SetScript("OnClick", function(self, button)
    if button == "RightButton" then if self.menu then self.menu(self) end
    elseif self.onClick then self.onClick(self) end
  end)
  ui.lines[i] = l
  return l
end

function R.AddLine(key, text, onClick, opts)
  opts = opts or {}
  ui.nLines = ui.nLines + 1
  local l = Line(ui.nLines)
  l:ClearAllPoints()
  local x = opts.inside and R.PAD + 4 or 0
  l:SetPoint("TOPLEFT", ui.content, "TOPLEFT", x, ui.y)
  local h = opts.tight and K.LINE_H - 4 or K.LINE_H + 1
  l:SetSize(ui.width - 2 * x, h)
  l.key:SetText(not opts.swap and key or "")
  l.swapFn, l.swapTip = opts.swap, opts.swapTip
  l.swap:SetText(opts.swap and key or "")
  l.swap:SetHeight(h)
  l.swap:SetShown(opts.swap ~= nil)
  local kc = opts.lime and C.lime or C.dim
  l.key:SetTextColor(kc[1], kc[2], kc[3])
  l.text:ClearAllPoints()
  l.text:SetPoint("LEFT", R.PAD + R.LABEL_W - (opts.inside and 12 or 0), 0)
  l.text:SetPoint("RIGHT", (opts.test or opts.dots) and -(l.test:GetWidth() + 34) or -24, 0)
  l.text:SetText((tostring(text or "")):gsub(LP.Look.Hex("lime") .. "(.-)|r", "%1"))
  l.color = opts.color or C.ink
  l.text:SetTextColor(l.color[1], l.color[2], l.color[3])
  l.onClick, l.menu = onClick, opts.menu or opts.dots
  l.hasDots = opts.dots ~= nil
  l.testFn = opts.test
  local over = l:IsMouseOver()
  l:Hot(over and onClick)
  l.dots:SetShown(over and l.hasDots) l.test:SetShown(over and opts.test ~= nil)
  if opts.dots then l.dots:SetScript("OnClick", function(self) opts.dots(self) end) end
  l:Show()
  ui.y = ui.y - h
  return l
end

function R.ItemMenu(anchor, list, i, test)
  local items = {}
  if test then items[#items + 1] = { text = "Test", onClick = test } end
  items[#items + 1] = { text = "Duplicate", onClick = function() table.insert(list, i + 1, LP.DeepCopy(list[i])) F.changed() end }
  if i > 1 then items[#items + 1] = { text = "Move up", onClick = function() list[i - 1], list[i] = list[i], list[i - 1] F.changed() end } end
  if i < #list then items[#items + 1] = { text = "Move down", onClick = function() list[i + 1], list[i] = list[i], list[i + 1] F.changed() end } end
  items[#items + 1] = { separator = true }
  items[#items + 1] = { text = "Delete", red = true, onClick = function() table.remove(list, i) F.changed() end }
  K.Menu(anchor, items, 130)
end

function R.PlaceForm(key, specs, x, w, labelW, max)
  local form = ui.forms[key]
  if not form then
    form = F.Form(ui.content, specs, labelW)
    ui.forms[key] = form
  end
  ui.formsUsed[form] = true
  form:ClearAllPoints()
  form:SetPoint("TOPLEFT", ui.content, "TOPLEFT", x, ui.y)
  local h = form:Layout(w, max)
  form:Show()
  ui.wide = math.max(ui.wide or 0, x + form.wide)
  return h, form
end

function R.Foot(x, w, more, test, gone)
  local f = ui.foot
  if not f then
    f = CreateFrame("Frame", nil, ui.box)
    f:SetHeight(FOOT_H)
    K.TopLine(f, C.line)
    f.test = K.PlayButton(f, function() f.onTest() end, "Test")
    f.test:SetPoint("LEFT", f, "TOPLEFT", x - R.PAD - 1, -FOOT_H / 2)
    K.Tip(f.test, "Try it now")
    f.more = K.Button(f, "More options \226\128\186", function() f.onMore() end, "lime")
    f.gone = K.IconButton(f, "trash", "", function() f.onGone() end, "Delete")
    f.gone.forceIcon = true f.gone:Arrange()
    f.gone:SetPoint("RIGHT", f, "TOPRIGHT", -7, -FOOT_H / 2)
    ui.foot = f
  end
  f.onMore, f.onTest, f.onGone = more, test, gone
  f.test:SetShown(test ~= nil) f.gone:SetShown(gone ~= nil)
  f.more:ClearAllPoints()
  f.more:SetPoint("LEFT", f, "TOPLEFT", x - R.PAD - 3 + (test and f.test:GetWidth() + 14 or 0), -FOOT_H / 2)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", ui.content, "TOPLEFT", R.PAD + 1, ui.y - 4)
  f:SetWidth(w)
  f:Show()
  ui.y = ui.y - FOOT_H - 4
end

function R.ChangeItems()
  local items = {}
  local function add(text, make)
    items[#items + 1] = { text = text, onClick = function()
      R.cfg.conditions = R.cfg.conditions or {}
      table.insert(R.cfg.conditions, make())
      R.opt, R.open, R.openItem = nil, "change", #R.cfg.conditions
      F.changed()
    end }
  end
  for _, st in ipairs(B.COND_STARTS or {}) do
    if st.fits(R.cfg) then add(st.label:gsub("%.%.%.$", ""), function() return st.make(R.cfg) end) end
  end
  add("Something else", function() return B.NewCondition(R.cfg.triggers) end)
  return items
end

local KINDS = {
  { text = "Sound", icon = "bell", "sound", "speak" },
  { text = "On screen", icon = "box", "text", "timer", "flash", "anim" },
  { text = "Glow", icon = "sun", "glow", "glowext", "unglow" },
  { text = "Chat", icon = "chat", "chat", "say", "emote" },
}
local SHORT = { text = "Show text", chat = "Write in my own chat", say = "Say it in chat" }

function R.ActionItems()
  local items, left = {}, {}
  for _, it in ipairs(B.ACTIONS) do
    if it.value ~= "text" or R.cfg.kind == "none" then left[it.value] = { text = SHORT[it.value] or it.label, onClick = function()
      R.opt, R.open, R.openPhase, R.openItem = nil, "also", "show", Parts.AddAction("show", it.value)
      F.changed()
    end } end
  end
  for _, kind in ipairs(KINDS) do
    local sub = {}
    for _, value in ipairs(kind) do sub[#sub + 1], left[value] = left[value], nil end
    if #sub > 0 then items[#items + 1] = { text = kind.text, icon = kind.icon, sub = sub } end
  end
  for _, it in ipairs(B.ACTIONS) do
    local item = left[it.value]
    if item then item.icon = "code" items[#items + 1] = item end
  end
  return items
end

function R.LayoutAdd()
  if not ui.addBtn then
    ui.addBtn = K.Button(ui.content, "+ Add", function(self)
      local items = R.ActionItems()
      if R.cfg.kind ~= "none" then
        table.insert(items, 1, { text = "Change how it looks", icon = "wand", sub = R.ChangeItems() })
        table.insert(items, 2, { text = "Text", icon = "text", onClick = Parts.AddText })
        table.insert(items, 3, { separator = true })
      end
      if not R.Used("only") then
        items[#items + 1] = { separator = true }
        items[#items + 1] = { text = "Only when\226\128\166", icon = "filter", onClick = function() R.Open("only") end }
      end
      K.Menu(self, items, 180)
    end, "lime")
    K.Tip(ui.addBtn, "Change its look, play a sound, only in raids and more")
    ui.addIcon = K.Button(ui.content, "+ Add icon", function() R.open = "show" Parts.SetKind("icon") end, "lime")
    ui.addText = K.Button(ui.content, "+ Add text", function()
      R.open, R.openPhase, R.openItem = "also", "show", Parts.AddAction("show", "text")
      F.changed()
    end, "lime")
  end
  local plain = not LP.Canvas.Sees(R.s)
  local x = R.PAD - 2
  for _, b in ipairs({ ui.addIcon, ui.addText, ui.addBtn }) do
    b:SetShown(not R.opt and (plain or b == ui.addBtn or b == ui.addIcon and R.cfg.kind == "none"))
    if b:IsShown() then
      b:ClearAllPoints() b:SetPoint("TOPLEFT", ui.content, "TOPLEFT", x, ui.y - 6)
      x = x + b:GetWidth() + 16
    end
  end
  if not R.opt then ui.y = ui.y - K.CTRL_H - 10 end
end
