local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local App = LP.App
local UI = LP.UI
local group, bar

local function Snippets() return LP.Group(group) and LP.GroupSnippets(group) or {} end
local function Count()
  local n = #Snippets()
  return n == 0 and "Nothing in it yet" or n == 1 and "1 snippet" or n .. " snippets"
end

local function AddItems()
  local items = { { text = "New snippet", icon = "plus", onClick = function() W.Show("new", group) end } }
  for _, s in ipairs(LuaPadDB.snippets) do
    if s.folder ~= group then
      if #items == 1 then items[2] = { separator = true } end
      items[#items + 1] = { text = s.name or "Untitled", icon = "blank", onClick = function()
        s.folder = group
        LP.ReevaluateLoads() App.Refresh()
      end }
    end
  end
  return items
end

local function Rename(new)
  bar:Open(new and {
    made = function() new.made(group) end,
    cancel = function() LP.RemoveGroup(group) W.Show("list") end,
  })
end

local MORE = {
  { text = "Rename", icon = "text", onClick = function() Rename() end },
  { text = "Export", icon = "share", onClick = function() W.Show("import", { text = LP.Share and LP.Share.ExportGroup(group) or "" }) end },
  { separator = true },
  { text = "Remove the group", icon = "trash", sub = "Your snippets stay in the list", onClick = function() LP.RemoveGroup(group) W.Home() end },
}

local function BuildBar(head)
  bar = W.RenameBar(head, function() return group end, function(v)
    group = LP.RenameGroup(group, strtrim(v or "")) or group
    App.Refresh()
  end)
end

UI.Page("group", { mode = "low", rename = Rename,
  back = function() W.Show("list") end,
  enter = function(n) if n ~= group then bar:Hide() end group = n end,
  UI.Row { h = 26, padEnd = K.HEAD_R, ref = BuildBar,
    UI.Text { function() return group end, size = "h", grow = true, overTip = "Double-click to rename", onDouble = function() Rename() end },
    UI.Switch { big = true, gap = 8, show = function() return #Snippets() > 0 end,
      on = function() return (LP.GroupCount(group) or 0) > 0 end, set = function(v) LP.SetGroupEnabled(group, v) App.Refresh() end },
    UI.Icon { "dots", tip = "More", gap = 4, menu = MORE, menuW = 170 },
    UI.Button { "Done", style = "on", tip = "Back to the list", gap = 6, onClick = function() W.Show("list") end },
  },
  UI.Text { Count, dim = true, gap = 12, h = 22 },
  UI.Scroll { grow = true, x = -8, padEnd = 4, key = function() return group end,
    UI.Each { items = Snippets, row = UI.Row { h = K.LINE_H, pad = 8, padEnd = 8, space = 10,
      onClick = function(s) LP.SelectSnippet(s.id) end, onRight = function(s, _, frame) W.SnippetMenu(frame, s) end,
      UI.Thumb { function(s) return s end },
      UI.Text { function(s) return s.name end, grow = true, color = function(s) return s.enabled and C.ink or C.dim end },
      UI.Switch { on = function(s) return s.enabled end, set = function(v, s) App.SetEnabled(s, v) end },
    } },
    UI.Button { "+ Add a snippet", style = "lime", x = 6, gap = 6, menu = AddItems, menuW = 200 },
  },
})
