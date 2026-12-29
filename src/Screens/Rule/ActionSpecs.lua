local LP = LuaPad
local F = LP.Fields
local B = LP.Builder
local R = LP.RuleState
local Parts = LP.Parts
local Find = LP.Util.Find
local P = LP.Fields.P

local PHASE_WORD = { show = "when it appears", hide = "when it goes away", init = "when the snippet starts",
  load = "when it is allowed to show", unload = "when it is no longer allowed to show" }
Parts.PHASE_WORD = PHASE_WORD

local PHASES = { "show", "hide", "init", "load", "unload" }

function Parts.AlsoRows(cfg)
  local rows = {}
  for _, phase in ipairs(PHASES) do
    local list = cfg and cfg.actions and cfg.actions[phase] or {}
    if #list > 0 then
      rows[#rows + 1] = { head = PHASE_WORD[phase]:upper() }
      for i, a in ipairs(list) do rows[#rows + 1] = { phase = phase, i = i, a = a, text = Parts.ActionLine(a, phase, true) } end
    end
  end
  return rows
end

function Parts.CanTest(a) return a ~= nil and LP.Aura ~= nil and LP.Aura.TestAction ~= nil end

function Parts.ActionLine(a, phase, bare)
  local t = a.text and a.text ~= "" and ("\226\128\156" .. a.text .. "\226\128\157") or nil
  local kind = a.type
  local what
  if kind == "speak" then what = t and ("Say " .. t) or "Say something"
  elseif kind == "chat" then what = t and ("Write " .. t .. " in chat") or "Write in chat"
  elseif kind == "say" and a.channel == "HIDDEN" then what = t and ("Send " .. t .. " as a hidden message") or "Send a hidden message"
  elseif kind == "say" then what = t and ("Type " .. t .. " in chat") or "Type in chat"
  elseif kind == "text" then what = t and ("Show " .. t) or "Show text"
  elseif kind == "sound" then
    local s = Find(type(B.SOUNDS) == "function" and B.SOUNDS() or B.SOUNDS, a.sound)
    what = "Play " .. (s and s.label or "a sound")
  elseif kind == "glow" then what = "Make a button glow"
  elseif kind == "code" then what = "Run my own code"
  else
    local def = Find(B.ALL_ACTIONS, kind)
    what = def and def.label or tostring(kind)
  end
  if bare then return what end
  return what .. " " .. (PHASE_WORD[phase] or "")
end

-- A text that shows together with the icon has a line of its own under Show.
function Parts.ActionTypes(phase, now)
  local out = {}
  for _, it in ipairs(B.ACTIONS) do
    if it.value ~= "text" or phase ~= "show" or R.cfg.kind == "none" or now == "text" then out[#out + 1] = it end
  end
  return out
end

function Parts.WhereSpec(root)
  return { label = "Where", kind = "choice", seg = true, items = B.POSITIONS, help = "You can also drag it on your screen.",
    show = function() local a = root() return a ~= nil and a.type == "text" end,
    get = function() local a = root() return a and (a.pos or "top") end,
    set = function(v)
      local a = root()
      if not a then return end
      if v == "custom" then a.x, a.y = LP.Fx.Spot(a) end
      a.pos = v
      F.changed()
    end }
end

function Parts.ActionSpecs(root, few, phase)
  local function of(...) local set = {} for _, k in ipairs({ ... }) do set[k] = true end
    return function() local a = root() return a and set[a.type] or false end end
  local function eq(key, v) return function() local a = root() return a and a[key] == v end end
  local specs = {
    { label = few and "What" or "Also do", kind = "choice", items = function() local a = root() return Parts.ActionTypes(phase, a and a.type) end, select = true, width = 170,
      get = function() local a = root() return a and a.type end,
      set = function(v)
        local a = root()
        if not a or a.type == v then return end
        local new = B.ActionDefaults(v)
        for k in pairs(a) do a[k] = nil end
        for k, x in pairs(new) do a[k] = x end
        F.changed()
      end },
    P(root, "Channel", "channel", "choice", { items = Parts.L("CHANNELS"), show = of("say") }),
    P(root, "Channel number", "channelNum", "number", { min = 1, max = 20, show = function() return of("say")() and eq("channel", "CHANNEL")() end }),
    P(root, "Text", "text", "text", { show = of("text", "chat", "say", "speak"), width = 200, placeholder = "Type the text here" }),
    P(root, "Name", "text", "text", { show = of("timer"), width = 200, placeholder = "Under the icon" }),
    P(root, "Lasts (sec)", "duration", "number", { show = of("timer"), min = 1 }),
    P(root, "Sound", "sound", "choice", { items = Parts.L("SOUNDS"), show = of("sound"), preview = LP.Look.PreviewSound }),
    P(root, "Sound number (ID)", "custom", "number", { width = 90, show = function() return of("sound")() and eq("sound", "custom")() end }),
    P(root, "Sound file", "file", "text", { show = function() return of("sound")() and eq("sound", "file")() end }),
    P(root, "Code", "code", "code", { show = of("code") }),
    P(root, "Emote", "token", "choice", { items = Parts.L("EMOTES"), show = of("emote") }),
    P(root, "Spell number (ID)", "spell", "number", { width = 90, help = "The button of this spell lights up on your action bars.", show = of("glow") }),
    P(root, "What", "target", "choice", { items = Parts.L("GLOW_TARGETS"), show = of("glowext") }),
    P(root, "Its name in the game", "frame", "text", { show = function() return of("glowext")() and eq("target", "frame")() end }),
    P(root, "Spell number (ID)", "spell", "number", { width = 90, help = "The button of this spell lights up on your action bars.", show = function() return of("glowext")() and eq("target", "spell")() end }),
    P(root, "Animation", "preset", "choice", { items = Parts.L("ANIM_MAIN"), show = of("anim") }),
  }
  if few then return specs end
  local more = {
    P(root, "Volume it follows", "soundChannel", "choice", { items = Parts.L("SOUND_CHANNELS"), default = LP.Setting("soundChannel") or "Master", show = of("sound") }),
    P(root, "Repeat after (sec)", "every", "number", { show = of("sound") }),
    P(root, "Stop when it ends", "stop", "bool", { show = of("sound") }),
    P(root, "Colour", "color", "color", { show = of("text", "flash", "glowext") }),
    P(root, "Size", "size", "number", { min = 6, max = 120, show = of("text") }),
    P(root, "Seconds", "duration", "number", { show = of("text", "flash", "glow") }),
    P(root, "Font", "font", "choice", { items = function() return B.FontList and B.FontList() or {} end, show = of("text") }),
    P(root, "Edge of the letters", "outline", "choice", { items = Parts.L("OUTLINES"), show = of("text") }),
    P(root, "Icon number or file", "image", "text", { width = 160, show = of("timer") }),
    P(root, "Icon size", "size", "number", { min = 16, max = 128, show = of("timer") }),
    P(root, "When it ends, say", "doneText", "text", { show = of("timer"), width = 200 }),
    P(root, "Sound at the end", "doneSound", "choice", { items = Parts.L("DONE_SOUNDS"), show = of("timer"), preview = LP.Look.PreviewSound }),
    P(root, "Whisper to", "to", "text", { show = function() return of("say")() and eq("channel", "WHISPER")() end }),
    P(root, "Hide it from my chat", "hide", "bool", { show = function() return of("say")() and eq("channel", "WHISPER")() end }),
    P(root, "To who (empty = my group)", "to", "text", { show = function() return of("say")() and eq("channel", "HIDDEN")() end }),
    P(root, "Speed", "rate", "choice", { items = Parts.L("SPEECH_RATES"), show = of("speak") }),
    P(root, "Who", "unit", "choice", { items = Parts.L("GLOW_UNITS"), show = function() return of("glowext")() and eq("target", "unit")() end }),
    P(root, "Glow type", "style", "choice", { items = Parts.L("GLOW_EXT_STYLES"), show = of("glowext") }),
    P(root, "Speed ", "speed", "slider", { min = 0.25, max = 4, step = 0.25, show = of("anim") }),
  }
  for _, s in ipairs(more) do specs[#specs + 1] = s end
  return specs
end
