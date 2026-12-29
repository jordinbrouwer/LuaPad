local LP = LuaPad

function LP.Get(id)
  if not id or not LuaPadDB then return nil end
  for _, snippet in ipairs(LuaPadDB.snippets) do
    if snippet.id == id then return snippet end
  end
end

function LP.Current()
  return LuaPadDB and LP.Get(LuaPadDB.selected)
end

function LP.IsDirty(snippet)
  if not snippet then return false end
  if snippet.mode == "simple" then
    return snippet.luaDraft ~= nil or (snippet.savedCode ~= nil and snippet.code ~= snippet.savedCode)
  end
  return snippet.draft ~= nil
end

function LP.Incomplete(snippet)
  if snippet and snippet.mode == "simple" then
    local B = LP.Builder
    return (B.Problem or B.Validate)(B.EnsureCfg(snippet))
  end
end

function LP.NameTaken(name, exceptId)
  local want = (name or ""):lower()
  for _, s in ipairs(LuaPadDB.snippets) do
    if s.id ~= exceptId and (s.name or ""):lower() == want then return true end
  end
  return false
end

function LP.UniqueName(name, exceptId)
  name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" then name = "Snippet" end
  if not LP.NameTaken(name, exceptId) then return name end
  local base = name:match("^(.-)%s*%(%d+%)$")
  if not base or base == "" then base = name end
  local n = 1
  while LP.NameTaken(("%s (%d)"):format(base, n), exceptId) do n = n + 1 end
  return ("%s (%d)"):format(base, n)
end

function LP.New(mode, group)
  mode = mode or "simple"
  local db = LuaPadDB
  db.nextId = db.nextId + 1
  local n = 1
  while LP.NameTaken("Snippet " .. n) do n = n + 1 end
  local snippet = { id = db.nextId, name = "Snippet " .. n, code = LP.TEMPLATE,
    enabled = LP.Setting("newOnAtSave") == 1, fresh = true }
  if group and LP.Group(group) then snippet.folder = group end
  if mode == "simple" then
    snippet.mode = "simple"
    snippet.cfg = LP.Builder.DefaultCfg()
    snippet.code = LP.Builder.Generate(snippet.cfg)
  end
  db.snippets[#db.snippets + 1] = snippet
  return snippet
end

function LP.Store(id)
  local db = LuaPadDB
  db.store = type(db.store) == "table" and db.store or {}
  if type(db.store[id]) ~= "table" then db.store[id] = {} end
  return db.store[id]
end

function LP.Duplicate(snippet)
  local db = LuaPadDB
  db.nextId = db.nextId + 1
  local copy = LP.DeepCopy(snippet)
  copy.id, copy.enabled, copy.history, copy.fresh = db.nextId, false, nil, nil
  copy.name = LP.UniqueName(snippet.name or "Snippet")
  for i, s in ipairs(db.snippets) do
    if s.id == snippet.id then table.insert(db.snippets, i + 1, copy) return copy end
  end
  db.snippets[#db.snippets + 1] = copy
  return copy
end
