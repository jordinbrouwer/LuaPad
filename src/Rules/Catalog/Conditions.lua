local LP = LuaPad
local B = LP.Builder
local Blank = LP.Util.Blank
local Copy = LP.DeepCopy
local Find = B.Find

B.STRING_OPS = {
  { value = "==", label = "is" }, { value = "~=", label = "is not" },
  { value = "find", label = "contains" }, { value = "match", label = "matches pattern" },
}
B.CHOICE_OPS = { { value = "==", label = "is" }, { value = "~=", label = "is not" } }

local function Call(fn, ...)
  if type(fn) ~= "function" then return false end
  local ok, v = pcall(fn, ...)
  return ok and v and true or false
end

B.COND_GLOBALS = {
  { value = "combat", label = "I am in combat", events = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" },
    test = function()
      local Load = LP.Aura and LP.Aura.Load
      if Load and Load.InCombat then return Load.InCombat() and true or false end
      return Call(UnitAffectingCombat, "player")
    end },
  { value = "hastarget", label = "I have a target", events = { "PLAYER_TARGET_CHANGED" },
    test = function() return Call(UnitExists, "target") end },
  { value = "attackable", label = "My target can be attacked", events = { "PLAYER_TARGET_CHANGED", "UNIT_FLAGS:target", "UNIT_FACTION:target" },
    test = function() return Call(UnitCanAttack, "player", "target") and not Call(UnitIsDeadOrGhost, "target") end },
  { value = "targetplayer", label = "My target is a player", events = { "PLAYER_TARGET_CHANGED" },
    test = function() return Call(UnitIsPlayer, "target") end },
  { value = "group", label = "I am in a group", events = { "GROUP_ROSTER_UPDATE" },
    test = function() return Call(IsInGroup) end },
  { value = "raid", label = "I am in a raid", events = { "GROUP_ROSTER_UPDATE" },
    test = function() return Call(IsInRaid) end },
  -- Classic has no mount event; these change when you mount there.
  { value = "mounted", label = "I am mounted", events = { "PLAYER_MOUNT_DISPLAY_CHANGED", "COMPANION_UPDATE", "UNIT_AURA:player" },
    test = function() return Call(IsMounted) end },
  { value = "resting", label = "I am resting", events = { "PLAYER_UPDATE_RESTING" },
    test = function() return Call(IsResting) end },
  { value = "always", label = "Always", events = {}, test = function() return true end },
}

function B.CheckSource(ch)
  if type(ch) ~= "table" then return "trigger" end
  if type(ch.checks) == "table" then return "group" end
  if ch.source then return ch.source end
  if ch.prop == "incombat" then return "global" end
  return "trigger"
end

function B.CheckGlobal(ch)
  return ch.global or (ch.prop == "incombat" and "combat") or nil
end

local propCache = setmetatable({}, { __mode = "k" })
local ACTIVE = { value = "active", key = "active", label = "What it watches is true", type = "bool" }

local Choices
function Choices(items)
  if type(items) == "function" then return function() return Choices(items()) end end
  if type(items) ~= "table" then return items end
  local out = {}
  for _, it in ipairs(items) do
    if it.value ~= "any" then out[#out + 1] = it end
  end
  return out
end

function B.CondProps(triggerType)
  local def = Find(B.TRIGGER_TYPES, triggerType)
  local src = def and def.props or B.COND_PROPS
  if propCache[src] then return propCache[src] end
  local list, hasActive = {}, false
  for _, p in ipairs(src) do
    local key = p.key or p.value
    if key and key ~= "incombat" then
      local ty = p.type or (p.number and "number") or (src == B.COND_PROPS and "bool") or "number"
      list[#list + 1] = { value = key, key = key, label = p.label or key, type = ty, items = Choices(p.items) }
      if key == "active" then hasActive = true end
    end
  end
  if not hasActive then table.insert(list, 1, ACTIVE) end
  propCache[src] = list
  return list
end

function B.CondProp(triggerType, key)
  return Find(B.CondProps(triggerType), key)
end

function B.OpsFor(ty)
  if ty == "number" then return B.OPS end
  if ty == "string" then return B.STRING_OPS end
  if ty == "choice" then return B.CHOICE_OPS end
  return {}
end

function B.NewCheck(source, triggers)
  if source == "global" then return { source = "global", global = "combat", value = true } end
  if source == "code" then return { source = "code", code = "return true" } end
  if source == "group" then return { match = "any", checks = { { trigger = 1, prop = "active", value = true } } } end
  local t = triggers and triggers[1]
  local props = B.CondProps(t and t.type)
  local p = Find(props, "remaining") or props[1]
  local ch = { trigger = 1, prop = p.value }
  if p.type == "number" then ch.op, ch.value = "<", 5
  elseif p.type == "bool" then ch.value = true
  else ch.op, ch.value = "==", p.items and p.items[1] and p.items[1].value or "" end
  return ch
end

local ICONISH = { icon = true, bar = true }
local BORDERED = { icon = true, bar = true, texture = true, progress = true, model = true }
B.COND_CHANGES = {
  { value = "alpha", label = "Opacity", plain = "Fade", core = true, type = "slider", min = 0, max = 1, step = 0.05, default = 0.5 },
  { value = "scale", label = "Scale", plain = "Bigger", core = true, type = "slider", min = 0.2, max = 4, step = 0.05, default = 1.2 },
  { value = "width", label = "Width", type = "number", min = 1, max = 2048, default = 64 },
  { value = "height", label = "Height", type = "number", min = 1, max = 2048, default = 64 },
  { value = "x", label = "Offset X", type = "number", min = -4000, max = 4000, default = 0 },
  { value = "y", label = "Offset Y", type = "number", min = -4000, max = 4000, default = 0 },
  { value = "icon.tint", label = "Icon colour", plain = "Colour", core = true, type = "color", default = { 1, 0.25, 0.25, 1 }, kinds = ICONISH },
  { value = "icon.desaturate", label = "Desaturate", aliases = "grey", type = "bool", default = true, kinds = ICONISH },
  { value = "icon.desaturateInactive", label = "Desaturate when inactive", aliases = "grey", type = "bool", default = true, kinds = ICONISH },
  { value = "icon.desaturation", label = "Desaturation (with Desaturate)", aliases = "grey", type = "slider", min = 0, max = 1, step = 0.05, default = 1, kinds = ICONISH },
  { value = "icon.zoom", label = "Icon zoom", type = "slider", min = 0, max = 1, step = 0.05, default = 0.5, kinds = ICONISH },
  { value = "icon.swipe", label = "Cooldown swipe", type = "bool", default = false, kinds = { icon = true } },
  { value = "bar.color", label = "Bar colour", plain = "Colour", core = true, type = "color", default = { 1, 0.25, 0.25, 1 }, kinds = { bar = true } },
  { value = "bar.bg", label = "Bar background", type = "color", default = { 0.3, 0, 0, 0.6 }, kinds = { bar = true } },
  { value = "bar.texture", label = "Bar style", aliases = "texture", type = "choice", items = "BAR_TEXTURES", default = "Flat", kinds = { bar = true } },
  { value = "bar.inverse", label = "Bar reverse fill", type = "bool", default = true, kinds = { bar = true } },
  { value = "bar.orientation", label = "Bar orientation", type = "choice", items = "ORIENTATIONS", default = "VERTICAL", kinds = { bar = true } },
  { value = "bar.spark", label = "Bar spark", aliases = "spark", type = "bool", default = false, kinds = { bar = true } },
  { value = "texture.color", label = "Picture colour", aliases = "texture", plain = "Colour", core = true, type = "color", default = { 1, 0.25, 0.25, 1 }, kinds = { texture = true } },
  { value = "texture.rotation", label = "Picture rotation", aliases = "texture", type = "slider", min = 0, max = 360, step = 5, default = 90, kinds = { texture = true } },
  { value = "texture.mirror", label = "Picture mirrored", aliases = "texture", type = "bool", default = true, kinds = { texture = true } },
  { value = "progress.color", label = "Ring colour", plain = "Colour", core = true, type = "color", default = { 1, 0.25, 0.25, 1 }, kinds = { progress = true } },
  { value = "glow.shown", label = "Glow", plain = "Glow", core = true, type = "bool", default = true },
  { value = "glow.style", label = "Glow type", type = "choice", items = "GLOW_STYLES", default = "button" },
  { value = "glow.color", label = "Glow colour", type = "color", default = { 1, 0.25, 0.25, 1 } },
  { value = "border.shown", label = "Border", type = "bool", default = true, kinds = BORDERED },
  { value = "border.color", label = "Border colour", type = "color", default = { 1, 0.25, 0.25, 1 }, kinds = BORDERED },
  { value = "border.size", label = "Border size", type = "number", min = 0, max = 32, default = 2, kinds = BORDERED },
  { value = "background.shown", label = "Background", type = "bool", default = true },
  { value = "background.color", label = "Background colour", type = "color", default = { 0.3, 0, 0, 0.6 } },
}
B.COND_TEXT_CHANGES = {
  { key = "shown", label = "shown", type = "bool", default = false },
  { key = "text", label = "text", type = "text", default = "%name" },
  { key = "color", label = "colour", type = "color", default = { 1, 0.25, 0.25, 1 } },
  { key = "size", label = "size", type = "number", min = 4, max = 128, default = 24 },
  { key = "x", label = "x offset", type = "number", min = -2000, max = 2000, default = 0 },
  { key = "y", label = "y offset", type = "number", min = -2000, max = 2000, default = 0 },
}

local function TextChange(index, def)
  local who = index == "*" and "All texts" or ("Text " .. index)
  return { value = ("texts.%s.%s"):format(index, def.key), label = who .. ": " .. def.label, type = def.type,
    min = def.min, max = def.max, step = def.step, default = def.default }
end

function B.ConditionChanges(cfg)
  local kind = cfg and cfg.kind or "icon"
  local list = {}
  if kind == "none" then return list end
  for _, def in ipairs(B.COND_CHANGES) do
    if not def.kinds or def.kinds[kind] then list[#list + 1] = def end
  end
  local texts = cfg and cfg.display and cfg.display.texts or {}
  if #texts > 1 then
    for _, def in ipairs(B.COND_TEXT_CHANGES) do list[#list + 1] = TextChange("*", def) end
  end
  for i = 1, #texts do
    for _, def in ipairs(B.COND_TEXT_CHANGES) do list[#list + 1] = TextChange(i, def) end
  end
  return list
end

function B.ChangeDef(path)
  if type(path) ~= "string" then return end
  local def = Find(B.COND_CHANGES, path)
  if def then return def end
  local index, key = path:match("^texts%.([%d%*]+)%.([%a_]+)$")
  if index then
    for _, t in ipairs(B.COND_TEXT_CHANGES) do
      if t.key == key then return TextChange(index, t) end
    end
  end
end

function B.NewChange(path)
  local def = B.ChangeDef(path)
  return { path = path, value = def and Copy(def.default) }
end

function B.NewCondition(triggers)
  return { always = true, checks = { B.NewCheck("trigger", triggers) }, changes = { B.NewChange("glow.shown") } }
end

local LEGACY_SET = {
  alpha = { "alpha" }, scale = { "scale" }, iconTint = { "icon.tint" }, glow = { "glow.shown" },
  barColor = { "bar.color" }, textColor = { "texts.*.color" }, textSize = { "texts.*.size" },
}
B.LEGACY_SET_ORDER = { "alpha", "scale", "iconTint", "desaturate", "glow", "barColor", "textColor", "textSize" }

function B.LegacySetChanges(set)
  local out = {}
  if type(set) ~= "table" then return out end
  for _, key in ipairs(B.LEGACY_SET_ORDER) do
    local v = set[key]
    if v ~= nil then
      if key == "desaturate" then
        out[#out + 1] = { path = "icon.desaturate", value = v and true or false }
        -- "Not grey" used to win over "grey while inactive" too.
        if not v then out[#out + 1] = { path = "icon.desaturateInactive", value = false } end
      else
        out[#out + 1] = { path = LEGACY_SET[key][1], value = Copy(v) }
      end
    end
  end
  return out
end

function B.ReadCondition(c)
  if type(c) ~= "table" then return { checks = {}, changes = {}, actions = {} } end
  local sound = tonumber(c.sound)
  if c.set == nil and not (sound and sound > 0) then return c end
  local out = {}
  for k, v in pairs(c) do out[k] = v end
  out.set, out.sound = nil, nil
  out.changes = B.LegacySetChanges(c.set)
  for _, ch in ipairs(type(c.changes) == "table" and c.changes or {}) do out.changes[#out.changes + 1] = ch end
  out.actions = {}
  for _, a in ipairs(type(c.actions) == "table" and c.actions or {}) do out.actions[#out.actions + 1] = a end
  if sound and sound > 0 then table.insert(out.actions, 1, { type = "sound", sound = sound }) end
  if out.always == nil then out.always = true end
  return out
end

function B.ConditionNeeds(conditions)
  local needs = { events = {} }
  local seen = {}
  local function Walk(checks)
    for _, ch in ipairs(type(checks) == "table" and checks or {}) do
      local src = B.CheckSource(ch)
      if src == "group" then
        Walk(ch.checks)
      elseif src == "global" then
        local g = Find(B.COND_GLOBALS, B.CheckGlobal(ch))
        for _, ev in ipairs(g and g.events or {}) do
          if not seen[ev] then
            seen[ev] = true
            needs.events[#needs.events + 1] = ev
          end
        end
      elseif src == "code" then
        needs.code = true
      elseif ch.prop == "remaining" then
        needs.time = true
      end
    end
  end
  for _, c in ipairs(type(conditions) == "table" and conditions or {}) do
    if type(c) == "table" then Walk(c.checks) end
  end
  return needs
end

B.ACTION_PHASES = { "init", "show", "hide", "load", "unload" }

for _, item in ipairs({
  { value = "glowext", label = "Make a frame glow" },
  { value = "unglow", label = "Stop the glow of this snippet" },
  { value = "anim", label = "Play an animation" },
}) do
  B.ALL_ACTIONS[#B.ALL_ACTIONS + 1] = item
  B.ACTIONS[#B.ACTIONS + 1] = item
end

for _, key in ipairs({ "sound", "speak", "chat", "glow", "code" }) do Find(B.ALL_ACTIONS, key).core = true end

if not Find(B.SOUNDS, "file") then B.SOUNDS[#B.SOUNDS + 1] = { value = "file", label = "Sound file..." } end
if not Find(B.CHANNELS, "WHISPER") then
  B.CHANNELS[#B.CHANNELS + 1] = { value = "WHISPER", label = "Whisper to..." }
end

B.SOUND_CHANNELS = {
  { value = "Master", label = "Master" }, { value = "SFX", label = "Effects" }, { value = "Music", label = "Music" },
  { value = "Ambience", label = "Ambience" }, { value = "Dialog", label = "Dialog" },
}
B.GLOW_TARGETS = {
  { value = "frame", label = "Something else (by name)" },
  { value = "spell", label = "Action button of a spell" },
  { value = "unit", label = "Someone's health bar" },
}
B.GLOW_EXT_STYLES = {
  { value = "pixel", label = "Pixel lines" }, { value = "button", label = "Action button" },
  { value = "autocast", label = "Sparkles" }, { value = "proc", label = "Proc" },
}
B.GLOW_UNITS = {
  { value = "trigger", label = "Who the snippet is about" }, { value = "player", label = "Me" },
  { value = "target", label = "My target" }, { value = "focus", label = "My focus" }, { value = "pet", label = "My pet" },
}

local baseActionProblem = B.ActionProblem
function B.ActionProblem(a, what)
  local problem = baseActionProblem(a, what)
  if problem then return problem end
  if a.type == "sound" and a.sound == "file" and Blank(a.file) then return what .. ": type where the sound file is." end
  if a.type == "sound" and a.every ~= nil and not (tonumber(a.every) and tonumber(a.every) >= 0) then
    return what .. ": repeat every ... seconds must be a number."
  end
  if a.type == "glowext" then
    local target = a.target or "frame"
    if not Find(B.GLOW_TARGETS, target) then return what .. ": pick what should glow." end
    if target == "frame" and Blank(a.frame) then return what .. ": type its name in the game." end
    if target == "spell" and not (tonumber(a.spell) and tonumber(a.spell) > 0) then return what .. ": fill in the spell number of the button." end
  end
  if a.type == "anim" and not Find(B.ANIM_MAIN, a.preset) then return what .. ": pick an animation." end
end

local function CheckProblem(ch, where, triggers, depth)
  if type(ch) ~= "table" then return where .. ": pick what to check." end
  local src = B.CheckSource(ch)
  if src == "group" then
    if depth > 1 then return where .. ": a group can't hold another group." end
    if #ch.checks == 0 then return where .. ": add a check to the group." end
    for _, sub in ipairs(ch.checks) do
      local problem = CheckProblem(sub, where, triggers, depth + 1)
      if problem then return problem end
    end
  elseif src == "global" then
    if not Find(B.COND_GLOBALS, B.CheckGlobal(ch)) then return where .. ": pick what to check." end
  elseif src == "code" then
    return B.CodeProblem(where, ch.code, "local t, info = ...\n")
  elseif src == "trigger" then
    local n = tonumber(ch.trigger)
    if not (n and triggers[n]) then return where .. ": pick one of the triggers." end
    local prop = B.CondProp(triggers[n].type, ch.prop)
    if not prop then return where .. ": pick what to check." end
    if prop.type == "number" then
      if not Find(B.OPS, ch.op) then return where .. ": pick less than, more than or something else." end
      if not tonumber(ch.value) then return where .. ": fill in a number." end
    elseif prop.type ~= "bool" then
      if not Find(B.OpsFor(prop.type), ch.op or "==") then return where .. ": pick less than, more than or something else." end
      if ch.op == "match" and not pcall(string.find, "", tostring(ch.value or "")) then
        return where .. ": the pattern is not valid."
      end
    end
  else
    return where .. ": pick what to check."
  end
end

local ROW = { texts = "NewText", ticks = "NewTick", extras = "NewExtraTexture" }
local function WholePart(path)
  local parts = {}
  for p in path:gmatch("[^%.]+") do parts[#parts + 1] = p end
  if parts[#parts] == "*" or tonumber(parts[#parts]) then return true end
  for _, kind in ipairs(B.KINDS) do
    local node = B.DefaultCfg(kind.value).display
    for n, p in ipairs(parts) do
      if type(node) ~= "table" then node = nil break end
      if p == "*" or tonumber(p) then
        local new = ROW[parts[n - 1]]
        node = new and B[new] and B[new]() or node[1]
      else
        node = node[p]
      end
    end
    if type(node) == "table" then return true end
  end
end
B.ChangeWholePart = WholePart

function B.ConditionProblem(c, i, triggers)
  if type(c) ~= "table" then return ("Condition %d: remove it or fill it in."):format(i) end
  c = B.ReadCondition(c)
  local where = ("Condition %d"):format(i)
  for _, ch in ipairs(type(c.checks) == "table" and c.checks or {}) do
    local problem = CheckProblem(ch, where, triggers or {}, 1)
    if problem then return problem end
  end
  for n, change in ipairs(type(c.changes) == "table" and c.changes or {}) do
    if type(change) ~= "table" or type(change.path) ~= "string" or not change.path:find("^[%w_][%w_%.%*]*$") then
      return ("%s, change %d: pick what to change."):format(where, n)
    end
    if change.value == nil then return ("%s, change %d: pick a value."):format(where, n) end
    if type(change.value) ~= "table" and WholePart(change.path) then
      return ("%s, change %d: pick what to change."):format(where, n)
    end
  end
  for n, a in ipairs(type(c.actions) == "table" and c.actions or {}) do
    local problem = B.ActionProblem(a, ("%s action %d"):format(where, n))
    if problem then return problem end
  end
end
