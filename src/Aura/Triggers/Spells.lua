local LP = LuaPad
local Secret = LP.Util.Secret
local T = LP.Aura.Triggers
local Positive = LP.Aura.Triggers.Positive
local SpellId = LP.Aura.Triggers.SpellId
local SpellArg = LP.Aura.Triggers.SpellArg
local Ev = LP.Aura.Triggers.Ev
local OVERLAY = { SPELL_ACTIVATION_OVERLAY_GLOW_SHOW = true, SPELL_ACTIVATION_OVERLAY_GLOW_HIDE = true }

T.types.overlay = {
  events = function() return Ev("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", "SPELLS_CHANGED") end,
  read = function(t, mem, event, id)
    local want = SpellId(t.spell)
    local name, icon = T.SpellInfo(want or SpellArg(t.spell))
    if OVERLAY[event] then
      if Secret(id) then return nil end
      if id ~= want and (name == nil or T.SpellInfo(id) ~= name) then return nil end
      mem.on = event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW"
    else
      local fn = (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) or IsSpellOverlayed
      if fn and want then
        local on = fn(want)
        if Secret(on) then return nil end
        mem.on = on and true or false
      end
    end
    return { active = mem.on and true or false, name = name, icon = icon }
  end,
}

local function IsUsable(spell)
  if C_Spell and C_Spell.IsSpellUsable then return C_Spell.IsSpellUsable(spell) end
  if IsUsableSpell then return IsUsableSpell(spell) end
end

local function InRange(spell, name)
  local r
  if C_Spell and C_Spell.IsSpellInRange then r = C_Spell.IsSpellInRange(spell, "target")
  elseif IsSpellInRange then r = IsSpellInRange(name or spell, "target") end
  if r == nil or Secret(r) then return r end
  return r == true or r == 1
end

T.types.usable = {
  events = function()
    return Ev("SPELL_UPDATE_USABLE", "SPELL_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_USABLE", "PLAYER_TARGET_CHANGED",
      { "UNIT_POWER_FREQUENT", "player" }, "SPELLS_CHANGED")
  end,
  -- Range has no event.
  every = function(t) return t.check ~= "usable" and 0.25 or nil end,
  read = function(t, mem, event)
    local spell = SpellArg(t.spell)
    local name, icon = T.SpellInfo(spell)
    local usable, noMana = IsUsable(spell)
    local range = InRange(spell, name)
    if Secret(usable) or Secret(noMana) or Secret(range) then return nil end
    -- The game also calls a spell usable while it is on cooldown. Any other event can come before the one that tells the global cooldown apart.
    local onCd = T.OnCooldown(spell, mem, event == "SPELL_UPDATE_COOLDOWN" and event or "SPELLS_CHANGED") or false
    usable, range = usable and not onCd and true or false, range == true
    local on
    if t.check == "range" then on = range elseif t.check == "both" then on = usable and range else on = usable end
    return { active = on, name = name, icon = icon, usable = usable, inRange = range, noMana = noMana and true or false, poll = onCd }
  end,
}

local function Known(id, pet)
  if not id then return false end
  if not pet and IsPlayerSpell and IsPlayerSpell(id) then return true end
  if C_SpellBook and C_SpellBook.IsSpellKnown then
    local bank = Enum and Enum.SpellBookSpellBank
    if not pet or bank then
      local ok, known = pcall(C_SpellBook.IsSpellKnown, id, bank and (pet and bank.Pet or bank.Player) or nil)
      if ok and known then return true end
    end
  end
  return (IsSpellKnown and IsSpellKnown(id, pet and true or false)) and true or false
end

local LEARN = { "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_TALENT_UPDATE",
  "TRAIT_CONFIG_UPDATED", "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED" }

T.types.spellknown = {
  events = function() return Ev(unpack(LEARN)) end,
  read = function(t)
    local id = SpellId(t.spell)
    local name, icon = T.SpellInfo(id or SpellArg(t.spell))
    local known = Known(id, t.pet)
    return { active = (t.when == "unknown") ~= known, name = name, icon = icon }
  end,
}

local function ClassicTalent(name)
  if not (GetNumTalentTabs and GetNumTalents and GetTalentInfo) or type(name) ~= "string" then return nil end
  local low = name:lower()
  local okTabs, tabs = pcall(GetNumTalentTabs)
  for tab = 1, okTabs and tabs or 0 do
    local okN, n = pcall(GetNumTalents, tab)
    for i = 1, okN and n or 0 do
      local ok, tname, icon, _, _, rank = pcall(GetTalentInfo, tab, i)
      if ok and type(tname) == "string" and tname:lower() == low then return { known = (rank or 0) > 0, rank = rank, icon = icon } end
    end
  end
end

T.types.talent = {
  events = function() return Ev(unpack(LEARN)) end,
  read = function(t)
    local arg = SpellArg(t.spell)
    local tree = type(arg) == "string" and ClassicTalent(arg)
    local id = not tree and SpellId(arg)
    local name, icon = T.SpellInfo(id or arg)
    local known = tree and tree.known or Known(id)
    return { active = (t.when == "unknown") ~= known, name = name or (type(arg) == "string" and arg or nil),
      icon = icon or (tree and tree.icon), stacks = tree and Positive(tree.rank) }
  end,
}
