local LP = LuaPad
local B = LP.Builder
local Copy = LP.DeepCopy
local Find = B.Find

B.OPTION_BINDS = {
  toggle = { bool = true }, number = { number = true }, slider = { number = true }, color = { color = true },
  text = { text = true }, choice = { choice = true, text = true, number = true },
}

function B.ValidOptionKey(key)
  return type(key) == "string" and #key <= 32 and key:find("^[%a_][%w_]*$") ~= nil
end

local function Items(x)
  if type(x) == "string" then x = B[x] end
  if type(x) == "function" then x = x() end
  return type(x) == "table" and x or nil
end

local FIELD_TYPE = { text = "text", spell = "text", number = "number", item = "number", choice = "choice", bool = "bool" }

local ACTION_FIELDS = {
  sound = { { "sound", "Sound", "choice", function()
    local list = {}
    for _, s in ipairs(B.SOUNDS) do
      if s.value ~= "custom" and s.value ~= "file" then list[#list + 1] = s end
    end
    return list
  end } },
  text = { { "text", "Text", "text" }, { "size", "Size", "number" }, { "color", "Colour", "color" }, { "duration", "Seconds", "number" } },
  chat = { { "text", "Text", "text" } }, say = { { "text", "Text", "text" } }, speak = { { "text", "Text", "text" } },
  flash = { { "color", "Colour", "color" }, { "duration", "Seconds", "number" } },
}

local LOAD_FIELDS = {
  { "combat", "In combat", "choice", "LOAD_COMBAT" }, { "group", "In a group", "choice", "LOAD_GROUP" },
  { "mounted", "On a mount", "choice", "LOAD_YESNO" }, { "minLevel", "From level", "number" }, { "never", "Never show it", "bool" },
}

local ANIM_FIELDS = { { "start", "ANIM_START" }, { "main", "ANIM_MAIN" }, { "finish", "ANIM_FINISH" } }

local function TriggerLine(t, def)
  local ok, line
  if def.describe then ok, line = pcall(def.describe, t) end
  if not ok or type(line) ~= "string" or line == "" then line = def.label end
  return line
end

function B.BINDABLE(cfg)
  local list = {}
  if type(cfg) ~= "table" then return list end
  local W = B.W
  local function Add(path, label, ty, items, min, max)
    list[#list + 1] = { value = path, label = label, type = ty, items = items, min = min, max = max }
  end
  local seen = {}
  local function Part(text)
    seen[text] = (seen[text] or 0) + 1
    return seen[text] > 1 and ("%s (%d)"):format(text, seen[text]) or text
  end
  for _, d in ipairs(B.ConditionChanges and B.ConditionChanges(cfg) or {}) do
    Add("display." .. d.value, W.show .. ": " .. d.label, d.type == "slider" and "number" or d.type, d.items, d.min, d.max)
  end
  for i, t in ipairs(type(cfg.triggers) == "table" and cfg.triggers or {}) do
    local def = type(t) == "table" and Find(B.TRIGGER_TYPES or {}, t.type)
    if def and def.value ~= "code" then
      local part = Part(W.when .. " · " .. TriggerLine(t, def))
      for _, f in ipairs(def.fields or {}) do
        local ty = FIELD_TYPE[f.kind]
        if ty and f.key ~= "code" and f.key ~= "type" then
          Add(("triggers.%d.%s"):format(i, f.key), part .. ": " .. f.label:gsub("%s*%(.-%)", ""), ty, f.items, f.min, f.max)
        end
      end
    end
  end
  local actions = type(cfg.actions) == "table" and cfg.actions or {}
  for _, phase in ipairs(B.ACTION_PHASES or { "show", "hide" }) do
    for i, a in ipairs(type(actions[phase]) == "table" and actions[phase] or {}) do
      local part = Part(W.also .. " · " .. (W.phase[phase] or phase))
      for _, f in ipairs(type(a) == "table" and ACTION_FIELDS[a.type] or {}) do
        Add(("actions.%s.%d.%s"):format(phase, i, f[1]), part .. ": " .. f[2], f[3], f[4])
      end
    end
  end
  for _, f in ipairs(ANIM_FIELDS) do
    Add("anim." .. f[1] .. ".preset", ("%s: Animation %s"):format(W.show, W.anim_phase[f[1]]:lower()), "choice", f[2])
  end
  for _, f in ipairs(LOAD_FIELDS) do Add("load." .. f[1], W.only .. ": " .. f[2], f[3], f[4]) end
  return list
end

local function Color(v)
  if type(v) ~= "table" then return end
  local c = {}
  for i = 1, 4 do
    local n = tonumber(v[i] or (i == 4 and 1))
    if not n then return end
    c[i] = math.max(0, math.min(1, n))
  end
  return c
end

local function OwnItems(opt)
  local items = opt.items
  if type(items) ~= "table" or #items == 0 then return end
  for _, item in ipairs(items) do
    local v = type(item) == "table" and item.value
    if type(v) ~= "string" and type(v) ~= "number" then return end
    if item.label ~= nil and type(item.label) ~= "string" and type(item.label) ~= "number" then return end
  end
  return items
end

function B.OptionItems(opt, cfg)
  local own = OwnItems(opt)
  if own then return own end
  local first = type(opt.bind) == "table" and opt.bind[1]
  local target = first and Find(B.BINDABLE(cfg), first)
  return target and Items(target.items) or {}
end

function B.OptionValue(opt, v, cfg)
  local ty = opt.type
  if ty == "toggle" then
    if type(v) == "boolean" then return v end
    return opt.default == true
  elseif ty == "number" or ty == "slider" then
    local n = tonumber(v) or tonumber(opt.default) or tonumber(opt.min) or 0
    if tonumber(opt.min) then n = math.max(tonumber(opt.min), n) end
    if tonumber(opt.max) then n = math.min(tonumber(opt.max), n) end
    return n
  elseif ty == "color" then
    return Color(v) or Color(opt.default) or { 1, 1, 1, 1 }
  elseif ty == "text" then
    if type(v) == "string" then return v end
    return type(opt.default) == "string" and opt.default or ""
  elseif ty == "choice" then
    local items = B.OptionItems(opt, cfg)
    if (type(v) == "string" or type(v) == "number") and (#items == 0 or Find(items, v)) then return v end
    if opt.default ~= nil then return opt.default end
    return items[1] and items[1].value
  end
end

local function Coerce(v, ty)
  if ty == "number" then return tonumber(v) end
  if ty == "bool" then return v == true end
  if ty == "color" then return Color(v) end
  if ty == "text" then return (type(v) == "string" or type(v) == "number") and tostring(v):sub(1, 4000) or nil end
  if type(v) == "string" or type(v) == "number" then return v end
end

local function SetPath(t, parts, i, value)
  local k = parts[i]
  if k == "*" then
    if i == #parts then return end
    for _, sub in ipairs(t) do
      if type(sub) == "table" then SetPath(sub, parts, i + 1, value) end
    end
    return
  end
  k = tonumber(k) or k
  if i == #parts then
    t[k] = Copy(value)
    return
  end
  if type(t[k]) ~= "table" then
    if type(k) == "number" then return end
    t[k] = {}
  end
  SetPath(t[k], parts, i + 1, value)
end

function B.ApplyOptions(cfg)
  local values = {}
  if type(cfg) ~= "table" or type(cfg.options) ~= "table" or #cfg.options == 0 then return cfg, values end
  local out = Copy(cfg)
  local allowed = {}
  for _, b in ipairs(B.BINDABLE(cfg)) do allowed[b.value] = b end
  local config = type(cfg.config) == "table" and cfg.config or {}
  for _, opt in ipairs(cfg.options) do
    local fits = type(opt) == "table" and B.OPTION_BINDS[opt.type]
    if fits and B.ValidOptionKey(opt.key) and values[opt.key] == nil then
      local v = B.OptionValue(opt, config[opt.key], cfg)
      values[opt.key] = Copy(v)
      for _, path in ipairs(type(opt.bind) == "table" and opt.bind or {}) do
        local target = allowed[path]
        if target and fits[target.type] then
          -- Until someone fills the option in, the rule's own value counts.
          local x = config[opt.key] ~= nil and Coerce(v, target.type) or nil
          if x ~= nil then
            local parts = {}
            for part in path:gmatch("[^%.]+") do parts[#parts + 1] = part end
            SetPath(out, parts, 1, x)
          end
        end
      end
    end
  end
  return out, values
end

function B.OptionsProblem(cfg)
  local options = cfg.options
  if options == nil then return end
  if type(options) ~= "table" then return "Options: remove them or fill them in." end
  local seen, bindable = {}, nil
  for i, opt in ipairs(options) do
    local where = ("Option %d"):format(i)
    if type(opt) ~= "table" or not B.OPTION_BINDS[opt.type] then return where .. ": pick a type." end
    if not B.ValidOptionKey(opt.key) then return where .. ": the key must be a word (letters, digits, _)." end
    if seen[opt.key] then return ("%s: the key '%s' is used twice."):format(where, opt.key) end
    seen[opt.key] = true
    if (opt.type == "number" or opt.type == "slider") and tonumber(opt.min) and tonumber(opt.max)
      and tonumber(opt.min) > tonumber(opt.max) then
      return where .. ": the smallest value is above the largest."
    end
    if opt.type == "slider" and not (tonumber(opt.min) and tonumber(opt.max)) then return where .. ": a slider needs a smallest and largest value." end
    if opt.bind ~= nil and type(opt.bind) ~= "table" then return where .. ": pick what it changes." end
    if opt.type == "choice" then
      if type(opt.items) == "table" and #opt.items > 0 and not OwnItems(opt) then
        return where .. ": every choice needs a value and a name."
      end
      if #B.OptionItems(opt, cfg) == 0 then
        bindable = bindable or B.BINDABLE(cfg)
        local first = opt.bind and opt.bind[1]
        if first == nil or Find(bindable, first) then return where .. ": add choices." end
      end
    end
    for _, path in ipairs(opt.bind or {}) do
      bindable = bindable or B.BINDABLE(cfg)
      local target = Find(bindable, path)
      if target and not B.OPTION_BINDS[opt.type][target.type] then return ("%s: '%s' needs another type of option."):format(where, target.label) end
    end
  end
end
