local LP = LuaPad
local Secret = LP.Util.Secret
local Plain = LP.Util.Plain
local T = LP.Aura.Triggers
local List = LP.Aura.Triggers.List
local Positive = LP.Aura.Triggers.Positive
local InList = LP.Aura.Triggers.InList
local Ev = LP.Aura.Triggers.Ev
local Moment = LP.Aura.Triggers.Moment
local Remain = LP.Aura.Triggers.Remain
T.types.combat = {
  events = function() return Ev("PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED") end,
  read = function(_, _, event)
    if event == "PLAYER_REGEN_DISABLED" then return { active = true } end
    if event == "PLAYER_REGEN_ENABLED" then return { active = false } end
    return { active = (InCombatLockdown() or UnitAffectingCombat("player")) and true or false }
  end,
}

-- Registering the combat log on Midnight and Forever is a forbidden action, which pcall can't catch.
local CLEU = not issecretvalue and "COMBAT_LOG_EVENT_UNFILTERED" or nil
local function CombatInfo(...)
  if CombatLogGetCurrentEventInfo then return CombatLogGetCurrentEventInfo() end
  if C_CombatLog and C_CombatLog.GetCurrentEventInfo then return C_CombatLog.GetCurrentEventInfo() end
  return ... -- very old clients pass the fields with the event
end

local PREFIXES = { "SPELL_PERIODIC", "SPELL_BUILDING", "SPELL", "RANGE", "SWING", "ENVIRONMENTAL" }
local function SplitSub(sub)
  for _, p in ipairs(PREFIXES) do
    if sub:sub(1, #p + 1) == p .. "_" then return p, sub:sub(#p + 1) end
  end
  return nil, sub
end

local function SubFits(t, sub)
  if t.prefix == "special" then return sub == t.special end
  local prefix, suffix = SplitSub(sub)
  if not prefix then return t.prefix == "any" and t.suffix == "any" end
  return (t.prefix == "any" or prefix == t.prefix) and (t.suffix == "any" or suffix == t.suffix)
end

local function WhoFits(who, names, guid, name, flags)
  if who == nil or who == "any" then return true end
  if Secret(guid) or Secret(name) or Secret(flags) then return nil end
  if who == "none" then return guid == nil or guid == "" end
  if who == "me" or who == "pet" or who == "target" or who == "focus" then
    local unit = who == "me" and "player" or who
    return guid ~= nil and guid ~= "" and guid == UnitGUID(unit)
  end
  if who == "group" then return type(flags) == "number" and flags % 8 >= 1 end
  if who == "name" and type(name) == "string" then return InList(List(names), nil, (name:gsub("%-.*$", ""))) end
  return false
end

local function Amount(prefix, args)
  local at = prefix == "SWING" and 12 or prefix == "ENVIRONMENTAL" and 13 or 15
  local v = args[at]
  if type(v) == "number" and not Secret(v) then return v end
end

T.types.combatlog = {
  events = function() return Ev(CLEU) end,
  recheck = true,
  read = function(t, mem, event, ...)
    if event ~= "COMBAT_LOG_EVENT_UNFILTERED" then return Remain(mem) end
    -- Thousands of these a second in a raid: no table before we know the event fits.
    local _, sub = CombatInfo(...)
    if type(sub) ~= "string" or Secret(sub) or not SubFits(t, sub) then return nil end
    local args = { CombatInfo(...) }
    if WhoFits(t.source, t.sourceName, args[4], args[5], args[6]) ~= true then return nil end
    if WhoFits(t.dest, t.destName, args[8], args[9], args[10]) ~= true then return nil end
    local prefix = SplitSub(sub)
    local spellId, spellName
    if prefix ~= "SWING" and prefix ~= "ENVIRONMENTAL" then spellId, spellName = Plain(args[12]), Plain(args[13]) end
    local wanted = List(t.spells)
    if #wanted > 0 and not InList(wanted, spellId, spellName) then return nil end
    local _, icon = T.SpellInfo(spellId)
    return Moment(t, spellName or Plain(args[5]), icon, { subevent = sub, sourceName = Plain(args[5]),
      destName = Plain(args[9]), spellId = spellId, value = Amount(prefix, args) })
  end,
}

local RANGED = { [75] = true, [5019] = true }
local function SwingHand(sub, args)
  if sub == "SWING_DAMAGE" then return args[21] and "off" or "main" end
  if sub == "SWING_MISSED" then return args[13] and "off" or "main" end
end

T.types.swing = {
  events = function() return Ev({ "UNIT_SPELLCAST_SUCCEEDED", "player" }, "PLAYER_LEAVE_COMBAT", CLEU) end,
  recheck = true,
  read = function(t, mem, event, ...)
    local hand
    if event == "COMBAT_LOG_EVENT_UNFILTERED" then
      local _, sub, _, src = CombatInfo(...)
      if Secret(src) or src ~= UnitGUID("player") or Secret(sub) then return nil end
      if sub ~= "SWING_DAMAGE" and sub ~= "SWING_MISSED" then return nil end
      hand = SwingHand(sub, { CombatInfo(...) })
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
      local _, _, id = ...
      if not Secret(id) and RANGED[id] then hand = "ranged" end
    elseif event == "PLAYER_LEAVE_COMBAT" then
      return { active = false }
    else
      return Remain(mem)
    end
    if hand ~= (t.hand or "main") then return nil end
    local speed
    if hand == "ranged" then speed = UnitRangedDamage and UnitRangedDamage("player")
    else
      local main, off = UnitAttackSpeed("player")
      speed = hand == "off" and off or main
    end
    speed = Positive(speed)
    if not speed then return nil end
    return { active = true, expires = GetTime() + speed, duration = speed }
  end,
}
