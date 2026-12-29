local LP = LuaPad
local F = LP.Fields
local B = LP.Builder
local R = LP.RuleState
local Items = LP.Util.Items
local P = LP.Fields.P
local Parts = LP.Parts

local KINDS_OF = {
  icon = { icon = true, bar = true }, swipe = { icon = true }, bar = { bar = true }, progress = { progress = true },
  model = { model = true }, texture = { texture = true },
  glow = { icon = true, bar = true, texture = true, progress = true, model = true },
  border = { icon = true, bar = true, progress = true, model = true },
  background = { icon = true, bar = true, text = true, texture = true, progress = true, model = true },
}
local function For(part) local k = R.cfg.kind return KINDS_OF[part] == nil or KINDS_OF[part][k] == true end

local SHOWN = function(part) return function() local t = Parts.D()[part] return t and t.shown end end

local function IconSpecs()
  local r = Parts.Sub("icon")
  return {
    P(r, "Which icon", "source", "choice", { items = Items({ { "trigger", "The one it watches" }, { "fixed", "My own icon" } }), seg = true }),
    P(r, "Icon number or file", "texture", "text", { width = 160, show = function() return Parts.D().icon.source == "fixed" end }),
    P(r, "Zoom", "zoom", "slider", { min = 0, max = 0.5, step = 0.05 }),
    P(r, "Don't stretch it", "keepAspect", "bool"),
    P(r, "Always grey", "desaturate", "bool"),
    P(r, "Grey when off", "desaturateInactive", "bool"),
    P(r, "How grey", "desaturation", "slider", { min = 0, max = 1, default = 1, show = function() local i = Parts.D().icon return i.desaturate or i.desaturateInactive end }),
    P(r, "Colour", "tint", "color"),
  }
end

local function SwipeSpecs()
  local r = Parts.Sub("icon")
  return { P(r, "Cooldown shadow", "swipe", "bool"), P(r, "Run it backwards", "reverse", "bool"), P(r, "Bright line", "edge", "bool"),
    P(r, "Show the game's numbers", "numbers", "bool") }
end

local function BarSpecs()
  local r = Parts.Sub("bar")
  local grad = function() return Parts.D().bar.gradient end
  return {
    P(r, "Style", "texture", "choice", { items = Parts.L("BAR_TEXTURES") }),
    P(r, "Lies or stands", "orientation", "choice", { items = Items({ { "HORIZONTAL", "Lies flat" }, { "VERTICAL", "Stands up" } }), select = true }),
    P(r, "Colour", "color", "color"),
    P(r, "Background", "bg", "color"),
    P(r, "Fill from the other side", "inverse", "bool"),
    P(r, "Bright line at the end", "spark", "bool"),
    P(r, "Show icon", "icon", "bool"),
    P(r, "Icon side", "iconSide", "choice", { items = Items({ { "LEFT", "Left" }, { "RIGHT", "Right" } }), select = true, show = function() return Parts.D().bar.icon end }),
    P(r, "Use two colours", "gradient", "bool"),
    P(r, "Second colour", "color2", "color", { default = { 1, 0.2, 0.2, 1 }, show = grad }),
    P(r, "Colours go", "gradientDir", "choice", { items = Parts.L("ORIENTATIONS"), default = "HORIZONTAL", show = grad }),
  }
end

local function ProgressSpecs()
  local r = Parts.Sub("progress")
  local bg = function() return Parts.D().progress.bgShown ~= false end
  return {
    P(r, "Shape", "mode", "choice", { items = Parts.L("PROGRESS_MODES"), seg = true }),
    P(r, "Which way it fills", "direction", "choice", { items = Parts.L("PROGRESS_DIRECTIONS"), show = function() return Parts.D().progress.mode == "linear" end }),
    P(r, "Look of the fill", "texture", "choice", { items = Parts.L("PROGRESS_TEXTURES") }),
    P(r, "Colour", "color", "color"),
    P(r, "Fill from the other side", "inverse", "bool"),
    P(r, "Show background", "bgShown", "bool"),
    P(r, "Background colour", "bg", "color", { show = bg }),
  }
end

local function ModelSpecs()
  local r = Parts.Sub("model")
  return {
    P(r, "Show", "source", "choice", { items = Parts.L("MODEL_SOURCES") }),
    P(r, "ID", "id", "number", { min = 0, width = 90, show = function() return Parts.D().model.source ~= "unit" end }),
    P(r, "Who", "unit", "choice", { items = Parts.L("HEALTH_UNITS"), show = function() return Parts.D().model.source == "unit" end }),
    P(r, "Zoom in on the face", "zoom", "slider", { min = 0, max = 1 }),
    P(r, "How far away", "distance", "slider", { min = 0.2, max = 4, step = 0.1 }),
    P(r, "Turn it", "rotation", "slider", { min = 0, max = 360, step = 5 }),
  }
end

local function PictureSpecs()
  local r = Parts.Sub("texture")
  return {
    P(r, "Picture file or number", "path", "text", { width = 220 }),
    P(r, "Colour", "color", "color"),
    P(r, "Colour effect", "blend", "choice", { items = Items({ { "BLEND", "Normal" }, { "ADD", "Glowing" } }), seg = true }),
    P(r, "Turn it", "rotation", "slider", { min = 0, max = 360, step = 5 }),
    P(r, "Flip it", "mirror", "bool"),
  }
end

local function Remove(list, i) return function()
  B.RemovePart(R.cfg, list, i)
  R.optPart = nil
  F.changed()
end end

local CODES = { { "%name", "Name" }, { "%stacks", "Stacks" }, { "%remaining", "Time left" }, { "%duration", "Total time" },
  { "%value", "Value" }, { "%max", "Highest" }, { "%percent", "Percent" } }

local function CodeChips(root)
  return { label = "Add to the text", kind = "custom", keep = true, help = "The game fills these in for you. Click to add one, click again to take it out.",
    make = function(parent)
      local K, list = LP.Look, {}
      for i, c in ipairs(CODES) do
        list[i] = K.Chip(parent, c[2], function() local t = root() return t ~= nil and (t.text or ""):find(c[1], 1, true) ~= nil end, function()
          local t = root()
          if not t then return end
          local text = t.text or ""
          local a, b = text:find(c[1], 1, true)
          t.text = strtrim(a and (text:sub(1, a - 1) .. text:sub(b + 1)):gsub("  +", " ") or text .. " " .. c[1])
          F.changed()
        end)
      end
      local f = K.Chips(parent, list, 330)
      f.tall = true
      return f
    end }
end

local SECONDS = Items({ { 0, "3" }, { 1, "2.5" }, { 2, "2.50" } })
local UNDER = Items({ { 1, "Under 1 sec" }, { 2, "Under 2 sec" }, { 3, "Under 3 sec" }, { 5, "Under 5 sec" }, { 10, "Under 10 sec" },
  { 20, "Under 20 sec" }, { 30, "Under 30 sec" }, { 0, "The whole time" } })

-- How the time in a text looks. Only there when the text has a time in it.
function Parts.TimeSpecs(r)
  local function Has() local t = r() return t ~= nil and LP.Aura.Region.ShowsTime(t.text) end
  return P(r, "Seconds look like", "decimals", "choice", { items = SECONDS, default = 1, seg = true, show = Has }),
    P(r, "Show decimals", "decimalsUnder", "choice", { items = UNDER, default = 3, select = true, width = 150,
      help = "Before that you see whole seconds. From 1 minute on you see minutes, like 1:05.",
      show = function() return Has() and r().decimals ~= 0 end })
end

local function OwnSpecs(i, r)
  local function El() return r() or {} end
  return {
    P(r, "Text", "text", "text", { width = 200, placeholder = "Type the text here" }),
    { label = "Stick to", kind = "choice", seg = true, help = "It moves along with what it sticks to. You can also drag it on your screen.",
      items = function() return { { value = "on", label = B.Thing(R.cfg):gsub("^t", "T") }, { value = "off", label = "Nothing" } } end,
      get = function() return El().loose and "off" or "on" end,
      set = function(v)
        if v == "off" then LP.Canvas.LooseText(i) else B.StickText(El(), "RIGHT") end
        F.changed()
      end },
    { label = "Where", kind = "choice", select = true, width = 200, items = B.TEXT_SPOTS, show = function() return not El().loose end,
      get = function() local s = B.TextSpot(El()) return s and s.value end,
      set = function(v) B.StickText(El(), v) F.changed() end },
    P(r, "Gone after (sec)", "seconds", "number", { min = 0, default = 0, help = "0 keeps it for as long as the snippet shows." }),
    Parts.TimeSpecs(r),
  }
end

local function TextSpecs(i)
  local r = function() return Parts.D().texts[i] end
  local own = r() and r().own
  local specs = own and OwnSpecs(i, r) or {
    P(r, "Text", "text", "text", { width = 220 }),
    P(r, "Position", "point", "choice", { items = Parts.L("POINTS") }),
  }
  table.insert(specs, 2, CodeChips(r))
  if not own then for _, s in ipairs({ Parts.TimeSpecs(r) }) do specs[#specs + 1] = s end end
  local more = {
    P(r, "Show", "shown", "bool"),
    P(r, "Font", "font", "choice", { items = function() return B.FontList and B.FontList() or {} end }),
    P(r, "Size", "size", "number", { min = 6, max = 120 }),
    P(r, "Edge of the letters", "outline", "choice", { items = Parts.L("OUTLINES") }),
    P(r, "Colour", "color", "color"),
    P(r, "Align", "justify", "choice", { items = Parts.L("JUSTIFY"), default = "CENTER", seg = true }),
    P(r, "Offset X", "x", "number"), P(r, "Offset Y", "y", "number"),
    P(r, "Shadow", "shadow", "bool"),
    { label = "", kind = "button", text = "Remove this text", confirm = true, onClick = Remove("texts", i) },
  }
  for _, s in ipairs(more) do specs[#specs + 1] = s end
  return specs
end

local WORD = { ["%name"] = "name", ["%stacks"] = "stacks", ["%remaining"] = "time left", ["%duration"] = "total time" }
function Parts.TextLine(cfg, i)
  local el = cfg.display.texts[i]
  local text = strtrim(tostring(el.text or ""))
  return "Text: " .. (WORD[text] or "\226\128\156" .. text .. "\226\128\157")
end

function Parts.TextRows(cfg)
  local rows, d = {}, cfg.display
  for i, el in ipairs(cfg.kind ~= "none" and d and d.texts or {}) do
    if el.own then
      local spot = B.TextSpot(el)
      local where = spot and spot.word .. " " .. B.Thing(cfg) or el.loose and "loose" or "next to " .. B.Thing(cfg)
      rows[#rows + 1] = { i = i, text = Parts.TextLine(cfg, i) .. (where and LP.Look.Hex("dim") .. "  " .. where .. "|r" or ""),
        miss = strtrim(tostring(el.text or "")) == "" and "Type the text" or nil }
    end
  end
  return rows
end

function Parts.AddText()
  local _, i = B.AddOwnText(R.cfg)
  R.opt, R.open, R.openPhase, R.openItem = nil, "text", nil, i
  F.changed()
end

function Parts.RemoveText(i)
  B.RemovePart(R.cfg, "texts", i)
  R.open, R.openItem = nil, nil
  F.changed()
end

function Parts.CopyText(i)
  local texts = Parts.D().texts
  local new = LP.DeepCopy(texts[i])
  -- a bit lower, or it lies on top of the first one
  new.y = (tonumber(new.y) or 0) - (tonumber(new.size) or 14) - 4
  texts[#texts + 1] = new
  R.opt, R.open, R.openPhase, R.openItem = nil, "text", nil, #texts
  F.changed()
end

function Parts.OwnTextCore(i)
  return OwnSpecs(i, function() return Parts.D().texts[i] end), "text:core:" .. R.cfg.kind .. ":" .. i
end

function Parts.OwnTextParts()
  local out = {}
  for i, el in ipairs(Parts.D().texts or {}) do
    if el.own then out[#out + 1] = { name = Parts.TextLine(R.cfg, i):sub(7), key = "own:text:" .. R.cfg.kind .. ":" .. i, id = "show:text:" .. i, specs = TextSpecs(i) } end
  end
  out[#out + 1] = { name = "+ Add a text", dim = true, onClick = function()
    local _, i = B.AddOwnText(R.cfg)
    R.optPart = "show:text:" .. i
    F.changed()
  end }
  return out
end

local function TickSpecs(i)
  local r = function() return Parts.D().ticks[i] end
  return {
    P(r, "Where", "mode", "choice", { items = Parts.L("TICK_MODES") }),
    P(r, "Value", "value", "number"),
    P(r, "Show", "shown", "bool"),
    P(r, "Colour", "color", "color"),
    P(r, "Thickness", "thickness", "number", { min = 1, max = 64 }),
    P(r, "Length (0 = whole bar)", "length", "number", { min = 0, max = 2000 }),
    { label = "", kind = "button", text = "Remove this line", confirm = true, onClick = Remove("ticks", i) },
  }
end

local function ExtraSpecs(i)
  local r = function() return Parts.D().extras[i] end
  return {
    P(r, "Picture file or number", "path", "text", { width = 220 }),
    P(r, "Show", "shown", "bool"), P(r, "On top", "above", "bool"),
    P(r, "Colour", "color", "color"),
    P(r, "Colour effect", "blend", "choice", { items = Parts.L("BLEND_MODES") }),
    P(r, "Width", "width", "number", { min = 1, max = 2000 }), P(r, "Height", "height", "number", { min = 1, max = 2000 }),
    P(r, "Position", "point", "choice", { items = Parts.L("POINTS") }),
    P(r, "Offset X", "x", "number"), P(r, "Offset Y", "y", "number"),
    { label = "", kind = "button", text = "Remove this picture", confirm = true, onClick = Remove("extras", i) },
  }
end

local function Toggle3(part, extra)
  local r = Parts.Sub(part)
  local specs = { P(r, "Show", "shown", "bool") }
  for _, s in ipairs(extra or {}) do s.show = SHOWN(part) specs[#specs + 1] = s end
  specs[#specs + 1] = P(r, "Colour", "color", "color", { show = SHOWN(part) })
  return specs
end

local function Percent(v) return math.floor(v * 100 + 0.5) .. "%" end

-- A loose text stays where it is when the icon gets another place.
local function KeepLoose(spec)
  local set = spec.set
  spec.set = function(v)
    local d = Parts.D()
    local x, y, changed = tonumber(d.x) or 0, tonumber(d.y) or 0, F.changed
    F.changed = function() end
    set(v)
    F.changed = changed
    B.ShiftLoose(d, (tonumber(d.x) or 0) - x, (tonumber(d.y) or 0) - y)
    F.changed()
  end
  return spec
end

local function PositionSpecs()
  local frame = function() return Parts.D().anchorTo == "frame" end
  return {
    P(Parts.D, "Put it on", "anchorTo", "choice", { items = Parts.L("ANCHOR_TO"), default = "screen" }),
    P(Parts.D, "Its name in the game", "anchorFrame", "text", { show = frame }),
    P(Parts.D, "Position on screen", "point", "choice", { items = Parts.L("POINTS") }),
    KeepLoose(P(Parts.D, "Offset X", "x", "number")), KeepLoose(P(Parts.D, "Offset Y", "y", "number")),
    P(Parts.D, "Which side goes there", "anchorPoint", "choice", { items = Parts.L("POINTS"), default = "CENTER" }),
    P(Parts.D, "Total size", "scale", "slider", { min = 0.5, max = 3, default = 1, fmt = Percent }),
    P(Parts.D, "Visibility", "alpha", "slider", { min = 0, max = 1, default = 1, fmt = Percent }),
    P(Parts.D, "In front or behind", "strata", "choice", { items = Parts.L("STRATA") }),
  }
end

local function ClonesSpecs()
  local r = Parts.Sub("clones")
  return {
    P(r, "Which way they line up", "grow", "choice", { items = Parts.L("CLONE_GROW") }),
    P(r, "Space between them", "space", "number", { min = -100, max = 200 }),
    P(r, "Columns", "columns", "number", { min = 1, max = 40, show = function() return (Parts.D().clones or {}).grow == "GRID" end }),
    P(r, "Sort", "sort", "choice", { items = Parts.L("CLONE_SORT") }),
    P(r, "Most to show", "limit", "number", { min = 0, max = 40 }),
    P(r, "Slide to a new place", "animate", "bool"),
  }
end

local function AnimChoices(name)
  return function()
    local list = B[name] or {}
    local A = LP.Aura and LP.Aura.Anim
    if A and A.Choices then local ok, l = pcall(A.Choices, list) if ok and l then return l end end
    return list
  end
end

local function AnimSpecs()
  local a = function() return R.cfg.anim end
  local function plays(k) return function() local x = a() and a()[k] return x ~= nil and x.preset ~= nil and x.preset ~= "none" end end
  return {
    P(a, "When it appears", "start.preset", "choice", { items = AnimChoices("ANIM_START") }),
    P(a, "How long (sec)", "start.duration", "slider", { min = 0.05, max = 2, default = 0.3, show = plays("start") }),
    P(a, "While it shows", "main.preset", "choice", { items = AnimChoices("ANIM_MAIN") }),
    P(a, "Speed", "main.speed", "slider", { min = 0.25, max = 4, step = 0.25, default = 1, show = plays("main") }),
    P(a, "When it goes away", "finish.preset", "choice", { items = AnimChoices("ANIM_FINISH") }),
    P(a, "How long (sec) ", "finish.duration", "slider", { min = 0.05, max = 2, default = 0.3, show = plays("finish") }),
  }
end

local INSIDE = { { "CENTER", 0, 0 }, { "BOTTOMRIGHT", -2, 2 }, { "TOPLEFT", 2, -2 }, { "TOP", 0, -2 }, { "BOTTOM", 0, 2 },
  { "TOPRIGHT", -2, -2 }, { "BOTTOMLEFT", 2, 2 } }
local function FreeInside(texts)
  for _, p in ipairs(INSIDE) do
    local free = true
    for _, t in ipairs(texts) do if not t.own and (t.point or "CENTER") == p[1] then free = false end end
    if free then return p[1], p[2], p[3] end
  end
  return "CENTER", 0, 0
end

local function FreeSpot(texts)
  for line = 1, 10 do
    for _, p in ipairs({ { "BOTTOM", -16 * line }, { "TOP", 16 * line } }) do
      local free = true
      for _, t in ipairs(texts) do
        if (t.point or "CENTER"):find(p[1], 1, true) and math.abs((t.y or 0) - p[2]) < 14 then free = false end
      end
      if free then return p[1], 0, p[2] end
    end
  end
  return "CENTER", 0, 0
end

function Parts.ShowParts()
  local out, d = {}, Parts.D()
  local function add(name, key, specs, cond) if cond == nil or cond then out[#out + 1] = { name = name, key = key, specs = specs } end end
  local k = R.cfg.kind
  if k == "none" then
    out[#out + 1] = { name = "Animations", key = "show:anim", specs = AnimSpecs() }
    return out
  end
  add("Icon", "show:icon", IconSpecs(), For("icon"))
  add("Cooldown shadow", "show:swipe", SwipeSpecs(), For("swipe"))
  add("Bar", "show:bar", BarSpecs(), For("bar"))
  add("Ring", "show:progress", ProgressSpecs(), For("progress"))
  add("Model", "show:model", ModelSpecs(), For("model"))
  add("Picture", "show:texture", PictureSpecs(), For("texture"))
  for i, t in ipairs(d.texts or {}) do
    local word = (t.text or ""):find("%remaining", 1, true) and "time left" or (t.text or ""):find("%name", 1, true) and "name"
      or (t.text or ""):find("%stacks", 1, true) and "stacks" or tostring(i)
    if not t.own then
      add("Text \194\183 " .. word, "show:text:" .. i, TextSpecs(i))
      out[#out].id = "show:text:" .. i
    end
  end
  for i in ipairs(d.ticks or {}) do add("Tick " .. i, "show:tick:" .. i, TickSpecs(i)) end
  for i in ipairs(d.extras or {}) do add("Picture " .. i, "show:extra:" .. i, ExtraSpecs(i)) end
  add("Glow", "show:glow", Toggle3("glow", { P(Parts.Sub("glow"), "Style", "style", "choice", { items = Parts.L("GLOW_STYLES") }) }), For("glow"))
  add("Border", "show:border", Toggle3("border", { P(Parts.Sub("border"), "Size", "size", "slider", { min = 1, max = 8, step = 1 }) }), For("border"))
  add("Background", "show:background", Toggle3("background"), For("background"))
  out[#out + 1] = { name = "+ Add a part", dim = true, onClick = function(anchor)
    local items = { { text = "Text", onClick = function()
      d.texts = d.texts or {}
      local p, x, y = ((k == "bar" or k == "text") and FreeSpot or FreeInside)(d.texts)
      table.insert(d.texts, B.NewText("%name", p, x, y, 12))
      R.optPart = "show:text:" .. #d.texts
      F.changed()
    end } }
    if k == "bar" or k == "progress" and d.progress and d.progress.mode == "linear" then
      items[2] = { text = "Line on the bar", onClick = function() d.ticks = d.ticks or {} table.insert(d.ticks, B.NewTick()) R.optPart = "Tick " .. #d.ticks F.changed() end }
    end
    items[#items + 1] = { text = "Picture", onClick = function()
      d.extras = d.extras or {}
      local new = B.NewExtraTexture()
      new.above = true
      table.insert(d.extras, new)
      R.optPart = "Picture " .. #d.extras
      F.changed()
    end }
    LP.Look.Menu(anchor, items, 150)
  end }
  out[#out + 1] = { sep = true }
  add("Position", "show:position", PositionSpecs())
  local T = LP.Aura and LP.Aura.Triggers
  local t = R.cfg.triggers and R.cfg.triggers[R.cfg.infoFrom or 1]
  if T and T.CanClone and t and T.CanClone(t) then add("One for each", "show:clones", ClonesSpecs()) end
  add("Animations", "show:anim", AnimSpecs())
  return out
end
