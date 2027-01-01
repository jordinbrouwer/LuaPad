local LP = LuaPad

local Share = LP.Share

local function Pack(data)
  local out = {}
  Share.Ser(data, out, 0)
  return Share.PREFIX .. Share.Encode(table.concat(out))
end

local function ExportData(snippet, withChars)
  local data = { name = snippet.name or "", code = snippet.code or "" }
  data.load = Share.CleanLoad(snippet.load, withChars or false)
  if type(snippet.note) == "string" and snippet.note ~= "" then data.note = snippet.note end
  -- A snippet from the steps shows the icon of its steps (List.OwnIcon): one beside it is left from before, and luapad.com would show it.
  -- A backup of everything (withChars) keeps it.
  if snippet.icon ~= nil and (snippet.mode ~= "simple" or withChars) then data.icon = snippet.icon end
  if snippet.color then data.color = snippet.color end
  if snippet.mode == "simple" then
    data.mode = "simple"
    data.cfg = LP.DeepCopy(snippet.savedCfg or snippet.cfg)
    data.code = snippet.savedCode or snippet.code or ""
  end
  if type(snippet.options) == "table" and next(snippet.options) then data.options = Share.FlatOptions(snippet.options) end
  return data
end

-- The prefix stays "!LP1!", so older LuaPads recognise a string and skip what they don't know. 3 added the timer action and exact chat words.
Share.VERSION = 3

function Share.Export(snippet)
  local data = ExportData(snippet)
  data.v = Share.VERSION
  return Pack(data)
end

function Share.ExportAll()
  local list = {}
  for _, snippet in ipairs(LuaPadDB.snippets) do
    local data = ExportData(snippet, true)
    data.off = not snippet.enabled or nil
    if type(snippet.folder) == "string" and snippet.folder ~= "" then data.folder = snippet.folder end
    list[#list + 1] = data
  end
  local groups = {}
  for _, g in ipairs(LP.Groups()) do groups[#groups + 1] = LP.DeepCopy(g) end
  return Pack({ v = Share.VERSION, list = list, groups = groups }), #list
end

function Share.ExportList(snippets)
  local list = {}
  for _, snippet in ipairs(snippets or {}) do list[#list + 1] = ExportData(snippet) end
  return Pack({ v = Share.VERSION, list = list }), #list
end

function Share.ExportGroup(name)
  local list = {}
  for _, snippet in ipairs(LP.GroupSnippets(name)) do list[#list + 1] = ExportData(snippet) end
  local g = LP.Group(name)
  local copy = g and LP.DeepCopy(g)
  if copy then copy.load = Share.CleanLoad(g.load, false) end
  return Pack({ v = Share.VERSION, group = name, dynamic = g and g.dynamic, list = list, groups = { copy } }), #list
end

local function CheckOne(data)
  if type(data) ~= "table" or type(data.code) ~= "string" then return nil end
  if data.mode == "simple" and type(data.cfg) ~= "table" then data.mode = nil end
  if data.mode ~= "simple" then data.mode, data.cfg = nil, nil end
  data.options = type(data.options) == "table" and Share.FlatOptions(data.options) or nil
  data.load = Share.CleanLoad(data.load)
  return data
end

function Share.Parse(text)
  text = text or ""
  if #text > Share.MAX_SIZE then return nil, "This text is too long." end
  local first, last = text:find("%S"), text:find("%S%s*$")
  text = first and text:sub(first, last) or ""
  if text:sub(1, #Share.PREFIX) ~= Share.PREFIX then return nil, "This text is not from LuaPad. Copy it again and make sure you have all of it." end
  local ok, data = pcall(function()
    local raw = Share.Decode(text:sub(#Share.PREFIX + 1))
    local value, nextPos = Share.De(raw, 1, 0)
    if nextPos <= #raw then error("trailing data") end
    return value
  end)
  if not ok or type(data) ~= "table" then return nil, "A part of the text is missing. Copy it again." end
  local newer = (tonumber(data.v) or 1) > Share.VERSION
  if type(data.list) == "table" then
    local list = {}
    for i = 1, #data.list do
      local one = CheckOne(data.list[i])
      if one then list[#list + 1] = one end
    end
    if #list == 0 then return nil, "There are no snippets in this text." end
    local groups
    if type(data.groups) == "table" then
      groups = {}
      for i = 1, #data.groups do
        local g = data.groups[i]
        if type(g) == "table" and type(g.name) == "string" and g.name ~= "" then groups[#groups + 1] = Share.CleanDeep(g, 1) end
      end
    end
    return { list = list, groups = groups, group = type(data.group) == "string" and data.group or nil,
      dynamic = type(data.dynamic) == "table" and Share.Flat(data.dynamic) or nil, newer = newer }
  end
  data = CheckOne(data)
  if not data then return nil, "There is no code in this text." end
  data.list, data.groups, data.group, data.dynamic = nil, nil, nil, nil
  data.newer = newer
  return data
end

local ImportOne

local function SwitchOn(snippet, ready, off)
  if ready and not off and LP.Setting("newOnAtSave") == 1 and not LP.CheckSyntax(snippet.code) then LP.SetEnabled(snippet.id, true) end
  return snippet
end

local function Look(data, into)
  if (type(data.icon) == "string" and #data.icon <= 80 and not data.icon:find("[|\n]")) or type(data.icon) == "number" then
    into.icon = data.icon
  end
  if type(data.color) == "string" and (LP.ParseHex(data.color) or (LP.Builder and LP.Builder.Find(LP.Builder.COLORS, data.color))) then
    into.color = data.color
  end
end

function Share.Import(data)
  if data.list then
    local group = data.group and LP.NewGroup(data.group)
    if group and data.dynamic then group.dynamic = data.dynamic end
    local function Settle(g, from)
      Look(from, g)
      g.load = Share.CleanLoad(from.load)
      if type(from.dynamic) == "table" then g.dynamic = Share.Flat(from.dynamic) end
      if from.collapsed == true then g.collapsed = true end
    end
    if group then
      for _, g in ipairs(data.groups or {}) do
        if g.name == data.group then Settle(group, g) break end
      end
    end
    local settings, known = {}, {}
    local function GroupFor(name)
      if type(name) ~= "string" or name == "" then return nil end
      if known[name] == nil then
        local g = LP.Group(name)
        if not g then
          g = LP.NewGroup(name)
          Settle(g, settings[name] or {})
        end
        known[name] = g
      end
      return known[name]
    end
    if not group then
      for _, g in ipairs(data.groups or {}) do
        settings[g.name] = g
        GroupFor(g.name)
      end
    end
    local last, ready
    for _, one in ipairs(data.list) do
      last, ready = ImportOne(one)
      local g = group or GroupFor(one.folder)
      if g then last.folder = g.name end
      SwitchOn(last, ready, one.off)
    end
    return last, #data.list, group and group.name
  end
  return SwitchOn(ImportOne(data)), 1
end

-- The second result is false when a rule could not be read or is not finished: its code is not what the player was shown, so it stays off.
ImportOne = function(data)
  local db = LuaPadDB
  db.nextId = db.nextId + 1
  local name = type(data.name) == "string" and data.name:gsub("[|\n]", ""):sub(1, 60) or ""
  if name == "" then name = "Imported" end
  local snippet = { id = db.nextId, name = LP.UniqueName(name), code = data.code, enabled = false, options = data.options,
    load = Share.CleanLoad(data.load) }
  if type(data.note) == "string" and data.note ~= "" then snippet.note = data.note:sub(1, 4000) end
  Look(data, snippet)
  local ready = data.mode ~= "simple"
  if data.mode == "simple" then
    local B = LP.Builder
    local probe = { mode = "simple", cfg = Share.CleanCfg(data.cfg), code = "" }
    local hasOwnCode, unfinished
    if probe.cfg.v ~= 2 then hasOwnCode = Share.HasOwnCodeV1(probe.cfg) end
    local ok, code = pcall(function()
      B.EnsureCfg(probe)
      if probe.cfg.v == 2 and not Share.WellShaped(probe.cfg) then error("wrong shape") end
      if hasOwnCode == nil then hasOwnCode = Share.HasOwnCodeV2(probe.cfg) end
      unfinished = hasOwnCode and B.Validate(probe.cfg)
      if unfinished then
        return "-- Imported snippet. Not finished yet: " .. unfinished:gsub("[\r\n]", " ")
          .. "\nAura(" .. B.Literal(probe.cfg) .. ")\n"
      end
      return B.Generate(probe.cfg)
    end)
    if ok and type(code) == "string" then
      snippet.code, ready = code, not unfinished
      if not hasOwnCode then snippet.mode, snippet.cfg = "simple", probe.cfg end
    end
  end
  db.snippets[#db.snippets + 1] = snippet
  return snippet, ready
end
