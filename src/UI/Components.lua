local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local F = LP.Fields
local UI = LP.UI

local function Paint(text, c) text:SetTextColor(c[1], c[2], c[3]) end

-- [1] = the words. size, dim or color, wrap, bullet, least (how high it is at least), onDouble.
UI.Define("Text", function(parent, p, el)
  local text = K.Text(parent, "", p.size, p.dim and C.dim or type(p.color) == "table" and p.color or C.ink)
  text:SetJustifyV("TOP")
  if p.wrap then text:SetWordWrap(true) end
  if p.bullet then K.Text(parent, "\226\128\162"):SetPoint("TOPRIGHT", text, "TOPLEFT", -6, 0) end
  if p.onDouble then
    el.over = CreateFrame("Button", nil, parent)
    el.over:SetPoint("TOPLEFT", text) el.over:SetPoint("BOTTOMLEFT", text)
    el.over:SetScript("OnDoubleClick", el:Does(p.onDouble))
    K.Tip(el.over, p.overTip)
  end
  return text
end, function(el, p, text)
  text:SetText(el:Get(p[1]) or "")
  if type(p.color) == "function" then Paint(text, el:Get(p.color)) end
  if el.over then
    local w, room = text:GetStringWidth(), text:GetWidth() or 0
    el.over:SetWidth(math.max(1, room > 0 and math.min(w, room) or w))
  end
end, function(_, p, text, w)
  if p.wrap then text:SetWidth(w) end
  return math.max(p.least or 0, text:GetStringHeight() or 0)
end)

local function Click(el, p)
  if p.menu then return function(self) K.Menu(self, el:Get(p.menu), p.menuW, p.menuAt) end end
  return el:Does(p.onClick)
end

-- [1] = the words. style, confirm (asks "Sure?" first), able, onClick or menu.
UI.Define("Button", function(parent, p, el)
  el.natural = true
  return (p.confirm and K.ConfirmButton or K.Button)(parent, el:Get(p[1]), Click(el, p), p.style)
end, function(el, p, frame)
  if type(p[1]) == "function" then frame:SetText(el:Get(p[1])) end
  if p.able then frame:SetUsable(el:Get(p.able)) end
end)

-- [1] = the picture. word (next to it; auto: only when the settings say so), tip, key, onClick or menu.
UI.Define("Icon", function(parent, p, el)
  el.natural = true
  local b = K.IconButton(parent, p[1], p.word or "", Click(el, p), p.tip, p.key)
  if not p.auto then
    b[p.word and "forceBoth" or "forceIcon"] = true
    b:Arrange()
  end
  return b
end)

-- on, set(value, item), big.
UI.Define("Switch", function(parent, p, el)
  el.natural = true
  return K.Switch(parent, function() return el:Get(p.on) end, function(v) p.set(v, el.row.item) UI.Refresh() end, p.big)
end, function(_, _, frame) frame:Refresh() end)

-- hint, onType(text).
UI.Define("Input", function(parent, p)
  local box = K.Input(parent, p.w, function() return "" end, function() end, false, p.hint)
  box.edit:HookScript("OnTextChanged", function(self) if p.onType then p.onType(self:GetText()) end UI.Refresh() end)
  return box
end)

-- items, get, set.
UI.Define("Select", function(parent, p, el)
  el.natural = true
  return K.Select(parent, p.items, p.get, function(v) p.set(v) UI.Refresh() end, p.w)
end, function(_, _, frame) frame:Refresh() end)

-- [1] = the snippet.
UI.Define("Thumb", function(parent, _, el)
  el.natural = true
  local frame = CreateFrame("Frame", nil, parent)
  frame:SetSize(20, 20)
  LP.List.BuildThumb(frame)
  frame.thumb:SetPoint("LEFT")
  return frame
end, function(el, p, frame) LP.List.DrawThumb(frame, el:Get(p[1])) end)

-- [1] = the rule to show.
UI.Define("Stage", function(parent, p) return W.Stage(parent, p.h) end,
  function(el, p, frame) W.DrawRule(frame.host, el:Get(p[1])) end)

-- A dot as high as a line of text. color.
UI.Define("Dot", function(parent, _, el)
  el.natural = true
  local frame = CreateFrame("Frame", nil, parent)
  frame:SetSize(6, 14)
  el.dot = K.Dot(frame, C.dotOn)
  el.dot:SetPoint("CENTER")
  return frame
end, function(el, p) el.dot.shape:SetColor(el:Get(p.color)) end)

UI.Define("Space", function(parent) return CreateFrame("Frame", nil, parent) end)
UI.Define("Line", function(parent)
  local frame = CreateFrame("Frame", nil, parent)
  frame:SetSize(1, 1)
  K.Hair(frame, C.line):SetAllPoints()
  return frame
end)

-- Next to each other. space, pad, padEnd, line (above it), tall (all as high as the row), top (all this far from the top, and least), onClick, onRight, onDouble, chosen, off.
UI.Define("Row", function(parent, p, el)
  local click = p.onClick or p.onDouble
  local frame = CreateFrame(click and "Button" or "Frame", nil, parent)
  el.frame = frame
  if p.line then K.TopLine(frame) end
  if click then K.RowFill(frame) end
  el:MountKids()
  if not click then return frame end
  local left, right = el:Does(p.onClick), el:Does(p.onRight)
  frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  frame:SetScript("OnClick", function(self, button)
    local go = button ~= "RightButton" and left or button == "RightButton" and right
    if go then go(self) end
  end)
  if p.onDouble then frame:SetScript("OnDoubleClick", el:Does(p.onDouble)) end
  for _, kid in ipairs(el.kids) do
    if kid.frame.HookScript and kid.frame:IsMouseEnabled() then
      kid.frame:HookScript("OnEnter", function() frame:Hot(true) end)
      kid.frame:HookScript("OnLeave", function() if not frame:IsMouseOver() then frame:Hot(false) end end)
    end
  end
  return frame
end, function(el, p, frame)
  if p.chosen then frame:Choose(el:Get(p.chosen)) end
  if p.off then frame:EnableMouse(not el:Get(p.off)) end
  UI.PlaceRow(el, p)
end, UI.FitRow)

-- Under each other.
UI.Define("Col", function(parent, _, el)
  el.frame = CreateFrame("Frame", nil, parent)
  el:MountKids()
  return el.frame
end, UI.PlaceCol, UI.FitCol)

-- Under each other, in a box that scrolls. key: another one starts at the top again.
UI.Define("Scroll", function(parent, _, el)
  el.frame = K.Scroll(parent)
  el.box = el.frame.content
  el:MountKids()
  return el.frame
end, function(el, p, frame)
  UI.PlaceCol(el)
  local w, wide = frame:GetWidth() or 0, nil
  local h = UI.FitCol(el, p, frame, w)
  for _, kid in ipairs(el.shown) do wide = kid.wide or wide end
  frame:Fit(h, el:Get(p.key), wide)
end)

-- The same row for every item. items, row.
UI.Define("Each", function(parent, _, el)
  el.rows = {}
  return CreateFrame("Frame", nil, parent)
end, function(el, p, frame)
  local items = el:Get(p.items)
  el.count = #items
  for i, item in ipairs(items) do
    local row = el.rows[i]
    if row then row.row.item = item else
      row = UI.Mount(frame, p.row, { item = item, i = i })
      el.rows[i] = row
    end
    if type(p.row.h) == "function" then row.frame:SetHeight(row:Get(p.row.h)) end
    row:Refresh()
  end
  for i = el.count + 1, #el.rows do el.rows[i].frame:Hide() end
  if p.w then el:Fit(p.w) end
end, function(el, _, _, w)
  local y = 0
  for i = 1, el.count do
    local row = el.rows[i]
    row.frame:SetPoint("TOPLEFT", 0, -y)
    row.frame:SetWidth(w)
    y = y + row:Fit(w)
  end
  return math.max(1, y)
end)

-- The same size for all, cols next to each other. space.
UI.Define("Grid", function(parent, _, el)
  el.frame = CreateFrame("Frame", nil, parent)
  el:MountKids()
  return el.frame
end, nil, function(el, p, _, w)
  local cols, space, th = p.cols, p.space, 0
  local tw = math.floor((w - space * (cols - 1)) / cols)
  for _, kid in ipairs(el.kids) do kid.frame:SetWidth(tw) th = math.max(th, kid:Fit(tw)) end
  for i, kid in ipairs(el.kids) do
    kid.frame:SetHeight(th)
    kid.frame:SetPoint("TOPLEFT", ((i - 1) % cols) * (tw + space), -math.floor((i - 1) / cols) * (th + space))
  end
  return math.ceil(#el.kids / cols) * (th + space)
end)

-- Rows with a label and a control, see Look/Fields.lua. specs, or form() that gives a key, the specs for it and how wide the labels are. dress(form).
UI.Define("Form", function(parent, p, el)
  local frame = CreateFrame("Frame", nil, parent)
  el.forms = { static = p.specs and F.Form(frame, p.specs) }
  return frame
end, function(el, p, frame)
  local key, specs, labelW = "static", nil, nil
  if p.form then key, specs, labelW = p.form() end
  el.forms[key] = el.forms[key] or F.Form(frame, specs, labelW)
  el.form = el.forms[key]
  for _, form in pairs(el.forms) do form:SetShown(form == el.form) end
  el.form:SetPoint("TOPLEFT")
  if p.dress then p.dress(el.form) end
end, function(el, _, _, w)
  local h = el.form:Layout(w)
  el.wide = el.form.wide
  return math.max(1, h)
end)

-- [1] = one spec of a form, without the label.
UI.Define("Field", function(parent, p) return F.Control(parent, p[1]) end)

-- For a tip: the whole text of the row, when it does not fit.
function UI.Full(_, _, frame)
  for _, text in ipairs({ frame:GetRegions() }) do
    if text.IsTruncated and text:IsTruncated() then return text:GetText() end
  end
end
