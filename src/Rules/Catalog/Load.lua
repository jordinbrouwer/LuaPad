local LP = LuaPad
local B = LP.Builder

local DIFFICULTIES = {
  { value = 1, label = "Dungeon: Normal" }, { value = 2, label = "Dungeon: Heroic" },
  { value = 23, label = "Dungeon: Mythic" }, { value = 8, label = "Dungeon: Mythic+" },
  { value = 24, label = "Dungeon: Timewalking" }, { value = 205, label = "Dungeon: Follower" },
  { value = 208, label = "Delve" }, { value = 167, label = "Torghast" },
  { value = 17, label = "Raid: Looking for Raid" }, { value = 14, label = "Raid: Normal" },
  { value = 15, label = "Raid: Heroic" }, { value = 16, label = "Raid: Mythic" },
  { value = 33, label = "Raid: Timewalking" },
  { value = 3, label = "Raid: 10 Normal (legacy)" }, { value = 4, label = "Raid: 25 Normal (legacy)" },
  { value = 5, label = "Raid: 10 Heroic (legacy)" }, { value = 6, label = "Raid: 25 Heroic (legacy)" },
  { value = 7, label = "Raid: LFR (legacy)" }, { value = 9, label = "Raid: 40 player" },
  { value = 148, label = "Raid: 20 player" },
  { value = 12, label = "Scenario: Normal" }, { value = 11, label = "Scenario: Heroic" }, { value = 34, label = "PvP" },
}
local difficulties
function B.LOAD_DIFFICULTIES()
  if difficulties then return difficulties end
  if not GetDifficultyInfo then return DIFFICULTIES end
  local out = {}
  for _, d in ipairs(DIFFICULTIES) do
    local ok, name = pcall(GetDifficultyInfo, d.value)
    if ok and type(name) == "string" and name ~= "" then out[#out + 1] = d end
  end
  difficulties = #out > 0 and out or DIFFICULTIES
  return difficulties
end

local CLASSIC_RACES = 8
local RACES = {
  { "Human", "Human" }, { "Dwarf", "Dwarf" }, { "NightElf", "Night Elf" }, { "Gnome", "Gnome" }, { "Orc", "Orc" },
  { "Scourge", "Undead" }, { "Tauren", "Tauren" }, { "Troll", "Troll" },
  { "Draenei", "Draenei" }, { "Worgen", "Worgen" }, { "BloodElf", "Blood Elf" }, { "Goblin", "Goblin" },
  { "Pandaren", "Pandaren" }, { "VoidElf", "Void Elf" }, { "LightforgedDraenei", "Lightforged Draenei" },
  { "DarkIronDwarf", "Dark Iron Dwarf" }, { "KulTiran", "Kul Tiran" }, { "Mechagnome", "Mechagnome" },
  { "Nightborne", "Nightborne" }, { "HighmountainTauren", "Highmountain Tauren" }, { "MagharOrc", "Mag'har Orc" },
  { "ZandalariTroll", "Zandalari Troll" }, { "Vulpera", "Vulpera" }, { "Dracthyr", "Dracthyr" }, { "EarthenDwarf", "Earthen" },
}
local races
function B.LOAD_RACES()
  if races then return races end
  local own, ownFile
  if UnitRace then own, ownFile = UnitRace("player") end
  local names = {}
  if C_CreatureInfo and C_CreatureInfo.GetRaceInfo then
    for id = 1, 90 do
      local info = C_CreatureInfo.GetRaceInfo(id)
      if type(info) == "table" and info.clientFileString then names[info.clientFileString] = info.raceName end
    end
  end
  local classic = (select(4, GetBuildInfo()) or 0) < 20000
  local list, seen = {}, {}
  for i, r in ipairs(RACES) do
    if not classic or i <= CLASSIC_RACES then
      seen[r[1]] = true
      list[#list + 1] = { value = r[1], label = names[r[1]] or r[2] }
    end
  end
  -- Your own race always, also one this list doesn't know yet.
  if ownFile and not seen[ownFile] then list[#list + 1] = { value = ownFile, label = own or ownFile } end
  table.sort(list, function(a, b) return a.label < b.label end)
  if ownFile then races = list end
  return list
end

B.LOAD_FACTIONS = { { value = "any", label = "Doesn't matter" }, { value = "Alliance", label = "Alliance" }, { value = "Horde", label = "Horde" } }
B.LOAD_LEADER = {
  { value = "any", label = "Always" }, { value = "leader", label = "I am the leader" },
  { value = "assist", label = "Leader or assistant" }, { value = "none", label = "Neither" },
}
B.LOAD_ALIVE = { { value = "any", label = "Always" }, { value = "yes", label = "Alive" }, { value = "no", label = "Dead" } }

B.LOAD_FIELDS = {
  { key = "combat", label = "In combat", core = true },
  { key = "instance", label = "In a dungeon or raid", core = true, aliases = "instance type" },
  { key = "role", label = "Role", core = true },
}
