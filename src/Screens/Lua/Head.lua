local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local App = LP.App
local L = LP.LuaScreen

function L.RefreshCPU()
  local usage = LP.UsageText and LP.UsageText(L.snippet)
  local st = LP.State[L.snippet.id]
  local busy = usage and st and st.ms and st.ms >= (LP.HEAVY_MS or 10)
  L.head.cpu:SetText(busy and (usage .. " \194\183 busy") or "")
  L.head.cpu:SetTextColor(C.amber[1], C.amber[2], C.amber[3])
end

local function RevertText()
  local lines = App.RevertSummary and L.snippet and App.RevertSummary(L.snippet)
  return type(lines) == "table" and #lines > 0 and table.concat(lines, "\n") or "Goes back to your last save."
end

local function Revert()
  L.snippet.draft = nil
  L.CE().Revert(L.snippet.id, L.snippet.code or "")
  App.Refresh()
end

local function MoreMenu(self)
  local rule = L.IsRule()
  local dirty = not rule and L.snippet.draft ~= nil
  local usage = LP.UsageText and LP.UsageText(L.snippet)
  local items = {}
  if dirty then items[#items + 1] = { text = "Undo all", icon = "undo", sub = RevertText(), onClick = Revert } end
  if not rule then
    items[#items + 1] = { text = "Add code", icon = "code", sub = L.InsertItems(self) }
    local view = L.TabItems()
    if not K.Simple() then
      table.insert(view, 1, { text = "Reference  " .. K.Hex("dim") .. "F1|r", on = L.RefOpen(), onClick = function() L.ToggleRef() end })
    end
    if #view > 0 then items[#items + 1] = { text = "View", icon = "eye", sub = view } end
  end
  if usage then items[#items + 1] = { text = "Uses " .. usage, icon = "health", dim = true } end
  if #items > 0 then items[#items + 1] = { separator = true } end
  W.SnippetMenu(self, L.snippet, items)
end

function L.BuildHead()
  L.head = CreateFrame("Frame", nil, L.root)
  L.head:SetHeight(26)
  L.head:SetPoint("TOPLEFT") L.head:SetPoint("TOPRIGHT")
  L.head.name = K.Text(L.head, "", "h")
  L.head.icon = LP.IconPicker.Button(L.head, function() return L.snippet end)
  L.head.icon:SetPoint("LEFT")
  local nameBtn = CreateFrame("Button", nil, L.head)
  nameBtn:SetAllPoints(L.head.name)
  L.head.rename = W.RenameBar(L.head, function() return L.snippet and L.snippet.name end, function(v) if L.snippet then App.Rename(L.snippet, v) end end)
  nameBtn:SetScript("OnDoubleClick", function() W.screens.lua.Rename() end)
  L.head.switch = K.Switch(L.head, function() return L.snippet and L.snippet.enabled end, function(v) App.SetEnabled(L.snippet, v) end, true)
  L.head.more = K.IconButton(L.head, "dots", "More", MoreMenu, "Add code, share, delete and more")
  L.head.more.forceIcon = true L.head.more:Arrange()
  L.head.done = K.Button(L.head, "Done", function()
    if L.IsRule() then W.Show("rule", L.snippet) else App.Done(L.snippet) end
  end, "on")
  K.Tip(L.head.done, function() return L.IsRule() and "Back to the steps" or App.IsDirty(L.snippet) and "Save it and go back to the list" or "Back to the list" end)
  L.head.done:SetPoint("RIGHT", -K.HEAD_R, 0)
  L.head.more:SetPoint("RIGHT", L.head.done, "LEFT", -6, 0)
  L.head.switch:SetPoint("RIGHT", L.head.more, "LEFT", -8, 0)
  L.head.steps = W.BackButton(L.head, function() W.Show("rule", L.snippet) end, L.head.name)
  local function Running() local st = L.snippet and LP.State[L.snippet.id] return st and st.testRun and st.running end
  L.head.run = K.Button(L.head, "Run once", function()
    local st = LP.State[L.snippet.id]
    if st and st.testRun and st.running then LP.StopTest(L.snippet.id)
    else
      local t0 = debugprofilestop and debugprofilestop()
      local ok = LP.RunOnce(L.snippet.id, (not L.IsRule()) and L.CE().GetCode() or nil)
      local ms = t0 and debugprofilestop() - t0
      L.ranMsg = ok and { text = "Ran, no errors" .. (ms and (" \194\183 %d ms"):format(math.floor(ms + 0.5)) or ""), at = GetTime(), id = L.snippet.id } or nil
      if ok and C_Timer then C_Timer.After(4, function() if L.root:IsVisible() then W.screens.lua.Refresh() end end) end
    end
    App.Refresh()
  end, "on")
  L.head.run:SetPoint("RIGHT", L.head.switch, "LEFT", -8, 0)
  L.head.save = K.Button(L.head, "Save", function() App.Save(L.snippet, (not L.IsRule()) and L.CE().GetCode() or nil) end, "on")
  L.head.save:SetPoint("RIGHT", L.head.run, "LEFT", -8, 0)
  K.Tip(L.head.save, "Save", "Ctrl S", RevertText)
  K.Tip(nameBtn, "Double-click to rename", nil, function() return L.snippet and L.snippet.draft and "Not saved" or nil end)
  L.head.cpu = K.Text(L.head, "", "body", C.amber)
  L.head.cpu:SetPoint("LEFT", L.head.name, "RIGHT", 12, -1)
  L.head.Running = Running
end

function L.RefreshHead()
  L.head.name:SetText(L.snippet.name or "")
  L.head.switch:Refresh()
  local rule = L.IsRule()
  L.head.steps:Put(rule)
  L.head.icon:SetShown(not rule)
  L.head.icon:Refresh()
  if not rule then L.head.name:SetPoint("LEFT", L.head, "TOPLEFT", 32, -13) end
  local dirty = not rule and L.snippet.draft ~= nil
  L.head.save:SetShown(dirty)
  L.head.run:SetText(L.head.Running() and "Stop" or "Run once")
  L.head.run:SetStyle(dirty and "btn" or "on")
  L.head.name:SetWidth(0)
  local room = (L.head:GetWidth() or 400) - K.HEAD_R - L.head.done:GetWidth() - 24 - 42 - 34 - L.head.run:GetWidth() - (dirty and L.head.save:GetWidth() + 8 or 0) - (rule and 16 or 32) - 14
  L.head.name:SetWidth(math.min(math.ceil(L.head.name:GetStringWidth()) + 1, math.max(60, room)))
  L.RefreshCPU()
end
