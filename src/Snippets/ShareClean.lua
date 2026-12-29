local LP = LuaPad
local Share = LP.Share
local MAX_TEXT = 4000

function Share.Flat(t)
  if type(t) ~= "table" then return {} end
  local out = {}
  for k, v in pairs(t) do
    local tv = type(v)
    if type(k) == "string" and (tv == "string" or tv == "number" or tv == "boolean") then
      out[k] = tv == "string" and v:sub(1, k == "code" and 30000 or MAX_TEXT) or v
    end
  end
  return out
end

function Share.FlatOptions(t)
  local out = Share.Flat(t)
  for k, v in pairs(type(t) == "table" and t or {}) do
    if type(k) == "string" and LP.IsColor and LP.IsColor(v) then out[k] = { v[1], v[2], v[3], v[4] } end
  end
  return out
end

local function FlatList(t, max)
  local out = {}
  if type(t) ~= "table" then return out end
  for i = 1, max and math.min(#t, max) or #t do
    if type(t[i]) == "table" then out[#out + 1] = Share.Flat(t[i]) end
  end
  return out
end

local MAX_ID = 2 ^ 31

function Share.CleanDeep(t, depth)
  local out = {}
  if type(t) ~= "table" or depth > 16 then return out end
  for k, v in pairs(t) do
    local tk, tv = type(k), type(v)
    if (tk == "string" and #k <= 40) or (tk == "number" and k == math.floor(k) and k >= 0 and k < MAX_ID) then
      if tv == "string" then
        out[k] = v:sub(1, (k == "code" or k == "activationCode") and 30000 or MAX_TEXT)
      elseif (tv == "number" and v == v and v ~= math.huge and v ~= -math.huge) or tv == "boolean" then
        out[k] = v
      elseif tv == "table" then
        out[k] = Share.CleanDeep(v, depth + 1)
      end
    end
  end
  return out
end

local function Rows(t, key)
  local list = t[key]
  if list == nil then return end
  local out = {}
  for _, row in ipairs(type(list) == "table" and list or {}) do
    if type(row) == "table" then out[#out + 1] = row end
  end
  t[key] = out
end

local function CleanRows(cfg)
  for _, key in ipairs({ "triggers", "conditions", "options" }) do Rows(cfg, key) end
  if type(cfg.display) == "table" then
    for _, key in ipairs({ "texts", "ticks", "extras" }) do Rows(cfg.display, key) end
  end
  if type(cfg.actions) == "table" then
    for phase in pairs(cfg.actions) do Rows(cfg.actions, phase) end
  end
  local function Checks(owner)
    Rows(owner, "checks")
    for _, ch in ipairs(owner.checks or {}) do Checks(ch) end
  end
  for _, c in ipairs(cfg.conditions or {}) do
    Checks(c)
    Rows(c, "changes")
    Rows(c, "actions")
  end
  return cfg
end

local function CodeAction(list)
  for _, a in ipairs(type(list) == "table" and list or {}) do
    if type(a) == "table" and a.type == "code" then return true end
  end
  return false
end

local function CodeCheck(checks)
  for _, ch in ipairs(type(checks) == "table" and checks or {}) do
    if type(ch) == "table" and (ch.source == "code" or CodeCheck(ch.checks)) then return true end
  end
  return false
end

function Share.HasOwnCodeV2(cfg)
  if cfg.activation == "custom" then return true end
  for _, c in ipairs(cfg.conditions or {}) do
    if type(c) == "table" and (CodeCheck(c.checks) or CodeAction(c.actions)) then return true end
  end
  for _, t in ipairs(cfg.triggers or {}) do
    if type(t) == "table" and t.type == "code" then return true end
  end
  for _, list in pairs(cfg.actions or {}) do
    for _, a in ipairs(type(list) == "table" and list or {}) do
      if type(a) == "table" and a.type == "code" then return true end
    end
  end
  return false
end

-- Asked before the move to v2: that step writes Lua of its own, which is no reason to review the rule.
function Share.HasOwnCodeV1(cfg)
  return cfg.trigger.type == "code" or CodeAction(cfg.conds) or CodeAction(cfg.actions)
end

function Share.CleanCfg(cfg)
  if type(cfg) == "table" and cfg.v == 2 then return CleanRows(Share.CleanDeep(cfg, 1)) end
  return {
    trigger = Share.Flat(cfg.trigger),
    conds = FlatList(cfg.conds),
    condOp = cfg.condOp == "or" and "or" or "and",
    actions = FlatList(cfg.actions),
    throttle = tonumber(cfg.throttle),
    delay = tonumber(cfg.delay),
    repeatEvery = tonumber(cfg.repeatEvery),
    repeatTimes = tonumber(cfg.repeatTimes),
  }
end

function Share.CleanLoad(L, withChars)
  if type(L) ~= "table" then return nil end
  local out = {}
  local function Set(key, keyType, ok)
    if type(L[key]) ~= "table" then return end
    local t = {}
    for k, v in pairs(L[key]) do
      if type(k) == keyType and ok(k, v) then t[k] = v end
    end
    if next(t) then out[key] = t end
  end
  local function Name(k, v) return v == true and #k <= 80 and not k:find("[|\n]") end
  if withChars ~= false then Set("chars", "string", Name) end
  Set("classes", "string", Name)
  Set("specs", "number", function(k, v)
    return k == math.floor(k) and k > 0 and k < MAX_ID and (v == true or (type(v) == "string" and #v <= 60))
  end)
  if L.where == "instance" or L.where == "world" then out.where = L.where end
  if L.combat == "in" or L.combat == "out" then out.combat = L.combat end
  return next(out) and out or nil
end

function Share.WellShaped(cfg)
  local B = LP.Builder
  if not B.Shaped(cfg, B.DefaultCfg(cfg.kind)) then return false end
  for _, t in ipairs(cfg.triggers or {}) do
    local def = B.Find(B.TRIGGER_TYPES or {}, t.type)
    if def then
      if not B.Shaped(t, def.defaults) then return false end
      for _, f in ipairs(def.fields or {}) do
        if f.kind == "multi" and t[f.key] ~= nil and type(t[f.key]) ~= "table" then return false end
      end
    end
  end
  return true
end
