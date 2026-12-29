local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen

W.TOP_H = 32
local bell, gear

function W.RefreshNotices()
  if not bell then return end
  local n, color = W.ProblemCount(true)
  gear:SetBadge(n > 0 and color or nil)
  gear:SetActive(W.currentName == "settings")
  bell:SetShown(#(LP.NoticeLog or {}) > 0)
  bell:SetBadge((LP.NoticeUnread or 0) > 0 and C.lime or nil)
  W.RefreshBar()
end

function W.BuildTopBar(f)
  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", 1, -1) bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(W.TOP_H - 1)
  bar.tabGroup, bar.tabLast = true, true
  local fill = K.Round(bar, K.R_PANEL - 1, C.stage)
  fill:Square("BOTTOMLEFT", true) fill:Square("BOTTOMRIGHT", true)
  local line = K.Hair(bar, C.line)
  line:SetPoint("BOTTOMLEFT") line:SetPoint("BOTTOMRIGHT") line:SetHeight(1)
  local logo = K.Logo(bar)
  logo:SetPoint("LEFT", 11, 0)
  local name = K.Text(bar, "LuaPad", "head")
  name:SetPoint("LEFT", logo, "RIGHT", 8, 0)
  local prev
  local function Add(...)
    local b = K.IconButton(bar, ...)
    b.tipAt = "BOTTOM"
    b.forceIcon = true b:Arrange()
    if prev then b:SetPoint("RIGHT", prev, "LEFT", -2, 0) else b:SetPoint("RIGHT", -7, 0) end
    prev = b
    return b
  end
  Add("close", "", function() f:Hide() end, "Close LuaPad", "Esc")
  gear = Add("sliders", "Settings", function() if W.currentName == "settings" then W.OpenSelected() else W.Show("settings") end end)
  bell = Add("bell", "Messages", function(self) W.NoticesMenu(self) end)
end
