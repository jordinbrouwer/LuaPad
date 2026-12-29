local LP = LuaPad
local Secret = LP.Util.Secret
local T = LP.Aura.Triggers
local List = LP.Aura.Triggers.List
local Positive = LP.Aura.Triggers.Positive
local Op = LP.Aura.Triggers.Op
local InList = LP.Aura.Triggers.InList
local Label = LP.Aura.Triggers.Label
local Ev = LP.Aura.Triggers.Ev
local Call = LP.Aura.Triggers.Call
local function CurrentSpec()
  local id, name, _, icon, role = LP.Aura.Load.SpecInfo(LP.Aura.Load.SpecIndex())
  return id, name, icon, role
end

T.types.class = {
  events = function() return Ev("PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_ENTERING_WORLD") end,
  read = function(t)
    local className, class = UnitClass("player")
    local specId, specName, icon = CurrentSpec()
    local specOk = type(t.specs) ~= "table" or not next(t.specs) or not specId or t.specs[specId]
    local on = (not t.classes or t.classes[class]) and specOk and true or false
    return { active = on, name = specName or className, icon = icon, class = class, value = specId }
  end,
}

T.types.role = {
  events = function() return Ev("PLAYER_ROLES_ASSIGNED", "GROUP_ROSTER_UPDATE", "PLAYER_SPECIALIZATION_CHANGED") end,
  read = function(t)
    local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned("player") or "NONE"
    if role == "NONE" then role = select(4, CurrentSpec()) or "NONE" end
    return { active = (not t.roles or t.roles[role]) and true or false, role = role }
  end,
}

local function FormInfo(index)
  if not (index and index > 0 and GetShapeshiftFormInfo) then return nil end
  local icon, second, _, spellId = GetShapeshiftFormInfo(index)
  local name = T.SpellInfo(spellId) or (type(second) == "string" and second or nil)
  return name, icon, spellId
end

T.types.stance = {
  events = function() return Ev("UPDATE_SHAPESHIFT_FORM", "UPDATE_SHAPESHIFT_FORMS", "PLAYER_ENTERING_WORLD") end,
  read = function(t)
    local index = GetShapeshiftForm and GetShapeshiftForm() or 0
    if Secret(index) then return nil end
    local name, icon, spellId = FormInfo(index)
    local forms = List(t.forms)
    local inForm = (index or 0) > 0 and (#forms == 0 or InList(forms, spellId, name))
    return { active = (t.when == "out") ~= (inForm and true or false), name = name, icon = icon, value = index }
  end,
}

-- A hidden number can't be used in a sum; giving it back as it is tells the reader it is hidden.
local function Sum(a, b, c)
  if Secret(a) then return a elseif Secret(b) then return b elseif Secret(c) then return c end
  return (a or 0) + (b or 0) + (c or 0)
end

local STAT = {
  strength = function() return select(2, Call(UnitStat, "player", 1)) end,
  agility = function() return select(2, Call(UnitStat, "player", 2)) end,
  stamina = function() return select(2, Call(UnitStat, "player", 3)) end,
  intellect = function() return select(2, Call(UnitStat, "player", 4)) end,
  spirit = function() return select(2, Call(UnitStat, "player", 5)) end,
  crit = function() return Call(GetCritChance) end,
  haste = function() return Call(GetHaste) end,
  mastery = function() return (Call(GetMasteryEffect)) end,
  versatility = function()
    local id = CR_VERSATILITY_DAMAGE_DONE or 29
    return Sum(Call(GetCombatRatingBonus, id), (Call(GetVersatilityBonus, id)))
  end,
  leech = function() return Call(GetLifesteal) end,
  avoidance = function() return Call(GetAvoidance) end,
  dodge = function() return Call(GetDodgeChance) end,
  parry = function() return Call(GetParryChance) end,
  block = function() return Call(GetBlockChance) end,
  armor = function() return select(2, Call(UnitArmor, "player")) end,
  attackpower = function()
    return Sum(Call(UnitAttackPower, "player"))
  end,
  spellpower = function() return Call(GetSpellBonusDamage, 2) end,
  maxhealth = function() return UnitHealthMax("player") end,
  speed = function()
    local cur = Call(GetUnitSpeed, "player")
    if Secret(cur) then return cur end
    return cur and cur / (BASE_MOVEMENT_SPEED or 7) * 100
  end,
}

T.types.stat = {
  hides = true,
  events = function()
    return Ev({ "UNIT_STATS", "player" }, { "UNIT_AURA", "player" }, "COMBAT_RATING_UPDATE", "MASTERY_UPDATE",
      "PLAYER_EQUIPMENT_CHANGED", { "UNIT_ATTACK_POWER", "player" }, "SPELL_POWER_CHANGED", { "UNIT_RESISTANCES", "player" },
      { "UNIT_MAXHEALTH", "player" }, "PLAYER_DAMAGE_DONE_MODS", "LIFESTEAL_UPDATE", "AVOIDANCE_UPDATE", "SPEED_UPDATE")
  end,
  every = function(t) return t.stat == "speed" and 0.25 or nil end,
  read = function(t)
    local fn = STAT[t.stat]
    local v = fn and fn()
    if Secret(v) then return T.Hidden(Label(LP.Builder.STATS, t.stat)) end
    if type(v) ~= "number" then return { active = false } end
    return { active = Op(v, t.op, t.value), value = v, name = Label(LP.Builder.STATS, t.stat) }
  end,
}

T.types.xp = {
  events = function() return Ev("PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP") end,
  read = function(t)
    local cur, max = UnitXP("player"), UnitXPMax("player")
    local rested = GetXPExhaustion and GetXPExhaustion() or 0
    if not (max and max > 0) then return { active = false } end
    local v = t.what == "rested" and rested or cur
    local p = v / max * 100
    return { active = Op(p, t.op, t.percent), value = v, max = max, percent = p, rested = rested }
  end,
}

T.types.money = {
  events = function() return Ev("PLAYER_MONEY", "PLAYER_ENTERING_WORLD") end,
  read = function(t)
    local gold = (GetMoney and GetMoney() or 0) / 10000
    return { active = Op(gold, t.op, t.value), value = gold }
  end,
}

local function Currency(id)
  if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
    local c = C_CurrencyInfo.GetCurrencyInfo(id)
    if c then return c.name, c.quantity, c.maxQuantity, c.iconFileID end
    return nil
  end
  if GetCurrencyInfo then
    local name, amount, icon, _, _, max = GetCurrencyInfo(id)
    return name, amount, max, icon
  end
end

T.types.currency = {
  events = function() return Ev("CURRENCY_DISPLAY_UPDATE", "PLAYER_ENTERING_WORLD") end,
  read = function(t)
    local name, amount, max, icon = Currency(tonumber(t.currency))
    if Secret(amount) then return nil end
    if type(amount) ~= "number" then return { active = false } end
    return { active = Op(amount, t.op, t.value), name = name, icon = icon, value = amount, max = Positive(max) }
  end,
}

local function Faction(id)
  local R = C_Reputation
  if R and R.GetFactionDataByID then
    local d = id > 0 and R.GetFactionDataByID(id) or (id == 0 and R.GetWatchedFactionData and R.GetWatchedFactionData())
    if not d then return nil end
    return d.name, d.reaction, (d.currentStanding or 0) - (d.currentReactionThreshold or 0),
      (d.nextReactionThreshold or 0) - (d.currentReactionThreshold or 0)
  end
  if id == 0 and GetWatchedFactionInfo then
    local name, standing, min, max, value = GetWatchedFactionInfo()
    if not name then return nil end
    return name, standing, value - min, max - min
  end
  if GetFactionInfoByID then
    local name, _, standing, min, max, value = GetFactionInfoByID(id)
    if not name then return nil end
    return name, standing, value - min, max - min
  end
end

T.types.rep = {
  events = function() return Ev("UPDATE_FACTION", "CHAT_MSG_COMBAT_FACTION_CHANGE", "PLAYER_ENTERING_WORLD") end,
  read = function(t)
    local name, standing, value, max = Faction(tonumber(t.faction) or 0)
    if not name then return { active = false } end
    return { active = Op(standing, t.op, t.standing), name = name, standing = standing, value = value, max = max }
  end,
}
