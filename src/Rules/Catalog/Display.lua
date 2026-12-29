local LP = LuaPad
local B = LP.Builder
local Copy = LP.DeepCopy

local function AddKind(item)
  if B.Find(B.KINDS, item.value) then return end
  local at = #B.KINDS + 1
  for i, k in ipairs(B.KINDS) do
    if k.value == "none" then at = i end
  end
  table.insert(B.KINDS, at, item)
end
AddKind({ value = "progress", label = "Progress ring" })
AddKind({ value = "model", label = "Model" })

B.PROGRESS_MODES = { { value = "linear", label = "Straight" }, { value = "circular", label = "Round" } }
B.PROGRESS_DIRECTIONS = {
  { value = "RIGHT", label = "Left to right" }, { value = "LEFT", label = "Right to left" },
  { value = "UP", label = "Bottom to top" }, { value = "DOWN", label = "Top to bottom" },
}
B.PROGRESS_TEXTURES = {
  { value = "Interface\\Buttons\\WHITE8X8", label = "Flat" },
  { value = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", label = "Disc" },
  { value = "Interface\\TargetingFrame\\UI-StatusBar", label = "Blizzard bar" },
  { value = "Interface\\Cooldown\\star4", label = "Star" },
  { value = "Interface\\Cooldown\\ping4", label = "Ring glow" },
}
B.MODEL_SOURCES = {
  { value = "display", label = "Model ID" }, { value = "file", label = "File ID" },
  { value = "creature", label = "Creature ID" }, { value = "unit", label = "A player or creature" },
}
B.JUSTIFY = { { value = "LEFT", label = "Left" }, { value = "CENTER", label = "Centre" }, { value = "RIGHT", label = "Right" } }
B.TICK_MODES = { { value = "percent", label = "Percent of the bar" }, { value = "value", label = "Value / seconds" } }

B.PROGRESS_DEFAULT = { mode = "circular", direction = "RIGHT", texture = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask",
  color = { 0.2, 0.6, 1, 1 }, bgShown = true, bgTexture = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask",
  bg = { 0, 0, 0, 0.5 }, inverse = false }
B.MODEL_DEFAULT = { source = "display", id = 0, unit = "player", zoom = 0, distance = 1, rotation = 0, x = 0, y = 0, z = 0 }

B.KIND_DEFAULTS = {
  progress = { width = 64, height = 64, progress = B.PROGRESS_DEFAULT,
    texts = function() return { B.NewText("%remaining", "CENTER", 0, 0, 16) } end },
  model = { width = 128, height = 128, model = B.MODEL_DEFAULT },
}

local baseDefault = B.DefaultCfg
function B.DefaultCfg(kind)
  local extra = B.KIND_DEFAULTS[kind]
  if not extra then return baseDefault(kind) end
  local cfg = baseDefault("texture")
  cfg.kind = kind
  local d = cfg.display
  for key, value in pairs(extra) do
    if type(value) == "function" then d[key] = value() else d[key] = Copy(value) end
  end
  d.border.shown = false
  return cfg
end

function B.NewTick()
  return { shown = true, mode = "percent", value = 50, color = { 1, 1, 1, 1 }, thickness = 2, length = 0 }
end

function B.NewExtraTexture()
  return { shown = true, path = "Interface\\Cooldown\\star4", color = { 1, 1, 1, 1 }, blend = "ADD", width = 64,
    height = 64, point = "CENTER", x = 0, y = 0, rotation = 0, above = false }
end

B.ANIM_START = {
  { value = "none", label = "None" }, { value = "fade", label = "Fade in" }, { value = "grow", label = "Grow" },
  { value = "shrink", label = "Shrink in" }, { value = "slide", label = "Slide in" },
  { value = "slidetop", label = "Slide from top" }, { value = "slidebottom", label = "Slide from bottom" },
  { value = "slideleft", label = "Slide from left" }, { value = "slideright", label = "Slide from right" },
  { value = "spiral", label = "Spiral" }, { value = "bounce", label = "Bounce" },
  { value = "starshake", label = "Star shake" }, { value = "custom", label = "Custom" },
}
B.ANIM_MAIN = {
  { value = "none", label = "None" }, { value = "pulse", label = "Pulse" }, { value = "spin", label = "Spin" },
  { value = "bounce", label = "Bounce" }, { value = "flash", label = "Flash" }, { value = "shake", label = "Shake" },
  { value = "flip", label = "Flip" }, { value = "wobble", label = "Wobble" },
  { value = "rotateleft", label = "Rotate left" }, { value = "rotateright", label = "Rotate right" },
  { value = "spiralpulse", label = "Spiral + pulse" }, { value = "orbit", label = "Orbit" },
  { value = "custom", label = "Custom" },
}
B.ANIM_FINISH = {
  { value = "none", label = "None" }, { value = "fade", label = "Fade out" }, { value = "shrink", label = "Shrink" },
  { value = "grow", label = "Grow out" }, { value = "slide", label = "Slide out" },
  { value = "slidetop", label = "Slide to top" }, { value = "slidebottom", label = "Slide to bottom" },
  { value = "slideleft", label = "Slide to left" }, { value = "slideright", label = "Slide to right" },
  { value = "spiral", label = "Spiral" }, { value = "bounce", label = "Bounce" },
  { value = "starshake", label = "Star shake" }, { value = "custom", label = "Custom" },
}

B.ANCHOR_TO = {
  { value = "screen", label = "The screen" }, { value = "frame", label = "Something else (by name)" },
  { value = "unitframe", label = "Their health bar" }, { value = "nameplate", label = "Their nameplate" },
}
B.CLONE_GROW = {
  { value = "DOWN", label = "Down" }, { value = "UP", label = "Up" }, { value = "LEFT", label = "Left" },
  { value = "RIGHT", label = "Right" }, { value = "HCENTER", label = "Sideways from the middle" },
  { value = "VCENTER", label = "Up and down from the middle" }, { value = "GRID", label = "Grid" }, { value = "CIRCLE", label = "Circle" },
}
B.CLONE_SORT = { { value = "none", label = "As they come" }, { value = "asc", label = "Low to high" }, { value = "desc", label = "High to low" } }

B.DISPLAY_FIELDS = {
  { key = "kind", label = "Kind", core = true, aliases = "display type texture" },
  { key = "size", label = "Size", core = true, aliases = "width height" },
  { key = "move", label = "Move it", core = true, aliases = "unlock drag position" },
  { key = "time", label = "Time left", core = true, text = "%remaining", aliases = "remaining decimals seconds" },
  { key = "stacks", label = "Stacks", core = true, text = "%stacks" },
  { key = "name", label = "Name", core = true, text = "%name" },
  { key = "swipe", label = "Cooldown shadow", aliases = "cooldown swipe", core = true, path = "icon.swipe", kinds = { icon = true } },
  { key = "border", label = "Border", core = true, path = "border.shown", kinds = { icon = true, bar = true, progress = true, model = true } },
  { key = "texts", label = "Texts and fonts" },
  { key = "glow", label = "Glow", path = "glow.shown" },
  { key = "position", label = "Position", aliases = "anchor point x y scale opacity alpha" },
  { key = "strata", word = "layer", aliases = "strata" },
  { key = "attach", label = "Put it on something", aliases = "anchor frame nameplate" },
  { key = "desaturate", word = "grey", aliases = "desaturate", path = "icon.desaturate", kinds = { icon = true, bar = true } },
  { key = "ticks", label = "Lines and extra pictures", aliases = "texture textures" },
  { key = "clones", word = "one_per_unit", aliases = "clones" },
  { key = "anim", label = "Animations", aliases = "start main finish" },
}
