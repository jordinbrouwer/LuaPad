local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
K.BAR = 8

function K.Scrollbar(parent, vertical)
  local bar = CreateFrame("Frame", nil, parent)
  if vertical then bar:SetWidth(K.BAR) else bar:SetHeight(K.BAR) end
  bar.step = 40
  local thumb = CreateFrame("Frame", nil, bar)
  local shape = K.Round(thumb, 2, C.swOff, 0, "ARTWORK")

  local max, want, value, len = 0, 0, 0, 30
  local hover, dragging, grab = false, false, 0
  local onChange

  local function Length() return vertical and bar:GetHeight() or bar:GetWidth() end
  local function ThumbLen() return math.max(8, math.min(len, Length())) end
  local function Free() return math.max(0, Length() - ThumbLen()) end

  local function Layout()
    local pos = max > 0 and (value / max) * Free() or 0
    thumb:ClearAllPoints()
    if vertical then
      thumb:SetPoint("TOP", bar, "TOP", 0, -pos)
      thumb:SetSize(4, ThumbLen())
    else
      thumb:SetPoint("LEFT", bar, "LEFT", pos, 0)
      thumb:SetSize(ThumbLen(), 4)
    end
    shape:SetColor((dragging or hover) and C.knobOff or C.swOff)
  end

  local function UserSet(v)
    v = math.max(0, math.min(max, v))
    want = v
    if v == value then return end
    value = v
    Layout()
    if onChange then onChange(bar, value) end
  end

  local function CursorAlong()
    local x, y = GetCursorPosition()
    local scale = bar:GetEffectiveScale()
    if vertical then return (bar:GetTop() or 0) - y / scale end
    return x / scale - (bar:GetLeft() or 0)
  end

  local rawSetScript = bar.SetScript
  local function Drop()
    dragging = false
    rawSetScript(bar, "OnUpdate", nil)
    Layout()
  end
  local function Drag()
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return Drop() end
    local free = Free()
    if free <= 0 then return end
    UserSet(math.max(0, math.min(free, CursorAlong() - grab)) / free * max)
  end

  function bar:SetMinMaxValues(_, hi)
    max = math.max(0, hi or 0)
    -- The offset often arrives before the range, so the wanted value is kept and re-applied.
    value = math.max(0, math.min(max, want))
    Layout()
  end
  function bar:SetValue(v)
    want = v or 0
    value = math.max(0, math.min(max, want))
    Layout()
  end
  function bar:GetValue() return value end
  function bar:SetThumbLength(length) len = length Layout() end
  function bar:SetScript(name, fn)
    if name == "OnValueChanged" then onChange = fn else rawSetScript(self, name, fn) end
  end

  bar:EnableMouse(true)
  bar:EnableMouseWheel(true)
  rawSetScript(bar, "OnSizeChanged", Layout)
  rawSetScript(bar, "OnEnter", function() hover = true Layout() end)
  rawSetScript(bar, "OnLeave", function() hover = false Layout() end)
  rawSetScript(bar, "OnMouseDown", function(_, button)
    if button ~= "LeftButton" or max <= 0 then return end
    local p, pos = CursorAlong(), (value / max) * Free()
    grab = (p >= pos and p <= pos + ThumbLen()) and p - pos or ThumbLen() / 2
    dragging = true
    Drag()
    Layout()
    rawSetScript(bar, "OnUpdate", Drag)
  end)
  rawSetScript(bar, "OnMouseUp", function() if dragging then Drop() end end)
  rawSetScript(bar, "OnHide", function() hover = false Drop() end)
  rawSetScript(bar, "OnMouseWheel", function(_, delta) UserSet(value - delta * bar.step) end)
  Layout()
  return bar
end

function K.AddBar(s, range, inner)
  local bar = K.Scrollbar(s, true)
  bar:SetPoint("TOPLEFT", s, "TOPRIGHT") bar:SetPoint("BOTTOMLEFT", s, "BOTTOMRIGHT")
  bar:SetFrameLevel(s:GetFrameLevel() + 5)
  s.bar = bar
  function s:Update()
    local view, maxS = self:GetHeight() or 1, math.max(0, range() or 0)
    if (self:GetVerticalScroll() or 0) > maxS then self:SetVerticalScroll(maxS) end
    bar:SetShown(maxS > 1)
    if inner then self:EnableMouseWheel(maxS > 1) end
    if maxS > 1 then
      bar:SetThumbLength(math.max(24, view * view / (view + maxS)))
      bar:SetMinMaxValues(0, maxS)
      bar:SetValue(self:GetVerticalScroll() or 0)
    end
  end
  local function To(v) s:SetVerticalScroll(math.max(0, math.min(math.max(0, range() or 0), v))) s:Update() end
  bar:SetScript("OnValueChanged", function(_, v) To(v) end)
  s:EnableMouseWheel(true)
  s:SetScript("OnMouseWheel", function(self, d) To((self:GetVerticalScroll() or 0) - d * bar.step) end)
  bar:Hide()
end

-- The box for everything that can get longer or wider than its place. Put things in content and tell Fit how big they are together.
function K.Scroll(parent)
  local s = CreateFrame("ScrollFrame", nil, parent)
  local c = CreateFrame("Frame", nil, s)
  c:SetSize(1, 1)
  s:SetScrollChild(c)
  s.content = c
  local need, last = 0, nil
  local side = K.Scrollbar(s, false)
  side:SetPoint("BOTTOMLEFT") side:SetPoint("BOTTOMRIGHT")
  side:SetFrameLevel(s:GetFrameLevel() + 5)
  K.Hair(side, C.panel, "BACKGROUND"):SetAllPoints()
  side:Hide()
  s.side = side
  -- the bar at the bottom lies over the last line, so that line can go up a bit further
  local function Down() return (c:GetHeight() or 1) - (s:GetHeight() or 1) + (side:IsShown() and K.BAR or 0) end
  local function Across() return math.max(0, need - (s:GetWidth() or 0)) end
  K.AddBar(s, Down)
  local function ToSide(v) s:SetHorizontalScroll(math.max(0, math.min(Across(), v))) s:Update() end
  side:SetScript("OnValueChanged", function(_, v) ToSide(v) end)
  local wheel, down = s:GetScript("OnMouseWheel"), s.Update
  s:SetScript("OnMouseWheel", function(self, d)
    if side:IsShown() and (IsShiftKeyDown() or not self.bar:IsShown()) then return ToSide((self:GetHorizontalScroll() or 0) - d * side.step) end
    wheel(self, d)
  end)
  function s:Update()
    local view, far = self:GetWidth() or 0, Across()
    side:SetShown(far > 1)
    if (self:GetHorizontalScroll() or 0) > far then self:SetHorizontalScroll(far) end
    if far > 1 then
      side:SetThumbLength(math.max(24, view * view / (view + far)))
      side:SetMinMaxValues(0, far)
      side:SetValue(self:GetHorizontalScroll() or 0)
    end
    down(self)
  end
  s:SetScript("OnSizeChanged", function(self, w) c:SetWidth(math.max(w, need)) self:Update() end)
  function s:Wide(width)
    need = width or 0
    c:SetWidth(math.max(self:GetWidth() or 1, need, 1))
    self:Update()
  end
  -- what: the name of what is in it. Something else starts at the top left again. width: only when it can be wider than the box.
  function s:Fit(height, what, width)
    c:SetHeight(math.max(1, height))
    if what ~= last then last = what self:SetVerticalScroll(0) self:SetHorizontalScroll(0) end
    self:Wide(width)
  end
  function s:AtEnd() return (self:GetVerticalScroll() or 0) >= Down() - 1 end
  function s:ToEnd() self:SetVerticalScroll(math.max(0, Down())) self:Update() end
  return s
end

-- A scroll box for long lists of the same rows: only the rows you see are made.
-- fill(row, i) puts item i in a row, and gives back how wide that is when it can be wider than the box.
function K.Rows(parent, rowH, make, fill)
  local s, rows, count, widest, last = K.Scroll(parent), {}, 0, 0, nil
  s.rows = rows
  local function Draw()
    local first = math.floor((s:GetVerticalScroll() or 0) / rowH)
    local room = math.ceil((s:GetHeight() or 0) / rowH) + 1
    local was = widest
    for n = 1, math.max(room, #rows) do
      local i, r = first + n, rows[n]
      local on = n <= room and i <= count
      if on then
        if not r then
          r = make(s.content)
          r:SetHeight(rowH)
          rows[n] = r
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -(i - 1) * rowH)
        r:SetPoint("RIGHT")
        widest = math.max(widest, fill(r, i) or 0)
      end
      if r then r:SetShown(on) end
    end
    if widest > was then s:Wide(widest) end
  end
  s:SetScript("OnVerticalScroll", Draw)
  s:HookScript("OnSizeChanged", Draw)
  function s:SetCount(n, what)
    if n == 0 or what ~= last then widest, last = 0, what end
    count = n
    self:Fit(n * rowH, what, widest)
    Draw()
  end
  return s
end

function K.ScrollEdit(parent, edit)
  local s = CreateFrame("ScrollFrame", nil, parent)
  edit:SetParent(s)
  s:SetScrollChild(edit)
  K.AddBar(s, function() return s:GetVerticalScrollRange() end, true)
  s:SetScript("OnScrollRangeChanged", function(self) self:Update() end)
  s:SetScript("OnVerticalScroll", function(self) self:Update() end)
  return s
end
