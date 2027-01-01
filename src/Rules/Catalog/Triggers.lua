local LP = LuaPad
local B = LP.Builder
local Find = LP.Util.Find
local Blank = LP.Util.Blank
local Secret = LP.Util.Secret

local function F(key, label, kind, items, extra)
  local f = { key = key, label = label, kind = kind, items = items }
  for k, v in pairs(extra or {}) do f[k] = v end
  return f
end

local function Fields(...)
  local out = {}
  for _, x in ipairs({ ... }) do
    if x.key then out[#out + 1] = x else for _, f in ipairs(x) do out[#out + 1] = f end end
  end
  return out
end

local PROP = {
  active = { "What it watches is true", "bool" },
  remaining = { "Time left (sec)", "number" }, duration = { "Total time", "number" },
  stacks = { "Stacks", "number" }, value = { "Value", "number" }, max = { "Max value", "number" },
  percent = { "Percent", "number" }, name = { "Name", "string" }, matches = { "How many were found", "number" },
  units = { "How many have it", "number" }, total = { "How many were checked", "number" }, unitName = { "Name of who has it", "string" },
  spellId = { "Spell ID", "number" }, debuffType = { "Debuff type", "choice", B.DEBUFF_TYPES },
  charges = { "Charges", "number" }, maxCharges = { "Max charges", "number" },
  usable = { "I can use it", "bool" }, inRange = { "I can reach it", "bool" }, noMana = { "Not enough mana or energy", "bool" },
  subevent = { "Combat log event", "string" }, sourceName = { "Who did it", "string" }, destName = { "Who got it", "string" },
  level = { "Level", "number" }, class = { "Class", "choice", B.CLASS_LIST }, classification = { "Rank (elite, rare...)", "choice", B.CLASSIFICATIONS },
  raidMark = { "Raid mark", "choice", B.RAID_MARKS }, reaction = { "Friend or enemy", "choice", B.REACTIONS },
  status = { "Threat status (0-3)", "number" }, tanking = { "I am tanking", "bool" },
  locType = { "What stops me", "choice", B.LOC_TYPES }, standing = { "Standing", "choice", B.STANDINGS },
  rested = { "Rested experience", "number" }, success = { "Won the fight", "bool" }, difficulty = { "Difficulty ID", "number" },
  role = { "Role", "choice", B.TRIGGER_ROLES }, mode = { "Behaviour", "choice", B.PET_MODES },
  zone = { "Zone", "string" }, subzone = { "Place in the zone", "string" }, message = { "Message", "string" },
}

local function Props(keys)
  local out = { { key = "active", label = PROP.active[1], type = "bool" } }
  for k in keys:gmatch("%S+") do
    local p = PROP[k]
    out[#out + 1] = { key = k, label = p[1], type = p[2], items = p[3] }
  end
  return out
end
local ANY = { op = "any" }

local function OpValue(label, key, extra)
  local e = { hideIf = ANY }
  for k, v in pairs(extra or {}) do e[k] = v end
  return { F("op", "Show when it is", "choice", B.OPS_ANY), F(key or "value", label, "number", nil, e) }
end
local CLONE_UNITS = F("clone", "Show one for each player or enemy", "bool", nil, { showIf = { unit = B.GROUP_UNITS }, hideIf = { invert = true } })
local DURATION = F("duration", "Show for (seconds)", "number", nil, { min = 0 })
local CD_WHEN = F("when", "Show when it", "choice", B.CD_WHEN)

local function NeedSpell(t)
  if Blank(t.spell) then return "type the name of the spell." end
end
local function NeedItem(t)
  if not (tonumber(t.item) and tonumber(t.item) > 0) then return "pick an item. Drag it here or shift-click it." end
end

local function NeedValue(t, key)
  if t.op ~= "any" and not Find(B.OPS, t.op) then return "pick less than, more than or something else." end
  if t.op ~= "any" and not tonumber(t[key or "value"]) then return "fill in the number." end
end
local function Both(a, b) return function(t) return a(t) or b(t) end end

B.TRIGGER_TYPES = {
  { value = "aura", label = "Buff or debuff", group = "Buffs and debuffs", aliases = "aura auras", fields = {
      F("names", "Name", "text", nil, { help = "Watch more than one? Put a comma between the names." }),
      F("unit", "On", "choice", B.AURA_UNITS),
      F("auraType", "Kind", "choice", B.AURATYPES),
      F("when", "Show when", "choice", B.AURA_SHOW),
      F("source", "Cast by", "choice", B.AURA_SOURCES),
      F("debuffTypes", "Debuff type", "multi", B.DEBUFF_TYPES, { showIf = { auraType = "HARMFUL" } }),
      F("pattern", "Name contains", "text"),
      F("matchRanks", "Match all ranks", "bool"),
      F("stacksOp", "Stacks", "choice", B.OPS),
      F("minStacks", "Stack count", "number", nil, { min = 0 }),
      F("remOp", "Time left", "choice", B.OPS_ANY),
      F("remaining", "Seconds left", "number", nil, { min = 0, hideIf = { remOp = "any" } }),
      F("countOp", "How many have it", "choice", B.OPS_ANY, { showIf = { unit = B.GROUP_UNITS } }),
      F("count", "How many", "number", nil, { min = 0, showIf = { unit = B.GROUP_UNITS }, hideIf = { countOp = "any" } }),
      F("best", "Show the one with", "choice", B.AURA_BEST, { showIf = { unit = B.GROUP_UNITS } }),
      F("ignoreSelf", "Skip me", "bool", nil, { showIf = { unit = B.GROUP_UNITS } }),
      F("ignoreDead", "Skip the dead", "bool", nil, { showIf = { unit = B.GROUP_UNITS } }),
      F("ignoreOffline", "Skip offline players", "bool", nil, { showIf = { unit = B.GROUP_UNITS } }),
      F("ifNoUnit", "Also show when there is nobody to check", "bool"),
      F("clone", "Show one for each", "bool"),
    },
    defaults = { type = "aura", unit = "player", auraType = "HELPFUL", names = "", source = "any", when = "present",
      minStacks = 1, stacksOp = ">=", remOp = "any", remaining = 5, countOp = "any", count = 1, best = "longest",
      pattern = "", matchRanks = false, ignoreSelf = false, ignoreDead = false, ignoreOffline = false, ifNoUnit = false },
    props = Props("remaining duration stacks name spellId debuffType matches units total unitName"),
    validate = function(t)
      if Blank(t.names) and Blank(t.pattern) and not (t.auraType == "HARMFUL" and t.debuffTypes) then
        return "type the name of the buff or debuff."
      end
      if not Blank(t.pattern) and not pcall(string.find, "", tostring(t.pattern)) then return "the part of the name can't be read. Leave out signs like % and [." end
    end },

  { value = "cooldown", label = "Spell cooldown", group = "Cooldowns and spells", fields = {
      F("spell", "Spell name", "spell"), CD_WHEN,
    }, defaults = { type = "cooldown", spell = "", when = "ready" }, props = Props("remaining duration name"), validate = NeedSpell },
  { value = "charges", label = "Spell charges", group = "Cooldowns and spells", fields = Fields(
      F("spell", "Spell name", "spell"), OpValue("Charges", "charges", { min = 0 })),
    defaults = { type = "charges", spell = "", op = ">=", charges = 1 },
    props = Props("charges maxCharges remaining duration name"),
    validate = Both(NeedSpell, function(t) return NeedValue(t, "charges") end) },
  { value = "itemcd", label = "Item cooldown", group = "Cooldowns and spells", fields = { F("item", "Item", "item"), CD_WHEN },
    defaults = { type = "itemcd", item = 6948, when = "ready" }, props = Props("remaining duration name"), validate = NeedItem },
  { value = "slotcd", label = "Cooldown of something I wear", group = "Cooldowns and spells", fields = {
      F("slot", "Slot", "choice", B.EQUIP_SLOTS), CD_WHEN,
    }, defaults = { type = "slotcd", slot = 13, when = "ready" }, props = Props("remaining duration name") },
  { value = "gcd", label = "Global cooldown", group = "Cooldowns and spells", fields = {},
    note = "Shows during the short wait after every spell.", defaults = { type = "gcd" }, props = Props("remaining duration") },
  { value = "overlay", label = "Spell glows (proc)", group = "Cooldowns and spells", fields = { F("spell", "Spell name", "spell") },
    defaults = { type = "overlay", spell = "" }, props = Props("name"), validate = NeedSpell },
  { value = "usable", label = "Can I use a spell, or reach my target", group = "Cooldowns and spells", fields = {
      F("spell", "Spell name", "spell"),
      F("check", "Check", "choice", B.USABLE_CHECK),
    }, note = "\"I can use it\" means enough mana, rage or energy, and not on cooldown.", defaults = { type = "usable", spell = "", check = "usable", invert = false },
    props = Props("usable inRange noMana name"), validate = NeedSpell },
  { value = "spellknown", label = "I know this spell", group = "Cooldowns and spells", fields = {
      F("spell", "Spell name", "spell"), F("when", "Show when it is", "choice", B.KNOWN),
      F("pet", "A pet spell", "bool"),
    }, defaults = { type = "spellknown", spell = "", when = "known", pet = false }, props = Props("name"), validate = NeedSpell },
  { value = "talent", label = "I have this talent", group = "Cooldowns and spells", fields = {
      F("spell", "Talent name", "spell"), F("when", "Show when it is", "choice", B.KNOWN),
    }, defaults = { type = "talent", spell = "", when = "known" }, props = Props("name stacks"), validate = NeedSpell },

  { value = "cdm", label = "Cooldown Manager spell or buff", group = "Cooldown Manager (works in combat)",
    aliases = "cdm cooldown manager combat secret", fields = {
      F("spell", "Spell", "choice", function() return LP.Aura.CDM and LP.Aura.CDM.Entries() or {} end),
      F("when", "Show when it", "choice", B.CDM_WHEN),
      F("warn", "Turn red in the last seconds (0 = never)", "number", nil, { min = 0 }),
    }, note = "Uses the Cooldown Manager of the game, which also works in combat. Add the spell there first "
      .. "(Esc > Options > Gameplay > Cooldown Manager). \"Also do\" does not work with it in combat.",
    defaults = { type = "cdm", spell = "", when = "active", warn = 0 }, props = Props("remaining duration stacks name"),
    validate = function(t)
      if not (LP.Aura.CDM and LP.Aura.CDM.Available()) then return "this version of the game has no Cooldown Manager." end
      if not tonumber(t.spell) then return "pick a spell from the Cooldown Manager." end
    end },

  { value = "health", label = "Health", group = "Health and mana", fields = {
      F("unit", "Of", "choice", B.HEALTH_UNITS_ALL), F("op", "Is", "choice", B.OPS),
      F("percent", "Percent", "number", nil, { min = 0, max = 100 }), CLONE_UNITS,
    }, hidden = function() return Secret(UnitHealth("player")) and "The game hides health from addons here, so this never shows." end,
    defaults = { type = "health", unit = "player", op = "<", percent = 35 }, props = Props("value max percent name units unitName") },
  { value = "power", label = "Mana, rage or energy", group = "Health and mana", fields = {
      F("unit", "Of", "choice", B.HEALTH_UNITS_ALL), F("powerType", "Power", "choice", B.POWER_TYPES),
      F("op", "Is", "choice", B.OPS), F("value", "Value", "number", nil, { min = 0 }),
      F("percent", "Use percent", "bool"), CLONE_UNITS,
    }, hidden = function(t)
      return Secret(UnitPower("player", tonumber(t.powerType))) and "The game hides this from addons here, so this never shows." end,
    defaults = { type = "power", unit = "player", op = ">=", value = 3, percent = false }, props = Props("value max percent units unitName") },
  { value = "altpower", label = "Boss fight power bar", group = "Health and mana", aliases = "encounter alternate power", fields = Fields(
      OpValue("Value", "value", { min = 0 }), F("percent", "Use percent", "bool")),
    defaults = { type = "altpower", op = "any", value = 50, percent = false }, props = Props("value max percent name"),
    validate = function(t) return NeedValue(t) end },

  { value = "combat", label = "In combat", group = "Combat", fields = {}, note = "Shows as long as you are in combat.",
    defaults = { type = "combat" }, props = Props("") },
  { value = "cast", label = "Casting", group = "Combat", fields = {
      F("unit", "Who", "choice", B.CAST_UNITS_ALL), F("spells", "Only these spells (empty = all)", "text"),
      CLONE_UNITS,
    }, defaults = { type = "cast", unit = "target", spells = "" }, props = Props("remaining duration name units unitName") },
  { value = "spellcast", label = "Someone used a spell", group = "Combat", fields = {
      F("unit", "Who", "choice", B.CAST_WHO), F("spells", "Only these spells (empty = all)", "text"), DURATION,
    }, defaults = { type = "spellcast", unit = "player", spells = "", duration = 3 }, props = Props("remaining name spellId unitName") },
  { value = "combatlog", label = "Combat log event", group = "Combat", fields = {
      F("prefix", "Event", "choice", B.CLEU_PREFIX),
      F("suffix", "Kind", "choice", B.CLEU_SUFFIX, { hideIf = { prefix = "special" } }),
      F("special", "Special event", "choice", B.CLEU_SPECIAL, { showIf = { prefix = "special" } }),
      F("source", "Who did it", "choice", B.CLEU_WHO),
      F("sourceName", "Who did it: names (with commas)", "text", nil, { showIf = { source = "name" } }),
      F("dest", "Target", "choice", B.CLEU_WHO),
      F("destName", "Who got it: names (with commas)", "text", nil, { showIf = { dest = "name" } }),
      F("spells", "Only these spells (empty = all)", "text"),
      DURATION,
    }, note = "In the newest WoW (Midnight) addons can't read the combat log. There this never shows.",
    defaults = { type = "combatlog", prefix = "SPELL", suffix = "_CAST_SUCCESS", special = "UNIT_DIED", source = "me",
      sourceName = "", dest = "any", destName = "", spells = "", duration = 3 },
    props = Props("remaining name subevent sourceName destName spellId value") },
  { value = "threat", label = "Threat (aggro)", group = "Combat", fields = {
      F("unit", "On", "choice", B.SINGLE_UNITS), F("status", "Show when", "choice", B.THREAT_STATUS),
    }, defaults = { type = "threat", unit = "target", status = "aggro" }, props = Props("value percent status tanking") },
  { value = "cc", label = "I am stunned, feared or silenced", group = "Combat", fields = {
      F("locTypes", "What kind", "multi", B.LOC_TYPES),
    }, defaults = { type = "cc" }, props = Props("remaining duration name locType") },
  { value = "swing", label = "Swing timer", group = "Combat", fields = { F("hand", "Hand", "choice", B.SWING_HANDS) },
    note = "In the newest WoW (Midnight) this only works for ranged weapons.",
    defaults = { type = "swing", hand = "main" }, props = Props("remaining duration") },
  { value = "encounter", label = "Boss fight", group = "Combat", aliases = "boss encounter", fields = {
      F("when", "When", "choice", B.ENCOUNTER_WHEN),
      F("encounter", "Boss fight ID (0 = all)", "number", nil, { min = 0 }),
      F("duration", "Show for (seconds)", "number", nil, { min = 0, hideIf = { when = "fight" } }),
    }, defaults = { type = "encounter", when = "fight", encounter = 0, duration = 5 },
    props = Props("remaining name value difficulty success") },

  { value = "unit", label = "My target, focus or pet", group = "Target and pets",
    aliases = "unit units characteristics", fields = {
      F("unit", "Who", "choice", B.SINGLE_UNITS), F("exists", "Show when", "choice", B.UNIT_EXISTS),
      F("classes", "Class", "multi", B.CLASS_LIST, { hideIf = { exists = "no" } }),
      F("reaction", "Friend or enemy", "choice", B.REACTIONS, { hideIf = { exists = "no" } }),
      F("classifications", "Rank (elite, rare...)", "multi", B.CLASSIFICATIONS, { hideIf = { exists = "no" } }),
      F("raidMark", "Raid mark", "choice", B.RAID_MARKS, { hideIf = { exists = "no" } }),
      F("op", "Level", "choice", B.OPS_ANY, { hideIf = { exists = "no" } }),
      F("level", "Which level", "number", nil, { min = 0, hideIf = { op = "any" } }),
      F("names", "Names (with commas, empty = all)", "text", nil, { hideIf = { exists = "no" } }),
    }, defaults = { type = "unit", unit = "target", exists = "yes", reaction = "any", raidMark = "any", op = "any", level = 80, names = "" },
    props = Props("name level class classification raidMark reaction"),
    validate = function(t) if t.exists ~= "no" and t.op ~= "any" then return NeedValue(t, "level") end end },
  { value = "totem", label = "Totem", group = "Target and pets", fields = {
      F("slot", "Slot", "choice", B.TOTEM_SLOTS), F("names", "Totem names (with commas, empty = all)", "text"),
      F("when", "Show when it", "choice", B.AURA_WHEN),
    }, defaults = { type = "totem", slot = 0, names = "", when = "present" }, props = Props("remaining duration name") },
  { value = "petmode", label = "What my pet does", group = "Target and pets", fields = { F("mode", "Pet is", "choice", B.PET_MODES) },
    defaults = { type = "petmode", mode = "passive" }, props = Props("name mode") },

  { value = "class", label = "My class and spec", group = "Character", fields = {
      F("classes", "Class", "multi", B.CLASS_LIST), F("specs", "Spec", "multi", B.SPEC_LIST),
    }, defaults = { type = "class" }, props = Props("name class value") },
  { value = "role", label = "My role", group = "Character", fields = { F("roles", "Role", "multi", B.TRIGGER_ROLES) },
    defaults = { type = "role" }, props = Props("role") },
  { value = "stance", label = "My stance or form", group = "Character", fields = {
      F("forms", "Form names (empty = all)", "text"), F("when", "Show when", "choice", B.FORM_WHEN),
    }, defaults = { type = "stance", forms = "", when = "in" }, props = Props("name value") },
  { value = "stat", label = "My stats", group = "Character", fields = Fields(
      F("stat", "Stat", "choice", B.STATS), OpValue("Value", "value", { min = 0 })),
    defaults = { type = "stat", stat = "haste", op = ">=", value = 20 }, props = Props("value name"),
    validate = function(t) return NeedValue(t) end },
  { value = "xp", label = "My level progress", group = "Character", fields = Fields(
      F("what", "Look at", "choice", B.XP_WHAT), OpValue("Percent of the level", "percent", { min = 0, max = 150 })),
    defaults = { type = "xp", what = "xp", op = ">=", percent = 50 }, props = Props("value max percent rested"),
    validate = function(t) return NeedValue(t, "percent") end },
  { value = "money", label = "My gold", group = "Character", fields = OpValue("Gold", "value", { min = 0 }),
    defaults = { type = "money", op = ">=", value = 1000 }, props = Props("value"), validate = function(t) return NeedValue(t) end },
  { value = "currency", label = "Currency", group = "Character", fields = Fields(
      F("currency", "Currency ID", "number", nil, { min = 1, empty = true }), OpValue("Amount", "value", { min = 0 })),
    defaults = { type = "currency", currency = 1792, op = ">=", value = 1 }, props = Props("value max name"),
    validate = function(t)
      if not (tonumber(t.currency) and tonumber(t.currency) > 0) then return "fill in the number of the currency." end
      return NeedValue(t)
    end },
  { value = "rep", label = "My reputation", group = "Character", fields = {
      F("faction", "Faction ID (0 = the one I follow)", "number", nil, { min = 0 }),
      F("op", "Standing is", "choice", B.OPS_ANY), F("standing", "Standing", "choice", B.STANDINGS, { hideIf = ANY }),
    }, defaults = { type = "rep", faction = 0, op = ">=", standing = 8 }, props = Props("name value max standing") },

  { value = "item", label = "I wear this item", group = "Items and equipment", fields = { F("item", "Item", "item") },
    defaults = { type = "item", item = nil }, props = Props("name") },
  { value = "equipped", label = "I wear a kind of item or a set", group = "Items and equipment", fields = {
      F("what", "What", "choice", B.EQUIP_WHAT),
      F("text", "Name of the kind or set (empty = any set)", "text", nil, { hideIf = { what = "itemset" } }),
      F("setId", "Set ID", "number", nil, { min = 1, empty = true, showIf = { what = "itemset" } }),
      F("pieces", "Min pieces", "number", nil, { min = 1, showIf = { what = "itemset" } }),
    }, defaults = { type = "equipped", what = "type", text = "Shields", pieces = 4 }, props = Props("name value"),
    validate = function(t)
      if t.what == "type" and Blank(t.text) then return "type what kind of item, like Shields." end
      if t.what == "itemset" and not tonumber(t.setId) then return "fill in the number of the set." end
    end },
  { value = "itemcount", label = "How many of an item I have", group = "Items and equipment", fields = Fields(
      F("item", "Item", "item"), OpValue("Count", "value", { min = 0 }),
      F("bank", "Count the bank too", "bool"), F("charges", "Count charges", "bool")),
    defaults = { type = "itemcount", item = 6948, op = ">=", value = 1, bank = false, charges = false },
    props = Props("value name"), validate = Both(NeedItem, function(t) return NeedValue(t) end) },
  { value = "enchant", label = "Oil or poison on my weapon", group = "Items and equipment", fields = {
      F("hand", "Weapon", "choice", B.HANDS), F("when", "Show when it", "choice", B.AURA_WHEN),
      F("enchant", "Enchant ID (0 = all)", "number", nil, { min = 0 }),
    }, defaults = { type = "enchant", hand = "main", when = "present", enchant = 0 }, props = Props("remaining stacks value") },
  { value = "durability", label = "Gear durability", group = "Items and equipment", fields = Fields(
      F("what", "Look at", "choice", B.DURA_WHAT), OpValue("Percent", "percent", { min = 0, max = 100 })),
    defaults = { type = "durability", what = "lowest", op = "<", percent = 20 }, props = Props("value percent"),
    validate = function(t) return NeedValue(t, "percent") end },
  { value = "bags", label = "Free space in my bags", group = "Items and equipment", fields = OpValue("Free slots", "value", { min = 0 }),
    defaults = { type = "bags", op = "<", value = 5 }, props = Props("value max percent"), validate = function(t) return NeedValue(t) end },

  { value = "location", label = "Where I am", group = "World and group", fields = {
      F("names", "Zones", "text", nil, { place = "zone", many = true, help = "More than one? Put commas between them." }),
      F("subzones", "Places in a zone", "text", nil, { place = "place", many = true, help = "More than one? Put commas between them." }),
      F("maps", "Map IDs", "text", nil, { place = "map", many = true, help = "More than one? Put commas between them." }),
    }, defaults = { type = "location", names = "", subzones = "", maps = "" }, props = Props("name zone subzone value"),
    validate = function(t)
      if Blank(t.names) and Blank(t.subzones) and Blank(t.maps) then return "type a zone, a place or a map number." end
    end },
  { value = "readycheck", label = "Ready check", group = "World and group", fields = {},
    note = "Shows as long as the ready check is open.", defaults = { type = "readycheck" }, props = Props("remaining name") },
  { value = "event", label = "A game event happens", group = "World and group", fields = {
      F("event", "What", "choice", B.EVENT_KEYS),
      F("spell", "Spell ID", "spell", nil, { showIf = { event = "cast" } }),
      F("resource", "Resource", "choice", B.RESOURCES, { showIf = { event = "resource_gain" } }),
      F("zone", "Zone", "text", nil, { place = "zone", showIf = { event = "zone" } }),
      F("city", "Place", "text", nil, { place = "city", showIf = { event = "city" } }),
      F("seconds", "Every (seconds)", "number", nil, { min = 1, showIf = { event = "timer" } }),
      DURATION,
    }, defaults = { type = "event", event = "combat_start", duration = 5 }, props = Props("remaining name value") },
  { value = "chat", label = "Chat message", group = "World and group", fields = {
      F("text", "Word or text", "text"), F("match", "Message", "choice", B.CHAT_MATCH),
      F("from", "Where", "choice", B.CHAT_FROM),
      F("hide", "Hide from chat", "bool", nil, { hideIf = { from = "hidden" } }), DURATION,
    }, defaults = { type = "chat", from = "any", match = "contains", text = "", duration = 10 }, props = Props("remaining name message") },

  { value = "code", label = "My own check (Lua)", group = "Your own", fields = {
      F("events", "Check at these events (with spaces)", "text"),
      F("every", "Also check every ... seconds (0 = never)", "number", nil, { min = 0 }),
      F("code", "Code: return active, info", "code"),
    }, defaults = { type = "code", events = "", every = 0, code = "return true" },
    props = Props("remaining stacks value max percent name") },
}

local OWN_OPPOSITE = { aura = true, cooldown = true, itemcd = true, slotcd = true, cdm = true, spellknown = true, talent = true,
  totem = true, stance = true, enchant = true }
for _, def in ipairs(B.TRIGGER_TYPES) do
  if not OWN_OPPOSITE[def.value] then
    def.fields[#def.fields + 1] = F("invert", "Invert", "bool", nil,
      { help = "Turns it around. With a list of zones, for example, it shows everywhere except there." })
  end
end
