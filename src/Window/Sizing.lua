local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen

local WIDTH = { low = 456, wide = 590, tall = 556 }
local LEAST = { low = 410, wide = 410, tall = 450 }
local MOST = { low = 720, wide = 720, tall = 960 }
-- The same on every page, so the window doesn't jump.
local HEIGHT, LEAST_H = 420, 340

local function Place()
  LuaPadDB.win3 = type(LuaPadDB.win3) == "table" and LuaPadDB.win3 or {}
  return LuaPadDB.win3
end

function W.PaneMin() return LEAST[W.Mode()] or 0 end

local function ScreenSize(f)
  local k = f:GetScale()
  return UIParent:GetWidth() / k, UIParent:GetHeight() / k
end

local fromLeft

-- The corner under the list stays where it was put: the window opens to the other side and up, and moves only when that doesn't fit.
function W.PlaceWindow()
  local f = W.frame
  if not f or W.sizing then return end
  local mode, at = W.Mode(), Place()
  local sw, sh = ScreenSize(f)
  local list = W.ListWidth()
  local w = math.min(sw, list + W.EDGES + (mode == "slim" and 0 or math.max(LEAST[mode], math.min(MOST[mode], tonumber(at[mode]) or WIDTH[mode]))))
  local h = math.min(sh, math.max(LEAST_H, tonumber(at.height) or HEIGHT))
  f:ClearAllPoints()
  local bottom = math.max(0, math.min(sh - h, at.bottom or 14))
  local slim = W.ListSaved() + W.EDGES
  -- a page without the list keeps its side, so the window doesn't jump when you choose the other one there
  if not W.Alone() or fromLeft == nil then fromLeft = W.OpensRight() end
  if fromLeft then
    local left = at.left or sw - (at.right or 14) - slim
    f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", math.max(0, math.min(sw - w, left)), bottom)
  else
    local right = at.right or at.left and sw - at.left - slim or 14
    f:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -math.max(0, math.min(sw - w, right)), bottom)
  end
  f:SetSize(w, h)
  LP.PlaceToasts()
  W.PlaceBody()
end

function W.SaveSpot()
  local f, at = W.frame, Place()
  if not f:GetRight() then return end
  -- only this side is kept: the other one follows from how wide the list is by then
  if fromLeft then at.left, at.right = f:GetLeft(), nil
  else at.right, at.left = ScreenSize(f) - f:GetRight(), nil end
  at.bottom = f:GetBottom()
end

function W.SaveSize()
  local f, mode, at = W.frame, W.Mode(), Place()
  at.height = math.floor(f:GetHeight() + 0.5)
  if mode == "slim" then
    LuaPadDB.listW2 = math.floor(f:GetWidth() - W.EDGES + 0.5)
  else
    at[mode] = math.floor(f:GetWidth() - W.EDGES - W.ListWidth() + 0.5)
  end
end

function W.StepScale(dir)
  local def = LP.Prefs and LP.Prefs.Get("windowScale")
  if not def then return end
  local cur = LP.Setting("windowScale") or 100
  local at = 1
  for i, v in ipairs(def.values) do if v <= cur then at = i end end
  local v = def.values[math.max(1, math.min(#def.values, at + dir))]
  LP.Prefs.Put(def, v)
  if LP.Notice then LP.Notice("Window size", v .. "%", "info", 2) end
  return v
end

function W.BuildSizing(f)
  local glow = CreateFrame("Frame", nil, f)
  glow:SetAllPoints()
  glow:SetFrameLevel(f:GetFrameLevel() + 29)
  local bracket, stripe = K.Bracket(glow), K.Hair(glow, C.lime, "OVERLAY")
  stripe:Hide()
  local handles = {}
  local Light
  function Light(at)
    if LuaPadDB.locked2 then at = nil end
    local corner = at and #at > 6
    bracket:SetCorner(corner and at or nil)
    stripe:Hide()
    glow:SetScript("OnUpdate", at and function()
      if not W.sizing and not handles[at]:IsMouseOver() then return Light() end
      if not corner then K.StripeAt(stripe, f, at, K.R_PANEL) end
    end or nil)
  end
  local function LightUnderMouse()
    for side, b in pairs(handles) do if b:IsMouseOver() then return Light(side) end end
    Light()
  end
  -- Not f:StartSizing: that jumps on a scaled window and keeps growing when the button-up is missed.
  local sizer = CreateFrame("Frame", nil, f)
  sizer:Hide()
  local function Cursor()
    local x, y = GetCursorPosition()
    local k = f:GetEffectiveScale()
    return x / k, y / k
  end
  local function StopSize()
    if not W.sizing then return end
    sizer:Hide()
    LightUnderMouse()
    W.SaveSize()
    W.SaveSpot()
    W.sizing = false
    W.Relayout()
  end
  local function StartSize(side)
    if not f:GetLeft() then return end
    local maxW, sh = ScreenSize(f)
    local slim = W.Mode() == "slim"
    local minW, minH = slim and W.LIST_MIN + W.EDGES or W.PaneMin() + W.EDGES + W.ListWidth(), LEAST_H
    maxW = slim and W.LIST_MAX + W.EDGES or math.min(maxW, MOST[W.Mode()] + W.EDGES + W.ListWidth())
    local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
    local cx, cy = Cursor()
    W.sizing = true
    sizer:SetScript("OnUpdate", function()
      if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return StopSize() end
      local x, y = Cursor()
      local dx, dy = x - cx, y - cy
      local L, R, T, B = l, r, t, b
      if side:find("LEFT") then L = math.max(r - maxW, math.min(r - minW, l + dx)) end
      if side:find("RIGHT") then R = math.min(l + maxW, math.max(l + minW, r + dx)) end
      if side:find("TOP") then T = math.min(b + sh, math.max(b + minH, t + dy)) end
      if side:find("BOTTOM") then B = math.max(t - sh, math.min(t - minH, b + dy)) end
      f:ClearAllPoints()
      f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", L, T - sh)
      f:SetSize(R - L, T - B)
    end)
    sizer:Show()
  end
  local EDGE, CORNER = 6, 12
  for _, side in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT", "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
    local b = CreateFrame("Button", nil, f)
    b:SetFrameLevel(f:GetFrameLevel() + 30)
    handles[side] = b
    if #side > 6 then
      b:SetPoint(side)
      b:SetSize(CORNER, CORNER)
    elseif side == "TOP" or side == "BOTTOM" then
      b:SetPoint(side .. "LEFT", f, side .. "LEFT", CORNER, 0)
      b:SetPoint(side .. "RIGHT", f, side .. "RIGHT", -CORNER, 0)
      b:SetHeight(EDGE)
    else
      b:SetPoint("TOP" .. side, f, "TOP" .. side, 0, -CORNER)
      b:SetPoint("BOTTOM" .. side, f, "BOTTOM" .. side, 0, CORNER)
      b:SetWidth(EDGE)
    end
    b:SetScript("OnMouseDown", function(_, button)
      if button == "LeftButton" and not LuaPadDB.locked2 then StartSize(side) end
    end)
    b:SetScript("OnMouseUp", StopSize)
    b:SetScript("OnEnter", function() if not W.sizing then Light(side) end end)
    b:SetScript("OnLeave", function() if not W.sizing then Light() end end)
  end
  local pending
  f:SetScript("OnSizeChanged", function()
    if pending then return end
    pending = true
    C_Timer.After(0, function() pending = false W.Relayout() end)
  end)
  f:HookScript("OnHide", function() StopSize() Light() K.CloseMenu() end)
end
