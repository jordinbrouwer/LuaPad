local LP = LuaPad
local B = LP.Builder
local Find = LP.Util.Find

local function Low(s)
  s = tostring(s or ""):gsub("%s*%(.-%)", ""):gsub("%.%.%.$", "")
  if s:find("^I ") then return s end
  return (s:gsub("^%u", string.lower))
end

local function Label(list, v)
  if type(list) == "function" then list = list() end
  local item = Find(list or {}, v)
  return item and item.label or tostring(v == nil and "?" or v)
end

local function Txt(v, fallback)
  v = strtrim(tostring(v == nil and "" or v))
  if v ~= "" then return v end
  return fallback
end

local ONE = { group = "someone in my group", party = "someone in my party", raid = "someone in my raid", boss = "a boss",
  arena = "an arena enemy", nameplate = "someone nearby" }
local function Who(list, v) return ONE[v] or Low(Label(list, v)) end

local function Cmp(t, key)
  if t.op == "any" then return nil end
  local word = B.W and B.W.op[t.op] or tostring(t.op or "?")
  return word .. " " .. Txt(t[key or "value"], "?")
end

local function Chosen(set, list)
  if type(set) ~= "table" then return nil end
  if type(list) == "function" then list = list() end
  local out = {}
  for _, item in ipairs(list) do
    if set[item.value] then out[#out + 1] = item.label end
  end
  return #out > 0 and table.concat(out, " or ") or nil
end

local function ItemName(id)
  id = tonumber(id)
  if not id or id <= 0 then return "an item" end
  local fn = (C_Item and C_Item.GetItemNameByID) or GetItemInfo
  if fn then
    local ok, name = pcall(fn, id)
    if ok and type(name) == "string" and name ~= "" then return name end
  end
  return "item " .. id
end

local function Line(fmt, ...)
  local words, marks = {}, {}
  for i = 1, select("#", ...) do
    local a = select(i, ...)
    if type(a) == "table" then
      marks[#marks + 1] = a
      a = a[1]
    end
    words[i] = tostring(a)
  end
  return fmt:format(unpack(words)), marks
end

local function Spell(t) return { Txt(t.spell, "a spell"), "spell" } end

local function Cooldown(t, what)
  return Line(t.when == "cooldown" and "%s is on cooldown" or t.when == "always" and "%s is ready or cooling down"
    or "%s is ready", what)
end

local function Amount(t, subject, key, suffix)
  local cmp = Cmp(t, key)
  if not cmp then return Line("%s changes", subject) end
  return Line("%s is %s" .. (suffix or ""), subject, { cmp, key or "value" })
end

local DESCRIBE = {
  aura = function(t)
    local name = Txt(t.names) or (Txt(t.pattern) and ("a name like " .. Txt(t.pattern)))
    if not name then
      local types = t.auraType == "HARMFUL" and Chosen(t.debuffTypes, B.DEBUFF_TYPES)
      name = types and ("a " .. types:lower() .. " debuff") or (t.auraType == "HARMFUL" and "a debuff" or "a buff")
    end
    local on = "%s is on %s"
    if (t.stacksOp or ">=") ~= ">=" or (tonumber(t.minStacks) or 1) > 1 then
      on = on .. (" with %s %s stacks"):format(B.W.op[t.stacksOp or ">="] or "", Txt(t.minStacks, "1"))
    end
    if t.remOp and t.remOp ~= "any" then
      on = on .. (" and %s %s seconds left"):format(B.W.op[t.remOp] or "", Txt(t.remaining, "0"))
    end
    return Line(t.when == "missing" and "%s is missing on %s" or t.when == "always" and "%s is tracked on %s" or on,
      { name, "names" }, { Who(B.AURA_UNITS, t.unit), "unit" })
  end,
  cooldown = function(t) return Cooldown(t, Spell(t)) end,
  charges = function(t) return Line("%s has %s %s", Spell(t), { Cmp(t, "charges") or "any number of", "charges" }, tonumber(t.charges) == 1 and t.op ~= "any" and "charge" or "charges") end,
  itemcd = function(t) return Cooldown(t, { ItemName(t.item), "item" }) end,
  slotcd = function(t) return Cooldown(t, { Label(B.EQUIP_SLOTS, t.slot), "slot" }) end,
  gcd = function() return "the global cooldown runs" end,
  cdm = function(t)
    local name = tonumber(t.spell) and LP.Aura.Triggers.SpellInfo(tonumber(t.spell)) or (tonumber(t.spell) and ("spell " .. t.spell))
    local what = { name or "a tracked spell", "spell" }
    if t.when == "inactive" then return Line("%s is ready or its buff is gone", what) end
    if t.when == "always" then return Line("the Cooldown Manager tracks %s", what) end
    return Line("%s is up or cooling down", what)
  end,
  overlay = function(t) return Line("%s lights up", Spell(t)) end,
  usable = function(t)
    local no = t.invert
    if t.check == "range" then return Line(no and "%s is out of range" or "%s is in range", Spell(t)) end
    if t.check == "both" then return Line(no and "I can't use %s or it is out of range" or "I can use %s and it is in range", Spell(t)) end
    return Line(no and "I can't use %s" or "I can use %s", Spell(t))
  end,
  spellknown = function(t) return Line(t.when == "unknown" and "I don't know %s" or "I know %s", Spell(t)) end,
  talent = function(t)
    local talent = { Txt(t.spell) and ("the talent " .. Txt(t.spell)) or "a certain talent", "spell" }
    return Line(t.when == "unknown" and "I don't have %s" or "I have %s", talent)
  end,
  health = function(t)
    local who = t.unit == "player" and "my health" or ("the health of " .. Who(B.HEALTH_UNITS_ALL, t.unit))
    return Amount(t, { who, "unit" }, "percent", " percent")
  end,
  power = function(t)
    local power = Label(B.POWER_TYPES, t.powerType or "main"):lower()
    local who = t.unit == "player" and ("my " .. power) or (power .. " of " .. Who(B.HEALTH_UNITS_ALL, t.unit))
    return Amount(t, { who, "powerType" }, "value", t.percent and " percent" or "")
  end,
  altpower = function(t)
    if t.op == "any" then return "the boss fight power bar shows" end
    return Amount(t, "the boss fight power bar", "value", t.percent and " percent" or "")
  end,
  combat = function() return "I am in combat" end,
  cast = function(t)
    local spells = { Txt(t.spells, "a spell"), "spells" }
    if t.unit == "player" then return Line("I am casting %s", spells) end
    return Line("%s is casting %s", { Who(B.CAST_UNITS_ALL, t.unit), "unit" }, spells)
  end,
  spellcast = function(t)
    local spells = { Txt(t.spells, "a spell"), "spells" }
    if t.unit == "player" then return Line("I cast %s", spells) end
    return Line("%s has cast %s", { Who(B.CAST_WHO, t.unit), "unit" }, spells)
  end,
  combatlog = function(t)
    local event = t.prefix == "special" and Label(B.CLEU_SPECIAL, t.special)
      or (Label(B.CLEU_PREFIX, t.prefix) .. " " .. Low(Label(B.CLEU_SUFFIX, t.suffix)))
    return Line("the combat log shows %s", { Low(event), "prefix" })
  end,
  threat = function(t)
    local who = { Who(B.SINGLE_UNITS, t.unit), "unit" }
    if (t.status or "any") == "any" then return Line("I am on the threat list of %s", who) end
    return Line("%s on %s", { Low(Label(B.THREAT_STATUS, t.status)), "status" }, who)
  end,
  cc = function(t)
    local kinds = Chosen(t.locTypes, B.LOC_TYPES)
    return "I lose control of my character" .. (kinds and (": " .. kinds:lower()) or "")
  end,
  swing = function(t) return Line("my %s swing timer runs", { Low(Label(B.SWING_HANDS, t.hand)), "hand" }) end,
  encounter = function(t)
    local lines = { start = "a boss fight starts", ["end"] = "a boss fight ends", win = "we win a boss fight", wipe = "we wipe on a boss" }
    return lines[t.when] or "a boss fight is going on"
  end,
  unit = function(t)
    local who = { Who(B.SINGLE_UNITS, t.unit), "unit" }
    if t.exists == "no" then return Line("%s does not exist", who) end
    if Txt(t.names) then return Line("%s is %s", who, { Txt(t.names), "names" }) end
    return Line("%s exists", who)
  end,
  totem = function(t) return Line(t.when == "missing" and "%s is not out" or "%s is out", { Txt(t.names, "a totem"), "names" }) end,
  petmode = function(t)
    if t.mode == "nopet" then return "I have no pet" end
    return Line("my pet is %s", { Low(Label(B.PET_MODES, t.mode)), "mode" })
  end,
  class = function(t)
    return Line("I play %s", { Chosen(t.specs, B.SPEC_LIST) or Chosen(t.classes, B.CLASS_LIST) or "any class", "classes" })
  end,
  role = function(t)
    local roles = Chosen(t.roles, B.TRIGGER_ROLES)
    return Line("my role is %s", { roles and roles:lower() or "anything", "roles" })
  end,
  stance = function(t)
    return Line(t.when == "out" and "I am not in %s" or "I am in %s", { Txt(t.forms, "a stance or form"), "forms" })
  end,
  stat = function(t) return Amount(t, { "my " .. Low(Label(B.STATS, t.stat)):gsub(" %%", ""), "stat" }) end,
  xp = function(t)
    return Amount(t, { t.what == "rested" and "my rested experience" or "my experience", "what" }, "percent", " percent of a level")
  end,
  money = function(t)
    local cmp = Cmp(t)
    if not cmp then return "my gold changes" end
    return Line("I have %s gold", { cmp, "value" })
  end,
  currency = function(t)
    local id = { "currency " .. Txt(t.currency, "?"), "currency" }
    local cmp = Cmp(t)
    if not cmp then return Line("I have %s", id) end
    return Line("I have %s of %s", { cmp, "value" }, id)
  end,
  rep = function(t)
    local faction = { (tonumber(t.faction) or 0) > 0 and ("faction " .. t.faction) or "the faction I watch", "faction" }
    if t.op == "any" then return Line("I have a standing with %s", faction) end
    local word = B.W and B.W.op[t.op] or tostring(t.op or "?")
    return Line("my standing with %s is %s %s", faction, word, { Low(Label(B.STANDINGS, t.standing)), "standing" })
  end,
  item = function(t) return Line("%s is equipped", { ItemName(t.item), "item" }) end,
  equipped = function(t)
    if t.what == "itemset" then
      return Line("I wear %s pieces of item set %s", { Txt(t.pieces, "?"), "pieces" }, { Txt(t.setId, "?"), "setId" })
    end
    if t.what == "set" then return Line("I wear %s", { Txt(t.text) and ("the set " .. Txt(t.text)) or "an equipment set", "text" }) end
    return Line("I wear %s", { Txt(t.text, "a certain item type"), "text" })
  end,
  itemcount = function(t)
    local item = { ItemName(t.item), "item" }
    local cmp = Cmp(t)
    if not cmp then return Line("I carry %s", item) end
    return Line("I carry %s of %s", { cmp, "value" }, item)
  end,
  enchant = function(t)
    return Line(t.when == "missing" and "my %s weapon has no enchant" or "my %s weapon has an enchant",
      { Low(Label(B.HANDS, t.hand)), "hand" })
  end,
  durability = function(t)
    return Amount(t, { t.what == "average" and "my average durability" or "my lowest durability", "what" }, "percent", " percent")
  end,
  bags = function(t)
    local cmp = Cmp(t)
    if not cmp then return "my bag space changes" end
    return Line("I have %s free bag slots", { cmp, "value" })
  end,
  location = function(t)
    local place = Txt(t.names) or Txt(t.subzones) or (Txt(t.maps) and ("map " .. Txt(t.maps))) or "a certain place"
    return Line("I am in %s", { place, "names" })
  end,
  readycheck = function() return "a ready check runs" end,
  event = function(t)
    if t.event == "timer" then return Line("%s seconds have passed", { Txt(t.seconds, "a few"), "seconds" }) end
    if t.event == "cast" then return Line("I cast %s", { Txt(t.spell) and ("spell " .. Txt(t.spell)) or "a spell", "spell" }) end
    if t.event == "zone" and Txt(t.zone) then return Line("I enter %s", { Txt(t.zone), "zone" }) end
    if t.event == "city" then
      local city = B.FindCity(t.city)
      return Line("I enter %s", { city and (city.value == "any" and "a major city" or city.label) or Txt(t.city), "city" })
    end
    local item = Find(B.EVENT_KEYS, t.event)
    if item then return Line("%s", { Low(item.label), "event" }) end
    return Line("the event %s happens", { Txt(t.event, "?"), "event" })
  end,
  chat = function(t)
    local text = Txt(t.text)
    if not text then return "a chat message has my word" end
    if t.from == "hidden" then return Line("the hidden message %s comes in", { '"' .. text .. '"', "text" }) end
    return Line(t.from == "whisper" and "someone whispers %s" or "someone says %s in chat", { '"' .. text .. '"', "text" })
  end,
  code = function() return "my own check passes" end,
}

function B.Negate(label, otherwise)
  for _, p in ipairs({ { "^I am ", "I am not " }, { "^I have ", "I do not have " }, { " is ", " is not " }, { " can ", " can't " } }) do
    local out, n = label:gsub(p[1], p[2], 1)
    if n > 0 then return out end
  end
  return otherwise .. label
end

local function Describer(kind)
  local describe = DESCRIBE[kind]
  if kind == "usable" then return describe end
  return function(t)
    local line, marks = describe(t)
    return t.invert and B.Negate(line, "it is not true that ") or line, marks
  end
end

local CORE = {
  aura = "names unit when", cooldown = "spell when", charges = "spell op charges", itemcd = "item when",
  slotcd = "slot when", cdm = "spell when", overlay = "spell", usable = "spell check", spellknown = "spell when", talent = "spell when",
  health = "unit op percent", power = "unit powerType op value", altpower = "op value",
  cast = "spells unit", spellcast = "spells unit", combatlog = "prefix suffix special spells", threat = "unit status",
  cc = "locTypes", swing = "hand", encounter = "when", unit = "unit exists", totem = "names when", petmode = "mode",
  class = "classes specs", role = "roles", stance = "forms when", stat = "stat op value", xp = "what op percent",
  money = "op value", currency = "currency op value", rep = "faction op standing", item = "item",
  equipped = "text what setId pieces", itemcount = "item op value", enchant = "hand when", durability = "what op percent",
  bags = "op value", location = "names invert", event = "event spell resource zone city seconds", chat = "text from",
  code = "code",
}

local ALIASES = { unit = "unit", clone = "clones clone unit", names = "names ids", countOp = "units", count = "units",
  auraType = "aura type", suffix = "aura", special = "unit", source = "source unit", dest = "destination unit",
  encounter = "encounter", reaction = "reaction", classifications = "classification", specs = "specialization",
  check = "conditions resources", ifNoUnit = "unit" }

for _, def in ipairs(B.TRIGGER_TYPES) do
  def.describe = Describer(def.value)
  local core = {}
  for key in (CORE[def.value] or ""):gmatch("%S+") do
    def.main = def.main or key
    core[key] = true
  end
  for _, f in ipairs(def.fields) do
    if core[f.key] then f.core = true end
    f.aliases = ALIASES[f.key]
  end
end
