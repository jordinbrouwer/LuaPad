local LP = LuaPad
local B = LP.Builder
local Items = LP.Util.Items

local function Set(...)
  local s = {}
  for _, v in ipairs({ ... }) do s[v] = true end
  return s
end
B.OPS_ANY = { { value = "any", label = "Any" } }
for _, o in ipairs(B.OPS) do B.OPS_ANY[#B.OPS_ANY + 1] = o end

B.AURA_UNITS = Items({ { "player", "Me" }, { "target", "My target" }, { "focus", "My focus" }, { "pet", "My pet" },
  { "group", "My group (party or raid)" }, { "party", "My party" }, { "raid", "My raid" }, { "boss", "Bosses" },
  { "arena", "Arena enemies" }, { "nameplate", "Nameplates" } })
B.GROUP_UNITS = Set("group", "party", "raid", "boss", "arena", "nameplate")

B.SINGLE_UNITS = Items({ { "player", "Me" }, { "target", "My target" }, { "focus", "My focus" }, { "pet", "My pet" },
  { "targettarget", "Target of my target" }, { "focustarget", "Target of my focus" }, { "mouseover", "Mouseover" } })
for _, p in ipairs({ { "party", 4, "Party member" }, { "boss", 5, "Boss" }, { "arena", 5, "Arena enemy" } }) do
  for i = 1, p[2] do B.SINGLE_UNITS[#B.SINGLE_UNITS + 1] = { value = p[1] .. i, label = p[3] .. " " .. i } end
end

local function With(list, extra)
  local out = {}
  for _, item in ipairs(list) do out[#out + 1] = item end
  for _, item in ipairs(Items(extra)) do out[#out + 1] = item end
  return out
end
local MANY = { { "group", "My group (party or raid)" }, { "party", "My party" }, { "raid", "My raid" }, { "boss", "Bosses" },
  { "arena", "Arena enemies" }, { "nameplate", "Nameplates" } }
B.HEALTH_UNITS_ALL = With(B.HEALTH_UNITS, MANY)
B.CAST_UNITS_ALL = With(B.CAST_UNITS, MANY)
B.AURA_SHOW = Items({ { "present", "It is there" }, { "missing", "It is missing" }, { "always", "Always (grey when missing)" } })
B.AURA_SOURCES = Items({ { "any", "Anyone" }, { "mine", "Me" }, { "pet", "My pet" }, { "group", "My group" } })
B.AURA_BEST = Items({ { "longest", "Longest time left" }, { "shortest", "Shortest time left" }, { "stacks", "Most stacks" } })
B.DEBUFF_TYPES = Items({ { "Magic", "Magic" }, { "Curse", "Curse" }, { "Disease", "Disease" }, { "Poison", "Poison" },
  { "Enrage", "Enrage" }, { "None", "No type" } })
B.KNOWN = Items({ { "known", "Known" }, { "unknown", "Not known" } })
B.CAST_WHO = Items({ { "player", "Me" }, { "target", "My target" }, { "focus", "My focus" }, { "pet", "My pet" },
  { "group", "My group" }, { "boss", "Bosses" }, { "arena", "Arena enemies" }, { "nameplate", "Nameplates" } })
B.CLEU_PREFIX = Items({ { "any", "Any" }, { "SPELL", "Spell" }, { "SPELL_PERIODIC", "Spell periodic" },
  { "SPELL_BUILDING", "Building" }, { "RANGE", "Ranged" }, { "SWING", "Melee swing" },
  { "ENVIRONMENTAL", "Environment" }, { "special", "Special event" } })

B.CLEU_SUFFIX = Items({ { "any", "Any" }, { "_DAMAGE", "Damage" }, { "_MISSED", "Missed" }, { "_HEAL", "Heal" },
  { "_ABSORBED", "Absorbed" }, { "_ENERGIZE", "Energize" }, { "_DRAIN", "Drain" }, { "_LEECH", "Leech" },
  { "_INTERRUPT", "Interrupt" }, { "_DISPEL", "Dispel" }, { "_DISPEL_FAILED", "Dispel failed" }, { "_STOLEN", "Stolen" },
  { "_EXTRA_ATTACKS", "Extra attacks" }, { "_AURA_APPLIED", "Buff or debuff applied" }, { "_AURA_REMOVED", "Buff or debuff removed" },
  { "_AURA_APPLIED_DOSE", "Stack added" }, { "_AURA_REMOVED_DOSE", "Stack removed" },
  { "_AURA_REFRESH", "Buff or debuff refreshed" }, { "_AURA_BROKEN", "Buff or debuff broken" }, { "_AURA_BROKEN_SPELL", "Buff or debuff broken by a spell" },
  { "_CAST_START", "Cast start" }, { "_CAST_SUCCESS", "Cast success" }, { "_CAST_FAILED", "Cast failed" },
  { "_INSTAKILL", "Instant kill" }, { "_DURABILITY_DAMAGE", "Durability damage" }, { "_CREATE", "Create" },
  { "_SUMMON", "Summon" }, { "_RESURRECT", "Resurrect" } })
B.CLEU_SPECIAL = Items({ { "UNIT_DIED", "Someone died" }, { "UNIT_DESTROYED", "Something was destroyed" }, { "PARTY_KILL", "Party kill" },
  { "DAMAGE_SHIELD", "Damage shield" }, { "DAMAGE_SPLIT", "Damage split" }, { "ENCHANT_APPLIED", "Enchant applied" },
  { "ENCHANT_REMOVED", "Enchant removed" }, { "SPELL_ABSORBED", "Absorbed" } })
B.CLEU_WHO = Items({ { "any", "Anyone" }, { "me", "Me" }, { "pet", "My pet" }, { "target", "My target" },
  { "focus", "My focus" }, { "group", "My group" }, { "name", "By name..." }, { "none", "Nobody" } })
B.ENCOUNTER_WHEN = Items({ { "fight", "During the fight" }, { "start", "When it starts" }, { "end", "When it ends" },
  { "win", "When we win" }, { "wipe", "When we wipe" } })
B.REACTIONS = Items({ { "any", "Any" }, { "hostile", "Hostile" }, { "neutral", "Neutral" }, { "friendly", "Friendly" } })
B.CLASSIFICATIONS = Items({ { "worldboss", "Boss" }, { "rareelite", "Rare elite" }, { "elite", "Elite" }, { "rare", "Rare" },
  { "normal", "Normal" }, { "trivial", "Trivial" }, { "minus", "Minion" } })
B.RAID_MARKS = Items({ { "any", "Any" }, { "none", "No mark" }, { 1, "Star" }, { 2, "Circle" }, { 3, "Diamond" },
  { 4, "Triangle" }, { 5, "Moon" }, { 6, "Square" }, { 7, "Cross" }, { 8, "Skull" } })
B.UNIT_EXISTS = Items({ { "yes", "It exists and matches" }, { "no", "It does not exist" } })
B.THREAT_STATUS = Items({ { "any", "I am on its threat list" }, { "aggro", "I have aggro" }, { "noaggro", "I do not have aggro" },
  { 1, "More threat than the tank" }, { 2, "Tanking, can lose aggro" }, { 3, "Tanking securely" } })

B.LOC_TYPES = Items({ { "STUN", "Stun" }, { "STUN_MECHANIC", "Stun (mechanic)" }, { "FEAR", "Fear" },
  { "FEAR_MECHANIC", "Fear (mechanic)" }, { "ROOT", "Root" }, { "SILENCE", "Silence" }, { "PACIFY", "Pacify" },
  { "PACIFYSILENCE", "Pacify and silence" }, { "DISARM", "Disarm" }, { "CHARM", "Charm" }, { "CONFUSE", "Confuse" },
  { "POSSESS", "Possess" }, { "SCHOOL_INTERRUPT", "School lockout (interrupted)" } })
B.TOTEM_SLOTS = Items({ { 0, "Any slot" }, { 1, "Slot 1" }, { 2, "Slot 2" }, { 3, "Slot 3" }, { 4, "Slot 4" } })
B.FORM_WHEN = Items({ { "in", "I am in it" }, { "out", "I am not in it" } })
B.HANDS = Items({ { "main", "Main hand" }, { "off", "Off hand" } })
B.SWING_HANDS = Items({ { "main", "Main hand" }, { "off", "Off hand" }, { "ranged", "Ranged (auto shot, wand)" } })
B.TRIGGER_ROLES = Items({ { "TANK", "Tank" }, { "HEALER", "Healer" }, { "DAMAGER", "Damage" }, { "NONE", "No role" } })

B.STATS = Items({ { "strength", "Strength" }, { "agility", "Agility" }, { "stamina", "Stamina" }, { "intellect", "Intellect" },
  { "spirit", "Spirit" }, { "crit", "Critical strike %" }, { "haste", "Haste %" }, { "mastery", "Mastery %" },
  { "versatility", "Versatility %" }, { "leech", "Leech %" }, { "avoidance", "Avoidance %" }, { "dodge", "Dodge %" },
  { "parry", "Parry %" }, { "block", "Block %" }, { "armor", "Armor" }, { "attackpower", "Attack power" },
  { "spellpower", "Spell power" }, { "maxhealth", "Maximum health" }, { "speed", "Movement speed %" } })
B.EQUIP_WHAT = Items({ { "type", "An item type (e.g. Shields)" }, { "set", "An equipment set" },
  { "itemset", "Pieces of an item set (tier)" } })
B.DURA_WHAT = Items({ { "lowest", "Lowest item" }, { "average", "Average of all items" } })
B.STANDINGS = Items({ { 1, "Hated" }, { 2, "Hostile" }, { 3, "Unfriendly" }, { 4, "Neutral" }, { 5, "Friendly" },
  { 6, "Honored" }, { 7, "Revered" }, { 8, "Exalted" } })
B.XP_WHAT = Items({ { "xp", "Experience" }, { "rested", "Rested experience" } })
B.PET_MODES = Items({ { "assist", "Assist" }, { "defensive", "Defensive" }, { "passive", "Passive" },
  { "aggressive", "Aggressive" }, { "nopet", "I have no pet" } })
B.USABLE_CHECK = Items({ { "usable", "I can use it" }, { "range", "I can reach my target" },
  { "both", "I can use it and reach my target" } })
B.EQUIP_SLOTS = Items({ { 13, "Trinket 1" }, { 14, "Trinket 2" }, { 1, "Head" }, { 2, "Neck" }, { 3, "Shoulder" },
  { 15, "Back" }, { 5, "Chest" }, { 9, "Wrist" }, { 10, "Hands" }, { 6, "Waist" }, { 7, "Legs" }, { 8, "Feet" },
  { 11, "Ring 1" }, { 12, "Ring 2" }, { 16, "Main hand" }, { 17, "Off hand" }, { 18, "Ranged" } })

local CLASS_FILES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK",
  "MONK", "DRUID", "DEMONHUNTER", "EVOKER" }

function B.CLASS_LIST()
  local out = {}
  for _, file in ipairs(CLASS_SORT_ORDER or CLASS_FILES) do
    local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[file]
    out[#out + 1] = { value = file, label = name or (file:sub(1, 1) .. file:sub(2):lower()) }
  end
  return out
end

-- Some clients only have these under C_SpecializationInfo / C_CreatureInfo.
function B.SPEC_LIST()
  local out = {}
  local CS = C_SpecializationInfo
  local count = (CS and CS.GetNumSpecializationsForClassID) or GetNumSpecializationsForClassID
  local info = (CS and CS.GetSpecializationInfoForClassID) or GetSpecializationInfoForClassID
  local classInfo = C_CreatureInfo and C_CreatureInfo.GetClassInfo
  if not (count and info and (GetClassInfo or classInfo)) then return out end
  for classID = 1, 20 do
    local className
    if GetClassInfo then
      className = GetClassInfo(classID)
    else
      local ok, c = pcall(classInfo, classID)
      className = ok and type(c) == "table" and c.className or nil
    end
    local ok, n = pcall(count, classID)
    for i = 1, (className and ok and tonumber(n) or 0) do
      local fine, id, name = pcall(info, classID, i)
      if fine and id then out[#out + 1] = { value = id, label = ("%s (%s)"):format(tostring(name), className) } end
    end
  end
  return out
end
