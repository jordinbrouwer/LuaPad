local LP = LuaPad
local B = LP.Builder
local Items = LP.Util.Items
local Find = B.Find

B.W = {
  when = "When", show = "Show", change = "Change it when", also = "Also do", only = "Only when",
  settings = "Settings", more = "More options", optional = "optional",
  layer = "Layer", who = "Who", grey = "Grey", one_per_unit = "Show one for each player or enemy",
  all_of = "All of these", any_of = "Any of these", info_from = "Take icon, name and time from",
  otherwise = "otherwise",
  op = { ["<"] = "less than", ["<="] = "at most", ["=="] = "exactly", [">="] = "at least", [">"] = "more than", ["~="] = "not" },
  a_kind = { icon = "an icon", bar = "a bar", text = "text", texture = "a picture", progress = "a progress ring",
    model = "a model", none = "nothing" },
  act = { sound = "Play a sound", speak = "Read text out loud", chat = "Show a message only to me", glow = "Make a spell button glow" },
  chip_code = "My own code",
  phase = { show = "when it appears", hide = "when it goes away", init = "when the snippet starts",
    load = "when it is allowed to show", unload = "when it is no longer allowed to show" },
  anim_phase = { start = "When it appears", main = "While it shows", finish = "When it goes away" },
  done_when = "It knows what to watch", done_show = "It shows on screen", done_does = "It does something",
  done_saved = "It is saved", not_saved = "Not saved yet",
  tip_sound = "Add a sound so you notice it without looking.",
  tip_ending = "Make it stand out when it almost ends.",
  open_card = "Change", close_card = "Close", search = "Search these options", lua = "{ } Lua", steps = "Steps",
  tip_word = "Click to change this.",
  what = "What", and_also = "+ and also...", something_else = "+ Something else...", more_chip = "+ More...",
  size = "Size", move = "Move it", lock = "Lock it in place",
  tip_move = "Shows a handle on the screen: drag it, or move it with the arrow keys.",
  none_note = "This snippet shows nothing. It only does what is under \"Also do\".",
  animations = "Animations",
  character = "Character & class",
  character_note = "These stay with you. Others don't get them when you share the snippet.",
  adjust = "Let others change...", tip_adjust = "Pick what others can change when you share this snippet.",
  adjust_title = "Let others change this snippet",
  settings_line = { "1 setting to pick", "%d settings to pick" },
  preview = "Preview", shown = "Shown", ending = "Almost over", gone = "Gone",
  try = "Try it for 10 sec", tip_try = "Shows it on screen for 10 seconds as if it were happening now. Never types in chat.",
  next = "What's next", now = "Right now", tip = "Tip: %s",
  list = { empty = "Nothing here yet.", empty2 = "A snippet shows something on your screen when something happens in the game.",
    first = "Make your first snippet", tip_first = "We make one together, step by step.", new = "+ New Snippet",
    rule = "No code", lua = "Own code", tip_rule = "Made by clicking, no code needed.", tip_lua = "Made with your own Lua code." },
}
local W = B.W

for _, list in ipairs({ B.DISPLAY_FIELDS, B.LOAD_FIELDS }) do
  for _, f in ipairs(list) do
    if f.word then f.label = W[f.word] end
  end
end
for key, label in pairs(W.act) do
  local item = Find(B.ALL_ACTIONS, key)
  if item then item.plain = label end
end
Find(B.ALL_ACTIONS, "code").plain = W.chip_code

local function Trigger(kind, fields)
  local t = B.NewTrigger(kind)
  for k, v in pairs(fields) do t[k] = v end
  return t
end

local function Pick(answers)
  local pick = type(answers.pick) == "table" and answers.pick or {}
  local name = pick.name
  if type(name) ~= "string" or strtrim(name) == "" then name = pick.id end
  return name ~= nil and tostring(name) or ""
end

local function Answer(goal, answers, key)
  local v = answers[key]
  if v ~= nil then return v end
  for _, q in ipairs(goal.questions) do
    if q.key == key then return q.items[1].value end
  end
end

B.GOALS = {
  { key = "aura", label = "A buff or debuff", desc = "On you, your target or your group", search = "aura",
    icon = "Interface\\Icons\\Spell_Holy_PowerWordShield",
    questions = {
      { key = "unit", label = "On", items = Items({ { "player", "Me" }, { "target", "My target" }, { "group", "Everyone in my group" } }) },
      { key = "when", label = "Show it", items = Items({ { "present", "while it is there" }, { "missing", "when it is missing" } }) },
    },
    make = function(answers, goal)
      local unit = Answer(goal, answers, "unit")
      local pick = type(answers.pick) == "table" and answers.pick or {}
      local auraType = pick.auraType or (unit == "target" and "HARMFUL" or "HELPFUL")
      return Trigger("aura", { names = Pick(answers), unit = unit, when = Answer(goal, answers, "when"), auraType = auraType })
    end },
  { key = "cooldown", label = "A cooldown", desc = "A spell is ready, or not", search = "spell",
    icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    questions = {
      { key = "when", label = "Show it", items = Items({ { "ready", "when it is ready" }, { "cooldown", "while it is on cooldown" },
        { "always", "always, grey while it cools down" } }) },
    },
    make = function(answers, goal)
      return Trigger("cooldown", { spell = Pick(answers), when = Answer(goal, answers, "when") })
    end },
  { key = "resource", label = "Health or a resource", desc = "Low health, mana, energy...",
    icon = "Interface\\Icons\\Spell_Holy_Heal",
    questions = {
      { key = "what", label = "Of", items = Items({ { "health", "My health" }, { "power", "My mana, rage or energy" },
        { "target", "My target's health" } }) },
      { key = "percent", label = "When it is below", items = Items({ { 35, "35%" }, { 20, "20%" }, { 50, "50%" }, { 75, "75%" } }) },
    },
    make = function(answers, goal)
      local what, percent = Answer(goal, answers, "what"), tonumber(Answer(goal, answers, "percent")) or 35
      if what == "power" then return Trigger("power", { unit = "player", op = "<", value = percent, percent = true }) end
      return Trigger("health", { unit = what == "target" and "target" or "player", op = "<", percent = percent })
    end },
  { key = "cast", label = "Someone casts a spell", desc = "Interrupt and dodge warnings", search = "spell", optional = true,
    icon = "Interface\\Icons\\Ability_Kick",
    questions = {
      { key = "unit", label = "Who", items = Items({ { "target", "My target" }, { "focus", "My focus" },
        { "nameplate", "Anyone nearby" }, { "player", "Me" } }) },
    },
    make = function(answers, goal)
      return Trigger("cast", { unit = Answer(goal, answers, "unit"), spells = Pick(answers) })
    end },
  { key = "other", label = "Something else...", desc = "Everything LuaPad can watch",
    icon = "Interface\\Icons\\INV_Misc_QuestionMark", questions = {},
    make = function(answers)
      local t = B.NewTrigger(answers.type)
      local def = Find(B.TRIGGER_TYPES, t.type)
      local name = Pick(answers)
      if name ~= "" and def.main and type(t[def.main]) == "string" then t[def.main] = name end
      return t
    end },
}
for _, goal in ipairs(B.GOALS) do
  local make = goal.make
  goal.value = goal.key
  goal.make = function(answers) return make(type(answers) == "table" and answers or {}, goal) end
end

local COLOUR = { icon = "icon.tint", bar = "bar.color", texture = "texture.color", progress = "progress.color", text = "texts.*.color" }

local function TriggerWith(cfg, prop)
  local triggers = type(cfg) == "table" and type(cfg.triggers) == "table" and cfg.triggers or {}
  local function Has(i)
    local t = triggers[i]
    return type(t) == "table" and Find(B.TRIGGER_TYPES, t.type) and B.CondProp(t.type, prop) ~= nil
  end
  local info = tonumber(cfg.infoFrom) or 1
  if Has(info) then return info end
  for i = 1, #triggers do
    if Has(i) then return i end
  end
end

local function Changes(cfg, ...)
  local out = {}
  for _, path in ipairs({ ... }) do
    if path == "colour" then path = COLOUR[cfg.kind] end
    if path == "glow.shown" and cfg.kind == "text" then path = nil end
    if path and (path:find("^texts") or Find(B.ConditionChanges(cfg), path)) then out[#out + 1] = B.NewChange(path) end
  end
  if #out == 0 and cfg.kind ~= "none" then out[1] = B.NewChange("alpha") end
  return out
end

local function Start(key, label, prop, check, ...)
  local paths = { ... }
  return { key = key, value = key, label = label,
    fits = function(cfg) return type(cfg) == "table" and (prop == nil or TriggerWith(cfg, prop) ~= nil) end,
    make = function(cfg)
      local ch = {}
      for k, v in pairs(check) do ch[k] = v end
      if prop then ch.trigger, ch.prop = TriggerWith(cfg, prop) or 1, prop end
      return { always = true, checks = { ch }, changes = Changes(cfg, unpack(paths)) }
    end }
end

B.COND_STARTS = {
  Start("ending", "It is almost over", "remaining", { op = "<", value = 5 }, "colour", "glow.shown"),
  Start("stacks", "Stacks reach...", "stacks", { op = ">=", value = 3 }, "scale"),
  Start("unusable", "I can't use it", "usable", { value = false }, "icon.desaturate"),
  Start("range", "Out of range", "inRange", { value = false }, "colour"),
  Start("nocombat", "I'm not in combat", nil, { source = "global", global = "combat", value = false }, "alpha"),
}

local function LoadOf(cfg)
  if type(cfg.load) ~= "table" then cfg.load = {} end
  return cfg.load
end

local function SetKeys(holder, name, keys, on)
  local set = type(holder[name]) == "table" and holder[name] or {}
  for _, k in ipairs(keys) do set[k] = on and true or nil end
  holder[name] = next(set) and set or nil
end
local function HasKeys(holder, name, keys)
  local set = type(holder) == "table" and holder[name]
  if type(set) ~= "table" then return false end
  for _, k in ipairs(keys) do
    if not set[k] then return false end
  end
  return true
end

local function LoadChip(key, label, name, keys)
  return { key = key, value = key, label = label,
    get = function(cfg) return HasKeys(cfg.load, name, keys) end,
    set = function(cfg, _, on) SetKeys(LoadOf(cfg), name, keys, on) end }
end

local function MyClass()
  local _, class = UnitClass("player")
  return class or "?"
end

local function SnippetChip(key, label, name, who)
  return { key = key, value = key, label = label,
    get = function(_, snippet) return type(snippet) == "table" and HasKeys(snippet.load, name, { who() }) end,
    set = function(_, snippet, on)
      if type(snippet) ~= "table" then return end
      local load = type(snippet.load) == "table" and snippet.load or {}
      SetKeys(load, name, { who() }, on)
      snippet.load = next(load) and load or nil
    end }
end

B.ONLY_CHIPS = {
  { key = "combat", value = "combat", label = "In combat",
    get = function(cfg) return type(cfg.load) == "table" and cfg.load.combat == "yes" end,
    set = function(cfg, _, on) LoadOf(cfg).combat = on and "yes" or "any" end },
  { key = "nocombat", value = "nocombat", label = "Out of combat",
    get = function(cfg) return type(cfg.load) == "table" and cfg.load.combat == "no" end,
    set = function(cfg, _, on) LoadOf(cfg).combat = on and "no" or "any" end },
  LoadChip("instance", "In a dungeon or raid", "instance", { "party", "raid" }),
  LoadChip("healer", "As healer", "role", { "HEALER" }),
  LoadChip("tank", "As tank", "role", { "TANK" }),
  LoadChip("damage", "As damage", "role", { "DAMAGER" }),
  SnippetChip("character", "On this character", "chars", function() return LP.CharKey() end),
  SnippetChip("class", "On this class", "classes", MyClass),
}
