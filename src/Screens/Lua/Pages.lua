local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local F = LP.Fields
local L = LP.LuaScreen

local loadLine
L.forms = {}

local function LoadRoot() return function()
  L.snippet.load = type(L.snippet.load) == "table" and L.snippet.load or {}
  return L.snippet.load
end end

local function LoadSpecs()
  local r = LoadRoot()
  local function after() LP.ReevaluateLoads() end
  return {
    { label = "This character", kind = "bool", get = function() local l = r() return l.chars and l.chars[LP.CharKey()] or false end,
      set = function(v) local l = r() l.chars = l.chars or {} l.chars[LP.CharKey()] = v or nil if not next(l.chars) then l.chars = nil end after() F.changed() end },
    F.P(r, "Classes", "classes", "multi", { items = LP.Builder.CLASS_LIST, after = after }),
    F.P(r, "Where", "where", "choice", { items = { { value = nil, label = "Anywhere" }, { value = "instance", label = "Dungeons and raids" }, { value = "world", label = "Outside" } }, seg = true, after = after }),
    F.P(r, "Combat", "combat", "choice", { items = { { value = nil, label = "Always" }, { value = "in", label = "In combat" }, { value = "out", label = "Out of combat" } }, seg = true, after = after }),
  }
end

local function LoadSentence()
  local l = type(L.snippet.load) == "table" and L.snippet.load or {}
  local parts = {}
  if l.chars and next(l.chars) then
    parts[#parts + 1] = l.chars[LP.CharKey()] and "on this character" or "only on other characters"
  end
  if type(l.classes) == "table" and next(l.classes) then
    local names = {}
    for c in pairs(l.classes) do
      names[#names + 1] = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c]) or (c:sub(1, 1) .. c:sub(2):lower())
    end
    table.sort(names)
    parts[#parts + 1] = "as " .. table.concat(names, " or ")
  end
  if l.where == "instance" then parts[#parts + 1] = "only in dungeons and raids" end
  if l.where == "world" then parts[#parts + 1] = "only outside dungeons and raids" end
  if l.combat == "in" then parts[#parts + 1] = "in combat" end
  if l.combat == "out" then parts[#parts + 1] = "out of combat" end
  if #parts == 0 then return "Works everywhere, on all your characters." end
  return "Runs " .. table.concat(parts, ", ") .. "."
end

local function Step(def)
  for _, n in ipairs({ def.default, def.min or 0, def.max or 0 }) do
    if n ~= math.floor(n) then return 0.05 end
  end
  return (def.max or 2) - (def.min or 0) > 1 and 1 or 0.05
end

local function VarKey(specs)
  local out = {}
  for i, s in ipairs(specs) do
    local items = {}
    for n, it in ipairs(s.items or {}) do items[n] = tostring(it.value) end
    local from = type(s.first) == "table" and table.concat(s.first, " ") or tostring(s.first)
    out[i] = table.concat({ s.label or "", s.kind, from, table.concat(items, "/"), tostring(s.min), tostring(s.max) }, "|")
  end
  return table.concat(out, ",")
end

local function VarSpecs()
  local specs = {}
  for _, def in ipairs(LP.ScanOptions(L.snippet.draft or L.snippet.code or "")) do
    local name = def.name
    local get = function()
      local v = L.snippet.options and L.snippet.options[name]
      if v == nil then return def.default end
      return v
    end
    local set = function(v) L.snippet.options = L.snippet.options or {} L.snippet.options[name] = v end
    local s = { label = name, get = get, set = set, help = false, first = def.default }
    if def.kind == "color" then s.kind = "color"
    elseif def.choices then
      s.kind, s.items = "choice", {}
      for i, c in ipairs(def.choices) do s.items[i] = { value = c, label = c } end
    elseif def.kind == "icon" then
      s.kind, s.width, s.placeholder = "text", 220, "File ID or path"
      s.iconFor = function(t) return tonumber(t) or t ~= "" and t or nil end
      s.set = function(v) set(tonumber(v) or v ~= "" and v or nil) end
    elseif def.kind == "key" then s.kind = "key"
    elseif def.kind == "boolean" then s.kind = "bool"
    elseif def.kind == "number" then s.kind, s.min, s.max, s.step = def.min and def.max and "slider" or "number", def.min, def.max, Step(def)
    else s.kind = "text" end
    specs[#specs + 1] = s
  end
  if #specs == 0 then specs[1] = { kind = "note", text = "Nothing here yet. Write Option(\"Name\", value) in your code to add one." } end
  return specs
end

local function WatchSpecs()
  local st = LP.State[L.snippet.id]
  local specs = {}
  for _, label in ipairs(st and st.watchOrder or {}) do
    specs[#specs + 1] = { label = label, kind = "note", textFn = function() local s = LP.State[L.snippet.id] return s and s.watch and s.watch[label] or "" end, text = "" }
  end
  if #specs == 0 then specs[1] = { kind = "note", text = "Nothing here yet. Write Watch(\"Name\", value) in your code to see a value here." } end
  return specs
end

local function NoteSpecs()
  return { { kind = "code", words = true, height = 220, get = function() return L.snippet.note end, set = function(v) L.snippet.note = v ~= "" and v or nil end } }
end

function L.LayoutPage()
  for _, f in pairs(L.forms) do f:Hide() end
  if L.tab == "code" then return end
  local specs = L.tab == "load" and LoadSpecs() or L.tab == "vars" and VarSpecs() or L.tab == "watch" and WatchSpecs() or NoteSpecs()
  local key = L.tab .. ":" .. L.snippet.id .. ":" .. #specs .. (L.tab == "vars" and VarKey(specs) or "")
  local form = L.forms[key]
  if not form then
    form = F.Form(L.page.content, specs, 150)
    form.columns = L.tab == "vars"
    L.forms[key] = form
  end
  local top = 0
  loadLine:SetShown(L.tab == "load")
  if L.tab == "load" then
    loadLine:SetWidth(L.page:GetWidth())
    loadLine:SetText(LoadSentence())
    top = -(loadLine:GetStringHeight() + 6)
  end
  form:ClearAllPoints()
  form:SetPoint("TOPLEFT", L.page.content, "TOPLEFT", 0, top)
  if L.tab == "notes" then form.rows[1].control:SetHeight(math.max(120, L.page:GetHeight() - 12)) end
  local h = form:Layout(L.page:GetWidth())
  L.page:Fit(h - top, L.tab .. L.snippet.id, form.wide)
  form:Show()
end

function L.BuildPage(frame)
  L.page = K.Scroll(frame)
  loadLine = K.Text(L.page.content, "", "body", C.lime)
  loadLine:SetPoint("TOPLEFT", 0, -2)
  loadLine:SetWordWrap(true)
  loadLine:Hide()
end
