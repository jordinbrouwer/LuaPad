local LP = LuaPad
local Secret = LP.Util.Secret
local Plain = LP.Util.Plain
local T = LP.Aura.Triggers
local MULTI = LP.Aura.Triggers.MULTI
local List = LP.Aura.Triggers.List
local Compare = LP.Aura.Triggers.Compare
local Positive = LP.Aura.Triggers.Positive
local Op = LP.Aura.Triggers.Op
local InList = LP.Aura.Triggers.InList
local UnitEvents = LP.Aura.Triggers.UnitEvents
local UnitList = LP.Aura.Triggers.UnitList
-- Asking for a hidden one is an error, also when T.AurasHidden() was a moment behind: then ok is false.
local function AuraAt(unit, i, filter)
  if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then return pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter) end
  if not UnitAura then return true, nil end
  local name, icon, count, dispel, duration, expires, source, _, _, spellId = UnitAura(unit, i, filter)
  if name == nil then return true, nil end
  return true, { name = name, icon = icon, applications = count, dispelName = dispel, duration = duration,
    expirationTime = expires, sourceUnit = source, spellId = spellId }
end

-- The direct lookup also works when the aura's fields are secret, where a scan can't compare names.
local function Lookup(unit, w, filter, mine)
  local data
  if type(w) == "number" then
    data = C_UnitAuras and C_UnitAuras.GetUnitAuraBySpellID and C_UnitAuras.GetUnitAuraBySpellID(unit, w)
    if data then
      local helpful = Plain(data.isHelpful)
      if helpful ~= nil and helpful ~= (filter:find("HELPFUL") ~= nil) then data = nil end
    end
    -- Looking up by spell ID can't filter on the caster.
    if data and mine then
      local src = data.sourceUnit
      if not Secret(src) and src ~= "player" then data = nil end
    end
  elseif C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
    data = C_UnitAuras.GetAuraDataBySpellName(unit, w, filter)
  end
  return data
end

local function Any(unit, names, filter)
  for _, w in ipairs(names) do
    if Lookup(unit, w, filter, false) then return true end
  end
  return false
end

-- A lookup finds nothing for an aura the game hides, which is not the same as "it is gone".
local function MayBeHidden(t)
  local f = C_Secrets and C_Secrets.ShouldSpellAuraBeSecret
  local ids, _, missing = LP.Aura.Container.Ids(t)
  if not f or missing or not next(ids) or strtrim(tostring(t.pattern or "")) ~= "" then return true end
  for id in pairs(ids) do if f(id) then return true end end
  return false
end

-- Only known while the game hides the others.
function T.AlwaysReadable(t) return T.AurasHidden() and not MayBeHidden(t) end

local function CanLookup(t, names)
  if #names == 0 or strtrim(tostring(t.pattern or "")) ~= "" or t.matchRanks then return false end
  if t.source == "pet" or t.source == "group" then return false end
  return C_UnitAuras and C_UnitAuras.GetUnitAuraBySpellID and C_UnitAuras.GetAuraDataBySpellName and true or false
end

local function OneCopyDoes(t, names)
  if t.source == "mine" then
    for _, w in ipairs(names) do
      if type(w) == "number" then return false end
    end
    return true
  end
  if t.clone and not MULTI[t.unit or "player"] then return false end
  if (t.stacksOp or ">=") ~= ">=" or (tonumber(t.minStacks) or 1) > 1 then return false end
  if t.remOp and t.remOp ~= "any" then return false end
  return MULTI[t.unit or "player"] ~= nil or t.when == "missing"
end

local function NameFits(t, names, data)
  local name, id = data.name, data.spellId
  if Secret(name) and Secret(id) then return nil end
  name, id = Plain(name), Plain(id)
  if #names == 0 and strtrim(tostring(t.pattern or "")) == "" then return true end
  if InList(names, id, name) then return true end
  if t.matchRanks and type(name) == "string" then
    for _, w in ipairs(names) do
      if type(w) == "number" and T.SpellInfo(w) == name then return true end
    end
  end
  local pat = strtrim(tostring(t.pattern or ""))
  if pat ~= "" and type(name) == "string" then
    local ok, hit = pcall(string.find, name, pat)
    return ok and hit ~= nil
  end
  return false
end

local function DebuffClass(d)
  if d == nil then return "None" end
  if d == "" then return "Enrage" end
  return d
end

local function SourceFits(who, src)
  if who == nil or who == "any" or who == "mine" then return true end
  if Secret(src) then return nil end
  if type(src) ~= "string" then return false end
  if who == "pet" then return UnitIsUnit(src, "pet") and true or false end
  return (UnitIsUnit(src, "player") or UnitIsUnit(src, "pet") or (UnitInParty and UnitInParty(src))
    or (UnitInRaid and UnitInRaid(src))) and true or false
end

local function Left(data)
  local exp = Plain(data.expirationTime)
  if type(exp) ~= "number" or exp <= 0 then return math.huge end
  return exp - GetTime()
end

local function Accept(t, data)
  if t.auraType == "HARMFUL" and t.debuffTypes then
    if Secret(data.dispelName) then return nil end
    if not t.debuffTypes[DebuffClass(data.dispelName)] then return false end
  end
  local src = SourceFits(t.source, data.sourceUnit)
  if src ~= true then return src end
  -- "1 or more stacks" holds for every aura: a secret count must not hide it.
  local anyStacks = (t.stacksOp or ">=") == ">=" and (tonumber(t.minStacks) or 1) <= 1
  if (not anyStacks and Secret(data.applications)) or (t.remOp and t.remOp ~= "any" and Secret(data.expirationTime)) then return nil end
  if not anyStacks and not Compare(math.max(data.applications or 0, 1), t.stacksOp or ">=", tonumber(t.minStacks) or 1) then return false end
  if t.remOp and t.remOp ~= "any" and not Compare(Left(data), t.remOp, tonumber(t.remaining) or 0) then return false end
  return true
end

local function Better(t, a, b)
  if t.best == "stacks" then return (Positive(a.applications) or 0) > (Positive(b.applications) or 0) end
  if t.best == "shortest" then return Left(a) < Left(b) end
  return Left(a) > Left(b)
end

local function ScanUnit(t, names, unit, blocked, unsure)
  local mine = t.source == "mine"
  local filter = (t.auraType == "HARMFUL" and "HARMFUL" or "HELPFUL") .. (mine and "|PLAYER" or "")
  local best, n, hidden, all = nil, 0, false, t.clone and {} or nil
  local function Take(data, nameOk)
    local ok = nameOk
    if ok then ok = Accept(t, data) end
    if ok == nil then hidden = true end
    if ok then
      if #names > 0 and strtrim(t.pattern or "") == "" then LP.Aura.Container.Learn(data.name, data.spellId, data.duration) end
      n = n + 1
      if not best or Better(t, data, best) then best = data end
      if all then all[#all + 1] = data end
    end
  end
  local lookup = CanLookup(t, names)
  if blocked or lookup and OneCopyDoes(t, names) then
    for _, w in ipairs(names) do
      local data = Lookup(unit, w, filter, mine)
      if data then Take(data, true) end
    end
  elseif not lookup or Any(unit, names, filter:match("^%u+")) then
    for i = 1, 255 do
      local ok, data = AuraAt(unit, i, filter)
      if not ok then hidden = true end
      if not data or not ok then break end
      Take(data, NameFits(t, names, data))
    end
  end
  if best then return { data = best, n = n, all = all } end
  return (hidden or unsure) and "hidden" or false
end

local function Eligible(t, unit)
  if not UnitExists(unit) then return false end
  if not MULTI[t.unit or "player"] then return true end
  if t.ignoreSelf and UnitIsUnit(unit, "player") then return false end
  if t.ignoreDead and UnitIsDeadOrGhost(unit) then return false end
  if t.ignoreOffline and UnitIsConnected and not UnitIsConnected(unit) then return false end
  return true
end

local function Rescan(t, mem, names, unit, blocked, unsure)
  if not Eligible(t, unit) then
    mem.per[unit] = nil
    return
  end
  mem.per[unit] = ScanUnit(t, names, unit, blocked, unsure)
  return mem.per[unit] == "hidden"
end

local function CountOk(t, n)
  if not MULTI[t.unit or "player"] then return true end
  return Op(n, t.countOp, t.count)
end

local function AuraName(names)
  local name, icon = T.SpellInfo(names[1])
  return name or (type(names[1]) == "string" and names[1] or nil), icon
end

local function Summary(t, mem, names)
  local total, have, matches, best, bestUnit, firstMissing = 0, 0, 0, nil, nil, nil
  for _, u in ipairs(mem.list) do
    local r = mem.per[u]
    if r ~= nil then
      total = total + 1
      if r then
        have, matches = have + 1, matches + r.n
        if not best or Better(t, r.data, best) then best, bestUnit = r.data, u end
      elseif not firstMissing then firstMissing = u end
    end
  end
  return { total = total, have = have, matches = matches, best = best, unit = bestUnit, missing = firstMissing }
end

local function FromData(st, d, unit, name, icon)
  st.name, st.icon = Plain(d.name) or name, Plain(d.icon) or icon
  st.stacks, st.expires, st.duration = Positive(d.applications), Positive(d.expirationTime), Positive(d.duration)
  st.spellId, st.unit, st.unitName = Plain(d.spellId), unit, Plain(UnitName(unit))
  if not Secret(d.dispelName) then st.debuffType = DebuffClass(d.dispelName) end
  return st
end

local function AuraState(t, s, names)
  local name, icon = AuraName(names)
  local st = { matches = s.matches, units = s.have, total = s.total }
  if s.total == 0 then
    st.active, st.name, st.icon = t.ifNoUnit and true or false, name, icon
    return st
  end
  if t.when == "missing" then
    local missing = s.total - s.have
    st.active, st.name, st.icon, st.units = missing > 0 and CountOk(t, missing), name, icon, missing
    st.unit, st.unitName = s.missing, s.missing and Plain(UnitName(s.missing))
    return st
  end
  local on = s.have > 0 and CountOk(t, s.have)
  st.active = on or t.when == "always"
  st.inactive = not on
  if not s.best then
    st.name, st.icon = name, icon
    return st
  end
  return FromData(st, s.best, s.unit, name, icon)
end

local function AuraClones(t, mem, names)
  local name, icon = AuraName(names)
  local out, many = {}, MULTI[t.unit or "player"] ~= nil
  for _, u in ipairs(mem.list) do
    local r = mem.per[u]
    if t.when == "missing" then
      if r == false then out[u] = { active = true, name = name, icon = icon, unit = u, unitName = Plain(UnitName(u)) } end
    elseif type(r) == "table" then
      if many then
        out[u] = FromData({ active = true }, r.data, u, name, icon)
      else
        for i, d in ipairs(r.all or { r.data }) do
          out[Plain(d.auraInstanceID) or i] = FromData({ active = true }, d, u, name, icon)
        end
      end
    end
  end
  return out
end

T.types.aura = {
  events = function(t)
    local unit = t.unit or "player"
    local out = UnitEvents(unit, { "UNIT_AURA" })
    if MULTI[unit] and t.ignoreOffline then out[#out + 1] = { "UNIT_CONNECTION" } end
    if MULTI[unit] and t.ignoreDead then out[#out + 1] = { "UNIT_FLAGS" } end
    return out
  end,
  every = function(t) return (t.remOp and t.remOp ~= "any") and 0.25 or nil end,
  read = function(t, mem, event, unit)
    local names = List(t.names)
    local hidden, blocked = false, T.AurasHidden()
    local unsure = blocked and MayBeHidden(t)
    if (event == "UNIT_AURA" or event == "UNIT_FLAGS") and mem.per and not mem.hidden and not Secret(unit) then
      if not mem.inList[unit] then return nil end
      hidden = Rescan(t, mem, names, unit, blocked, unsure)
    else
      mem.list, mem.inList, mem.per = UnitList(t), {}, {}
      for _, u in ipairs(mem.list) do
        mem.inList[u] = true
        if event ~= "NAME_PLATE_UNIT_REMOVED" or u ~= unit then hidden = Rescan(t, mem, names, u, blocked, unsure) or hidden end
      end
    end
    mem.hidden = hidden
    if hidden then
      mem.name, mem.icon = AuraName(names)
      return nil
    end
    local st = AuraState(t, Summary(t, mem, names), names)
    if st then mem.total = st.duration or mem.total end
    if st and t.clone then st.clones = AuraClones(t, mem, names) end
    return st
  end,
}
