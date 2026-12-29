local LP = LuaPad
local Secret = LP.Util.Secret
local Plain = LP.Util.Plain
local Compare = LP.Aura.Triggers.Compare
local Ev = LP.Aura.Triggers.Ev
local UnitEvents = LP.Aura.Triggers.UnitEvents
local UnitRead = LP.Aura.Triggers.UnitRead
local T = LP.Aura.Triggers
T.types.health = {
  hides = true,
  events = function(t) return UnitEvents(t.unit or "player", { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEALTH_FREQUENT" }) end,
  read = UnitRead("player", function(t, unit)
    if not UnitExists(unit) then return { active = false } end
    local cur, max = UnitHealth(unit), UnitHealthMax(unit)
    if Secret(cur) or Secret(max) then return T.Hidden() end
    if not max or max <= 0 then return { active = false } end
    local p = cur / max * 100
    return { active = Compare(p, t.op or "<", tonumber(t.percent) or 35), name = Plain(UnitName(unit)),
      value = cur, max = max, percent = p }
  end),
}

local function ReadPower(unit, pt, t)
  if not UnitExists(unit) then return { active = false } end
  local cur, max = UnitPower(unit, pt), UnitPowerMax(unit, pt)
  if Secret(cur) or Secret(max) then return T.Hidden() end
  local p = (max and max > 0) and cur / max * 100 or 0
  return { active = Compare(t.percent and p or cur, t.op or ">=", tonumber(t.value) or 0), value = cur, max = max, percent = p }
end

T.types.power = {
  hides = true,
  events = function(t) return UnitEvents(t.unit or "player", { "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }) end,
  read = UnitRead("player", function(t, unit) return ReadPower(unit, tonumber(t.powerType), t) end),
}

-- Power type 10 is the encounter bar on every client.
T.types.altpower = {
  hides = true,
  events = function()
    return Ev({ "UNIT_POWER_UPDATE", "player" }, { "UNIT_MAXPOWER", "player" }, { "UNIT_POWER_BAR_SHOW", "player" },
      { "UNIT_POWER_BAR_HIDE", "player" })
  end,
  read = function(t)
    local pt = Enum and Enum.PowerType and Enum.PowerType.Alternate or 10
    local st = ReadPower("player", pt, { op = t.op == "any" and ">=" or t.op, value = t.op == "any" and 0 or t.value, percent = t.percent })
    if st.blind then return st end
    st.active = st.active and (st.max or 0) > 0
    st.name = GetUnitPowerBarStrings and Plain((GetUnitPowerBarStrings("player")))
    return st
  end,
}
