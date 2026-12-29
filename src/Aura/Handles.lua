local LP = LuaPad
LP.Aura = LP.Aura or {}
local Handles = {}
LP.Aura.Handles = Handles

local SNAP_DIST = 8
local SPOT_DIST = 24
local WHITE = "Interface\\Buttons\\WHITE8X8"
local LEVEL = 900

local handle, guides, guideV, guideH, keys, watch
-- What is being moved: display (its place and size), unit, bounds, move, grow and click.
local target
local active = false
local padL, padR, padT, padB = 0, 0, 0, 0

local function Accent()
  local c = LP.Look.C.lime
  return c[1], c[2], c[3]
end

local function Display() return target and target.display or {} end

local function Size()
  local d = Display()
  local s = tonumber(d.scale) or 1
  return math.max(8, (tonumber(d.width) or 56) * s), math.max(8, (tonumber(d.height) or 56) * s)
end

local function Anchor()
  return LP.Aura.Region.AnchorTarget(Display(), nil, target and target.unit)
end

local function PointXY(point)
  point = point or "CENTER"
  local l, b, w, h = 0, 0, UIParent:GetWidth(), UIParent:GetHeight()
  local f = Anchor() or UIParent
  if f ~= UIParent and f:GetLeft() then
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    l, b, w, h = f:GetLeft() * k, f:GetBottom() * k, f:GetWidth() * k, f:GetHeight() * k
  end
  local x = point:find("LEFT") and l or point:find("RIGHT") and l + w or l + w / 2
  local y = point:find("BOTTOM") and b or point:find("TOP") and b + h or b + h / 2
  return x, y
end

local function OwnOffset()
  local point = Display().anchorPoint or "CENTER"
  local w, h = Size()
  local x = point:find("LEFT") and -w / 2 or point:find("RIGHT") and w / 2 or 0
  local y = point:find("BOTTOM") and -h / 2 or point:find("TOP") and h / 2 or 0
  return x, y
end

local function ShowGuides(on, snapX, snapY)
  guides:SetShown(on)
  guideV:SetAlpha(snapX and 0.95 or 0.4)
  guideH:SetAlpha(snapY and 0.95 or 0.4)
end

local function Nearest(value, list)
  local best, dist = nil, SNAP_DIST + 0.001
  for _, c in ipairs(list) do
    local d = math.abs(value - c)
    if d < dist then best, dist = c, d end
  end
  return best
end

-- Moves everything you picked, when that is more than one. block: how far all of it sticks out of the handle.
local together, block, words

local function Pads()
  if block then return block[1], block[2], block[3], block[4] end
  return padL, padR, padT, padB
end

local function Snap(left, bottom)
  local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
  local w, h = Size()
  local L, R, T, D = Pads()
  w, h = w - L - R, h - T - D
  left, bottom = left + L, bottom + D
  local cx, cy = sw / 2 - w / 2, sh / 2 - h / 2
  local x, y = Nearest(left, { 0, cx, sw - w }), Nearest(bottom, { 0, cy, sh - h })
  local onX, onY = x and math.abs(x - cx) < 0.5, y and math.abs(y - cy) < 0.5
  x = x or math.floor(left + 0.5)
  y = y or math.floor(bottom + 0.5)
  return math.max(0, math.min(sw - w, x)) - L, math.max(0, math.min(sh - h, y)) - D, onX, onY
end

local function PositionHandle()
  local d = Display()
  local w, h = Size()
  local px, py = PointXY(d.point)
  local ox, oy = OwnOffset()
  handle:SetSize(w, h)
  local L, R, T, B = 0, 0, 0, 0
  if target.bounds then
    local l, r, t, b = target.bounds()
    if l then
      local s = tonumber(d.scale) or 1
      L, R = math.min(0, l * s + w / 2), math.min(0, w / 2 - r * s)
      T, B = math.min(0, h / 2 - t * s), math.min(0, b * s + h / 2)
    end
  end
  padL, padR, padT, padB = L, R, T, B
  handle:SetHitRectInsets(L, R, T, B)
  handle.box:ClearAllPoints()
  handle.box:SetPoint("TOPLEFT", handle, "TOPLEFT", L - 3, 3 - T)
  handle.box:SetPoint("BOTTOMRIGHT", handle, "BOTTOMRIGHT", 3 - R, B - 3)
  handle.label:SetText(Anchor() and "" or "It is not on your screen now, so this starts in the middle")
  handle:ClearAllPoints()
  handle:SetPoint("CENTER", UIParent, "BOTTOMLEFT", px + (tonumber(d.x) or 0) - ox, py + (tonumber(d.y) or 0) - oy)
  handle.pos:SetText(("x %d  \194\183  y %d"):format(tonumber(d.x) or 0, tonumber(d.y) or 0))
end

local function Store(left, bottom, final, spot)
  local d = Display()
  local w, h = Size()
  local px, py = PointXY(d.point)
  local ox, oy = OwnOffset()
  d.x = math.floor(left + w / 2 + ox - px + 0.5)
  d.y = math.floor(bottom + h / 2 + oy - py + 0.5)
  if together then
    together(d.x, d.y, final, spot == "nudge")
    return PositionHandle()
  end
  PositionHandle()
  target.move(final, spot)
  if type(spot) == "table" then handle.pos:SetText(spot.word) end
end

local DOT, DOT_ON = 8, 14
local dots = {}
local function ShowDots(list, on)
  local ux, uy = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
  for i, s in ipairs(list or {}) do
    local d = dots[i]
    if not d then
      d = CreateFrame("Frame", nil, UIParent)
      d:SetFrameStrata("MEDIUM")
      d:SetFrameLevel(LEVEL + 8)
      LP.Look.Plate(d, 3, LP.Look.C.lime, LP.Look.C.black)
      dots[i] = d
    end
    d:SetSize(s == on and DOT_ON or DOT, s == on and DOT_ON or DOT)
    d:SetPoint("CENTER", UIParent, "BOTTOMLEFT", ux + s.dotX, uy + s.dotY)
    d:SetAlpha(s == on and 1 or 0.7)
    d:Show()
  end
  for i = #(list or {}) + 1, #dots do dots[i]:Hide() end
end

-- The spot of the icon that is close enough to stick to.
local function NearSpot(list, left, bottom)
  local w, h = Size()
  local x, y = left + w / 2 - UIParent:GetWidth() / 2, bottom + h / 2 - UIParent:GetHeight() / 2
  local best, dist = nil, SPOT_DIST
  for _, s in ipairs(list or {}) do
    local d = math.sqrt((s.x - x) ^ 2 + (s.y - y) ^ 2)
    if d < dist then best, dist = s, d end
  end
  if not best then return nil end
  return best, best.x + UIParent:GetWidth() / 2 - w / 2, best.y + UIParent:GetHeight() / 2 - h / 2
end

local function Hold()
  local area
  if target.together then together, area, words = target.together() end
  if not (together and area) then return end
  local w, h = Size()
  local left, bottom = handle:GetLeft(), handle:GetBottom()
  block = { area.left - left, left + w - area.right, bottom + h - area.top, area.bottom - bottom }
end

local function LetGo()
  together, block = nil, nil
  LP.Look.DragChip(nil)
  handle.all:Hide()
end

local function ShowBlock()
  if not block then return end
  handle.all:ClearAllPoints()
  handle.all:SetPoint("TOPLEFT", handle, "TOPLEFT", block[1] - 7, 7 - block[3])
  handle.all:SetPoint("BOTTOMRIGHT", handle, "BOTTOMRIGHT", 7 - block[2], block[4] - 7)
  local r, g, b = Accent()
  for _, e in ipairs(handle.all.edges) do e:SetVertexColor(r, g, b, 1) end
  handle.all:Show()
end

function Handles.Nudge(dx, dy)
  if not (handle and target and handle:GetLeft()) then return end
  local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
  local w, h = Size()
  Hold()
  local L, R, T, D = Pads()
  local x = math.max(-L, math.min(sw - w + R, handle:GetLeft() + dx))
  local y = math.max(-D, math.min(sh - h + T, handle:GetBottom() + dy))
  Store(x, y, true, "nudge")
  LetGo()
end

function Handles.Middle()
  if not (handle and target and handle:GetLeft()) then return end
  local w, h = Size()
  local L, R, T, D = Pads()
  Store((UIParent:GetWidth() - w + R - L) / 2, (UIParent:GetHeight() - h + T - D) / 2, true)
end

local function SetActive(on)
  active = on and true or false
  handle.pos:SetShown(active)
end

local function Edge(frame, p1, p2, horizontal)
  local line = frame:CreateTexture(nil, "BORDER")
  line:SetTexture(WHITE)
  line:SetPoint(p1, frame, p1, 0, 0)
  line:SetPoint(p2, frame, p2, 0, 0)
  if horizontal then line:SetHeight(1) else line:SetWidth(1) end
  return line
end

local function Edges(frame)
  return { Edge(frame, "TOPLEFT", "TOPRIGHT", true), Edge(frame, "BOTTOMLEFT", "BOTTOMRIGHT", true),
    Edge(frame, "TOPLEFT", "BOTTOMLEFT", false), Edge(frame, "TOPRIGHT", "BOTTOMRIGHT", false) }
end

local function Drop()
  if not handle:GetScript("OnUpdate") then return end
  handle:SetScript("OnUpdate", nil)
  ShowGuides(false)
  ShowDots(nil)
  if target and handle:GetLeft() then Store(handle:GetLeft(), handle:GetBottom(), true, handle.spot) end
  LetGo()
end

-- Follows the mouse until the button is up, once it moved this far. click: what to do when it did not move.
function Handles.Grab(slack, click)
  if not (handle and target and handle:GetLeft()) then return end
  SetActive(true)
  local scale = UIParent:GetEffectiveScale()
  local mx, my = GetCursorPosition()
  local grabX, grabY = mx / scale - handle:GetLeft(), my / scale - handle:GetBottom()
  local moved = false
  Hold()
  local list = not together and target.spots and target.spots() or nil
  handle.spot = nil
  handle:SetScript("OnUpdate", function(box)
    local cx, cy = GetCursorPosition()
    moved = moved or math.abs(cx - mx) + math.abs(cy - my) > slack
    if not IsMouseButtonDown("LeftButton") then
      if moved then return Drop() end
      box:SetScript("OnUpdate", nil)
      LetGo()
      if click then click() end
      return
    end
    if not moved then return end
    local x, y, onX, onY = Snap(cx / scale - grabX, cy / scale - grabY)
    local spot, sx, sy = NearSpot(list, cx / scale - grabX, cy / scale - grabY)
    if spot then x, y, onX, onY = sx, sy, false, false end
    handle.spot = spot
    ShowDots(list, spot)
    box:ClearAllPoints()
    box:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
    ShowBlock()
    if together then LP.Look.DragChip(words) end
    ShowGuides(true, onX, onY)
    Store(x, y, false, spot)
  end)
end

-- Tells the target how many times bigger it has to be than when you took the corner.
local function Resize(corner)
  local scale = UIParent:GetEffectiveScale()
  local mx, my = GetCursorPosition()
  local w, h = handle.box:GetWidth() - 6, handle.box:GetHeight() - 6
  local own = Display().anchorPoint or "CENTER"
  local fx, fy = (own:find("LEFT") or own:find("RIGHT")) and 1 or 2, (own:find("TOP") or own:find("BOTTOM")) and 1 or 2
  local mine, start = target, target.start()
  local kw, kh = 1, 1
  SetActive(true)
  corner:SetScript("OnUpdate", function(self)
    local up = not IsMouseButtonDown("LeftButton")
    if target ~= mine then return self:SetScript("OnUpdate", nil) end
    if not up then
      local cx, cy = GetCursorPosition()
      kw, kh = math.max(0.1, 1 + fx * (cx - mx) / scale / w), math.max(0.1, 1 + fy * (my - cy) / scale / h)
    else self:SetScript("OnUpdate", nil) end
    if kw == 1 and kh == 1 then return end
    target.grow(start, kw, kh, up)
  end)
end

local function BuildHandle()
  local h = CreateFrame("Frame", nil, UIParent)
  handle = h
  h:SetFrameStrata("MEDIUM")
  h:SetFrameLevel(LEVEL + 5)
  h:SetClampedToScreen(true)
  h:EnableMouse(true)
  h:Hide()
  h.box = CreateFrame("Frame", nil, h)
  h.box:SetAllPoints()
  h.edges = Edges(h.box)
  h.all = CreateFrame("Frame", nil, h)
  h.all.edges = Edges(h.all)
  h.all:Hide()
  h.label = LP.Look.Text(h, nil, "body")
  h.label:SetPoint("BOTTOM", h.box, "TOP", 0, 8)
  h.pos = LP.Look.Text(h, nil, "body", LP.Look.C.lime)
  h.pos:SetPoint("TOP", h.box, "BOTTOM", 0, -8)
  h.pos:Hide()
  h.corner = CreateFrame("Button", nil, h)
  h.corner:SetSize(16, 16)
  h.corner:SetPoint("CENTER", h.box, "BOTTOMRIGHT")
  h.corner:SetFrameLevel(LEVEL + 7)
  h.corner.knob = CreateFrame("Frame", nil, h.corner)
  h.corner.knob:SetPoint("CENTER")
  h.corner.knob:SetSize(9, 9)
  LP.Look.Plate(h.corner.knob, 3, LP.Look.C.lime, LP.Look.C.black)
  h.corner:SetScript("OnMouseDown", function(self, button) if button == "LeftButton" then Resize(self) end end)
  h.corner:SetScript("OnEnter", function(self) self.knob:SetSize(12, 12) end)
  h.corner:SetScript("OnLeave", function(self) self.knob:SetSize(9, 9) end)
  h:SetScript("OnMouseDown", function(_, button)
    if button == "RightButton" and target.menu then return target.menu(h.box) end
    if button ~= "LeftButton" then return end
    LP.Look.CloseMenu()
    if target.click then target.click() end
    Handles.Grab(3)
  end)
end

local function BuildSpot()
  local s = CreateFrame("Frame", nil, UIParent)
  s:SetFrameStrata("MEDIUM")
  s:SetFrameLevel(LEVEL)
  s:EnableMouse(true)
  s.edges = Edges(s)
  s.label = LP.Look.Text(s, nil, "body", LP.Look.C.lime)
  s.label:SetPoint("TOP", s, "BOTTOM", 0, -6)
  local function Hot(on)
    local r, g, b = Accent()
    for _, e in ipairs(s.edges) do e:SetVertexColor(r, g, b, 1) e:SetShown(on or s.picked) end
    s.label:SetShown(on and not LP.Look.MenuOpen())
  end
  s.Hot = Hot
  s:SetScript("OnEnter", function() Hot(true) end)
  s:SetScript("OnLeave", function() Hot(false) end)
  s:SetScript("OnMouseDown", function(_, button)
    if button == "RightButton" then s.menu(s) return Hot(true) end
    if button ~= "LeftButton" then return end
    LP.Look.CloseMenu()
    local more, picked, pick, toggle = IsModifierKeyDown(), s.picked, s.pick, s.toggle
    if picked and not s.along then
      if more then return toggle() end
      pick()
      return Handles.Grab(4)
    end
    if more and not picked then
      toggle()
      return Handles.Grab(4)
    elseif picked then
      return Handles.Grab(4, more and toggle or pick)
    end
    Hot(false)
    pick()
    Handles.Grab(4)
  end)
  s:SetScript("OnHide", function() Hot(false) end)
  Hot(false)
  return s
end

local spots, others = {}, nil

local function PlaceSpots()
  local n = 0
  for _, o in ipairs(others and others() or {}) do
    n = n + 1
    local s = spots[n] or BuildSpot()
    spots[n] = s
    local k = o.region:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local l, r, t, b = LP.Aura.Region.Bounds(o.region, true)
    s:ClearAllPoints()
    s:SetPoint("TOPLEFT", o.region, "CENTER", l * k - 3, t * k + 3)
    s:SetPoint("BOTTOMRIGHT", o.region, "CENTER", r * k + 3, b * k - 3)
    s.pick, s.toggle, s.picked, s.along, s.menu = o.pick, o.toggle, o.picked, o.along, o.menu
    s.label:SetText(o.name .. LP.Look.Hex("dim") .. "  " .. (o.picked and "Shift + click to let go" or "Shift + click to move together") .. "|r")
    s.Hot(s:IsShown() and s:IsMouseOver())
    s:Show()
  end
  for i = n + 1, #spots do spots[i]:Hide() end
  watch:SetShown(n > 0)
end

-- The other things on screen, that you can click to change those instead.
function Handles.SetOthers(list)
  if not watch then
    watch = CreateFrame("Frame", nil, UIParent)
    watch:Hide()
    local since = 0
    watch:SetScript("OnUpdate", function(_, elapsed)
      since = since + elapsed
      if since > 0.2 then since = 0 PlaceSpots() end
    end)
  end
  others = list
  PlaceSpots()
end

local STEPS = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
local propagate = false

local function Propagate(value)
  -- SetPropagateKeyboardInput is protected in combat.
  if propagate == value or InCombatLockdown() then return end
  propagate = value
  keys:SetPropagateKeyboardInput(value)
end

local function BuildKeys()
  keys = CreateFrame("Frame", nil, UIParent)
  keys:Hide()
  keys:SetScript("OnKeyDown", function(_, key)
    if InCombatLockdown() then return end
    local step = active and STEPS[key]
    if step and not IsControlKeyDown() and not IsAltKeyDown() then
      local n = IsShiftKeyDown() and 10 or 1
      Handles.Nudge(step[1] * n, step[2] * n)
      -- After the nudge: storing the place shows the handle again, which lets keys through.
      Propagate(false)
    else
      Propagate(true)
    end
  end)
  keys:RegisterEvent("PLAYER_REGEN_DISABLED")
  keys:RegisterEvent("PLAYER_REGEN_ENABLED")
  keys:SetScript("OnEvent", function(_, event)
    local fighting = event == "PLAYER_REGEN_DISABLED"
    keys:EnableKeyboard(keys:IsShown() and not fighting)
    if not fighting then Propagate(true) end
  end)
  local wasDown = false
  keys:SetScript("OnUpdate", function()
    local down = IsMouseButtonDown("LeftButton")
    if down and not wasDown and active and not handle.box:IsMouseOver() and not handle.corner:IsMouseOver() then SetActive(false) end
    wasDown = down
  end)
end

local DASH, GAP = 6, 4
local function Dashes(parent, vertical)
  local line = { parts = {} }
  local long = (vertical and UIParent:GetHeight() or UIParent:GetWidth()) or 1080
  local n = math.ceil(long * 1.5 / (DASH + GAP))
  local r, g, b = Accent()
  for i = 0, n - 1 do
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetTexture(WHITE)
    t:SetVertexColor(r, g, b)
    if vertical then
      t:SetSize(1, DASH)
      t:SetPoint("TOP", parent, "TOP", 0, -i * (DASH + GAP))
    else
      t:SetSize(DASH, 1)
      t:SetPoint("LEFT", parent, "LEFT", i * (DASH + GAP), 0)
    end
    line.parts[#line.parts + 1] = t
  end
  function line:SetAlpha(a) for _, t in ipairs(self.parts) do t:SetAlpha(a) end end
  return line
end

local function BuildGuides()
  guides = CreateFrame("Frame", nil, UIParent)
  guides:SetAllPoints(UIParent)
  guides:SetFrameStrata("MEDIUM")
  guides:SetFrameLevel(LEVEL - 1)
  guideV, guideH = Dashes(guides, true), Dashes(guides, false)
  ShowGuides(false)
end

-- Shows the handle on t, or takes it away. The same t again keeps it as it is, also while you drag.
function Handles.Show(t)
  if not t and not handle then return end
  if not handle then
    BuildHandle()
    BuildGuides()
    BuildKeys()
  end
  local same = t ~= nil and t == target
  target = t
  local on = t ~= nil
  local r, g, b = Accent()
  for _, e in ipairs(handle.edges) do e:SetVertexColor(r, g, b, 1) end
  handle.label:SetTextColor(r, g, b)
  keys:SetShown(on)
  keys:EnableKeyboard(on and not InCombatLockdown())
  if on and not same then Propagate(true) end
  handle:SetShown(on)
  if not same then
    handle:SetScript("OnUpdate", nil)
    ShowGuides(false)
    ShowDots(nil)
    LetGo()
    SetActive(false)
  end
  if on then PositionHandle() end
end

function Handles.IsShown()
  return handle ~= nil and handle:IsShown()
end
