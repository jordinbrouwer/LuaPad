local LP = LuaPad
local B = LP.Builder
local Find = B.Find
local W = B.W

local MAX_TRIGGERS, MAX_CONDITIONS, MAX_ACTIONS = 3, 2, 3

local function List(v) return type(v) == "table" and v or {} end
local function Low(s) return (tostring(s):gsub("^(%u)(%l)", function(a, b) return a:lower() .. b end)) end
local function Cap(s) return (tostring(s):gsub("^%l", string.upper)) end
local function Plural(n, one, many) return ("%d %s"):format(n, n == 1 and one or many) end

local function Add(parts, text, card, field)
  if text ~= "" then parts[#parts + 1] = { text = text, card = card, field = field } end
end
local function Text(parts)
  local out = {}
  for i, p in ipairs(parts) do out[i] = p.text end
  return table.concat(out)
end
local function Join(into, lists, sep)
  for i, list in ipairs(lists) do
    if i > 1 then Add(into, sep) end
    for _, p in ipairs(list) do into[#into + 1] = p end
  end
  return into
end

local function TriggerParts(t)
  local parts = {}
  local def = type(t) == "table" and Find(B.TRIGGER_TYPES or {}, t.type)
  local line, marks
  if def and def.describe then
    local ok, a, b = pcall(def.describe, t)
    if ok and type(a) == "string" and a ~= "" then line, marks = a, b end
  end
  if not line then
    Add(parts, def and Low(def.label) or (type(t) == "table" and t.type and tostring(t.type)) or "something happens",
      "when", def and def.main)
    return parts
  end
  local at, cut = 1, false
  for _, m in ipairs(List(marks)) do
    local s, e = line:find(tostring(m[1]), at, true)
    if s and e >= s then
      Add(parts, line:sub(at, s - 1), "when")
      Add(parts, line:sub(s, e), "when", m[2])
      at, cut = e + 1, true
    end
  end
  Add(parts, line:sub(at), "when", not cut and def.main or nil)
  return parts
end

local function WhenParts(cfg)
  local triggers, lists = List(cfg.triggers), {}
  for i = 1, math.min(#triggers, MAX_TRIGGERS) do lists[i] = TriggerParts(triggers[i]) end
  if #lists == 0 then lists[1] = { { text = "something happens", card = "when" } } end
  local custom = cfg.activation == "custom" and #triggers > 1
  local parts = Join({}, lists, custom and ", " or cfg.activation == "any" and " or " or " and ")
  if #triggers > MAX_TRIGGERS then Add(parts, " and " .. (#triggers - MAX_TRIGGERS) .. " more", "when") end
  if custom then Add(parts, " (with my own check)", "when", "activationCode") end
  return parts
end

local function ColourName(c)
  if type(c) ~= "table" then return "another colour" end
  local best, bestD
  for _, item in ipairs(B.COLORS) do
    local d = 0
    for i = 1, 3 do d = d + ((tonumber(c[i]) or 0) - item.rgb[i]) ^ 2 end
    if not bestD or d < bestD then best, bestD = item, d end
  end
  return best.label:lower()
end

local NOUNS = { glow = "glow", border = "border", background = "background" }
local MAIN_COLOUR = { ["icon.tint"] = true, ["bar.color"] = true, ["texture.color"] = true, ["progress.color"] = true }

local function ChangeWord(ch)
  local path, v = ch.path, ch.value
  if type(path) ~= "string" then return nil, "another look" end
  if MAIN_COLOUR[path] then return ColourName(v) end
  if path == "scale" then return (tonumber(v) or 1) < 1 and "smaller" or "bigger" end
  if path == "alpha" then return (tonumber(v) or 0) <= 0 and "hidden" or (tonumber(v) or 0) < 1 and "faded" or "fully visible" end
  if path == "icon.desaturate" then return v and Low(W.grey) or "in colour" end
  if path == "icon.desaturateInactive" then return nil, v and "a grey icon when off" or "no grey icon when off" end
  local part, key = path:match("^(%a+)%.(%a+)$")
  if NOUNS[part] and key == "shown" then return nil, (v and "a " or "no ") .. NOUNS[part] end
  if NOUNS[part] and key == "color" then return nil, ("a %s %s"):format(ColourName(v), NOUNS[part]) end
  if path:find("^texts%.[%d%*]+%.color$") then return nil, ColourName(v) .. " text" end
  local def = B.ChangeDef(path)
  return nil, "a different " .. Low(def and def.label or path)
end

local function ActionWord(a)
  if type(a) ~= "table" then return "do something" end
  local item = Find(B.ALL_ACTIONS, a.type)
  local label = W.act[a.type] or (item and item.label) or "do something"
  return Low((label:gsub("%s*%(.-%)", "")))
end

local function ChangesText(c)
  local adj, nouns = {}, {}
  for _, ch in ipairs(List(c.changes)) do
    local a, n = ChangeWord(type(ch) == "table" and ch or {})
    if a then adj[#adj + 1] = a else nouns[#nouns + 1] = n end
  end
  local verb, text = "Turn it ", table.concat(adj, ", ")
  if #adj > 0 and #nouns > 0 then
    text = text .. " with " .. table.concat(nouns, " and ")
  elseif #nouns > 0 then
    verb, text = "Give it ", table.concat(nouns, " and ")
  end
  local actions = List(c.actions)
  if #actions > 0 then
    local act = ActionWord(actions[1])
    if text == "" then verb, text = "", act else text = text .. ", and " .. act end
  end
  if text == "" then verb, text = "", "change nothing yet" end
  return verb, text
end

local function Negate(label) return B.Negate(label, "not: ") end

local BOOLS = {
  usable = { "I can use it", "I can't use it" }, inRange = { "it is in range", "it is out of range" },
  noMana = { "I don't have enough mana or energy for it", "I have enough mana or energy for it" },
}

local CheckText
local function ChecksText(checks, any)
  local out = {}
  for _, ch in ipairs(List(checks)) do out[#out + 1] = CheckText(ch) end
  if #out == 0 then return "something you still have to pick" end
  return table.concat(out, any and " or " or " and ")
end

local triggersNow

function CheckText(ch)
  if type(ch) ~= "table" then return "something you still have to pick" end
  local src = B.CheckSource(ch)
  local v = ch.value
  local want = v == nil or v == true or v == 1 or v == "true" or v == "yes"
  if ch.op == "~=" then want = not want end
  if src == "group" then return "(" .. ChecksText(ch.checks, ch.match == "any") .. ")" end
  if src == "code" then return "my own check passes" end
  if src == "global" then
    local g = Find(B.COND_GLOBALS, B.CheckGlobal(ch))
    local label = g and g.label or "something in the game"
    return Low(want and label or Negate(label))
  end
  local t = triggersNow[tonumber(ch.trigger) or 0]
  local prop = B.CondProp(type(t) == "table" and t.type or nil, ch.prop)
  local op = W.op[ch.op] or tostring(ch.op or "?")
  local value = tostring(ch.value == nil and "?" or ch.value)
  if ch.prop == "remaining" then return ("%s %s sec is left"):format(op, value) end
  if ch.prop == "stacks" then return ("it has %s %s stacks"):format(op, value) end
  if ch.prop == "active" then
    local line = Text(TriggerParts(t))
    return want and line or ("it is not true that " .. line)
  end
  if BOOLS[ch.prop] then return BOOLS[ch.prop][want and 1 or 2] end
  if not prop then return tostring(ch.prop or "something") .. " fits" end
  local label = Low((prop.label:gsub("%s*%(.-%)", "")))
  if prop.type == "bool" then return want and label or Low(Negate(prop.label)) end
  if prop.type == "number" then return ("%s is %s %s"):format(label, op, value) end
  local items = type(prop.items) == "function" and prop.items() or prop.items
  local item = Find(List(items), ch.value)
  local how = Find(B.OpsFor(prop.type), ch.op or "==")
  return ("%s %s %s"):format(label, how and how.label or "is", item and item.label or ('"' .. value .. '"'))
end

function B.CheckLine(ch, triggers)
  triggersNow = List(triggers)
  return CheckText(ch)
end

local function ConditionParts(c, i)
  c = B.ReadCondition(c)
  local verb, text = ChangesText(c)
  local parts = {}
  Add(parts, text, "change", i)
  Add(parts, " when ")
  Add(parts, ChecksText(c.checks, c.match == "any"), "change", i)
  return verb, parts
end

local PHASES = { "show", "hide", "init", "load", "unload" }

local function ActionParts(cfg)
  local actions, out = List(cfg.actions), {}
  for _, phase in ipairs(PHASES) do
    for _, a in ipairs(List(actions[phase])) do
      out[#out + 1] = { text = ActionWord(a) .. (phase == "show" and "" or (" " .. W.phase[phase])), card = "also", field = phase }
    end
  end
  return out
end

local function Empty(v)
  return v == nil or v == false or v == "" or v == "any" or (type(v) == "table" and next(v) == nil)
end

local function Only(set, ...)
  local names = {}
  for _, name in ipairs({ ... }) do names[name] = true end
  for k, on in pairs(type(set) == "table" and set or {}) do
    if on and not names[k] then return false end
  end
  return true
end

local function OnlyParts(cfg, snippet)
  local lists, covered, others = {}, {}, 0
  local load = List(cfg.load)
  for _, chip in ipairs(B.ONLY_CHIPS) do
    local ok, on = pcall(chip.get, cfg, snippet)
    if ok and on and chip.key == "instance" then on = Only(load.instance, "party", "raid") end
    if ok and on then
      lists[#lists + 1] = { { text = Low(chip.label), card = "only", field = chip.key } }
      covered[chip.key] = true
    end
  end
  local base = B.DefaultCfg(cfg.kind).load
  local named = {}
  for k, v in pairs(load) do
    local chip = k == "combat" or k == "role" or (k == "instance" and covered.instance)
    if not chip and not k:find("Not$") and not Empty(v) and v ~= base[k] then
      local order, text
      if B.LoadWord then order, text = B.LoadWord(k, v, load[k .. "Not"]) end
      if text then named[#named + 1] = { order, text } else others = others + 1 end
    end
  end
  table.sort(named, function(a, b) return a[1] < b[1] end)
  for _, it in ipairs(named) do lists[#lists + 1] = { { text = it[2], card = "only" } } end
  for k, v in pairs(List(type(snippet) == "table" and snippet.load or nil)) do
    local chip = (k == "chars" and covered.character) or (k == "classes" and covered.class)
    if not chip and not Empty(v) then others = others + 1 end
  end
  if others > 0 then
    lists[#lists + 1] = { { text = "when " .. Plural(others, "other thing holds", "other things hold"), card = "only" } }
  end
  return Join({}, lists, ", ")
end

local function Cards(cfg, snippet)
  cfg = type(cfg) == "table" and cfg or {}
  triggersNow = List(cfg.triggers)
  local c = { when = WhenParts(cfg), show = {}, change = {}, also = ActionParts(cfg), only = OnlyParts(cfg, snippet) }
  if cfg.kind == "none" and c.also[1] and c.also[1].field == "show" then
    c.first = table.remove(c.also, 1)
  else
    Add(c.show, cfg.kind == nil and "something" or W.a_kind[cfg.kind] or tostring(cfg.kind), "show", "kind")
  end
  for i, cond in ipairs(List(cfg.conditions)) do
    local verb, parts = ConditionParts(cond, i)
    c.change[i] = { verb = verb, parts = parts }
  end
  return c
end

function B.Describe(cfg, snippet)
  local c = Cards(cfg, snippet)
  local parts = {}
  Add(parts, "When ")
  Join(parts, { c.when }, "")
  if c.first then
    Add(parts, ", ")
    parts[#parts + 1] = c.first
  else
    Add(parts, ", show ")
    Join(parts, { c.show }, "")
  end
  Add(parts, ".")
  for i = 1, math.min(#c.change, MAX_CONDITIONS) do
    local cond = c.change[i]
    Add(parts, " " .. cond.verb)
    if cond.verb == "" then cond.parts[1].text = Cap(cond.parts[1].text) end
    Join(parts, { cond.parts }, "")
    Add(parts, ".")
  end
  if #c.change > MAX_CONDITIONS then
    Add(parts, " And ")
    Add(parts, Plural(#c.change - MAX_CONDITIONS, "more change", "more changes"), "change")
    Add(parts, ".")
  end
  if #c.also > 0 then
    Add(parts, " Also ")
    local lists = {}
    for i = 1, math.min(#c.also, MAX_ACTIONS) do lists[i] = { c.also[i] } end
    if #c.also > MAX_ACTIONS then
      lists[#lists + 1] = { { text = Plural(#c.also - MAX_ACTIONS, "more thing", "more things"), card = "also" } }
    end
    Join(parts, lists, " and ")
    Add(parts, ".")
  end
  if #c.only > 0 then
    Add(parts, " Only ")
    Join(parts, { c.only }, "")
    Add(parts, ".")
  end
  return parts
end

function B.Sentence(cfg, snippet)
  return Text(B.Describe(cfg, snippet))
end

function B.CardLine(cfg, snippet, card)
  local c = Cards(cfg, snippet)
  if card == "show" then return Cap(c.first and W.a_kind.none or Text(c.show)) end
  if card == "change" then
    local lines = {}
    for i, cond in ipairs(c.change) do lines[i] = Cap(Text(cond.parts)) end
    return table.concat(lines, "; ")
  end
  if card == "also" then
    local lines = { c.first and c.first.text }
    for _, p in ipairs(c.also) do lines[#lines + 1] = p.text end
    return Cap(table.concat(lines, ", "))
  end
  return Cap(Text(List(c[card])))
end

local function Todo(cfg, problem)
  local card, field = "settings", nil
  if problem:find("^Trigger") or problem:find("^Add a trigger") then
    card = "when"
    if problem:find("^Trigger check") then field = "activationCode" end
    for _, t in ipairs(List(cfg.triggers)) do
      local def = type(t) == "table" and Find(B.TRIGGER_TYPES, t.type)
      if not field and def and def.validate and def.validate(t) then field = def.main end
    end
  elseif problem:find("^Condition") then
    card, field = "change", tonumber(problem:match("^Condition (%d+)"))
  elseif problem:find("^Pick what to show") then
    card, field = "show", "kind"
  elseif problem:find("^%a+ action %d") or problem:find("^Add an action") then
    card, field = "also", (problem:match("^(%a+) action %d") or "show"):lower()
  elseif problem:find("needs to be opened") then
    card = nil
  end
  local text = problem:gsub("^Trigger check: ", ""):gsub("^Trigger %d+: ", ""):gsub("^Trigger: ", "")
    :gsub("^Condition (%d+) action %d+", "Change %1"):gsub("^Condition (%d+), change %d+", "Change %1")
    :gsub("^Condition (%d+)", "Change %1"):gsub("^%a+ action %d+: ", "")
    :gsub("^Add a trigger%.", "Pick what to watch."):gsub("a trigger type", "what to watch")
    :gsub("one of the triggers", "what it looks at")
  return { text = Cap(text), card = card, field = field }
end

function B.Problem(cfg)
  local problem = B.Validate(cfg)
  return problem and Todo(type(cfg) == "table" and cfg or {}, problem).text or nil
end

local function Unsaved(snippet)
  if type(snippet) ~= "table" then return false end
  return snippet.savedCode == nil or LP.IsDirty(snippet) or (snippet.fresh and LP.Setting("newOnAtSave") == 1) or false
end

function B.Next(cfg, snippet)
  cfg = type(cfg) == "table" and cfg or {}
  local out = { done = {}, todo = {} }
  local problem = B.Validate(cfg)
  local todo = problem and Todo(cfg, problem)
  if not (todo and todo.card == "when") and #List(cfg.triggers) > 0 then out.done[#out.done + 1] = W.done_when end
  if cfg.kind ~= "none" and Find(B.KINDS, cfg.kind) then
    out.done[#out.done + 1] = W.done_show
  elseif not problem then
    out.done[#out.done + 1] = W.done_does
  end
  out.todo[1] = todo or nil
  if Unsaved(snippet) then
    out.todo[#out.todo + 1] = { text = W.not_saved }
  elseif type(snippet) == "table" then
    out.done[#out.done + 1] = W.done_saved
  end
  if problem then return out end

  local sound = false
  local function Look(list)
    for _, a in ipairs(List(list)) do
      if type(a) == "table" and (a.type == "sound" or a.type == "speak") then sound = true end
    end
  end
  for _, phase in pairs(List(cfg.actions)) do Look(phase) end
  for _, c in ipairs(List(cfg.conditions)) do
    c = B.ReadCondition(c)
    Look(c.actions)
  end
  if not sound and (Find(B.ACTIONS, "sound") or Find(B.ACTIONS, "speak")) then
    out.tip = { text = W.tip_sound, card = "also" }
  elseif #List(cfg.conditions) == 0 and cfg.kind ~= "none" and B.COND_STARTS[1].fits(cfg) then
    out.tip = { text = W.tip_ending, card = "change" }
  end
  return out
end

function B.Fill(cfg)
  if type(cfg) ~= "table" or (cfg.v ~= nil and cfg.v ~= 2) then return cfg end
  cfg.v = 2
  if cfg.kind == nil then cfg.kind = "icon" end
  B.FillMissing(cfg, B.DefaultCfg(cfg.kind))
  for _, t in ipairs(cfg.triggers) do
    local def = type(t) == "table" and Find(B.TRIGGER_TYPES, t.type)
    if def then B.FillMissing(t, def.defaults) end
  end
  return cfg
end
