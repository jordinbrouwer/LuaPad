local LP = LuaPad
local K = LP.Look
local C = K.C
local B = LP.Builder
local Parts = LP.Parts
local Where = LP.Aura.Triggers.Where

local KINDS = { [3] = true, [4] = true, [6] = true } -- zones, dungeons, and maps that lie nowhere, such as a battleground
-- shortcut: the highest numbers of today are 2718 and 17853, raise these when the game gets near them
local LAST_MAP, LAST_AREA = 5000, 25000
local JUNK = { "unused", "%*%*%*", "delete me", "do not use", "deprecated", "prototype", "disabled", "test map", "test dungeon", "^%-", "^%d+%.%d", "^programmer isle$", "^designer island$", "^gm island$" }

local function Add(list, seen, name, id, key)
  if type(name) ~= "string" or name == "" then return end
  local low = name:lower()
  key = key or low
  if seen[key] then return end
  for _, junk in ipairs(JUNK) do if low:find(junk) then return end end
  seen[key] = true
  list[#list + 1] = { name = name, low = low, id = id }
end

-- Every zone, place and map the game has a name for, in its own language. Read once, when you first type.
local world
local function World()
  if world then return world end
  local map, area = C_Map and C_Map.GetMapInfo, C_Map and C_Map.GetAreaInfo
  local w, zones, places, maps = { zone = {}, place = {}, map = {} }, {}, {}, {}
  for id = 1, map and LAST_MAP or 0 do
    local m = map(id)
    if m and KINDS[m.mapType] then Add(w.zone, zones, m.name, id) Add(w.map, maps, m.name, id, id) end
  end
  for _, id in ipairs(area and B.ZONE_AREAS or {}) do Add(w.zone, zones, area(id), id) end
  for id = 1, area and LAST_AREA or 0 do
    local name = area(id)
    if name and not zones[name:lower()] then Add(w.place, places, name, id) end
  end
  world = w
  return w
end

local function Here(kind)
  local zone, sub, map = Where()
  if kind == "map" then return map and tostring(map) or "" end
  if kind == "zone" then return zone end
  return sub ~= "" and sub or kind ~= "place" and zone or ""
end

local function Split(text, many)
  local head, last = (many and text or ""):match("^(.*,%s*)([^,]*)$")
  return head or "", strtrim(last or text)
end

local function Nearby(kind, head)
  local zone, sub, map = Where()
  local out = { { label = "You are here", head = true } }
  local function Add(name, tag, value) if name ~= "" then out[#out + 1] = { label = name, tag = tag, value = head .. (value or name) } end end
  if kind == "map" then
    local info = map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    if map then Add(info and info.name or "This map", tostring(map), map) end
  else
    if kind ~= "zone" then Add(sub, "Place") end
    if kind ~= "place" and zone ~= sub then Add(zone, "Zone") end
  end
  if #out == 1 then out[1] = nil end
  if kind == "city" then
    out[#out + 1] = { label = "Cities", head = true }
    for _, c in ipairs(B.Cities()) do Add(c.label) end
  else
    out.note = "Type to find another one"
  end
  out.max, out.free = 14, true
  return out
end

local function Matching(kind, head, text)
  local zone, sub, map = Where()
  local low, out, seen = text:lower(), {}, {}
  local function Offer(name, tag, value)
    local nameLow = name:lower()
    local at, key = nameLow:find(low, 1, true), value or nameLow
    if not at or seen[key] then return end
    seen[key] = true
    local to = at + #low - 1
    out[#out + 1] = { label = name:sub(1, at - 1) .. K.Hex("lime") .. name:sub(at, to) .. "|r" .. name:sub(to + 1),
      name = name, first = at == 1, tag = tag, value = head .. (value or name) }
  end
  local both = kind == "city" or kind == "any"
  if kind == "city" then
    for _, c in ipairs(B.Cities()) do
      Offer(c.label, "City")
      for _, id in ipairs(c.maps or {}) do -- the game's own name for it, such as Stormwind City
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
        if info and info.name then seen[info.name:lower()] = true end
      end
    end
  end
  if both or kind == "place" then Offer(sub, "You are here") end
  if both or kind == "zone" then Offer(zone, "You are here") end
  local w = World()
  if kind == "map" then for _, m in ipairs(w.map) do Offer(m.name, m.id == map and "You are here" or tostring(m.id), m.id) end end
  if both or kind == "zone" then for _, z in ipairs(w.zone) do if z.low:find(low, 1, true) then Offer(z.name, both and "Zone" or nil) end end end
  if both or kind == "place" then for _, a in ipairs(w.place) do if a.low:find(low, 1, true) then Offer(a.name, both and "Place" or nil) end end end
  table.sort(out, function(a, b)
    if a.first ~= b.first then return a.first end
    if a.name ~= b.name then return a.name < b.name end
    return a.value < b.value
  end)
  return out
end

-- kind: see WORD, or any for a zone or a place.
function Parts.PlaceSuggester(kind, many)
  return function(text)
    local head, last = Split(text, many)
    if last == "" then return Nearby(kind, head) end
    return not (kind == "map" and tonumber(last)) and Matching(kind, head, last) or {}
  end
end

local WORD = { zone = "zone", place = "place", city = "place", map = "map" }
local HINT = { zone = "Any zone", city = "Any major city" }
local GAP, LEAST = 8, 100

-- A box for a zone, place or map, with a button for the one you are in. kind: see WORD. many: several, with commas.
function Parts.PlaceControl(parent, kind, many, get, set)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(K.CTRL_H)
  local function Get()
    local v = get()
    if kind ~= "city" then return v end
    local c = B.FindCity(v)
    return c and (c.value == "any" and "" or c.label) or v
  end
  local function Set(text)
    text = strtrim(text)
    if text == strtrim(tostring(Get() or "")) then return end
    if kind == "city" then
      local c = B.FindCity(text == "" and "any" or text)
      text = c and c.value or text
    elseif text == "" and not many then
      text = nil
    end
    set(text)
  end
  local box = K.Input(f, 220, Get, Set, false, many and "With commas" or HINT[kind], nil, Parts.PlaceSuggester(kind, many))
  box:SetPoint("LEFT")
  box.edit:HookScript("OnEditFocusGained", function(self) if strtrim(self:GetText() or "") == "" then box:Suggest() end end)
  f.box = box

  local word = many and "Add current" or "Use current " .. WORD[kind]
  local function Has(here)
    for part in (many and box.edit:GetText() or ""):gmatch("[^,]+") do if strtrim(part):lower() == here:lower() then return true end end
    return strtrim(box.edit:GetText() or ""):lower() == here:lower()
  end
  local button = K.Button(f, word, function()
    local here, text = Here(kind), strtrim(box.edit:GetText() or ""):gsub("%s*,$", "")
    K.Suggest.Hide()
    if here ~= "" and not Has(here) then box:Choose(many and text ~= "" and text .. ", " .. here or here) end
  end)
  button.pin = K.LineIcon(button, "pin", 12, C.lime)
  button:SetPoint("LEFT", box, "RIGHT", GAP, 0)
  K.Tip(button, many and word .. " " .. WORD[kind] or word, nil, function() return Here(kind) end)
  f.button = button
  local full = button:GetWidth() + 16

  function f:Fit(room)
    local short = room < LEAST + GAP + full
    button.label:SetShown(not short)
    button.label:ClearAllPoints() button.label:SetPoint("CENTER", 8, 0)
    button.pin:ClearAllPoints()
    if short then button.pin:SetPoint("CENTER") else button.pin:SetPoint("LEFT", 11, 0) end
    button:SetWidth(short and K.CTRL_H + 4 or full)
    box:Fit(room - GAP - button:GetWidth())
    self:SetWidth(box:GetWidth() + GAP + button:GetWidth())
  end
  function f:Refresh()
    box:Refresh()
    local here = Here(kind)
    button:SetUsable(here ~= "" and not Has(here))
  end
  for _, event in ipairs(LP.Aura.Triggers.ZONE_EVENTS) do f:RegisterEvent(event) end
  f:SetScript("OnEvent", function(self) if self:IsVisible() then self:Refresh() end end)
  f:Fit(1e4)
  f:Refresh()
  return f
end
