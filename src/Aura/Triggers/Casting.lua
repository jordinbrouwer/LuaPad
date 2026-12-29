local LP = LuaPad
local Secret = LP.Util.Secret
local Plain = LP.Util.Plain
local T = LP.Aura.Triggers
local MULTI = LP.Aura.Triggers.MULTI
local List = LP.Aura.Triggers.List
local InList = LP.Aura.Triggers.InList
local UnitIn = LP.Aura.Triggers.UnitIn
local UnitEvents = LP.Aura.Triggers.UnitEvents
local Moment = LP.Aura.Triggers.Moment
local Remain = LP.Aura.Triggers.Remain
local UnitRead = LP.Aura.Triggers.UnitRead
local CAST_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
  "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE",
  "UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_STOP" }

T.types.cast = {
  events = function(t) return UnitEvents(t.unit or "target", CAST_EVENTS) end,
  hides = true,
  read = UnitRead("target", function(t, unit)
    if not UnitExists(unit) then return { active = false } end
    local name, icon, startMS, endMS, spellID
    local left = UnitCastingDuration
    if UnitCastingInfo then
      local _
      name, _, icon, startMS, endMS, _, _, _, spellID = UnitCastingInfo(unit)
    end
    if not Secret(name) and name == nil and UnitChannelInfo then
      local _
      name, _, icon, startMS, endMS, _, _, spellID = UnitChannelInfo(unit)
      left = UnitChannelDuration
    end
    if not Secret(name) and name == nil then return { active = false } end
    local wanted = List(t.spells)
    if #wanted > 0 then
      if Secret(name) and Secret(spellID) then return T.Hidden() end
      if not InList(wanted, Plain(spellID), Plain(name)) then return { active = false } end
    end
    local st = { active = true, name = Plain(name), icon = Plain(icon), secret = { name = name, icon = icon } }
    if Secret(startMS) and left then st.dur = T.Duration(select(2, pcall(left, unit))) end
    startMS, endMS = Plain(startMS), Plain(endMS)
    if startMS and endMS and endMS > startMS then
      st.expires, st.duration = endMS / 1000, (endMS - startMS) / 1000
    end
    return st
  end),
}

T.types.spellcast = {
  events = function(t)
    local unit = t.unit or "player"
    return { { "UNIT_SPELLCAST_SUCCEEDED", (not MULTI[unit]) and unit or nil } }
  end,
  recheck = true,
  read = function(t, mem, event, unit, _, spellID)
    if event ~= "UNIT_SPELLCAST_SUCCEEDED" then return Remain(mem) end
    if Secret(unit) or Secret(spellID) or not UnitIn(t.unit or "player", unit) then return nil end
    local name, icon = T.SpellInfo(spellID)
    local wanted = List(t.spells)
    if #wanted > 0 and not InList(wanted, spellID, name) then return nil end
    return Moment(t, name, icon, { spellId = spellID, unit = unit, unitName = Plain(UnitName(unit)) })
  end,
}
