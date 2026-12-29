local LP = LuaPad
LP.Aura = LP.Aura or {}
local Load = {}
LP.Aura.Load = Load

-- Some clients (Forever, newer Classic) only have C_SpecializationInfo.
function Load.SpecIndex()
  local fn = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or GetSpecialization
  if not fn then return nil end
  local ok, index = pcall(fn)
  return ok and index or nil
end

function Load.SpecInfo(index)
  local fn = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or GetSpecializationInfo
  if not (fn and index) then return nil end
  local ok, id, name, desc, icon, role = pcall(fn, index)
  if ok and id and id ~= 0 then return id, name, desc, icon, role end
end

-- PLAYER_REGEN_DISABLED fires before InCombatLockdown() turns true, so combat is kept from the events.
local inCombat = InCombatLockdown() or false
local encounterID
local newLevel -- PLAYER_LEVEL_UP's level, before UnitLevel has it

local function AnyKey(t)
  return type(t) == "table" and next(t) ~= nil
end

local function Lower(s)
  return (tostring(s or ""):lower():gsub("%s+", ""))
end

local lists = {}
local function List(text)
  if type(text) ~= "string" then return nil end
  local list = lists[text]
  if not list then
    list = {}
    for part in text:gmatch("[^,;]+") do
      part = strtrim(part)
      if part ~= "" then list[#list + 1] = part end
    end
    lists[text] = list
  end
  return list[1] and list or nil
end

local function InList(list, ...)
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if v ~= nil then
      v = Lower(v)
      for _, want in ipairs(list) do
        if Lower(want) == v then return true end
      end
    end
  end
  return false
end

local function AnyOf(list, test)
  for _, item in ipairs(list) do
    if test(item) then return true end
  end
  return false
end

-- zonesNot = true turns the list in zones around: everywhere but there.
local function Fits(load, key, found)
  return (found and true or false) ~= (load[key .. "Not"] == true)
end

local function Instance()
  if not GetInstanceInfo then return end
  local _, _, difficultyID, _, _, _, _, instanceID = GetInstanceInfo()
  return difficultyID, instanceID
end

local function Role()
  local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")
  if role and role ~= "NONE" then return role end
  local spec = Load.SpecIndex()
  if not spec then return nil end
  return GetSpecializationRole and GetSpecializationRole(spec) or (select(5, Load.SpecInfo(spec))) or nil
end

local function SpecID()
  return (Load.SpecInfo(Load.SpecIndex()))
end

local function GroupOK(want)
  if want == "solo" then return not IsInGroup() end
  if want == "group" then return IsInGroup() end
  if want == "party" then return IsInGroup() and not IsInRaid() end
  if want == "raid" then return IsInRaid() end
  return true
end

local function YesNo(want, actual)
  if want == "yes" then return actual and true or false end
  if want == "no" then return not actual end
  return true
end

-- Classic's GetSpellInfo gives the ID 7th, retail's C_Spell gives a table.
local function SpellID(item)
  local id = tonumber(item)
  if id then return id end
  if C_Spell and C_Spell.GetSpellInfo then
    local info = C_Spell.GetSpellInfo(item)
    return type(info) == "table" and info.spellID or nil
  end
  if GetSpellInfo then return (select(7, GetSpellInfo(item))) end
end

local function SpellKnown(item)
  local id = SpellID(item)
  if not id then return false end
  if IsPlayerSpell and IsPlayerSpell(id) then return true end
  if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(id) and true or false end
  return IsSpellKnown and IsSpellKnown(id) and true or false
end

-- Newer clients return other things from GetTalentInfo; then this finds nothing and SpellKnown decides.
local function ClassicTalent(item)
  if not (GetNumTalentTabs and GetNumTalents and GetTalentInfo) then return false end
  for tab = 1, GetNumTalentTabs() or 0 do
    for i = 1, GetNumTalents(tab) or 0 do
      local name, _, _, _, rank = GetTalentInfo(tab, i)
      if type(name) == "string" and type(rank) == "number" and rank > 0 and Lower(name) == Lower(item) then return true end
    end
  end
  return false
end

local function TalentKnown(item)
  return SpellKnown(item) or ClassicTalent(item)
end

local function Equipped(item)
  local f = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem
  return f and f(tonumber(item) or item) and true or false
end

local function TypeEquipped(item)
  local f = (C_Item and C_Item.IsEquippedItemType) or IsEquippedItemType
  return f and f(item) and true or false
end

local function HeroTalent()
  if not (C_ClassTalents and C_ClassTalents.GetActiveHeroTalentSpec) then return end
  local ok, id = pcall(C_ClassTalents.GetActiveHeroTalentSpec)
  return ok and id or nil
end

local function WarMode()
  return C_PvP and C_PvP.IsWarModeDesired and C_PvP.IsWarModeDesired() or false
end

local function Skyriding()
  if not (C_PlayerInfo and C_PlayerInfo.GetGlidingInfo) then return false end
  local _, canGlide = C_PlayerInfo.GetGlidingInfo()
  return canGlide and true or false
end

local function AffixActive(set)
  if not (C_MythicPlus and C_MythicPlus.GetCurrentAffixes) then return true end
  for _, a in ipairs(C_MythicPlus.GetCurrentAffixes() or {}) do
    if type(a) == "table" and set[a.id] then return true end
  end
  return false
end

local function Leader(want)
  if want == "leader" then return UnitIsGroupLeader and UnitIsGroupLeader("player") or false end
  local lead = (UnitIsGroupLeader and UnitIsGroupLeader("player")) or (UnitIsGroupAssistant and UnitIsGroupAssistant("player"))
  if want == "assist" then return lead and true or false end
  if want == "none" then return not lead end
  return true
end

local function RaidRole()
  if not GetPartyAssignment then return end
  if GetPartyAssignment("MAINTANK", "player") then return "MAINTANK" end
  if GetPartyAssignment("MAINASSIST", "player") then return "MAINASSIST" end
  return "NONE"
end

local HAS = {
  spec = function() return Load.SpecInfo(1) ~= nil end,
  heroTalent = function() return C_ClassTalents ~= nil and C_ClassTalents.GetActiveHeroTalentSpec ~= nil end,
  warMode = function()
    if not (C_PvP and C_PvP.IsWarModeDesired) then return false end
    return not C_PvP.IsWarModeFeatureEnabled or C_PvP.IsWarModeFeatureEnabled() and true or false
  end,
  affixes = function() return C_MythicPlus ~= nil and C_MythicPlus.GetCurrentAffixes ~= nil end,
  skyriding = function() return C_PlayerInfo ~= nil and C_PlayerInfo.GetGlidingInfo ~= nil end,
  raidRole = function() return GetPartyAssignment ~= nil end,
  difficulty = function() return GetInstanceInfo ~= nil end,
  instanceIds = function() return GetInstanceInfo ~= nil end,
  mapIds = function() return C_Map ~= nil and C_Map.GetBestMapForUnit ~= nil end,
  zoneGroups = function() return C_Map ~= nil and C_Map.GetBestMapForUnit ~= nil and C_Map.GetMapGroupID ~= nil end,
  minimap = function() return GetMinimapZoneText ~= nil end,
  itemTypes = function() return (C_Item and C_Item.IsEquippedItemType or IsEquippedItemType) ~= nil end,
  vehicle = function() return UnitInVehicle ~= nil end,
  petBattle = function() return C_PetBattles ~= nil and C_PetBattles.IsInBattle ~= nil end,
  leader = function() return UnitIsGroupLeader ~= nil end,
  guild = function() return GetGuildInfo ~= nil end,
}
function Load.Has(key)
  local f = HAS[key]
  return not f or f()
end

function Load.Check(load)
  if type(load) ~= "table" then return true end
  if load.never then return false, "switched off (never)" end
  if load.combat == "yes" and not inCombat then return false, "only in combat" end
  if load.combat == "no" and inCombat then return false, "only out of combat" end
  if not GroupOK(load.group) then return false, "group" end
  if load.alive and not YesNo(load.alive, not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player"))) then
    return false, load.alive == "yes" and "only while alive" or "only while dead"
  end
  if AnyKey(load.instance) then
    local _, kind = IsInInstance()
    if not load.instance[kind or "none"] then return false, "instance type" end
  end
  if AnyKey(load.role) then
    -- A client without roles or specs (Classic) can't tell: then it loads.
    local role = Role()
    if role and not load.role[role] then return false, "role" end
  end
  if AnyKey(load.spec) then
    local id = SpecID()
    if id and not load.spec[id] then return false, "specialization" end
  end
  if load.mounted == "yes" and not IsMounted() then return false, "only mounted" end
  if load.mounted == "no" and IsMounted() then return false, "only not mounted" end
  if load.vehicle == "no" and UnitInVehicle and UnitInVehicle("player") then return false, "in a vehicle" end
  if load.petBattle ~= "any" and C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle() then
    return false, "in a pet battle"
  end
  local level = UnitLevel("player")
  if newLevel and newLevel > level then level = newLevel end
  local minLevel, maxLevel = tonumber(load.minLevel), tonumber(load.maxLevel)
  if minLevel and level < minLevel then return false, "level" end
  if maxLevel and level > maxLevel then return false, "level" end

  if AnyKey(load.race) then
    local _, race = UnitRace("player")
    if race and not load.race[race] then return false, "race" end
  end
  if load.faction and load.faction ~= "any" and UnitFactionGroup("player") ~= load.faction then return false, "faction" end
  local names = List(load.names)
  if names then
    local name, realm = UnitName("player"), GetRealmName and GetRealmName() or ""
    if not Fits(load, "names", InList(names, name, (name or "") .. "-" .. realm)) then return false, "character" end
  end
  local realms = List(load.realm)
  if realms and not Fits(load, "realm", InList(realms, GetRealmName and GetRealmName(), GetNormalizedRealmName and GetNormalizedRealmName())) then
    return false, "realm"
  end
  local guilds = List(load.guild)
  if guilds and GetGuildInfo and not Fits(load, "guild", InList(guilds, (GetGuildInfo("player")))) then return false, "guild" end

  if AnyKey(load.difficulty) or load.instanceIds then
    local difficultyID, instanceID = Instance()
    if AnyKey(load.difficulty) and difficultyID and not load.difficulty[difficultyID] then return false, "difficulty" end
    local ids = List(load.instanceIds)
    if ids and instanceID and not Fits(load, "instanceIds", InList(ids, instanceID)) then return false, "instance" end
  end
  if load.encounter and not YesNo(load.encounter, encounterID) then
    return false, load.encounter == "yes" and "only in a boss fight" or "only outside boss fights"
  end
  local encounters = List(load.encounterIds)
  if encounters and not Fits(load, "encounterIds", InList(encounters, encounterID)) then return false, "encounter" end
  local zones = List(load.zones)
  if zones and not Fits(load, "zones", InList(zones, GetRealZoneText and GetRealZoneText(), GetZoneText and GetZoneText(),
    GetSubZoneText and GetSubZoneText())) then
    return false, "zone"
  end
  local minimap = List(load.minimap)
  if minimap and GetMinimapZoneText and not Fits(load, "minimap", InList(minimap, GetMinimapZoneText())) then return false, "minimap zone" end
  local maps, groups = List(load.mapIds), List(load.zoneGroups)
  if (maps or groups) and C_Map and C_Map.GetBestMapForUnit then
    local mapID = C_Map.GetBestMapForUnit("player")
    if maps and not Fits(load, "mapIds", InList(maps, mapID)) then return false, "zone ID" end
    if groups and C_Map.GetMapGroupID and not Fits(load, "zoneGroups", InList(groups, mapID and C_Map.GetMapGroupID(mapID))) then return false, "zone group" end
  end

  local size = (IsInGroup() and GetNumGroupMembers) and GetNumGroupMembers() or 1
  local groupMin, groupMax = tonumber(load.groupMin), tonumber(load.groupMax)
  if groupMin and size < groupMin then return false, "group size" end
  if groupMax and size > groupMax then return false, "group size" end
  if load.leader and load.leader ~= "any" and UnitIsGroupLeader and not Leader(load.leader) then return false, "group leader" end
  if AnyKey(load.raidRole) then
    local role = RaidRole()
    if role and not load.raidRole[role] then return false, "raid role" end
  end
  if load.pvp and not YesNo(load.pvp, UnitIsPVP and UnitIsPVP("player")) then return false, "PvP flag" end
  if load.warMode and HAS.warMode() and not YesNo(load.warMode, WarMode()) then return false, "war mode" end
  if load.skyriding and HAS.skyriding() and not YesNo(load.skyriding, Skyriding()) then return false, "skyriding" end
  if AnyKey(load.affixes) and not AffixActive(load.affixes) then return false, "affixes" end

  local talents = List(load.talents)
  if talents and not Fits(load, "talents", AnyOf(talents, TalentKnown)) then return false, "talent" end
  if AnyKey(load.heroTalent) then
    local id = HeroTalent()
    if HAS.heroTalent() and not (id and load.heroTalent[id]) then return false, "hero talent" end
  end
  local known, unknown = List(load.spellKnown), List(load.spellUnknown)
  if known and not AnyOf(known, SpellKnown) then return false, "spell not known" end
  if unknown and AnyOf(unknown, SpellKnown) then return false, "spell known" end
  local items, noItems = List(load.itemEquipped), List(load.itemUnequipped)
  if items and not AnyOf(items, Equipped) then return false, "item not equipped" end
  if noItems and AnyOf(noItems, Equipped) then return false, "item equipped" end
  local types = List(load.itemTypes)
  if types and HAS.itemTypes() and not Fits(load, "itemTypes", AnyOf(types, TypeEquipped)) then return false, "item type" end
  return true
end

local EVENTS = {
  "ADDON_RESTRICTION_STATE_CHANGED",
  "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD",
  "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_DIFFICULTY_CHANGED",
  "ENCOUNTER_START", "ENCOUNTER_END",
  "PLAYER_ROLES_ASSIGNED", "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "TRAIT_CONFIG_UPDATED",
  "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "SPELLS_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
  "PLAYER_MOUNT_DISPLAY_CHANGED", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "PET_BATTLE_OPENING_START",
  "PET_BATTLE_CLOSE", "PLAYER_LEVEL_UP", "PLAYER_GUILD_UPDATE", "PARTY_LEADER_CHANGED",
  "PLAYER_FLAGS_CHANGED", "UNIT_FACTION", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
  "CHALLENGE_MODE_START", "MYTHIC_PLUS_CURRENT_AFFIX_UPDATE", "PLAYER_CAN_GLIDE_CHANGED",
}
local PLAYER_ONLY = { UNIT_ENTERED_VEHICLE = true, UNIT_EXITED_VEHICLE = true, PLAYER_FLAGS_CHANGED = true, UNIT_FACTION = true }

-- These events come before the game starts hiding things or after it stops, and how much is not documented: look for a moment longer.
local EDGES = { PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true, ADDON_RESTRICTION_STATE_CHANGED = true,
  ENCOUNTER_START = true, ENCOUNTER_END = true, CHALLENGE_MODE_START = true, PLAYER_ENTERING_WORLD = true }
local hidden, looking
local function Look()
  local now = LP.Aura.Triggers.AurasHidden()
  if now == hidden then return end
  hidden = now
  LP.Aura.Reload()
  local W = LP.Screen
  if W and W.RefreshList and W.frame and W.frame:IsShown() then W.RefreshList() end
end
-- At the pull buffs can still be read for a moment: a snippet that starts then waits, or it flashes and beeps.
local pulling
function Load.Pulling() return pulling ~= nil and not LP.Aura.Triggers.AurasHidden() end
local function Pull()
  if not LP.Aura.Triggers.CanHide() then return end
  if pulling then pulling:Cancel() end
  pulling = C_Timer.NewTimer(0.1, function() pulling = nil LP.Aura.Reload() end)
end
local function LookAgain()
  if not LP.Aura.Triggers.CanHide() then return end
  C_Timer.After(0, Look)
  if looking then looking:Cancel() end
  looking = C_Timer.NewTicker(0.1, Look, 20)
end

local watcher = CreateFrame("Frame")
for _, e in ipairs(EVENTS) do pcall(watcher.RegisterEvent, watcher, e) end
-- Classic has no mount event: mounting shows as a companion or a buff.
pcall(watcher.RegisterEvent, watcher, "COMPANION_UPDATE")
if watcher.RegisterUnitEvent then pcall(watcher.RegisterUnitEvent, watcher, "UNIT_AURA", "player")
else pcall(watcher.RegisterEvent, watcher, "UNIT_AURA") end
local mounted
watcher:SetScript("OnEvent", function(_, event, arg1)
  if event == "PLAYER_REGEN_DISABLED" then inCombat = true Pull()
  elseif event == "PLAYER_REGEN_ENABLED" then inCombat = false
  elseif event == "ENCOUNTER_START" then encounterID = arg1
  elseif event == "ENCOUNTER_END" then encounterID = nil
  elseif event == "PLAYER_LEVEL_UP" then newLevel = tonumber(arg1)
  elseif event == "UNIT_AURA" or event == "COMPANION_UPDATE" or event == "PLAYER_MOUNT_DISPLAY_CHANGED" then
    if event == "UNIT_AURA" and arg1 ~= "player" then return end
    local now = IsMounted and IsMounted() and true or false
    if now == mounted then return end
    mounted = now
  elseif event == "PLAYER_ENTERING_WORLD" then
    -- After a reload in a boss fight the ID is unknown; outside one it must be cleared.
    if not (IsEncounterInProgress and IsEncounterInProgress()) then encounterID = nil end
  elseif PLAYER_ONLY[event] and arg1 ~= "player" then return end
  -- This one can come before the end of the fight is known, so LookAgain waits a moment for it.
  if LP.Aura.Reload and event ~= "ADDON_RESTRICTION_STATE_CHANGED" then LP.Aura.Reload() end
  if EDGES[event] then LookAgain() end
end)

function Load.InCombat()
  return inCombat
end
