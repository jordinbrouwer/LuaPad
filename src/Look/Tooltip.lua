local LP = LuaPad

local MAX_W, PAD = 260, 10
local frame, title, body

local function Build()
  local L = LP.Look
  frame = CreateFrame("Frame", "LuaPadKitTip", UIParent)
  frame:SetFrameStrata("TOOLTIP")
  frame:SetClampedToScreen(true)
  frame:Hide()
  L.Plate(frame, L.R_PANEL, L.C.field, L.C.line)
  title = L.Text(frame, "", "head", L.C.ink)
  title:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -PAD)
  body = L.Text(frame, "", "body", L.C.dim)
  body:SetWordWrap(true)
end

local Tip = {}
LP.Tooltip = Tip

local function FollowCursor()
  local x, y = GetCursorPosition()
  local scale = frame:GetEffectiveScale()
  frame:ClearAllPoints()
  frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / scale + 12, y / scale + 12)
end

local function Room(owner, side)
  local s = frame:GetEffectiveScale()
  if side == "left" then return (owner:GetLeft() or 0) * owner:GetEffectiveScale() / s end
  local win = LP.Screen and LP.Screen.frame
  if not (win and win:IsShown() and owner:IsMouseOver() and win:IsMouseOver()) then win = UIParent end
  return ((win:GetRight() or 0) * win:GetEffectiveScale() - (owner:GetRight() or 0) * owner:GetEffectiveScale()) / s
end

function Tip.Show(owner, anchor, titleText, ...)
  if not owner then return end
  if not frame then Build() end
  local bodyText = table.concat({ ... }, "\n")
  local hasTitle = titleText ~= nil and titleText ~= ""
  local hasBody = bodyText ~= ""
  if not hasTitle and not hasBody then return end
  frame.owner = owner
  local w, h = 0, PAD * 2
  title:SetShown(hasTitle)
  if hasTitle then
    title:SetWidth(0)
    title:SetText(titleText)
    w = title:GetStringWidth()
    h = h + title:GetStringHeight()
  end
  body:SetShown(hasBody)
  body:ClearAllPoints()
  if hasBody then
    body:SetWidth(0)
    body:SetText(bodyText)
    local bodyW = math.min(MAX_W, body:GetStringWidth())
    body:SetWidth(math.ceil(bodyW) + 1)
    w = math.max(w, bodyW)
    h = h + body:GetStringHeight() + (hasTitle and 4 or 0)
    if hasTitle then
      body:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    else
      body:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -PAD)
    end
  end
  frame:SetSize(math.ceil(w) + PAD * 2, math.ceil(h))
  frame:ClearAllPoints()
  if anchor == "OUT" then
    local win = LP.Screen and LP.Screen.frame
    local s, o = frame:GetEffectiveScale(), owner:GetEffectiveScale()
    local need = frame:GetWidth() + 12
    local top = (owner:GetTop() or 0) * o / s
    if win and win:IsShown() then
      local ws, us = win:GetEffectiveScale(), UIParent:GetEffectiveScale()
      local l, r = (win:GetLeft() or 0) * ws / s, (win:GetRight() or 0) * ws / s
      if r + need <= UIParent:GetWidth() * us / s then
        frame:SetScript("OnUpdate", nil)
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r + 8, top + PAD)
        return frame:Show()
      elseif l >= need then
        frame:SetScript("OnUpdate", nil)
        frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", l - 8, top + PAD)
        return frame:Show()
      end
    end
    anchor = "TOP"
  end
  frame:SetScript("OnUpdate", anchor == "CURSOR" and FollowCursor or nil)
  if anchor == "CURSOR" then
    FollowCursor()
  elseif anchor == "LEFT" then
    frame:SetPoint("BOTTOMRIGHT", owner, "TOPLEFT", -2, 2)
  elseif anchor == "BOTTOM" then
    frame:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
  elseif anchor == "TOP" then
    frame:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", 0, 2)
  elseif anchor == "SIDE" and Room(owner, "left") >= frame:GetWidth() + 20 then
    frame:SetPoint("TOPRIGHT", owner, "TOPLEFT", -18, 0)
  elseif Room(owner, "right") < frame:GetWidth() + 2 then
    frame:SetPoint("BOTTOMRIGHT", owner, "TOPRIGHT", 0, 2)
  else
    frame:SetPoint("BOTTOMLEFT", owner, "TOPRIGHT", 2, 2)
  end
  frame:Show()
end

function Tip.Hide(owner)
  if frame and (not owner or frame.owner == owner) then
    frame:Hide()
    frame.owner = nil
  end
end
