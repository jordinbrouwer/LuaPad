local LP = LuaPad
local Secret = LP.Util.Secret
local T = LP.Aura.Triggers
local Op = LP.Aura.Triggers.Op
local SpellArg = LP.Aura.Triggers.SpellArg
local Ev = LP.Aura.Triggers.Ev
local function Info(spell) return C_Spell and C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(spell) end

-- In combat the times are hidden, but not whether it runs. isOnGCD is only right inside SPELL_UPDATE_COOLDOWN.
local function OnCooldown(spell, mem, event)
  local info = Info(spell)
  if not info or Secret(info.isActive) or info.isActive == nil then return nil end
  if event == "SPELL_UPDATE_COOLDOWN" or mem.gcd == nil then mem.gcd = not Secret(info.isOnGCD) and info.isOnGCD or false end
  -- With these events it may just be the global cooldown; the right event follows.
  if (event == "SPELL_UPDATE_CHARGES" or event == "SPELLS_CHANGED") and mem.on == false then return false end
  mem.on = info.isActive and not mem.gcd
  return mem.on
end
T.OnCooldown = OnCooldown

local function Try(name, ...)
  local ok, v = pcall(C_Spell[name] or error, ...)
  if ok then return v end
end

local function SpellCooldown(spell)
  if C_Spell and C_Spell.GetSpellCooldown then
    local info = C_Spell.GetSpellCooldown(spell)
    if not info then return false end
    return info.startTime, info.duration
  end
  if GetSpellCooldown then return GetSpellCooldown(spell) end
  return false
end

local function CooldownState(when, start, dur, name, icon)
  if Secret(start) or Secret(dur) then return nil end
  local onCd = (start and dur and start > 0 and dur > 1.5) and true or false
  local st = { name = name, icon = icon, inactive = onCd }
  if onCd then st.expires, st.duration = start + dur, dur end
  if when == "cooldown" then st.active = onCd
  elseif when == "always" then st.active = true
  else st.active = not onCd end
  return st
end

T.types.cooldown = {
  events = function() return Ev("SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "SPELLS_CHANGED") end,
  recheck = true,
  read = function(t, mem, event)
    local spell = SpellArg(t.spell)
    local name, icon = T.SpellInfo(spell)
    local start, dur = SpellCooldown(spell)
    if Secret(start) or Secret(dur) then -- before any ==: comparing a secret value is an error
      local on = OnCooldown(spell, mem, event)
      if on == nil then return nil end
      local st = { active = on, inactive = on, name = name, icon = icon, poll = on, span = mem.total, dur = on and Try("GetSpellCooldownDuration", spell, true) or nil }
      if t.when == "always" then st.active = true elseif t.when ~= "cooldown" then st.active = not on end
      return st
    end
    if start == false then return { active = false, name = name, icon = icon } end
    local st = CooldownState(t.when, start, dur, name, icon)
    mem.total = st.duration or mem.total
    return st
  end,
}

local function Charges(spell)
  if C_Spell and C_Spell.GetSpellCharges then
    local c = C_Spell.GetSpellCharges(spell)
    if c then return c.currentCharges, c.maxCharges, c.cooldownStartTime, c.cooldownDuration end
    return nil
  end
  if GetSpellCharges then return GetSpellCharges(spell) end
end

-- The game only says "not all" and "on cooldown", so none, all and sometimes in between are known.
local function HiddenCharges(t, mem, event, spell, name, icon)
  local c = C_Spell.GetSpellCharges(spell)
  local on = OnCooldown(spell, mem, event)
  if on == nil or Secret(c.isActive) or c.isActive == nil or Secret(c.maxCharges) then return nil end
  local lo, hi = 1, c.maxCharges - 1
  if not c.isActive then lo, hi = c.maxCharges, c.maxCharges elseif on then lo, hi = 0, 0 end
  local yes, no = false, false
  for n = lo, hi do if Op(n, t.op, t.charges) then yes = true else no = true end end
  local st = { active = yes and not no, blind = yes and no or nil, name = name, icon = icon, maxCharges = c.maxCharges, max = c.maxCharges,
    inactive = hi == 0, poll = c.isActive, span = mem.total, dur = c.isActive and Try("GetSpellChargeDuration", spell) or nil }
  if lo == hi then
    st.charges, st.stacks, st.value = lo, lo, lo
  else
    local count = Try("GetSpellDisplayCount", spell)
    st.secret = { stacks = count, value = count }
    if not Secret(count) then st.stacks, st.value = tonumber(count), tonumber(count) end
  end
  return st
end

T.types.charges = {
  events = function() return Ev("SPELL_UPDATE_CHARGES", "SPELL_UPDATE_COOLDOWN", "SPELLS_CHANGED") end,
  recheck = true,
  read = function(t, mem, event)
    local spell = SpellArg(t.spell)
    local name, icon = T.SpellInfo(spell)
    local cur, max, start, dur = Charges(spell)
    if Secret(cur) then return HiddenCharges(t, mem, event, spell, name, icon) end
    if cur == nil then
      local s, d = SpellCooldown(spell)
      if Secret(s) or Secret(d) then return nil end
      if s == false then return { active = false, name = name, icon = icon } end
      local onCd = s and d and s > 0 and d > 1.5
      cur, max, start, dur = onCd and 0 or 1, 1, s, d
    end
    if Secret(cur) or Secret(max) or Secret(start) or Secret(dur) then return nil end
    local st = { active = Op(cur, t.op, t.charges), name = name, icon = icon, charges = cur, maxCharges = max,
      stacks = cur, value = cur, max = max, inactive = cur == 0 }
    if cur < max and start and dur and start > 0 and dur > 0 then st.expires, st.duration = start + dur, dur end
    mem.total = st.duration or mem.total
    return st
  end,
}

local function ItemCooldown(id)
  local fn = (C_Container and C_Container.GetItemCooldown) or (C_Item and C_Item.GetItemCooldown) or GetItemCooldown
  if fn then return fn(id) end
end

T.types.itemcd = {
  events = function() return Ev("BAG_UPDATE_COOLDOWN", "SPELL_UPDATE_COOLDOWN", "GET_ITEM_INFO_RECEIVED") end,
  recheck = true,
  read = function(t)
    local id = tonumber(t.item)
    if not id then return { active = false } end
    local name, icon = T.ItemInfo(id)
    local start, dur = ItemCooldown(id)
    return CooldownState(t.when, start, dur, name, icon)
  end,
}

T.types.slotcd = {
  events = function() return Ev("BAG_UPDATE_COOLDOWN", "SPELL_UPDATE_COOLDOWN", "PLAYER_EQUIPMENT_CHANGED") end,
  recheck = true,
  read = function(t)
    local slot = tonumber(t.slot) or 13
    local item = GetInventoryItemID and GetInventoryItemID("player", slot)
    if not item then return { active = false } end
    local name = T.ItemInfo(item)
    local icon = GetInventoryItemTexture and GetInventoryItemTexture("player", slot)
    if not GetInventoryItemCooldown then return { active = false, name = name, icon = icon } end
    local start, dur = GetInventoryItemCooldown("player", slot)
    return CooldownState(t.when, start, dur, name, icon)
  end,
}

-- Spell 61304 is the global cooldown itself on every client.
T.types.gcd = {
  events = function() return Ev("SPELL_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_COOLDOWN") end,
  recheck = true,
  read = function()
    local start, dur = SpellCooldown(61304)
    if Secret(start) or Secret(dur) then
      local info = Info(61304)
      if Secret(info.isActive) or info.isActive == nil then return nil end
      return { active = info.isActive, poll = info.isActive, dur = info.isActive and Try("GetSpellCooldownDuration", 61304) or nil }
    end
    if start == false then return { active = false } end
    if not (start and dur and start > 0 and dur > 0) or start + dur <= GetTime() then return { active = false } end
    return { active = true, expires = start + dur, duration = dur }
  end,
}
