local LP = LuaPad
local Plain = LP.Util.Plain
local MULTI = LP.Aura.Triggers.MULTI
local UnitList = LP.Aura.Triggers.UnitList
local T = LP.Aura.Triggers
local function PerUnit(t, mem, event, unit, ReadOne)
  local function One(u, old)
    -- The unit still exists while its nameplate is being removed.
    if not UnitExists(u) or (event == "NAME_PLATE_UNIT_REMOVED" and u == unit) then return nil end
    local st = ReadOne(t, u)
    if st then st.unit, st.unitName = u, Plain(UnitName(u)) end
    return st or old
  end
  if mem.per and type(event) == "string" and event:find("^UNIT_") then
    if not mem.inList[unit] then return nil end
    mem.per[unit] = One(unit, mem.per[unit])
  else
    local old = mem.per or {}
    mem.list, mem.inList, mem.per = UnitList(t), {}, {}
    for _, u in ipairs(mem.list) do
      mem.inList[u] = true
      mem.per[u] = One(u, old[u])
    end
  end
  local hidden = false
  local st, n, clones = { active = false }, 0, t.clone and {} or nil
  for _, u in ipairs(mem.list) do
    local s = mem.per[u]
    if s and s.blind then hidden = true end
    if s and s.active then
      n = n + 1
      if n == 1 then for k, v in pairs(s) do st[k] = v end end
      if clones then clones[u] = s end
    end
  end
  st.units, st.clones = n, clones
  if n == 0 and hidden then st.blind = true end
  return st
end

function T.UnitRead(default, ReadOne)
  return function(t, mem, event, unit)
    if MULTI[t.unit or default] then return PerUnit(t, mem, event, unit, ReadOne) end
    local st = ReadOne(t, t.unit or default)
    -- Someone else now: what was known belonged to the one before.
    if st == nil and T.SWAPPED[event or ""] then return { active = false } end
    return st
  end
end

local CLONE_PER_UNIT = { health = true, power = true, cast = true }
function T.CanClone(t)
  if type(t) ~= "table" or t.clone ~= true or t.invert then return false end
  return t.type == "aura" or (CLONE_PER_UNIT[t.type] and MULTI[t.unit or ""] ~= nil) or false
end
