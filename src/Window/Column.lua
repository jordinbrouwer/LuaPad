local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen

local PAD, GAP, TOP = 12, 10, 10
local LIST_W = 216
W.LIST_MIN, W.LIST_MAX = 196, 360
W.EDGES, W.GAP = 2 * PAD, GAP

function W.ListSaved() return math.floor(math.max(W.LIST_MIN, math.min(LuaPadDB and LuaPadDB.listW2 or LIST_W, W.LIST_MAX))) end

function W.ListWidth()
  if W.Alone() then return 0 end
  if W.sizing and W.Mode() == "slim" then return W.frame:GetWidth() - W.EDGES end
  return W.ListSaved()
end

-- The list stays where it is; a snippet opens on this side of it.
function W.OpensRight() return LP.Setting("openSide") == "right" end

-- The strip along the bottom of the list, from the line next to it to the edge of the window.
function W.DockWidth()
  if W.Alone() then return W.frame:GetWidth() - 2 end
  return W.ListWidth() + PAD + (W.Mode() == "slim" and PAD or GAP) - 2
end

function W.PlaceBody()
  local list, body, alone = W.list, W.body, W.Alone()
  list:SetShown(not alone) body.line:SetShown(not alone) W.split:SetShown(not alone)
  if not alone then list:SetWidth(W.ListWidth()) end
  local right = W.OpensRight()
  local side, far, dir = right and "LEFT" or "RIGHT", right and "RIGHT" or "LEFT", right and 1 or -1
  list:ClearAllPoints()
  list:SetPoint("TOP" .. side, dir * PAD, -W.TOP_H - TOP)
  list:SetPoint("BOTTOM" .. side, dir * PAD, PAD)
  body.line:ClearAllPoints()
  local x = right and GAP - 1 or -GAP
  body.line:SetPoint("TOPLEFT", list, "TOP" .. far, x, TOP)
  body.line:SetPoint("BOTTOMLEFT", list, "BOTTOM" .. far, x, 1 - PAD)
  W.split:ClearAllPoints()
  W.split:SetPoint("TOPLEFT", list, "TOP" .. far, x - 3, TOP)
  W.split:SetPoint("BOTTOMLEFT", list, "BOTTOM" .. far, x - 3, 1 - PAD)
  body:SetShown(W.Mode() ~= "slim")
  body:ClearAllPoints()
  if alone then
    body:SetPoint("TOPLEFT", 20, -W.TOP_H - TOP)
    body:SetPoint("BOTTOMRIGHT", -20, PAD + LP.NoticeRoom())
  else
    body:SetPoint("TOP" .. far, -dir * 20, -W.TOP_H - TOP)
    body:SetPoint("BOTTOM" .. side, list, "BOTTOM" .. far, dir * (GAP + 14), 0)
  end
end

function W.BuildColumn(f)
  local list = CreateFrame("Frame", nil, f)
  list:SetWidth(W.ListWidth())
  W.list = list
  list.tabGroup = true
  local body = CreateFrame("Frame", nil, f)
  body.line = K.Hair(body, C.line)
  body.line:SetWidth(1)
  K.FadeIn(body)
  W.body = body
  body.tabGroup = true
end

function W.BuildSplit(f, list)
  local split = CreateFrame("Button", nil, W.body)
  W.split = split
  split:SetWidth(7)
  split:SetFrameLevel(f:GetFrameLevel() + 25)
  local onLine = CreateFrame("Frame", nil, split)
  onLine:SetPoint("TOPLEFT", 3, 0) onLine:SetPoint("BOTTOMLEFT", 3, 0)
  onLine:SetWidth(2)
  split.bar = K.Hair(split, C.lime, "OVERLAY")
  split.bar:Hide()
  local function Follow(self)
    if self.drag then
      local x, right, left = GetCursorPosition() / (f:GetEffectiveScale() or 1), list:GetRight(), list:GetLeft()
      if right then
        local most = f:GetWidth() - W.EDGES - W.PaneMin()
        local wide = W.OpensRight() and x - left - GAP or right - x - GAP
        LuaPadDB.listW2 = math.floor(math.max(W.LIST_MIN, math.min(most, W.LIST_MAX, wide)) + 0.5)
        list:SetWidth(W.ListWidth())
      end
    end
    K.StripeAt(self.bar, onLine, "LEFT", 0)
  end
  local function Rest(self) self:SetScript("OnUpdate", nil) self.bar:Hide() end
  split:SetScript("OnEnter", function(self) self:SetScript("OnUpdate", Follow) end)
  split:SetScript("OnLeave", function(self) if not self.drag then Rest(self) end end)
  split:SetScript("OnHide", function(self) self.drag = false Rest(self) end)
  split:SetScript("OnMouseDown", function(self, button) if button == "LeftButton" then self.drag = true end end)
  split:SetScript("OnMouseUp", function(self)
    if not self.drag then return end
    self.drag = false
    if not self:IsMouseOver() then Rest(self) end
    W.SaveSize()
    W.Relayout()
  end)
  split:SetScript("OnDoubleClick", function() LuaPadDB.listW2 = nil W.Relayout() end)
end
