local LP = LuaPad
local K = LP.Look
local C = K.C
local F = {}
LP.Fields = F

F.changed = function() end

local function Keys(path)
  local keys = {}
  for k in path:gmatch("[^%.]+") do keys[#keys + 1] = tonumber(k) or k end
  return keys
end

local function Lookup(t, keys)
  for i = 1, #keys do t = type(t) == "table" and t[keys[i]] or nil end
  return t
end

function F.Bind(root, path, default, after)
  local keys = Keys(path)
  local function get()
    local v = Lookup(root(), keys)
    if v == nil then return default end
    return v
  end
  local function set(v)
    local t = root()
    if type(t) ~= "table" then return end
    for i = 1, #keys - 1 do
      if type(t[keys[i]]) ~= "table" then t[keys[i]] = {} end
      t = t[keys[i]]
    end
    t[keys[#keys]] = v
    if after then after(v) end
    F.changed()
  end
  return get, set
end

function F.P(root, label, path, kind, extra)
  local s = extra or {}
  s.label, s.kind = label, kind
  s.get, s.set = F.Bind(root, path, s.default, s.after)
  s.root, s.keys = root, Keys(path)
  return s
end

F.baseline = nil

local NONE = {}
local function Base(s)
  if not (s.keys and F.baseline) then return nil end
  local ok, v = pcall(F.baseline, function()
    local t = s.root()
    for i = 1, #s.keys - 1 do t = type(t) == "table" and t[s.keys[i]] or nil end
    if type(t) ~= "table" then return nil end
    local x = t[s.keys[#s.keys]]
    if x == nil then return NONE end
    return x
  end)
  if not ok or v == nil then return nil end
  if v == NONE then
    if s.default ~= nil then return s.default end
    return NONE
  end
  return v
end

local function Same(a, b)
  if type(a) == "table" and type(b) == "table" then
    for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
  end
  if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 1e-6 end
  return a == b
end
F.Same = Same

function F.IsChanged(s)
  if s.also and F.IsChanged(s.also) then return true end
  local base = Base(s)
  if base == nil then return false end
  local ok, parent = pcall(Lookup, s.root(), { unpack(s.keys, 1, #s.keys - 1) })
  if not ok or type(parent) ~= "table" then return false end
  local cur = parent[s.keys[#s.keys]]
  if cur == nil then cur = s.default end
  if base == NONE then base = nil end
  local function Empty(v) return v == nil or v == false or v == "" or (type(v) == "table" and next(v) == nil) end
  if Empty(cur) and Empty(base) then return false end
  return not Same(cur, base)
end

function F.Reset(s)
  if s.also then F.Reset(s.also) end
  local base = Base(s)
  if base == NONE then base = nil end
  s.set(type(base) == "table" and LP.DeepCopy(base) or base)
end

F.HELP = {
  ["Bright line at the end"] = "A bright line where the bar ends, so you see it move.",
  ["Bright line"] = "A bright line on the part that moves.",
  ["Cooldown shadow"] = "The dark shadow that turns over the icon while the time runs out.",
  ["Show the game's numbers"] = "The numbers that the game puts on the icon.",
  ["Don't stretch it"] = "Keeps the picture from looking stretched.",
  ["Grey when off"] = "Grey when it is off, in colour when it is on.",
  ["Zoom"] = "Makes the picture in the icon bigger, so you see less of its edge.",
  ["Take name and time from"] = "It watches more than one thing. Pick the one that gives the name, icon and time.",
  ["Which icon"] = "Use the icon of the buff or spell it watches, or pick your own.",
  ["Put it on"] = "Put it on something else, like your health bar. It moves along with it.",
  ["Which side goes there"] = "Which side or corner of it goes on the position you picked.",
  ["In front or behind"] = "Things in front cover the things behind them.",
  ["Colour effect"] = "Normal, or bright as if it gives light.",
  ["Flip it"] = "Swaps left and right.",
  ["Slide to a new place"] = "When one goes away, the others slide over to fill the gap.",
  ["Line up with others"] = "Sits in one row with the other snippets in its group.",
  ["Use two colours"] = "The bar goes from one colour to another.",
  ["Fill from the other side"] = "It fills up from the other side.",
  ["Or the name has this in it"] = "Type a part of the name. Handy when there are more versions of it. Lua patterns work too.",
  ["Repeat after (sec)"] = "Plays it again after this many seconds, as long as it shows.",
  ["Stop when it ends"] = "Stops the sound when it goes away.",
  ["Zoom in on the face"] = "How close you look at it.",
  ["Length (0 = whole bar)"] = "How long the line is. 0 makes it as long as the bar is high.",
  ["Position"] = "Where it sits on the icon or bar.",
  ["Position on screen"] = "The part of the screen where it starts. The offsets move it from there.",
  ["Offset X"] = "Moves it to the right. Use a minus number to go left.",
  ["Offset Y"] = "Moves it up. Use a minus number to go down.",
  ["Preset"] = "Sets the size, border and text size in one click.",
  ["Run it backwards"] = "The shadow grows instead of getting smaller.",
  ["Always grey"] = "It is always grey, also when it is on.",
  ["How grey"] = "0 is full colour, 1 is fully grey.",
  ["Icon number or file"] = "The number of a spell or icon, or the place of a picture file.",
  ["Total size"] = "Makes all of it bigger or smaller, also the text and border.",
  ["I have this talent"] = "It only shows if you have this talent. More than one? Put commas between them.",
  ["I know this spell"] = "It only shows if you know this spell. More than one? Put commas between them.",
  ["I don't know this spell"] = "It only shows if you do not know this spell. More than one? Put commas between them.",
  ["I wear this item"] = "It only shows if you wear this item. More than one? Put commas between them.",
  ["I don't wear this item"] = "It only shows if you do not wear this item. More than one? Put commas between them.",
  ["I wear this kind of item"] = "It only shows if you wear this kind of item, like Shields. More than one? Put commas between them.",
  ["Never show it"] = "The snippet stays in your list but never shows. Handy if you only want to share it.",
  ["Zone names"] = "The zone names you see on the map. More than one? Put commas between them.",
  ["Character"] = "The names of your characters. More than one? Put commas between them.",
  ["Match"] = "Must all of them be true, or is one enough?",
  ["Show this when"] = "It watches more than one thing. Must all of them be true, or is one enough?",
}

local function Items(s)
  local it = s.items
  if type(it) == "function" then it = it() end
  return it or {}
end

local function Multi(parent, s)
  local chips = {}
  local function set(v, on)
    local cur = s.get()
    local t = type(cur) == "table" and cur or {}
    t[v] = on or nil
    s.set(next(t) ~= nil and t or nil)
  end
  local list = Items(s)
  local function isOn(v) local cur = s.get() return type(cur) == "table" and cur[v] and true or false end
  if s.list or #list > 10 then return K.MultiSelect(parent, function() return Items(s) end, isOn, function(v) set(v, not isOn(v)) end) end
  for i, it in ipairs(list) do
    chips[i] = K.Chip(parent, it.label, function() return isOn(it.value) end,
      function() set(it.value, not isOn(it.value)) end, it.icon)
  end
  local f = K.Chips(parent, chips, 320)
  f.tall = true
  return f
end

local function Code(parent, s)
  local f = CreateFrame("Frame", nil, parent)
  f.plate = K.Plate(f, K.R, C.field, C.line)
  f:SetSize(320, s.height or 90)
  local e = CreateFrame("EditBox", nil, f)
  local sc = K.ScrollEdit(f, e)
  sc:SetPoint("TOPLEFT", 8, -5) sc:SetPoint("BOTTOMRIGHT", -10, 5)
  e:SetMultiLine(true)
  e.tabStop, e.multi = true, true
  e:SetScript("OnTabPressed", K.Focus.FromBox)
  e:SetAutoFocus(false)
  K.Font(e, s.words and "body" or "code", C.ink, not s.words)
  if s.words then e:SetSpacing(K.GAP) end
  e:SetSize(300, (s.height or 90) - 10) -- without a height it can stay empty
  e:SetScript("OnEscapePressed", e.ClearFocus)
  e:SetScript("OnEditFocusLost", function(self) s.set(self:GetText()) end)
  e:SetScript("OnCursorChanged", function(self, x, y, w, h) sc:SetVerticalScroll(math.max(0, -y - sc:GetHeight() + h + 4)) end)
  f.edit, f.tall = e, true
  function f:Refresh() if not e:HasFocus() then e:SetText(tostring(s.get() or "")) end end
  f:SetScript("OnSizeChanged", function(self, w) e:SetWidth(math.max(50, w - 18)) end)
  f:SetScript("OnMouseDown", function() e:SetFocus() end)
  f:Refresh()
  return f
end

local function Note(parent, s)
  local f = CreateFrame("Frame", nil, parent)
  f.text = K.Text(f, s.text or "", s.head and "head" or "body", s.head and C.ink or C.dim)
  f.text:SetPoint("TOPLEFT")
  f.text:SetWordWrap(true)
  f.text:SetJustifyV("TOP")
  f.tall, f.note = true, true
  function f:Refresh() if s.textFn then self.text:SetText(s.textFn()) end end
  if s.tip then
    f:EnableMouse(true)
    K.Tip(f, s.tip)
  end
  return f
end

local function Size(parent, s)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(150, K.CTRL_H)
  f.w = K.Input(f, 56, s.getW, s.setW, true)
  f.w:SetPoint("LEFT")
  local x = K.Text(f, "\195\151", "body", C.dim)
  x:SetPoint("LEFT", f.w, "RIGHT", 6, 0)
  f.h = K.Input(f, 56, s.getH, s.setH, true)
  f.h:SetPoint("LEFT", x, "RIGHT", 6, 0)
  function f:Refresh() self.w:Refresh() self.h:Refresh() end
  return f
end

function F.Control(parent, s)
  local k = s.kind
  if k == "choice" then
    local list = Items(s)
    if s.seg or (type(s.items) ~= "function" and #list <= 3 and not s.select) then return K.Seg(parent, list, s.get, s.set) end
    return K.Select(parent, s.items, s.get, s.set, s.width, s.preview)
  elseif k == "seg" then return K.Seg(parent, Items(s), s.get, s.set)
  elseif k == "bool" then return K.Switch(parent, s.get, s.set)
  elseif k == "key" then return K.KeyButton(parent, s.get, s.set)
  elseif k == "color" then return K.Swatch(parent, s.get, s.set)
  elseif k == "slider" then return K.Slider(parent, s.min or 0, s.max or 1, s.step or 0.05, s.get, s.set, s.fmt, s.onRelease)
  elseif k == "number" then return K.Input(parent, s.width or 70, s.get, function(v)
      if s.min and v < s.min then v = s.min end
      if s.max and v > s.max then v = s.max end
      s.set(v)
    end, true)
  elseif k == "multi" then return Multi(parent, s)
  elseif k == "code" then return Code(parent, s)
  elseif k == "note" then return Note(parent, s)
  elseif k == "size" then return Size(parent, s)
  elseif k == "button" then
    if s.confirm then return K.ConfirmButton(parent, s.text, s.onClick) end
    return K.Button(parent, s.text, s.onClick, s.style)
  elseif k == "custom" then return s.make(parent)
  end
  return K.Input(parent, s.width or 190, s.get, s.set, false, s.placeholder, s.iconFor, s.suggest)
end

local function Relayout()
  local W = LP.Screen
  if W and W.current and W.current.Layout then W.current.Layout() end
end

local function IsShort(s, c)
  local k = s.kind
  return s.label ~= nil and not c.tall and not c.note and not c.parts
    and (k == "bool" or k == "color" or k == "number" or k == "choice")
end

local function Resettable(row)
  return row.spec.label ~= nil and not row.control.tall and not row.control.note
end

local TWO_COL_W = 700

local function BuildRow(form, s)
  local row = CreateFrame("Frame", nil, form)
  row.spec = s
  row.label = K.Text(row, s.label or "", "body", s.lime and C.lime or C.dim)
  row.label:SetWordWrap(true)
  if s.caps then
    row.caps = K.KeyCaps(row, s.caps)
    row.caps:SetPoint("LEFT", row.label)
    row.label:SetAlpha(0)
  end
  row.control = F.Control(row, s)
  row.short = IsShort(s, row.control)
  -- A search result wraps a spec with __index; only a fold set on the spec itself counts.
  row.more = rawget(s, "more") or false
  row.mark = K.Dot(row, C.lime)
  row.reset = K.IconButton(row, "reset", "Reset", function() F.Reset(s) Relayout() end, "Reset", nil)
  row.reset.forceIcon = true
  row.reset:Arrange()
  row.reset:Hide()
  local help = s.help
  if help == nil and s.label then help = F.HELP[s.label] end
  if help then
    row.help = CreateFrame("Frame", nil, row)
    row.help:EnableMouse(true)
    row.help:SetScript("OnEnter", function(self)
      row.label:SetTextColor(C.ink[1], C.ink[2], C.ink[3], 1)
      LP.Tooltip.Show(self, "OUT", s.label, help)
    end)
    row.help:SetScript("OnLeave", function(self)
      local c = s.lime and C.lime or C.dim
      row.label:SetTextColor(c[1], c[2], c[3], 1)
      LP.Tooltip.Hide(self)
    end)
  end
  return row
end

local function BuildFold(form)
  local fold = CreateFrame("Button", nil, form)
  fold:SetHeight(24)
  fold.icon = K.LineIcon(fold, "chevd", 12)
  fold.icon:SetPoint("LEFT", 0, 0)
  fold.text = K.Text(fold, "", "body", C.dim)
  fold.text:SetPoint("LEFT", fold.icon, "RIGHT", 6, 0)
  fold:SetScript("OnEnter", function(self) self.text:SetTextColor(C.ink[1], C.ink[2], C.ink[3]) self.icon:SetColor(C.ink) end)
  fold:SetScript("OnLeave", function(self) self.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3]) self.icon:SetColor(C.dim) end)
  fold:SetScript("OnClick", function() form.expanded = not form.expanded Relayout() end)
  fold:Hide()
  return fold
end

local function WordsWidth(row) return row.caps and row.caps:GetWidth() or row.label:GetStringWidth() end

local function LabelWidth(form, asked, width)
  local need = asked
  for _, row in ipairs(form.rows) do
    local s = row.spec
    if s.label and not s.lime and (not s.show or s.show()) and (row.more ~= true or form.expanded) then
      row.label:SetWidth(0)
      need = math.max(need, math.ceil(WordsWidth(row)) + 18)
    end
  end
  return math.floor(math.min(need, math.max(asked, width * 0.4)))
end

local LABEL_Y, CONTROL_Y = -10, -5

local function FillRow(row, rw, lw)
  local s, c = row.spec, row.control
  row.label:SetWidth(lw - 16)
  row.label:ClearAllPoints()
  row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, LABEL_Y)
  local h
  c:ClearAllPoints()
  if c.note then
    c:SetPoint("TOPLEFT", row, "TOPLEFT", s.label and lw or 0, LABEL_Y)
    local w = s.label and rw - lw or rw
    c.text:SetWidth(w)
    c:SetSize(w, c.text:GetStringHeight())
    h = c:GetHeight() + 14
  elseif c.tall then
    local x = s.label and lw or 0
    if c.Flow then c:Flow(rw - x) end
    if c.edit then c:SetWidth(rw - x) end
    if c.Fit then c:Fit(rw - x) end
    c:SetPoint("TOPLEFT", row, "TOPLEFT", x, CONTROL_Y)
    h = c:GetHeight() + 10
  else
    if c.Fit then c:Fit(rw - lw - 8) end
    c:SetPoint("TOPLEFT", row, "TOPLEFT", lw, CONTROL_Y - (K.CTRL_H - c:GetHeight()) / 2)
    h = math.max(K.FIELD_H, c:GetHeight() + 10)
  end
  if s.label then h = math.max(h, (row.label:GetStringHeight() or 0) - 2 * LABEL_Y - 4) end
  return h
end

local function MarkRow(row, lw)
  local textW = math.min(WordsWidth(row), lw - 16)
  if row.help then
    row.help:ClearAllPoints()
    row.help:SetPoint("TOPLEFT", row.label, "TOPLEFT", 0, 2)
    row.help:SetSize(math.max(1, textW), (row.label:GetStringHeight() or 14) + 4)
  end
  row.changed = Resettable(row) and F.IsChanged(row.spec)
  row.mark:SetShown(row.changed)
  if not row.changed then return row.reset:Hide() end
  row.mark:ClearAllPoints() row.mark:SetPoint("LEFT", row.label, "LEFT", textW + 5, 0)
  row.reset:ClearAllPoints() row.reset:SetPoint("RIGHT", row, "TOPRIGHT", 0, CONTROL_Y - K.CTRL_H / 2)
end

local COL_MIN, COL_GAP, COL_ONE, COL_FROM = 320, 28, 420, 6

-- Tables side by side, as many as fit: the name on the left, the control on the right. The list fills the left one first.
local function LayoutColumns(form, width)
  local rows = {}
  for _, row in ipairs(form.rows) do
    local show = not row.spec.show or row.spec.show()
    row:SetShown(show)
    if show then rows[#rows + 1] = row end
  end
  local cols = #rows < COL_FROM and 1 or math.max(1, math.min(math.floor((width + COL_GAP) / (COL_MIN + COL_GAP)), math.floor(#rows / 3)))
  local colW = math.max(COL_MIN, math.floor((width - COL_GAP * (cols - 1)) / cols))
  if cols == 1 then colW = math.min(colW, COL_ONE) end
  local per = math.ceil(#rows / cols)
  local tall, y = 0, 0
  form.wide, form.labelW = 0, colW
  form.fold:Hide()
  for i, row in ipairs(rows) do
    local s, c = row.spec, row.control
    local col = math.floor((i - 1) / per)
    if (i - 1) % per == 0 then y = 0 end
    local x = col * (colW + COL_GAP)
    if c.Refresh then c:Refresh() end
    local h, lw
    if c.note or c.tall or not s.label then
      lw = math.min(form.askedW, colW)
      h = FillRow(row, colW, lw)
    else
      local under = c:GetWidth() + 90 > colW
      lw = under and colW or colW - c:GetWidth() - 12
      row.label:SetWidth(lw - 4)
      row.label:ClearAllPoints()
      row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, LABEL_Y)
      local labelH = row.label:GetStringHeight() or 14
      c:ClearAllPoints()
      if under then
        c:SetPoint("TOPLEFT", row, "TOPLEFT", 0, LABEL_Y - labelH - 6)
        h = labelH + c:GetHeight() + 24
      else
        c:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, CONTROL_Y - (K.CTRL_H - c:GetHeight()) / 2)
        h = math.max(K.FIELD_H, c:GetHeight() + 10, labelH - 2 * LABEL_Y - 4)
      end
      form.wide = math.max(form.wide, math.ceil(x + (under and c:GetWidth() or colW)))
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", form, "TOPLEFT", x, y)
    row:SetSize(colW, h)
    MarkRow(row, lw)
    if row.changed and not c.note then
      row.reset:ClearAllPoints()
      row.reset:SetPoint("RIGHT", c, "LEFT", -6, 0)
    end
    row.line = row.line or K.Hair(row)
    row.line:ClearAllPoints()
    row.line:SetPoint("BOTTOMLEFT") row.line:SetPoint("BOTTOMRIGHT")
    row.line:SetHeight(1)
    row.line:SetShown(i % per ~= 0 and i ~= #rows)
    y = y - h
    tall = math.max(tall, -y)
  end
  form:SetSize(width, math.max(1, tall))
  return tall, #rows
end

local function LayoutForm(form, width, max)
  if form.columns then return LayoutColumns(form, width) end
  local two = width >= TWO_COL_W
  local colW = two and math.floor((width - 24) / 2) or width
  local y, n, folded, fields, extra = 0, 0, 0, 0, 0
  form.wide = 0
  local wide = LabelWidth(form, form.askedW, width)
  form.labelW = wide
  local waiting = 0
  local function Flush() y, waiting = y - waiting, 0 end
  local fold, foldPlaced = form.fold, false
  local function PlaceFold()
    if foldPlaced then return end
    foldPlaced = true
    Flush()
    local foldable = folded > 0 or form.expanded and extra > 0
    fold:SetShown(foldable)
    if not foldable then return end
    fold.text:SetText(form.expanded and "Show fewer" or (folded .. " more"))
    fold.icon:SetIcon(form.expanded and "minus" or "chevd")
    fold:ClearAllPoints()
    fold:SetPoint("TOPLEFT", form, "TOPLEFT", 0, y - 2)
    fold:SetWidth(math.max(80, fold.text:GetStringWidth() + 24))
    y = y - 28
  end
  for _, row in ipairs(form.rows) do
    local s, c = row.spec, row.control
    local show = not s.show or s.show()
    local over = show and row.more and (row.more == true or fields >= row.more)
    if over then extra = extra + 1 end
    if show and s.label and s.label ~= "" and not s.keep then fields = fields + 1 end
    if over and not form.expanded then
      if c.Refresh then c:Refresh() end
      if not (Resettable(row) and F.IsChanged(s)) then show = false folded = folded + 1 end
    end
    if show and max and n >= max and not s.always then show = false end
    row:SetShown(show)
    if show then
      n = n + 1
      if s.head and n > 1 then Flush() y = y - 14 end
      if s.confirm then PlaceFold() y = y - 6 end
      if c.Refresh then c:Refresh() end
      local paired = two and row.short
      local rw = paired and colW or width
      local lw = paired and math.max(90, math.min(wide, colW - 200)) or wide
      local h = FillRow(row, rw, lw)
      row:ClearAllPoints()
      if paired and waiting > 0 then
        row:SetPoint("TOPLEFT", form, "TOPLEFT", colW + 24, y)
        y, waiting = y - math.max(waiting, h), 0
      else
        Flush()
        row:SetPoint("TOPLEFT", form, "TOPLEFT", 0, y)
        if paired then waiting = h else y = y - h end
      end
      row:SetSize(rw, h)
      if not c.note then
        local x = paired and select(4, row:GetPoint(1)) or 0
        form.wide = math.max(form.wide, math.ceil(x + (s.label and lw or 0) + c:GetWidth()))
      end
      MarkRow(row, lw)
    end
  end
  PlaceFold()
  form:SetSize(width, math.max(1, -y))
  return -y, n
end

function F.Form(parent, specs, labelW)
  local form = CreateFrame("Frame", nil, parent)
  form.askedW = labelW or K.LABEL_W
  form.rows = {}
  for i, s in ipairs(specs) do form.rows[i] = BuildRow(form, s) end
  form.fold = BuildFold(form)
  local acc = 0
  form:SetScript("OnUpdate", function(self, el)
    acc = acc + el
    if acc < 0.1 then return end
    acc = 0
    for _, row in ipairs(self.rows) do
      if row.changed then row.reset:SetShown(row:IsMouseOver()) end
    end
  end)
  function form:Refresh()
    for _, row in ipairs(self.rows) do if row.control.Refresh then row.control:Refresh() end end
  end
  form.Layout = LayoutForm
  return form
end
