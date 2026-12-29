local LP = LuaPad
local B = LP.Builder
local Find = LP.Util.Find

local function CodeProblem(what, code, pre, post)
  code = tostring(code or "")
  if strtrim(code) == "" then return what .. ": type your Lua code." end
  pre = pre or ""
  local fn, err = loadstring(pre .. code .. (post or ""), "=code")
  if fn then return nil end
  local shift = select(2, pre:gsub("\n", ""))
  local line, msg = tostring(err):match("^code:(%d+):%s*(.*)$")
  if line then return ("%s: your code has an error on line %d: %s"):format(what, math.max(1, tonumber(line) - shift), msg) end
  return what .. ": your code has an error: " .. tostring(err)
end
B.CodeProblem = CodeProblem

local function ActionProblem(a, what)
  if type(a) ~= "table" or not a.type then return what .. ": pick what should happen." end
  -- A rule from a newer LuaPad can hold an action this version doesn't know.
  if not Find(B.ACTIONS, a.type) then
    local ext = B.ACTION_EXT[a.type]
    if ext then return ("%s: needs the %s extension (Settings > Extensions)."):format(what, ext) end
    return what .. ": this was made with a newer LuaPad. Update LuaPad to use it."
  end
  if a.type == "sound" and not a.sound then return what .. ": pick a sound." end
  if a.type == "sound" and a.sound == "custom" and not tonumber(a.custom) then return what .. ": fill in the number of the sound." end
  if (a.type == "text" or a.type == "chat" or a.type == "speak" or a.type == "say") and (a.text or "") == "" then
    return what .. ": type a message."
  end
  if a.type == "say" and a.channel == "CHANNEL" and not (tonumber(a.channelNum) and tonumber(a.channelNum) >= 1) then
    return what .. ": fill in the channel number (General is 1, Trade is 2)."
  end
  if a.type == "code" then return CodeProblem(what, a.code, "do\n", "\nend") end
  if a.type == "timer" and not (tonumber(a.duration) and tonumber(a.duration) >= 1) then
    return what .. ": fill in how many seconds the timer runs."
  end
  if a.type == "emote" and not Find(B.EMOTES, a.token) then return what .. ": pick an emote." end
  if a.type == "glow" and not (tonumber(a.spell) and tonumber(a.spell) > 0) then return what .. ": fill in the spell number of the button." end
end

local function TriggerProblem(t, what)
  local def = type(t) == "table" and Find(B.TRIGGER_TYPES, t.type)
  if not def then return what .. ": pick a trigger type." end
  if def.validate then
    local problem = def.validate(t)
    if problem then return what .. ": " .. problem end
  end
  local ty = t.type
  if ty == "item" and not (tonumber(t.item) and tonumber(t.item) > 0) then return what .. ": pick an item. Drag it here or shift-click it." end
  if ty == "health" and not (tonumber(t.percent) and tonumber(t.percent) >= 0 and tonumber(t.percent) <= 100) then
    return what .. ": fill in a percentage from 0 to 100."
  end
  if ty == "power" and not tonumber(t.value) then return what .. ": fill in the number." end
  if (ty == "health" or ty == "power") and not Find(B.OPS, t.op) then return what .. ": pick less than, more than or something else." end
  if ty == "chat" and strtrim(tostring(t.text or "")) == "" then return what .. ": fill in the word to look for." end
  if ty == "event" then
    local key = t.event
    if not (Find(B.EVENT_KEYS, key) or (type(key) == "string" and key:find("^[A-Z][A-Z0-9_]+$"))) then
      return what .. ": pick what should happen."
    end
    if key == "cast" and (strtrim(tostring(t.spell or "")) == "" or tonumber(t.spell) == 0) then return what .. ": type the name of the spell." end
    if key == "resource_gain" and not Find(B.RESOURCES, t.resource) then return what .. ": pick mana, energy or something else." end
    if key == "timer" and not (tonumber(t.seconds) and tonumber(t.seconds) >= 1) then return what .. ": fill in the seconds (1 or more)." end
  end
  if ty == "code" then return CodeProblem(what, t.code, "local function check(event, ...)\n", "\nend") end
end

function B.ConditionProblem(c, i, triggers)
  for _, ch in ipairs(type(c) == "table" and c.checks or {}) do
    local n = tonumber(ch.trigger)
    if not (n and triggers[n]) then return ("Condition %d: pick one of the triggers."):format(i) end
    local prop = Find(B.COND_PROPS, ch.prop)
    if not prop then return ("Condition %d: pick what to check."):format(i) end
    if not Find(B.OPS, ch.op) then return ("Condition %d: pick less than, more than or something else."):format(i) end
    if prop.number and not tonumber(ch.value) then return ("Condition %d: fill in a number."):format(i) end
  end
end

B.ActionProblem = function(a, what) return ActionProblem(a, what) end

function B.Validate(cfg)
  if type(cfg) ~= "table" or cfg.v ~= 2 then return "This snippet needs to be opened once, then it works again." end
  if not Find(B.KINDS, cfg.kind) then return "Pick what to show." end
  local triggers = cfg.triggers or {}
  if #triggers == 0 then return "Add a trigger." end
  for i, t in ipairs(triggers) do
    local problem = TriggerProblem(t, #triggers > 1 and ("Trigger " .. i) or "Trigger")
    if problem then return problem end
  end
  if cfg.activation == "custom" then
    local problem = CodeProblem("Trigger check", cfg.activationCode, "local t = ...\n")
    if problem then return problem end
  end
  for i, c in ipairs(cfg.conditions or {}) do
    local problem = B.ConditionProblem(c, i, triggers)
    if problem then return problem end
  end
  local optionsProblem = B.OptionsProblem and B.OptionsProblem(cfg)
  if optionsProblem then return optionsProblem end
  local actions = cfg.actions or {}
  for _, phase in ipairs(B.ACTION_PHASES or { "show", "hide" }) do
    for i, a in ipairs(actions[phase] or {}) do
      local problem = B.ActionProblem(a, ("%s action %d"):format(phase:sub(1, 1):upper() .. phase:sub(2), i))
      if problem then return problem end
    end
  end
  local any = false
  for _, phase in ipairs(B.ACTION_PHASES or { "show", "hide" }) do
    if #(actions[phase] or {}) > 0 then any = true end
  end
  if cfg.kind == "none" and not any and #(cfg.conditions or {}) == 0 then
    return "Add an action, or pick something to show."
  end
end
