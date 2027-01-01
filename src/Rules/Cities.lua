local LP = LuaPad
local B = LP.Builder

-- 1453 and up (below 2000) are the Classic maps of the same cities.
B.CITIES = {
  { value = "any", label = "Any major city" },
  { value = "stormwind", label = "Stormwind", maps = { 84, 1453 } },
  { value = "ironforge", label = "Ironforge", maps = { 87, 1455 } },
  { value = "darnassus", label = "Darnassus", maps = { 89, 1457 } },
  { value = "exodar", label = "The Exodar", maps = { 103, 1947 } },
  { value = "orgrimmar", label = "Orgrimmar", maps = { 85, 1454 } },
  { value = "thunderbluff", label = "Thunder Bluff", maps = { 88, 1456 } },
  { value = "undercity", label = "Undercity", maps = { 90, 1458 } },
  { value = "silvermoon", label = "Silvermoon City", maps = { 110, 2393, 1954 } },
  { value = "shattrath", label = "Shattrath City", maps = { 111, 1955 } },
  { value = "dalaran_nr", label = "Dalaran (Northrend)", maps = { 125 } },
  { value = "dalaran_bi", label = "Dalaran (Broken Isles)", maps = { 627 } },
  { value = "boralus", label = "Boralus", maps = { 1161 } },
  { value = "dazaralor", label = "Dazar'alor", maps = { 1165 } },
  { value = "oribos", label = "Oribos", maps = { 1670 } },
  { value = "valdrakken", label = "Valdrakken", maps = { 2112 } },
  { value = "dornogal", label = "Dornogal", maps = { 2339 } },
}

-- Areas that are a zone of their own without a map: in Forever that is every dungeon. C_Map.GetAreaInfo gives the name.
B.ZONE_AREAS = { 25, 170, 207, 209, 269, 293, 308, 330, 377, 408, 409, 457, 491, 717, 718, 719, 721, 722, 796, 1176, 1337, 1417, 1477,
  1581, 1583, 1584, 1941, 1977, 2017, 2057, 2100, 2159, 2257, 2366, 2367, 2437, 2557, 2677, 2717, 2917, 2918, 3428, 3429, 3456, 3478,
  15475, 15531, 15532, 15793, 15825, 15828, 15938, 16074, 16076, 16236, 16295, 16362, 16544, 16550, 16554, 16597, 16611, 16619, 16620,
  16632, 16653, 16667, 16732, 16756, 16842, 16870, 16871, 16876, 16919, 17065, 17066, 17191, 17852 }

-- By its value or by the name you typed. Nothing is any city.
function B.FindCity(text)
  text = strtrim(tostring(text or "")):lower()
  if text == "" then text = "any" end
  for _, c in ipairs(B.CITIES) do if c.value == text or c.label:lower() == text then return c end end
end

function B.CityMaps(value)
  local list = {}
  for _, c in ipairs(B.CITIES) do
    if c.maps and (value == "any" or value == c.value) then
      for _, id in ipairs(c.maps) do list[#list + 1] = id end
    end
  end
  return list
end

-- The cities of this game: Forever does not have those of retail.
function B.Cities()
  local info, list = C_Map and C_Map.GetMapInfo, {}
  for _, c in ipairs(B.CITIES) do
    local here = not (info and c.maps)
    for _, id in ipairs(not here and c.maps or {}) do here = here or info(id) ~= nil end
    if here then list[#list + 1] = c end
  end
  return list
end
