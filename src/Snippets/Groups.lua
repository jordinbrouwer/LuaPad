local LP = LuaPad

function LP.Groups()
  local db = LuaPadDB
  db.groups = type(db.groups) == "table" and db.groups or {}
  return db.groups
end

function LP.Group(name)
  if type(name) ~= "string" or name == "" then return nil end
  for _, g in ipairs(LP.Groups()) do
    if g.name == name then return g end
  end
end

function LP.EnsureGroup(name)
  local g = LP.Group(name)
  if not g then
    g = { name = name }
    table.insert(LP.Groups(), g)
  end
  return g
end

LP.GROUP_ICONS = { "folder", "code", "rule", "sparkles", "gauge", "crosshair", "broadcast", "share",
  "palette", "pin", "settings", "load", "note", "download", "upload" }

function LP.ParseHex(text)
  local r, g, b = tostring(text or ""):match("^#(%x%x)(%x%x)(%x%x)$")
  if r then return { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 } end
end

function LP.GroupRGB(group)
  local B = LP.Builder
  local value = group and group.color
  if not value then return nil end
  local hex = LP.ParseHex(value)
  if hex then return hex end
  local c = B and B.Find(B.COLORS, value)
  return c and c.rgb or nil
end

function LP.IconPath(value)
  if value == nil or value == "" then return nil end
  if type(value) == "number" then return value end
  value = tostring(value)
  for _, name in ipairs(LP.GROUP_ICONS) do
    if name == value then return LP.Icons.Path(value) end
  end
  local id = tonumber(value)
  if id then return id end
  if value:find("[/\\]") then return value end
  return "Interface\\Icons\\" .. value
end

function LP.GroupOf(snippet)
  local f = snippet.folder
  if type(f) == "string" and f ~= "" then return LP.EnsureGroup(f) end
end

function LP.GroupSnippets(name)
  local out = {}
  for _, s in ipairs(LuaPadDB.snippets) do
    if s.folder == name then out[#out + 1] = s end
  end
  return out
end

local function CleanGroupName(name)
  return strtrim(tostring(name or "")):gsub("[|%[%]]", ""):sub(1, 30)
end

function LP.NewGroup(base)
  base = CleanGroupName(base)
  if base == "" then base = "New group" end
  local name, n = base, 1
  while LP.Group(name) do
    n = n + 1
    name = base .. " " .. n
  end
  return LP.EnsureGroup(name)
end

function LP.RenameGroup(old, new)
  new = CleanGroupName(new)
  local g = LP.Group(old)
  if not g or new == "" then return nil end
  if new == old then return old end
  if LP.Group(new) then return nil end
  g.name = new
  for _, s in ipairs(LuaPadDB.snippets) do
    if s.folder == old then s.folder = new end
  end
  for _, e in ipairs(LP.Trash()) do
    if type(e) == "table" and type(e.snippet) == "table" and e.snippet.folder == old then e.snippet.folder = new end
  end
  return new
end

function LP.RemoveGroup(name)
  for i, g in ipairs(LP.Groups()) do
    if g.name == name then table.remove(LP.Groups(), i) break end
  end
  for _, s in ipairs(LuaPadDB.snippets) do
    if s.folder == name then s.folder = nil end
  end
  for _, e in ipairs(LP.Trash()) do
    if type(e) == "table" and type(e.snippet) == "table" and e.snippet.folder == name then e.snippet.folder = nil end
  end
  if LP.ReevaluateLoads then LP.ReevaluateLoads() end
  if LP.Aura and LP.Aura.Group then LP.Aura.Group.Changed() end
end

function LP.SetGroupEnabled(name, on)
  local skipped = 0
  for _, s in ipairs(LP.GroupSnippets(name)) do
    if on and LP.Incomplete(s) then
      skipped = skipped + 1
    elseif (s.enabled and true or false) ~= (on and true or false) then
      LP.SetEnabled(s.id, on)
    end
  end
  return skipped
end

function LP.GroupCount(name)
  local on, total = 0, 0
  for _, s in ipairs(LuaPadDB.snippets) do
    if s.folder == name then
      total = total + 1
      if s.enabled then on = on + 1 end
    end
  end
  return on, total
end
