local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local CORNER = "Interface\\AddOns\\LuaPad\\Media\\Round\\q.tga"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local COORDS = { { 0, 1, 0, 1 }, { 1, 0, 0, 1 }, { 0, 1, 1, 0 }, { 1, 0, 1, 0 } }
local POINTS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
local Shape = {}
Shape.__index = Shape
function Shape:SetColor(c, a) for _, t in ipairs(self) do K.Paint(t, c, a) end self.color = c end
function Shape:SetShown(v) for _, t in ipairs(self) do t:SetShown(v) end end
function Shape:Show() self:SetShown(true) end
function Shape:Hide() self:SetShown(false) end

-- A straight corner instead of a round one.
function Shape:Square(corner, on) self[corner]:SetTexture(on and WHITE or CORNER) end

function K.Round(frame, r, color, inset, layer, sub)
  inset = inset or 0
  local s = setmetatable({}, Shape)
  local function tex(file)
    local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    t:SetTexture(file)
    s[#s + 1] = t
    return t
  end
  for i, p in ipairs(POINTS) do
    local t = tex(CORNER)
    t:SetTexCoord(unpack(COORDS[i]))
    t:SetSize(r, r)
    local x = p:find("LEFT") and inset or -inset
    local y = p:find("TOP") and -inset or inset
    t:SetPoint(p, frame, p, x, y)
    s[p] = t
  end
  local mid = tex(WHITE)
  mid:SetPoint("TOPLEFT", s.TOPLEFT, "TOPRIGHT")
  mid:SetPoint("BOTTOMRIGHT", s.BOTTOMRIGHT, "BOTTOMLEFT")
  local left = tex(WHITE)
  left:SetPoint("TOPLEFT", s.TOPLEFT, "BOTTOMLEFT")
  left:SetPoint("BOTTOMRIGHT", s.BOTTOMLEFT, "TOPRIGHT")
  local right = tex(WHITE)
  right:SetPoint("TOPLEFT", s.TOPRIGHT, "BOTTOMLEFT")
  right:SetPoint("BOTTOMRIGHT", s.BOTTOMRIGHT, "TOPRIGHT")
  s:SetColor(color or C.panel)
  return s
end

local Plate = {}
Plate.__index = Plate
function Plate:SetColors(fill, edge)
  if edge then self.edge:SetColor(edge) end
  if fill then self.fill:SetColor(fill) end
end
function Plate:SetShown(v) self.edge:SetShown(v) self.fill:SetShown(v) end
function Plate:Show() self:SetShown(true) end
function Plate:Hide() self:SetShown(false) end

function K.Plate(frame, r, fill, edge, layer)
  local p = setmetatable({}, Plate)
  p.edge = K.Round(frame, r, edge or C.line, 0, layer, 0)
  p.fill = K.Round(frame, math.max(1, r - 1), fill or C.panel, 1, layer, 1)
  return p
end

function K.Hair(parent, color, layer)
  local t = parent:CreateTexture(nil, layer or "BORDER")
  t:SetTexture(WHITE)
  K.Paint(t, color or C.hair)
  return t
end
local STRIPE, TAIL = 40, 16
local ARC = "Interface\\AddOns\\LuaPad\\Media\\Round\\arc.tga"
function K.StripeAt(t, frame, side, ends)
  local x, y = GetCursorPosition()
  local k = frame:GetEffectiveScale()
  local flat = side == "TOP" or side == "BOTTOM"
  local at, len = (frame:GetTop() or 0) - y / k, frame:GetHeight()
  if flat then at, len = x / k - (frame:GetLeft() or 0), frame:GetWidth() end
  at = math.max(ends, math.min(len - ends - STRIPE, at - STRIPE / 2))
  t:ClearAllPoints()
  if flat then t:SetSize(STRIPE, 2) t:SetPoint(side .. "LEFT", frame, side .. "LEFT", at, 0)
  else t:SetSize(2, STRIPE) t:SetPoint("TOP" .. side, frame, "TOP" .. side, 0, -at) end
  t:Show()
end
function K.Bracket(frame)
  local arc, h, v = frame:CreateTexture(nil, "OVERLAY"), K.Hair(frame, C.lime, "OVERLAY"), K.Hair(frame, C.lime, "OVERLAY")
  arc:SetTexture(ARC)
  arc:SetSize(K.R_PANEL, K.R_PANEL)
  K.Paint(arc, C.lime)
  local b = {}
  function b:SetCorner(p)
    for _, t in ipairs({ arc, h, v }) do t:SetShown(p ~= nil) t:ClearAllPoints() end
    if not p then return end
    for i, point in ipairs(POINTS) do if point == p then arc:SetTexCoord(unpack(COORDS[i])) end end
    arc:SetPoint(p)
    h:SetSize(TAIL, 2) h:SetPoint(p, p:find("LEFT") and K.R_PANEL or -K.R_PANEL, 0)
    v:SetSize(2, TAIL) v:SetPoint(p, 0, p:find("TOP") and -K.R_PANEL or K.R_PANEL)
  end
  b:SetCorner(nil)
  return b
end

function K.TopLine(frame, color)
  local t = K.Hair(frame, color)
  t:SetPoint("TOPLEFT") t:SetPoint("TOPRIGHT") t:SetHeight(1)
  return t
end

function K.Edge(frame, color, w)
  for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", "SetHeight" }, { "BOTTOMLEFT", "BOTTOMRIGHT", "SetHeight" },
    { "TOPLEFT", "BOTTOMLEFT", "SetWidth" }, { "TOPRIGHT", "BOTTOMRIGHT", "SetWidth" } }) do
    local t = K.Hair(frame, color, "OVERLAY")
    t:SetPoint(e[1]) t:SetPoint(e[2]) t[e[3]](t, w or 1)
  end
end

function K.Shade(frame)
  local t = K.Hair(frame, { 0, 0, 0, K.SHADE }, "BACKGROUND")
  t:SetAllPoints()
  frame:HookScript("OnShow", function() K.HideFirstTip() end)
  return t
end

function K.WarnEdge()
  local e = {}
  for i = 1, 3 do e[i] = C.panel[i] + (C.amber[i] - C.panel[i]) * 0.33 end
  return e
end

function K.Dot(parent, color, layer)
  local d = CreateFrame("Frame", nil, parent)
  d:SetSize(6, 6)
  d.shape = K.Round(d, 3, color, 0, layer or "OVERLAY", 0)
  return d
end

function K.RowFill(b, byHand)
  local fill = K.Round(b, K.R, C.itemOn, 0, "BACKGROUND", 1)
  local chosen, hot = false, false
  local function paint()
    fill:SetShown(chosen or hot)
    fill:SetColor(chosen and C.onFill or C.itemOn)
  end
  b:HookScript("OnHide", function() hot = false paint() end)
  function b:Hot(v) hot = v and true or false paint() end
  function b:Choose(v) chosen = v and true or false paint() end
  if not byHand then
    b:HookScript("OnEnter", function(self) self:Hot(true) end)
    b:HookScript("OnLeave", function(self) self:Hot(false) end)
  end
  paint()
end

function K.Glyph(parent, kind, color, layer)
  local g = CreateFrame("Frame", nil, parent)
  g.parts = {}
  if kind == "dots" then
    g:SetSize(15, 3)
    for i = 1, 3 do
      local d = CreateFrame("Frame", nil, g)
      d:SetSize(3, 3)
      d:SetPoint("LEFT", g, "LEFT", (i - 1) * 6, 0)
      local r = K.Round(d, 1.5, color or C.dim, 0, layer or "OVERLAY", 0)
      for _, t in ipairs(r) do g.parts[#g.parts + 1] = t end
    end
  else
    local down = kind == "down"
    g:SetSize(down and 7 or 4, down and 4 or 7)
    for i = 1, 4 do
      local t = K.Hair(g, color or C.dim, layer or "OVERLAY")
      local len = 9 - 2 * i
      if down then
        t:SetSize(len, 1)
        t:SetPoint("TOP", g, "TOP", 0, -(i - 1))
      else
        t:SetSize(1, len)
        t:SetPoint("LEFT", g, "LEFT", i - 1, 0)
      end
      g.parts[#g.parts + 1] = t
    end
  end
  function g:SetColor(c) for _, t in ipairs(self.parts) do K.Paint(t, c) end end
  return g
end

local LINE = "Interface\\AddOns\\LuaPad\\Media\\Line\\"
function K.LineIcon(parent, name, size, color, layer)
  local t = parent:CreateTexture(nil, layer or "ARTWORK")
  t:SetTexture(LINE .. name)
  t:SetSize(size or 14, size or 14)
  if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) t:SetTexelSnappingBias(0) end
  local c = color or C.dim
  t:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
  function t:SetIcon(n) self:SetTexture(LINE .. n) end
  function t:SetColor(col) self:SetVertexColor(col[1], col[2], col[3], col[4] or 1) end
  return t
end

-- The logo in the colour of the theme.
function K.Logo(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(18, 18)
  K.Plate(f, 5, C.onFill, C.lime)
  f.icon = K.LineIcon(f, "code", 12, C.lime)
  f.icon:SetPoint("CENTER")
  return f
end

function K.Swatches(parent, n)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(n * 13 - 3, 10)
  f.dots = {}
  for i = 1, n do
    local d = CreateFrame("Frame", nil, f)
    d:SetSize(10, 10)
    d:SetPoint("LEFT", (i - 1) * 13, 0)
    d.ring = K.Round(d, 5, C.line, 0, "ARTWORK", 0)
    d.fill = K.Round(d, 4, C.ink, 1, "ARTWORK", 1)
    f.dots[i] = d
  end
  function f:SetColors(list)
    for i, d in ipairs(self.dots) do
      d:SetShown(list[i] ~= nil)
      if list[i] then d.fill:SetColor(list[i]) end
    end
  end
  return f
end
