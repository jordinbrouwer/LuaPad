local LP = LuaPad
local K = LP.Look
local C = LP.Look.C

-- Walks over every button and box with Tab. A green edge shows where you are, Enter clicks it.
local Focus = {}
K.Focus = Focus
local ARC = "Interface\\AddOns\\LuaPad\\Media\\Round\\arc.tga"
local CORNERS = { { "TOPLEFT", 0, 1, 0, 1 }, { "TOPRIGHT", 1, 0, 0, 1 }, { "BOTTOMLEFT", 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, 0, 1, 0 } }
local SAME_LINE, WIDE = 8, 150
local modals = {}
local ring, catcher, at, place, row

-- While f is open, Tab stays inside it.
function Focus.Modal(f) modals[#modals + 1] = f end

local function Root()
  for i = #modals, 1, -1 do if modals[i]:IsVisible() then return modals[i] end end
  local f = LP.Screen and LP.Screen.frame
  return f and f:IsVisible() and f or nil
end

local function Stops(f)
  if f.tabStop then return true end
  return f:GetObjectType() == "Button" and f:IsMouseEnabled() and (f.Nudge or f:GetScript("OnClick")) and (f:GetWidth() or 0) > 1
end

-- A scroll page or a frame with tabGroup is one block: everything in it comes before what is next to it.
local function Collect(f, out)
  for _, x in ipairs({ f:GetChildren() }) do
    if x:IsVisible() and x:GetTop() then
      if x:GetObjectType() == "ScrollFrame" or x.tabGroup then
        local group = {}
        Collect(x, group)
        if #group > 0 then out[#out + 1] = { y = x.tabLast and -1e5 or x:GetTop() - 12, x = x:GetLeft(), group = group } end
      else
        if Stops(x) then out[#out + 1] = { y = (x:GetTop() + x:GetBottom()) / 2, x = x:GetLeft(), f = x } end
        Collect(x, out)
      end
    end
  end
end

local function Flat(list, out)
  table.sort(list, function(a, b) return a.y > b.y end)
  local line, top = 0, nil
  for _, it in ipairs(list) do
    if not top or top - it.y > SAME_LINE then line, top = line + 1, it.y end
    it.line = line
  end
  table.sort(list, function(a, b) if a.line ~= b.line then return a.line < b.line end return a.x < b.x end)
  for _, it in ipairs(list) do if it.group then Flat(it.group, out) else out[#out + 1] = it.f end end
  return out
end

local function All(root)
  local list = {}
  Collect(root, list)
  return Flat(list, {})
end

local function Leave(f)
  local leave = f:GetScript("OnLeave")
  if leave then pcall(leave, f) end
  if f.Hot then f:Hot(false) end
  LP.Tooltip.Hide(f)
end

-- to: where it goes next. A row stays lit while you are on a button in it, or that button would hide.
function Focus.Clear(to)
  local f, inside = at, type(to) == "table" and to:GetParent() or nil
  at = nil
  if f and f ~= inside then Leave(f) end
  if row and row ~= inside and row ~= f then Leave(row) end
  row = inside and (inside == f or inside == row) and inside or nil
  if ring then ring:Hide() catcher:Hide() end
end

-- The button with the green edge, or nil.
function Focus.At() return at and at:IsVisible() and at or nil end

local function Click()
  local f = Focus.At()
  if not f then Focus.Clear() return false end
  if not f.Nudge then f:Click() end
  if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then Focus.Clear() end
  return true
end

local function Keys(_, key)
  if IsControlKeyDown() then return false end
  local root = Root()
  -- The mouse left the window: the keys are for the game again.
  if root and root == (LP.Screen and LP.Screen.frame) and not root:IsMouseOver() then Focus.Clear() return false end
  if key == "TAB" then return Focus.Step(IsShiftKeyDown() and -1 or 1) end
  if key == "ENTER" or key == "SPACE" then return Click() end
  local f = Focus.At()
  if f and f.Nudge and (key == "LEFT" or key == "RIGHT") then f.Nudge(key == "LEFT" and -1 or 1) return true end
  return false
end

local function Build()
  catcher = CreateFrame("Frame", nil, UIParent)
  catcher:SetFrameStrata("FULLSCREEN")
  catcher:Hide()
  K.OnEscape(catcher, function() Focus.Clear() end, Keys)
  catcher:RegisterEvent("GLOBAL_MOUSE_DOWN")
  catcher:SetScript("OnEvent", function() if at then Focus.Clear() end end)
  ring = CreateFrame("Frame", nil, UIParent)
  ring:Hide()
  for i, c in ipairs(CORNERS) do
    local t = ring:CreateTexture(nil, "OVERLAY")
    t:SetTexture(ARC)
    t:SetTexCoord(c[2], c[3], c[4], c[5])
    t:SetPoint(c[1])
    K.Paint(t, C.lime)
    ring[i] = t
  end
  local function Line(from, to, flat)
    local t = K.Hair(ring, C.lime, "OVERLAY")
    t:SetPoint(CORNERS[from][1], ring[from], flat and "TOPRIGHT" or "BOTTOMLEFT")
    if flat then t:SetHeight(2) else t:SetWidth(2) end
    return t, ring[to]
  end
  local t, to = Line(1, 2, true) t:SetPoint("TOPRIGHT", to, "TOPLEFT")
  t, to = Line(1, 3) t:SetPoint("BOTTOMLEFT", to, "TOPLEFT")
  t = K.Hair(ring, C.lime, "OVERLAY") t:SetHeight(2)
  t:SetPoint("BOTTOMLEFT", ring[3], "BOTTOMRIGHT") t:SetPoint("BOTTOMRIGHT", ring[4], "BOTTOMLEFT")
  t = K.Hair(ring, C.lime, "OVERLAY") t:SetWidth(2)
  t:SetPoint("TOPRIGHT", ring[2], "BOTTOMRIGHT") t:SetPoint("BOTTOMRIGHT", ring[4], "TOPRIGHT")
  ring:SetScript("OnHide", function() if at and not Root() then Focus.Clear() end end)
end

local function Show(f)
  if not ring then Build() end
  at = f
  local out = f:GetWidth() > WIDE and 0 or 2
  ring:SetParent(f)
  ring:SetFrameLevel(f:GetFrameLevel() + 8)
  ring:ClearAllPoints()
  ring:SetPoint("TOPLEFT", -out, out) ring:SetPoint("BOTTOMRIGHT", out, -out)
  local r = math.floor(math.min(K.R_PANEL, (f:GetHeight() + 2 * out) / 2, (f:GetWidth() + 2 * out) / 2))
  for i = 1, 4 do ring[i]:SetSize(r, r) end
  ring:Show()
  catcher:Show()
  local enter = f:GetScript("OnEnter")
  if enter then pcall(enter, f) end
  if f.Hot then f:Hot(true) end
  if f.ShowTip then f:ShowTip() end
end

local function ScrollTo(f)
  local s = f:GetParent()
  while s and s:GetObjectType() ~= "ScrollFrame" do s = s:GetParent() end
  if not s or f.multi then return end
  local up, down = f:GetTop() + 8 - s:GetTop(), s:GetBottom() - f:GetBottom() + 8
  local by = up > 0 and -up or down > 0 and down or 0
  if by == 0 then return end
  s:SetVerticalScroll(math.max(0, (s:GetVerticalScroll() or 0) + by))
  if s.Update then s:Update() end
end

-- by: 1 or -1.
function Focus.Step(by)
  local root = Root()
  if not root then Focus.Clear() return false end
  local typing = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  local from = typing and typing.tabStop and typing or nil
  local cur = from or Focus.At()
  if from then
    for i, f in ipairs(All(root)) do if f == from then place = i end end
    from:ClearFocus()
  end
  local list = All(root)
  if #list == 0 then return false end
  local i
  for n, f in ipairs(list) do if f == cur then i = n end end
  -- What had the edge is gone: go on from the same place.
  if not i then i = (at or from) and place and (by > 0 and place - 1 or place) or by > 0 and 0 or #list + 1 end
  place = (i + by - 1) % #list + 1
  local f = list[place]
  Focus.Clear(f)
  ScrollTo(f)
  if f.tabStop then
    f:SetFocus()
    if not f.multi then f:HighlightText() end
  else
    if typing and typing:HasFocus() then typing:ClearFocus() end
    Show(f)
  end
  return true
end

function Focus.FromBox() if not IsControlKeyDown() then Focus.Step(IsShiftKeyDown() and -1 or 1) end end
