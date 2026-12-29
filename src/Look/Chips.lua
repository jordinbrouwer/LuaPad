local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
function K.Seg(parent, items, get, set)
  local f = K.Boxed(CreateFrame("Frame", nil, parent))
  f:SetHeight(K.CTRL_H)
  f.parts = {}
  local x = 1
  for i, it in ipairs(items) do
    local b = CreateFrame("Button", nil, f)
    b.on = K.Round(b, K.R - 2, C.onFill, 1, "ARTWORK", 0)
    b.text = K.Text(b, it.label)
    local w = math.ceil(b.text:GetStringWidth()) + 20
    if it.icon then
      b.icon = K.LineIcon(b, it.icon, 12)
      b.icon:SetPoint("LEFT", 9, 0)
      b.text:SetPoint("LEFT", b.icon, "RIGHT", 5, 0)
      w = w + 17
    else
      b.text:SetPoint("CENTER")
    end
    b:SetSize(w, K.CTRL_H - 2)
    b:SetPoint("LEFT", f, "LEFT", x, 0)
    x = x + w
    b.value = it.value
    b:SetScript("OnClick", function() set(it.value) f:Refresh() end)
    K.Hover(b, function(self) if not self.isOn then self.on:SetColor(C.itemOn) self.on:Show() self.text:SetTextColor(C.ink[1], C.ink[2], C.ink[3]) end end,
      function(self) if not self.isOn then self.on:Hide() self.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3]) end end)
    f.parts[i] = b
  end
  local natural = x + 1
  f:SetWidth(natural)
  function f:Fit(room)
    local list = natural > room + 1
    if list and not self.list then
      self.list = K.Select(self, items, get, function(v) set(v) f:Refresh() end)
      self.list:SetPoint("LEFT")
    end
    for _, b in ipairs(self.parts) do b:SetShown(not list) end
    self.plate:SetShown(not list)
    if self.list then self.list:SetShown(list) end
    if list then self.list:Fit(room) end
    self:SetWidth(list and self.list:GetWidth() or natural)
  end
  function f:Refresh()
    if self.list and self.list:IsShown() then self.list:Refresh() end
    local v = get()
    for _, b in ipairs(self.parts) do
      b.isOn = b.value == v
      b.on:SetColor(C.onFill) b.on:SetShown(b.isOn)
      local c = b.isOn and C.lime or C.dim
      b.text:SetTextColor(c[1], c[2], c[3], 1)
      if b.icon then b.icon:SetColor(c) end
    end
  end
  f:Refresh()
  return f
end

function K.Chip(parent, text, isOn, toggle, icon)
  local b = CreateFrame("Button", nil, parent)
  b.plate = K.Plate(b, K.R, C.panel, C.line)
  b.text = K.Text(b, text)
  local w = math.ceil(b.text:GetStringWidth()) + 22
  if icon then
    b.icon = K.LineIcon(b, icon, 12)
    b.icon:SetPoint("LEFT", 10, 0)
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 5, 0)
    w = w + 17
  else
    b.text:SetPoint("CENTER")
  end
  b:SetSize(w, 22)
  function b:Refresh(hot)
    local on = isOn()
    local c = on and C.lime or C.dim
    self.text:SetTextColor(c[1], c[2], c[3], 1)
    if self.icon then self.icon:SetColor(c) end
    self.plate:SetColors(on and C.onFill or hot and C.itemOn or C.panel, on and C.onEdge or hot and C.hotEdge or C.line)
  end
  K.Hover(b, function(self) self:Refresh(true) end, function(self) self:Refresh() end)
  b:SetScript("OnClick", function(self) toggle() self:Refresh() end)
  b:Refresh()
  return b
end

function K.Chips(parent, chips, width)
  local f = CreateFrame("Frame", nil, parent)
  f.chips = chips
  function f:Flow(w)
    w = w or width or 300
    local x, y = 0, 0
    for _, c in ipairs(self.chips) do
      c:SetParent(self)
      local cw = c:GetWidth()
      if x > 0 and x + cw > w then x, y = 0, y - 27 end
      c:ClearAllPoints()
      c:SetPoint("TOPLEFT", self, "TOPLEFT", x, y)
      x = x + cw + 5
    end
    self:SetSize(w, -y + 22)
  end
  function f:Refresh() for _, c in ipairs(self.chips) do c:Refresh() end end
  f:Flow(width)
  return f
end
