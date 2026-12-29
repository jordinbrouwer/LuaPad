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

function B.CityMaps(value)
  local list = {}
  for _, c in ipairs(B.CITIES) do
    if c.maps and (value == c.value or value == "any" or not B.Find(B.CITIES, value)) then
      for _, id in ipairs(c.maps) do list[#list + 1] = id end
    end
  end
  return list
end
