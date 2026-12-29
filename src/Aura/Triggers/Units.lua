local LP = LuaPad
local Secret = LP.Util.Secret
local Plain = LP.Util.Plain
local SWAP = LP.Aura.Triggers.SWAP
local List = LP.Aura.Triggers.List
local Positive = LP.Aura.Triggers.Positive
local Op = LP.Aura.Triggers.Op
local InList = LP.Aura.Triggers.InList
local Ev = LP.Aura.Triggers.Ev
local UnitEvents = LP.Aura.Triggers.UnitEvents
local T = LP.Aura.Triggers
local UNIT_INFO = { "UNIT_LEVEL", "UNIT_FACTION", "UNIT_NAME_UPDATE", "UNIT_CLASSIFICATION_CHANGED", "UNIT_FLAGS" }

local function Reaction(unit)
  local r = UnitReaction and UnitReaction(unit, "player")
  if Secret(r) then return nil end
  if r then return r <= 3 and "hostile" or r == 4 and "neutral" or "friendly" end
  if UnitCanAttack and UnitCanAttack("player", unit) then return "hostile" end
  return "friendly"
end

local function MouseoverEvery(t)
  return t.unit == "mouseover" and 0.2 or nil
end

local function UnitFits(t, info)
  if t.classes and not t.classes[info.class] then return false end
  if t.reaction and t.reaction ~= "any" then
    if info.reaction == nil then return nil end
    if info.reaction ~= t.reaction then return false end
  end
  if t.classifications and not t.classifications[info.classification] then return false end
  if t.raidMark == "none" and info.raidMark then return false end
  if tonumber(t.raidMark) and info.raidMark ~= tonumber(t.raidMark) then return false end
  local level = info.level == -1 and 999 or info.level
  if t.op and t.op ~= "any" and not Op(level, t.op, t.level) then return false end
  local names = List(t.names)
  if #names > 0 and not InList(names, nil, info.name) then return false end
  return true
end

T.types.unit = {
  hides = true,
  events = function(t)
    local out = UnitEvents(t.unit or "target", UNIT_INFO)
    out[#out + 1] = { "RAID_TARGET_UPDATE" }
    return out
  end,
  every = MouseoverEvery,
  read = function(t)
    local unit = t.unit or "target"
    local exists = UnitExists(unit) and true or false
    if t.exists == "no" then return { active = not exists } end
    if not exists then return { active = false } end
    local name, class, level, classification = UnitName(unit), select(2, UnitClass(unit)), UnitLevel(unit), UnitClassification and UnitClassification(unit)
    local mark = GetRaidTargetIndex and GetRaidTargetIndex(unit)
    if t.classes and Secret(class) or t.classifications and Secret(classification) or t.raidMark and t.raidMark ~= "any" and Secret(mark)
      or t.op and t.op ~= "any" and Secret(level) or #List(t.names) > 0 and Secret(name) then return T.Hidden() end
    local secret = { name = name, value = level }
    name, class, level, classification, mark = Plain(name), Plain(class), Plain(level), Plain(classification), Plain(mark)
    local info = { name = name, class = class, level = level, value = level, classification = classification, secret = secret,
      raidMark = mark, reaction = Reaction(unit), unit = unit }
    local fits = UnitFits(t, info)
    if fits == nil then return T.Hidden() end
    info.active = fits
    return info
  end,
}

T.types.threat = {
  hides = true,
  events = function(t)
    local out = Ev("UNIT_THREAT_SITUATION_UPDATE", "UNIT_THREAT_LIST_UPDATE")
    for _, e in ipairs(SWAP[t.unit or "target"] or SWAP[((t.unit or ""):gsub("%d+$", ""))] or {}) do out[#out + 1] = e end
    return out
  end,
  every = MouseoverEvery,
  read = function(t)
    local unit = t.unit or "target"
    if not (UnitExists(unit) and UnitDetailedThreatSituation) then return { active = false } end
    local tanking, status, pct = UnitDetailedThreatSituation("player", unit)
    if Secret(tanking) or Secret(status) then return T.Hidden(Plain(UnitName(unit))) end
    local want, on = t.status
    if want == "any" then on = status ~= nil
    elseif want == "aggro" then on = (status or 0) >= 2
    elseif want == "noaggro" then on = (status or 0) < 2
    else on = status == tonumber(want) end
    local name = UnitName(unit)
    return { active = on, value = Plain(pct), percent = Plain(pct), status = status, tanking = tanking and true or false,
      name = Plain(name), secret = { name = name, value = pct } }
  end,
}

T.types.cc = {
  events = function() return Ev("LOSS_OF_CONTROL_ADDED", "LOSS_OF_CONTROL_UPDATE", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED") end,
  recheck = true,
  read = function(t)
    local L, hidden = C_LossOfControl, false
    if not (L and L.GetActiveLossOfControlDataCount and L.GetActiveLossOfControlData) then return { active = false } end
    for i = 1, L.GetActiveLossOfControlDataCount() or 0 do
      local d = L.GetActiveLossOfControlData(i)
      if d and (not t.locTypes or (not Secret(d.locType) and t.locTypes[d.locType])) then
        local start, dur = Positive(d.startTime), Positive(d.duration)
        local left
        if Secret(d.startTime) and L.GetActiveLossOfControlDuration then left = select(2, pcall(L.GetActiveLossOfControlDuration, "player", i)) end
        return { active = true, dur = T.Duration(left), secret = { name = d.displayText, icon = d.iconTexture }, name = Plain(d.displayText), icon = Plain(d.iconTexture), locType = Plain(d.locType),
          spellId = Plain(d.spellID), expires = start and dur and start + dur, duration = dur }
      end
      hidden = hidden or d ~= nil and Secret(d.locType)
    end
    return hidden and T.Hidden() or { active = false }
  end,
}

T.types.totem = {
  hides = true,
  events = function() return Ev("PLAYER_TOTEM_UPDATE", "PLAYER_ENTERING_WORLD") end,
  recheck = true,
  read = function(t, mem)
    if not GetTotemInfo then return { active = t.when == "missing" } end
    local slot, names = tonumber(t.slot) or 0, List(t.names)
    local from, to = slot > 0 and slot or 1, slot > 0 and slot or (MAX_TOTEMS or 4)
    for i = from, to do
      local have, name, start, dur, icon = GetTotemInfo(i)
      if Secret(have) or Secret(name) then
        -- One place without a name: the game knows whether something stands there, and may show it by that.
        if from == to and #names == 0 and Secret(have) then
          local left = C_Totem and C_Totem.GetTotemDuration or GetTotemDuration
          return { active = true, gated = true, gate = have, gateShow = t.when ~= "missing", dur = left and T.Duration(select(2, pcall(left, i))),
            secret = { name = name, icon = icon } }
        end
        local last = mem.state
        if last and last.active and last.expires and last.expires > GetTime() then return nil end
        return T.Hidden(type(names[1]) == "string" and names[1] or nil)
      end
      if have and name and name ~= "" and (#names == 0 or InList(names, nil, name)) then
        if t.when == "missing" then return { active = false, name = name, icon = icon } end
        start, dur = Positive(start), Positive(dur)
        return { active = true, name = name, icon = icon, expires = start and dur and start + dur, duration = dur }
      end
    end
    return { active = t.when == "missing", name = type(names[1]) == "string" and names[1] or nil }
  end,
}

local PET_MODE = { PET_MODE_ASSIST = "assist", PET_MODE_DEFENSIVE = "defensive", PET_MODE_DEFENSIVEASSIST = "defensive",
  PET_MODE_PASSIVE = "passive", PET_MODE_AGGRESSIVE = "aggressive" }

T.types.petmode = {
  events = function() return Ev("PET_BAR_UPDATE", { "UNIT_PET", "player" }, "PET_UI_UPDATE", "PLAYER_ENTERING_WORLD") end,
  read = function(t)
    if not UnitExists("pet") then return { active = t.mode == "nopet", mode = "nopet" } end
    for i = 1, (NUM_PET_ACTION_SLOTS or 10) do
      local name, tex, isToken, isActive
      if GetPetActionInfo then name, tex, isToken, isActive = GetPetActionInfo(i) end
      if isActive and PET_MODE[name] then
        local icon = isToken and _G[tex] or tex
        return { active = PET_MODE[name] == t.mode, mode = PET_MODE[name], name = isToken and _G[name] or name, icon = icon }
      end
    end
    return { active = false }
  end,
}
