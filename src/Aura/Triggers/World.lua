local LP = LuaPad
local Secret = LP.Util.Secret
local Plain = LP.Util.Plain
local T = LP.Aura.Triggers
local List = LP.Aura.Triggers.List
local InList = LP.Aura.Triggers.InList
local Label = LP.Aura.Triggers.Label
local Ev = LP.Aura.Triggers.Ev
local Moment = LP.Aura.Triggers.Moment
local Remain = LP.Aura.Triggers.Remain
local ZONE_EVENTS = { "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }

T.types.location = {
  events = function() return Ev(unpack(ZONE_EVENTS)) end,
  read = function(t)
    local zone = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or ""
    local sub = GetSubZoneText and GetSubZoneText() or ""
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local zones, subs, maps = List(t.names), List(t.subzones), List(t.maps)
    local on = (#zones == 0 or InList(zones, nil, zone)) and (#subs == 0 or InList(subs, nil, sub))
      and (#maps == 0 or InList(maps, map, nil))
    return { active = on and true or false, name = sub ~= "" and sub or zone, zone = zone, subzone = sub, value = map }
  end,
}

T.types.readycheck = {
  events = function() return Ev("READY_CHECK", "READY_CHECK_FINISHED") end,
  recheck = true,
  read = function(t, mem, event, who, seconds)
    if event == "READY_CHECK" then
      return Moment({ duration = tonumber(seconds) or 35 }, Plain(who))
    end
    if event == "READY_CHECK_FINISHED" then return { active = false } end
    return Remain(mem)
  end,
}

local function InCity(maps)
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  for _ = 1, 6 do
    if not map or map == 0 then return false end
    if maps[map] then return true end
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    map = info and info.parentMapID
  end
  return false
end

local function ResourceType(res)
  return Enum and Enum.PowerType and Enum.PowerType[res.enum]
end

local function EventName(key)
  local def = LP.Builder.Find(LP.Builder.TRIGGERS, key)
  if def and def.event then return def.event end
  if type(key) == "string" and key:find("^[A-Z][A-Z0-9_]+$") then return key end
end

T.types.event = {
  events = function(t)
    local key = t.event
    if key == "cast" then return { { "UNIT_SPELLCAST_SUCCEEDED", "player" } } end
    if key == "resource_gain" then return { { "UNIT_POWER_UPDATE", "player" } } end
    if key == "city" then return Ev(unpack(ZONE_EVENTS)) end
    local ev = EventName(key)
    return ev and { { ev } } or {}
  end,
  every = function(t) return t.event == "timer" and math.max(1, tonumber(t.seconds) or 10) or nil end,
  recheck = true,
  read = function(t, mem, event, ...)
    local key = t.event
    if key == "city" then
      local maps = {}
      for _, id in ipairs(LP.Builder.CityMaps(t.city)) do maps[id] = true end
      local now, before = InCity(maps), mem.inCity
      mem.inCity = now
      local isLogin, isReload = ...
      -- Logging in inside a city is not entering it.
      local quiet = event == nil or (event == "PLAYER_ENTERING_WORLD" and (isLogin or isReload))
      if now and before == false and not quiet then return Moment(t, Label(LP.Builder.CITIES, t.city)) end
      return Remain(mem)
    end
    if event == nil or event == "EXPIRE" then
      if key == "resource_gain" then
        local res = LP.Builder.Find(LP.Builder.RESOURCES, t.resource) or LP.Builder.RESOURCES[1]
        mem.prev = Plain(UnitPower("player", ResourceType(res)))
      end
      return Remain(mem)
    end
    if key == "timer" then
      -- It has to end before the next one, or it stays on and never fires again.
      local last = math.max(1, tonumber(t.seconds) or 10) * 0.8
      return Moment({ duration = math.min(tonumber(t.duration) or 5, last) }, Label(LP.Builder.EVENT_KEYS, key))
    end
    if key == "cast" then
      local _, _, spellID = ...
      if Secret(spellID) then return nil end
      local name, icon = T.SpellInfo(spellID)
      if not InList(List(t.spell), spellID, name) then return nil end
      return Moment(t, name, icon)
    end
    if key == "resource_gain" then
      local _, powerType = ...
      local res = LP.Builder.Find(LP.Builder.RESOURCES, t.resource) or LP.Builder.RESOURCES[1]
      if Secret(powerType) or powerType ~= res.value then return nil end
      local cur = UnitPower("player", ResourceType(res))
      if Secret(cur) then return nil end
      local prev = mem.prev
      mem.prev = cur
      if prev and cur > prev then return Moment(t, res.label, nil, { value = cur }) end
      return nil
    end
    return Moment(t, Label(LP.Builder.TRIGGERS, key))
  end,
}
