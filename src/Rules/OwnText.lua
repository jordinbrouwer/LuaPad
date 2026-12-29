local LP = LuaPad
local B = LP.Builder

-- A text next to the icon, with a line of its own. It is one of display.texts, marked with own.
local GAP = 6
B.TEXT_SPOTS = {
  { value = "RIGHT", label = "Right", word = "right of", point = "LEFT", rel = "RIGHT", x = GAP, y = 0 },
  { value = "LEFT", label = "Left", word = "left of", point = "RIGHT", rel = "LEFT", x = -GAP, y = 0 },
  { value = "TOP", label = "Above", word = "above", point = "BOTTOM", rel = "TOP", x = 0, y = GAP },
  { value = "BOTTOM", label = "Below", word = "below", point = "TOP", rel = "BOTTOM", x = 0, y = -GAP },
  { value = "TOPLEFT", label = "Above, from the left side", word = "above", point = "BOTTOMLEFT", rel = "TOPLEFT", x = 0, y = GAP },
  { value = "TOPRIGHT", label = "Above, from the right side", word = "above", point = "BOTTOMRIGHT", rel = "TOPRIGHT", x = 0, y = GAP },
  { value = "BOTTOMLEFT", label = "Below, from the left side", word = "below", point = "TOPLEFT", rel = "BOTTOMLEFT", x = 0, y = -GAP },
  { value = "BOTTOMRIGHT", label = "Below, from the right side", word = "below", point = "TOPRIGHT", rel = "BOTTOMRIGHT", x = 0, y = -GAP },
  { value = "CENTER", label = "In the middle", word = "in the middle of", point = "CENTER", rel = "CENTER", x = 0, y = 0 },
}

local THING = { icon = "the icon", bar = "the bar", text = "the first text", texture = "the picture", progress = "the ring", model = "the model" }
function B.Thing(cfg) return THING[cfg.kind] or "it" end

function B.TextSpot(el)
  if el.loose then return nil end
  for _, s in ipairs(B.TEXT_SPOTS) do if s.point == el.point and s.rel == (el.relPoint or el.point) then return s end end
end

function B.StickText(el, key)
  local s = B.Find(B.TEXT_SPOTS, key)
  el.point, el.relPoint, el.x, el.y, el.loose = s.point, s.rel, s.x, s.y, nil
end

function B.LooseText(el, x, y)
  el.point, el.relPoint, el.x, el.y, el.loose = "CENTER", "CENTER", math.floor(x + 0.5), math.floor(y + 0.5), true
end

function B.AddOwnText(cfg, text)
  local el = B.NewText(text or "%name", nil, nil, nil, 24)
  el.own = true
  B.StickText(el, "RIGHT")
  local d = cfg.display
  d.texts = d.texts or {}
  local taken = {}
  for _, t in ipairs(d.texts) do local s = t.own and B.TextSpot(t) if s then taken[s.value] = true end end
  for _, s in ipairs(B.TEXT_SPOTS) do if not taken[s.value] then B.StickText(el, s.value) break end end
  d.texts[#d.texts + 1] = el
  return el, #d.texts
end

-- Loose texts are kept as a distance from the icon, so they get the opposite of its move.
function B.ShiftLoose(d, dx, dy)
  local s = tonumber(d.scale) or 1
  for _, t in ipairs(d.texts or {}) do
    if t.own and t.loose then t.x, t.y = (tonumber(t.x) or 0) - dx / s, (tonumber(t.y) or 0) - dy / s end
  end
end

function B.TextFromAction(cfg, a)
  local d = cfg.display
  local el, i = B.AddOwnText(cfg, (tostring(a.text or ""):gsub("%%time", "%%remaining")))
  local rgb, x, y = LP.Fx.RGB(a.color), LP.Fx.Spot(a)
  local s = tonumber(d.scale) or 1
  el.size = math.max(6, math.floor((tonumber(a.size) or LP.Setting("textSize")) / s + 0.5))
  el.color = { rgb[1], rgb[2], rgb[3], 1 }
  el.font, el.outline = a.font or el.font, a.outline or el.outline
  el.seconds = tonumber(a.duration) or LP.Setting("textDuration")
  B.LooseText(el, (x - (tonumber(d.x) or 0)) / s, (y - (tonumber(d.y) or 0)) / s)
  return el, i
end

local function Side(point, low, high) return point:find(low) and -1 or point:find(high) and 1 or 0 end

-- Whether a text of the icon itself is drawn outside it. size: how big the text is that way, when that is known.
local function Outside(own, rel, offset, half, size)
  local edge = rel * half + offset
  if own == 0 then return false end
  if edge * own <= -half then return true end
  return size ~= nil and (edge - own * size) * own >= half
end

-- In the icon belongs to the icon, next to it gets a line of its own. It stays on the same place.
function B.OwnBeside(cfg)
  if cfg.kind == "none" or cfg.kind == "bar" or cfg.kind == "text" then return false end
  local d, found = cfg.display, false
  for _, el in ipairs(d.texts or {}) do
    local point = el.point or "CENTER"
    local rel = el.relPoint or point
    if not el.own and (Outside(Side(point, "LEFT", "RIGHT"), Side(rel, "LEFT", "RIGHT"), tonumber(el.x) or 0, (tonumber(d.width) or 56) / 2)
      or Outside(Side(point, "BOTTOM", "TOP"), Side(rel, "BOTTOM", "TOP"), tonumber(el.y) or 0, (tonumber(d.height) or 56) / 2, tonumber(el.size) or 14)) then
      el.own, found = true, true
    end
  end
  return found
end

local function OnScreen(d)
  return (d.point or "CENTER") == "CENTER" and (d.anchorPoint or "CENTER") == "CENTER" and (d.anchorTo or "screen") == "screen"
end

-- Only when it looks the same after: the text now goes away together with the icon.
local function CanMove(cfg, a)
  if a.type ~= "text" or strtrim(tostring(a.text or "")) == "" then return false end
  for _, word in ipairs({ "%player", "%target", "%unit" }) do if a.text:find(word, 1, true) then return false end end
  local need = tonumber(a.duration) or LP.Setting("textDuration")
  for _, t in ipairs(cfg.triggers or {}) do
    if t.clone or tonumber(t.duration) and tonumber(t.duration) < need then return false end
  end
  return true
end

-- A text that shows when the snippet does can be a text of the snippet itself.
function B.CanBeOwnText(cfg, a) return cfg.kind ~= "none" and OnScreen(cfg.display) and CanMove(cfg, a) end

function B.MoveTexts(cfg, group)
  local list = cfg.actions and cfg.actions.show
  if cfg.kind == "none" or not list or cfg.options and #cfg.options > 0 or not OnScreen(cfg.display) then return false end
  if group and group.dynamic or not B.Find(B.ACTIONS, "text") then return false end
  local moved, below = false, {}
  for i = 1, #list do
    local a = list[i]
    if CanMove(cfg, a) then
      local el = B.TextFromAction(cfg, a)
      local spot = el.x .. ":" .. el.y
      el.y = el.y - (below[spot] or 0)
      below[spot] = (below[spot] or 0) + math.floor(el.size * 1.25)
      moved = true
    end
  end
  if moved then for i = #list, 1, -1 do if CanMove(cfg, list[i]) then table.remove(list, i) end end end
  return moved
end
