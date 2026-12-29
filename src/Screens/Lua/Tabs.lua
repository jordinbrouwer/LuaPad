local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local L = LP.LuaScreen

local function TabFilled()
  local l = type(L.snippet.load) == "table" and L.snippet.load or {}
  local counts = { vars = #LP.ScanOptions(L.snippet.draft or L.snippet.code or ""), watch = #((LP.State[L.snippet.id] or {}).watchOrder or {}) }
  return {
    code = true,
    load = ((l.chars and next(l.chars)) or (l.classes and next(l.classes)) or l.where or l.combat) and true or false,
    vars = counts.vars > 0, watch = counts.watch > 0,
    notes = (L.snippet.note or "") ~= "",
  }, counts
end

local function OpenTab(which)
  L.tab = which
  W.screens.lua.Refresh()
  if L.tab == "notes" then
    for _, form in pairs(L.forms) do if form:IsShown() and form.rows[1].control.edit then form.rows[1].control.edit:SetFocus() end end
  end
end

function L.TabItems()
  local filled, items = TabFilled(), {}
  for _, t in ipairs(L.TABS) do
    if not filled[t[1]] and t[1] ~= L.tab then items[#items + 1] = { text = t[2], sub = t[3], onClick = function() OpenTab(t[1]) end } end
  end
  return items
end

function L.RefreshTabs()
  local x = 0
  local filled, counts = TabFilled()
  local hidden, shown = 0, 0
  for _, b in ipairs(L.tabs.words) do
    local show = (not L.IsRule() or b.value == "code") and (filled[b.value] or b.value == L.tab)
    if not L.IsRule() and not show then hidden = hidden + 1 end
    b:SetShown(show)
    if b.dot then b.dot:SetShown(show and filled.load) end
    if show then
      shown = shown + 1
      local n = counts[b.value]
      b:SetText(b.word .. ((n and n > 0) and (" " .. n) or ""))
      b:SetStyle(b.value == L.tab and "lime" or "quiet")
      b:ClearAllPoints()
      b:SetPoint("LEFT", L.tabs, "LEFT", x, 0)
      x = x + b:GetWidth() + 12
      if b.dot and filled.load then x = x + 6 end
    end
  end
  local extra = not L.IsRule() and L.tab ~= "code" and not filled[L.tab]
  L.tabs.close:SetShown(extra)
  L.tabs.close:ClearAllPoints()
  L.tabs.close:SetPoint("LEFT", L.tabs, "LEFT", x - 12, 0)
  if extra then x = x + 12 end
  L.tabs.more:SetShown(hidden > 0)
  L.tabs.more:ClearAllPoints()
  L.tabs.more:SetPoint("LEFT", L.tabs, "LEFT", x - 6, 0)
  L.tabs:SetShown(shown > 1)
end

function L.BuildTabs(frame)
  L.tabs = CreateFrame("Frame", nil, frame)
  L.tabs:SetHeight(K.CTRL_H)
  L.tabs.words = {}
  for i, t in ipairs(L.TABS) do
    local b = K.Button(L.tabs, t[2], function() OpenTab(t[1]) end, "quiet")
    b.value, b.word = t[1], t[2]
    L.tabs.words[i] = b
    if t[1] == "load" then
      b.dot = K.Dot(b, C.lime)
      b.dot:SetPoint("LEFT", b, "RIGHT", 2, 0)
      b.dot:Hide()
    end
  end
  L.tabs.more = K.IconButton(L.tabs, "plus", "", function(self) K.Menu(self, L.TabItems(), 200) end, "Show another tab")
  L.tabs.more.forceIcon = true L.tabs.more:Arrange()
  L.tabs.close = K.IconButton(L.tabs, "close", "", function() L.tab = "code" L.Layout() end, "Close this empty tab")
  L.tabs.close.forceIcon = true L.tabs.close:Arrange()
  L.tabs.line = K.Hair(L.tabs)
  L.tabs.line:SetHeight(1)
  L.tabs.line:SetPoint("BOTTOMLEFT", 0, -4) L.tabs.line:SetPoint("BOTTOMRIGHT", 0, -4)
end
