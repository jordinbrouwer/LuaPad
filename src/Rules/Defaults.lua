local LP = LuaPad
local B = LP.Builder
local Find = LP.Util.Find
local Copy = LP.DeepCopy

function B.ActionDefaults(kind)
  if kind == "sound" then return { type = kind } end
  if kind == "text" then
    return { type = kind, text = "", color = LuaPad.Setting("textColor"), size = LuaPad.Setting("textSize"),
      duration = LuaPad.Setting("textDuration"), pos = "top", icon = "icon", bar = "none",
      font = LuaPad.Setting("textFont"), outline = LuaPad.Setting("textOutline") }
  end
  if kind == "timer" then
    return { type = kind, image = 134400, text = "", duration = 60, size = 48, pos = "center", doneText = "", doneSound = 8959 }
  end
  if kind == "flash" then return { type = kind, color = LuaPad.Setting("flashColor"), duration = 1 } end
  if kind == "emote" then return { type = kind, token = "WAVE" } end
  if kind == "speak" then return { type = kind, text = "", rate = LuaPad.Setting("speechRate") } end
  if kind == "glow" then return { type = kind, duration = LuaPad.Setting("glowSeconds") } end
  if kind == "say" then return { type = kind, text = "", channel = "GROUP" } end
  if kind == "code" then return { type = kind, code = "" } end
  if kind == "glowext" then return { type = kind, target = "unit", unit = "trigger", style = "pixel", color = { 1, 0.82, 0.2, 1 } } end
  if kind == "unglow" then return { type = kind } end
  if kind == "anim" then return { type = kind, preset = "pulse", speed = 1 } end
  return { type = "chat", text = "" }
end

function B.NewTrigger(kind)
  local def = Find(B.TRIGGER_TYPES, kind) or B.TRIGGER_TYPES[1]
  return Copy(def.defaults)
end

function B.NewText(text, point, x, y, size)
  return { text = text or "%name", point = point or "CENTER", x = x or 0, y = y or 0, font = "Default",
    size = size or 14, color = { 1, 1, 1, 1 }, outline = "outline", shown = true }
end

function B.NewCondition()
  return { checks = { { trigger = 1, prop = "remaining", op = "<", value = 5 } }, match = "all", set = { glow = true }, sound = 0 }
end

-- Not in DefaultCfg: a saved rule holds only what differs from that, so another default would move old rules.
function B.NewDefault(kind)
  local cfg = B.DefaultCfg(kind)
  if cfg.kind == "bar" then cfg.display.texts[1].x = cfg.display.height + 4 end
  return cfg
end

local KIND_SIZE = { icon = { 56, 56 }, bar = { 220, 24 }, text = { 200, 32 }, texture = { 128, 128 }, progress = { 64, 64 }, model = { 128, 128 }, none = { 56, 56 } }

function B.DefaultCfg(kind)
  kind = Find(B.KINDS, kind) and kind or "icon"
  local size = KIND_SIZE[kind]
  local texts = {}
  if kind == "icon" then
    texts = { B.NewText("%remaining", "CENTER", 0, 0, 16), B.NewText("%stacks", "BOTTOMRIGHT", -2, 2, 12) }
  elseif kind == "bar" then
    texts = { B.NewText("%name", "LEFT", 4, 0, 12), B.NewText("%remaining", "RIGHT", -4, 0, 12) }
  elseif kind == "text" then
    texts = { B.NewText("%name %remaining", "CENTER", 0, 0, 20) }
  end
  return {
    v = 2,
    kind = kind,
    display = {
      point = "CENTER", x = 0, y = 150, width = size[1], height = size[2], alpha = 1, strata = "MEDIUM", scale = 1,
      icon = { source = "trigger", texture = 134400, zoom = 0.3, keepAspect = true, desaturate = false,
        desaturateInactive = true, tint = { 1, 1, 1, 1 }, swipe = true, reverse = false, edge = false },
      bar = { texture = "Blizzard", color = { 0.2, 0.6, 1, 1 }, bg = { 0, 0, 0, 0.5 }, orientation = "HORIZONTAL",
        inverse = false, icon = true, iconSide = "LEFT", spark = true },
      texture = { path = "Interface\\Cooldown\\star4", color = { 1, 1, 1, 1 }, blend = "ADD", rotation = 0, mirror = false },
      texts = texts,
      glow = { shown = false, style = "pixel", color = { 1, 0.8, 0.2, 1 } },
      border = { shown = kind == "icon" or kind == "bar", size = 1, color = { 0, 0, 0, 1 } },
      background = { shown = kind == "bar", color = { 0, 0, 0, 0.5 } },
    },
    triggers = { B.NewTrigger("aura") },
    activation = "all",
    activationCode = "return t[1]",
    infoFrom = 1,
    conditions = {},
    actions = { show = {}, hide = {} },
    anim = {
      start = { preset = "none", duration = 0.2 },
      main = { preset = "none", speed = 1, onlyWhen = 0 },
      finish = { preset = "none", duration = 0.2 },
    },
    load = { combat = "any", group = "any", mounted = "any", vehicle = "any", petBattle = "no" },
  }
end

-- A set ({ TANK = true }) would be merged key by key, ticking its default again: keep sets out of defaults.
local LISTS = { texts = true, triggers = true, conditions = true, show = true, hide = true, tint = true, color = true, bg = true }

function B.FillMissing(dst, src)
  for k, v in pairs(src) do
    if dst[k] == nil or (type(v) == "table" and type(dst[k]) ~= "table") then
      dst[k] = Copy(v)
    elseif type(v) == "table" and not LISTS[k] then
      B.FillMissing(dst[k], v)
    end
  end
end
B.FillMissing = B.FillMissing
