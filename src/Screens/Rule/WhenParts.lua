local LP = LuaPad
local F = LP.Fields
local B = LP.Builder
local R = LP.RuleState
local Parts = LP.Parts
local Find = LP.Util.Find
local Items = LP.Util.Items
local P = LP.Fields.P

local function Matches(t, cond)
  for k, v in pairs(cond or {}) do
    if type(v) == "table" then
      if not v[t[k]] then return false end
    elseif t[k] ~= v then
      return false
    end
  end
  return true
end

local KIND = { choice = "choice", multi = "multi", number = "number", item = "number", bool = "bool", code = "code", text = "text", spell = "text" }

local function TriggerRoot(i) return function() return R.cfg and R.cfg.triggers and R.cfg.triggers[i] end end

local function TypeMenu(anchor, current, pick)
  local groups, order, menu = {}, {}, {}
  for _, def in ipairs(B.TRIGGER_TYPES) do
    if not groups[def.group] then groups[def.group] = {} order[#order + 1] = def.group end
    table.insert(groups[def.group], def)
  end
  for _, g in ipairs(order) do
    local sub, has = {}, false
    for _, def in ipairs(groups[g]) do
      local on = def.value == current
      has = has or on
      sub[#sub + 1] = { text = def.label, on = on, onClick = function() pick(def.value) end }
    end
    menu[#menu + 1] = #sub == 1 and sub[1] or { text = g, on = has, sub = sub }
  end
  LP.Look.Menu(anchor, menu, 200)
end

local function TypeChoice(i, label)
  return { label = label, kind = "custom", make = function(parent)
    local K = LP.Look
    local get = function() local t = TriggerRoot(i)() return t and t.type end
    local sel = K.Select(parent, function() return B.TRIGGER_TYPES end, get, function() end, 160)
    sel:SetScript("OnClick", function(self)
      TypeMenu(self, get(), function(v)
        R.cfg.triggers[i] = B.NewTrigger(v)
        self:Refresh()
        F.changed()
      end)
    end)
    return sel
  end }
end

local SPELLISH = { names = true, spell = true, spells = true }

local function SpellIcon(text)
  local T = LP.Aura and LP.Aura.Triggers
  local first = strtrim((tostring(text or "")):match("^[^,]*") or "")
  if first == "" or not (T and T.SpellInfo) then return nil end
  local ok, _, icon = pcall(T.SpellInfo, tonumber(first) or first)
  return ok and icon or nil
end

local SEARCH_KIND = { names = "aura", spell = "spell", spells = "spell", item = "item" }

function Parts.Suggester(key)
  local kind = SEARCH_KIND[key]
  return function(text)
    local A = LP.Aura
    if not (kind and A and A.Search) then return {} end
    local head, last = text:match("^(.*,%s*)([^,]*)$")
    if not head then head, last = "", text end
    last = strtrim(last)
    if #last < 2 or tonumber(last) then return {} end
    local ok, found = pcall(A.Search, kind, last, 8)
    local out = {}
    for _, r in ipairs(ok and found or {}) do
      if r.where ~= "typed" then
        out[#out + 1] = { label = r.name, icon = r.icon, tag = r.id and tostring(r.id) or nil,
          value = kind == "item" and r.id or (head .. r.name) }
      end
    end
    return out
  end
end

local SHORT = { names = "Name", spell = "Spell", spells = "Spells", item = "Item" }

local function TriggerField(i, f, short)
  local root = TriggerRoot(i)
  local label = short and not f.place and SHORT[f.key] or f.label
  local s = P(root, label, f.key, KIND[f.kind] or "text", { items = f.items, help = f.help, min = f.min, max = f.max,
    width = (f.kind == "text" or f.kind == "spell") and 220 or nil, select = true,
    iconFor = SPELLISH[f.key] and (f.kind == "text" or f.kind == "spell") and SpellIcon or nil })
  if f.place then
    local get, set = s.get, s.set
    s.kind, s.make = "custom", function(parent) return Parts.PlaceControl(parent, f.place, f.many, get, set) end
  elseif SEARCH_KIND[f.key] and (s.kind == "text" or (f.kind == "item" and s.kind == "number")) then
    local numeric, get, set = s.kind == "number", s.get, s.set
    s.kind = "custom"
    s.make = function(parent)
      return LP.Look.Input(parent, numeric and 90 or 220, get, function(v)
        if numeric and v and f.min and v < f.min then v = f.min end
        if numeric and v and f.max and v > f.max then v = f.max end
        set(v)
      end, numeric, nil, s.iconFor, Parts.Suggester(f.key))
    end
  end
  s.show = function()
    local t = root()
    if not t then return false end
    if f.showIf and not Matches(t, f.showIf) then return false end
    if f.hideIf and Matches(t, f.hideIf) then return false end
    return true
  end
  return s
end

local UNIT = { remaining = "sec", percent = "%", minStacks = "", count = "", level = "" }

local function CompareField(i, f, nf, short)
  local op, val = TriggerField(i, f, short), TriggerField(i, nf, short)
  local s = { label = op.label, kind = "custom", keys = op.keys, root = op.root, get = op.get, set = op.set, also = val }
  s.show = op.show
  s.make = function(parent)
    local K = LP.Look
    local c = CreateFrame("Frame", nil, parent)
    c:SetHeight(K.CTRL_H)
    c.op = K.Select(c, f.items, op.get, op.set, 90)
    c.op:SetPoint("LEFT")
    c.value = F.Control(c, val)
    c.value:SetPoint("LEFT", c.op, "RIGHT", 6, 0)
    c.unit = K.Text(c, UNIT[nf.key] or nf.label:lower(), "body", K.C.dim)
    c.unit:SetPoint("LEFT", c.value, "RIGHT", 6, 0)
    function c:Refresh()
      self.op:Refresh() self.value:Refresh()
      local on = val.show()
      self.value:SetShown(on) self.unit:SetShown(on)
      self:SetWidth(self.op:GetWidth() + (on and self.value:GetWidth() + self.unit:GetStringWidth() + 12 or 0))
    end
    function c:Fit(room)
      self.op:Fit(math.max(70, room - self.value:GetWidth() - self.unit:GetStringWidth() - 12))
      self:Refresh()
    end
    c:Refresh()
    return c
  end
  return s
end

local function TriggerFields(i, def, core)
  local out, fields = {}, def and def.fields or {}
  local n, at = 0, 1
  while at <= #fields do
    local f, nf = fields[at], fields[at + 1]
    local pair = (f.items == B.OPS or f.items == B.OPS_ANY) and nf and nf.kind == "number"
    local main = f.core or pair and nf.core
    if not core or n < core or not main then
      local s = pair and CompareField(i, f, nf, core ~= nil) or TriggerField(i, f, core ~= nil)
      if not core or main or s.show() and F.IsChanged(s) then
        out[#out + 1] = s
        n = n + (main and s.show() and 1 or 0)
      end
    end
    at = at + (pair and 2 or 1)
  end
  return out
end

local function TriggerDef(i)
  local t = TriggerRoot(i)()
  return t and Find(B.TRIGGER_TYPES, t.type)
end

local function HiddenNote(i, def)
  local text = def and def.hidden and def.hidden(TriggerRoot(i)())
  return text and { kind = "note", text = text } or nil
end

local function CombatNote(i, def)
  if not (def and def.value == "aura") then return nil end
  local function Text()
    local cfg = B.ApplyOptions(R.cfg)
    local t = cfg and cfg.triggers and cfg.triggers[i]
    return t and t.type == "aura" and LP.Aura.Container.Note(cfg, i, R.s) or nil
  end
  return { kind = "note", text = "", textFn = function() return Text() or "" end, show = function() return Text() ~= nil end,
    tip = LP.Aura.Container.NOTE_HELP }
end

function Parts.WhenCore()
  local def = TriggerDef(1)
  local specs, key = { TypeChoice(1, "What") }, ""
  if def then
    for _, s in ipairs(TriggerFields(1, def, 3)) do specs[#specs + 1] = s key = key .. ":" .. s.keys[#s.keys] end
    if not def.main and def.note then specs[#specs + 1] = { kind = "note", text = def.note } end
    local hidden = HiddenNote(1, def)
    if hidden then specs[#specs + 1] = hidden key = key .. ":hidden" end
    specs[#specs + 1] = CombatNote(1, def)
  end
  return specs, "when:core:" .. (def and def.value or "?") .. key
end

local function TriggerName(i)
  local t = TriggerRoot(i)()
  local def = t and Find(B.TRIGGER_TYPES, t.type)
  local line = t and B.CardLine({ triggers = { t } }, nil, "when") or ""
  return line ~= "" and line or (def and def.label) or ("Trigger " .. i)
end

Parts.TriggerName = TriggerName

function Parts.TriggerProblem(i)
  local cfg = B.DefaultCfg("icon")
  cfg.triggers = { TriggerRoot(i)() }
  return B.Validate(cfg)
end

function Parts.WhenParts()
  local out = {}
  local n = R.cfg.triggers and #R.cfg.triggers or 0
  for i = 1, n do
    local def = TriggerDef(i)
    local specs = { TypeChoice(i, "What") }
    for _, s in ipairs(TriggerFields(i, def)) do specs[#specs + 1] = s end
    if def and def.note then specs[#specs + 1] = { kind = "note", text = def.note } end
    specs[#specs + 1] = HiddenNote(i, def)
    specs[#specs + 1] = CombatNote(i, def)
    if n > 1 then
      specs[#specs + 1] = { label = "", kind = "button", text = "Delete", confirm = true, onClick = function()
        B.RemoveTrigger(R.cfg, i)
        R.optPart = nil
        F.changed()
      end }
    end
    out[#out + 1] = { name = TriggerName(i), id = "when:" .. i, key = "when:" .. i .. ":" .. (def and def.value or "?"), specs = specs }
  end
  out[#out + 1] = { name = "+ And also", dim = true, onClick = function(anchor)
    TypeMenu(anchor, nil, function(v)
      local t = B.NewTrigger(v)
      table.insert(R.cfg.triggers, t)
      R.Fresh("when", R.cfg.triggers, t)
      R.optPart = "when:" .. #R.cfg.triggers
      F.changed()
    end)
  end }
  out[#out + 1] = { sep = true }
  local items = function()
    local list = {}
    for i = 1, #(R.cfg.triggers or {}) do list[i] = { value = i, label = TriggerName(i) } end
    return list
  end
  out[#out + 1] = { name = "More", key = "when:advanced", specs = {
    P(Parts.Cfg, "Show this when", "activation", "choice", { items = Items({ { "all", "All of these" }, { "any", "Any of these" }, { "custom", "My own code" } }), seg = true }),
    P(Parts.Cfg, "Take icon, name and time from", "infoFrom", "choice", { items = items, default = 1, select = true }),
    P(Parts.Cfg, "My own code", "activationCode", "code", { show = function() return R.cfg.activation == "custom" end }),
  } }
  return out
end
