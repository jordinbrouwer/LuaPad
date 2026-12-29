local LP = LuaPad
local K = LP.Look
local W = LP.Screen
local UI = LP.UI

local function Ago(item)
  local days = math.floor((time() - (item.deletedAt or time())) / 86400)
  return days == 0 and "today" or days .. (days == 1 and " day ago" or " days ago")
end
local function Any() return #LP.Trash() > 0 end
local function PutBack(_, i) local s = LP.Restore(i) if s then LP.SelectSnippet(s.id) end end
local function Gone(_, i)
  return { { text = "Delete it for good", icon = "trash", onClick = function() table.remove(LuaPadDB.trash, i) UI.Refresh() end } }
end

UI.Page("trash", { title = "Trash", alone = true,
  headEnd = { UI.Button { "Empty trash", confirm = true, style = "red", tip = "Deletes everything in the trash for good", show = Any,
    onClick = function() LuaPadDB.trash = {} end } },
  UI.Text { "Nothing in it.", dim = true, h = 20, show = function() return not Any() end },
  UI.Scroll { grow = true, UI.Each { items = LP.Trash, row = UI.Row { h = K.LINE_H, line = true, padEnd = -5,
    UI.Text { function(item) return item.snippet and item.snippet.name or "?" end, grow = true },
    UI.Text { Ago, dim = true, gap = 10 },
    UI.Button { "Put back", tip = "Puts it back in your list", gap = 12, onClick = PutBack },
    UI.Icon { "trash", tip = "Delete it for good", gap = 6, menu = Gone, menuW = 150 },
  } } },
  UI.Row { h = K.CTRL_H, gap = 8, space = 8,
    UI.Text { function() return "You can put things back for " .. LP.TrashDays() .. " days." end, dim = true },
    UI.Button { "Change", style = "lime", onClick = function() W.Show("settings", "Snippets") end },
  },
})
