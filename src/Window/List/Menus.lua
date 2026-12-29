local LP = LuaPad
local K = LP.Look
local W = LP.Screen
local App = LP.App

-- The ways to give a snippet, or { group = name }, to someone in the game.
local function ShareMenu(item)
  local T = LP.Transfer
  if not T then return nil end
  local raid = IsInRaid()
  local function to(text, can, channel, why)
    return { text = text, dim = not can, sub = not can and why or nil, onClick = can and function() T.Broadcast(item, channel) end or nil }
  end
  return { text = "Share", icon = "chat", sub = {
    { text = "Link in chat", sub = "Or Shift + click it in the list while you type in chat", onClick = function() T.InsertLink(item) end },
    to(raid and "Send to my raid" or "Send to my group", IsInGroup(), raid and "RAID" or "PARTY", "You are not in a group"),
    to("Send to my guild", IsInGuild(), "GUILD", "You are not in a guild"),
  } }
end

function W.ShareItems(s)
  return { { text = "Export", icon = "share", onClick = function() W.ExportList({ s }) end }, ShareMenu(s) }
end

function W.SnippetMenu(anchor, s, first)
  local items = { unpack(first or {}) }
  local function add(text, icon, onClick, sub) items[#items + 1] = { text = text, icon = icon, onClick = onClick, sub = sub } end
  add("Rename", "text", function() LP.SelectSnippet(s.id) if W.current.Rename then W.current.Rename() end end)
  add("Make a copy", "copy", function() local c = LP.Duplicate(s) if c then LP.SelectSnippet(c.id) end end)
  if not first then add(s.enabled and "Turn off" or "Turn on", "eye", function() App.SetEnabled(s, not s.enabled) W.RefreshList() end) end
  for _, it in ipairs(W.ShareItems(s)) do items[#items + 1] = it end
  local groups = {}
  local function to(text, icon, name) groups[#groups + 1] = { text = text, icon = icon, onClick = function()
    if name == true then return W.NewGroup({ s }) end
    s.folder = name
    LP.ReevaluateLoads() App.Refresh()
  end } end
  for _, g in ipairs(LP.Groups()) do if g.name ~= s.folder then to(g.name, "layers", g.name) end end
  to("New group", "plus", true)
  if s.folder then to("Take out of the group", "close", nil) end
  add("Put in a group", "layers", nil, groups)
  add(s.pinned and "Unpin" or "Pin to the top", "pin", function() s.pinned = (not s.pinned) or nil W.RefreshList() end)
  items[#items + 1] = { separator = true }
  add("Delete", "trash", function() App.Delete(s) end, ("Stays in the trash for %d days"):format(LP.TrashDays()))
  items[#items].red = true
  K.Menu(anchor, items, 180)
end

function W.GroupMenu(anchor, name)
  local items = {
    { text = "Open", icon = "layers", onClick = function() W.Show("group", name) end },
    { text = "Rename", icon = "text", onClick = function() W.Show("group", name) W.current.Rename() end },
  }
  items[#items + 1] = ShareMenu({ group = name })
  items[#items + 1] = { text = "Remove the group", icon = "trash", sub = "Your snippets stay in the list", onClick = function()
      LP.RemoveGroup(name)
      if W.currentName == "group" then W.Home() else W.RefreshList() end
    end }
  K.Menu(anchor, items, 160)
end

-- Asks for the name first. The snippets in the list go in once it is made; Cancel leaves everything as it was.
function W.NewGroup(list)
  local g = LP.NewGroup()
  W.Show("group", g.name)
  W.current.Rename({ made = function(name)
    for _, s in ipairs(list or {}) do s.folder = name end
    wipe(LP.List.picked)
    LP.ReevaluateLoads() App.Refresh()
  end })
end

function W.NoticesMenu(anchor)
  local log = LP.NoticeLog
  local function Items()
    local items = {}
    if #log == 0 then return items end
    items[1] = { text = #log == 1 and "1 message" or (#log .. " messages"), dim = true, right = "Clear all", onClick = function() wipe(log) W.RefreshNotices() end }
    items[2] = { separator = true }
    for i = #log, math.max(1, #log - 11), -1 do
      local n = log[i]
      items[#items + 1] = { text = n.title, sub = (n.msg ~= "" and n.msg or nil), onClick = n.onClick, onRemove = function()
        for j, x in ipairs(log) do if x == n then table.remove(log, j) break end end
        W.RefreshNotices()
      end }
    end
    return items
  end
  LP.NoticeUnread = 0
  W.RefreshNotices()
  if #log > 0 then K.Menu(anchor, Items, 280, "right") end
end
