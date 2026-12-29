local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local App = LP.App
local List = LP.List

local function PickedList()
  local out = {}
  for _, x in ipairs(LuaPadDB.snippets) do if List.picked[x] then out[#out + 1] = x end end
  return out
end

local function MoveItems(chosen)
  local items = {}
  local function to(text, icon, name)
    items[#items + 1] = { text = text, icon = icon, onClick = function()
      if name == true then return W.NewGroup(chosen) end
      for _, x in ipairs(chosen) do x.folder = name end
      wipe(List.picked) LP.ReevaluateLoads() App.Refresh()
    end }
  end
  for _, g in ipairs(LP.Groups()) do to(g.name, "layers", g.name) end
  to("New group", "plus", true)
  to("Take out of the group", "close", nil)
  return items
end

local function DeleteItems(chosen)
  return { { text = "Move " .. #chosen .. " to the trash", icon = "trash", onClick = function() List.BarAction("delete") end } }
end

function W.PickedMenu(anchorFrame)
  local chosen = PickedList()
  if #chosen == 1 then return W.SnippetMenu(anchorFrame, chosen[1]) end
  local allOn = true
  for _, x in ipairs(chosen) do if not x.enabled then allOn = false end end
  K.Menu(anchorFrame, {
    { text = #chosen .. " selected", dim = true, icon = "blank", keep = true },
    { separator = true },
    { text = allOn and "Turn off" or "Turn on", icon = "eye", onClick = function() List.BarAction("toggle") end },
    { text = "Put in a group", icon = "layers", sub = MoveItems(chosen) },
    { text = "Export", icon = "share", onClick = function() List.BarAction("export") end },
    { text = "Delete", icon = "trash", sub = DeleteItems(chosen) },
    { text = "Select nothing", icon = "close", onClick = function() wipe(List.picked) W.RefreshList() end },
  }, 180)
end

function List.BarAction(what, anchorFrame)
  local chosen = PickedList()
  if what == "none" then wipe(List.picked) return W.RefreshList() end
  if what == "move" then return K.Menu(anchorFrame, MoveItems(chosen), 160, "above") end
  if what == "ask" then return K.Menu(anchorFrame, DeleteItems(chosen), 160, "above") end
  if what == "export" then return W.ExportList(chosen) end
  if what == "toggle" then
    what = "off"
    for _, x in ipairs(chosen) do if not x.enabled then what = "on" end end
  end
  wipe(List.picked)
  local gone = {}
  for _, x in ipairs(chosen) do
    if what == "delete" then local index, wasOn = App.Delete(x, true) gone[#gone + 1] = { x, index, wasOn }
    elseif (x.enabled and true or false) ~= (what == "on") then App.SetEnabled(x, what == "on") end
  end
  if #gone > 0 and LP.Notice then
    LP.Notice(#gone .. " moved to Trash", nil, "trash", 6, function()
      for i = #gone, 1, -1 do App.Undelete(gone[i][1], gone[i][2], gone[i][3]) end
    end, "Undo")
  end
  W.RefreshList()
end
local BAR_H = 38
function List.ScrollBottom()
  local picked = List.bar and List.bar:IsShown()
  local taken = LP.NoticeRoom() + (picked and BAR_H or 0)
  return math.max(List.HasFoot() and 34 or 0, taken > 0 and taken + 6 or 0)
end
local bottomNow, roomNow

function W.RefreshBar()
  if not List.bar then return end
  if W.Alone() then
    if roomNow ~= LP.NoticeRoom() then
      roomNow = LP.NoticeRoom()
      W.PlaceBody()
      if W.current.Layout then W.current.Layout() end
    end
    return
  end
  local bar, n = List.bar, #PickedList()
  bar:SetShown(n > 0)
  bar.count:SetText(LP.Look.Hex("lime") .. n .. "|r selected")
  local room, slim = LP.NoticeRoom(), W.Mode() == "slim"
  bar:SetWidth(W.DockWidth())
  local right = W.OpensRight()
  bar:ClearAllPoints()
  bar:SetPoint(right and "BOTTOMLEFT" or "BOTTOMRIGHT", W.frame, right and "BOTTOMLEFT" or "BOTTOMRIGHT", right and 1 or -1, room > 0 and room + 13 or 1)
  bar.shape:Square(right and "BOTTOMLEFT" or "BOTTOMRIGHT", room > 0) bar.shape:Square(right and "BOTTOMRIGHT" or "BOTTOMLEFT", room > 0 or not slim)
  if bottomNow ~= List.ScrollBottom() then
    bottomNow = List.ScrollBottom()
    List.scroll:SetPoint("BOTTOMRIGHT", List.frame, "BOTTOMRIGHT", 0, bottomNow)
  end
end

-- Sits where the buttons at the bottom are, as long as snippets are selected.
function List.BuildBar(parent)
  local bar = CreateFrame("Frame", nil, parent)
  List.bar = bar
  bar:SetHeight(BAR_H)
  bar:SetFrameLevel(parent:GetFrameLevel() + 20)
  bar:EnableMouse(true)
  bar.shape = K.Round(bar, K.R_PANEL - 1, C.itemOn)
  bar.shape:Square("TOPLEFT", true) bar.shape:Square("TOPRIGHT", true)
  local top = K.Hair(bar, C.lime, "OVERLAY")
  top:SetPoint("TOPLEFT") top:SetPoint("TOPRIGHT") top:SetHeight(2)
  bar.count = K.Text(bar, "")
  bar.count:SetPoint("LEFT", 14, 0)
  local prev
  for _, it in ipairs({ { "none", "close", "Select nothing" }, { "ask", "trash", "Delete", "red" }, { "export", "share", "Export" },
    { "move", "layers", "Put in a group" }, { "toggle", "eye", "Turn on or off" } }) do
    local b = K.IconButton(bar, it[2], "", function(self) List.BarAction(it[1], self) end, it[3], nil, it[4])
    b.forceIcon = true b:Arrange()
    if prev then b:SetPoint("RIGHT", prev, "LEFT") else b:SetPoint("RIGHT", -7, 0) end
    prev, bar[it[1]] = b, b
  end
  bar:Hide()
end
