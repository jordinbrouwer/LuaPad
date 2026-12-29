std = "lua51"
max_line_length = false
exclude_files = { ".git/**" }
ignore = {
  "212", -- arguments the game passes that a handler does not use
  "412", "422", "431", -- the same short name (x, w, i) again further in
}

globals = {
  "LuaPad", "LuaPadDB", "SLASH_LUAPAD1", "SLASH_LUAPAD2", "SlashCmdList", "BINDING_HEADER_LUAPAD",
  "BINDING_NAME_LUAPAD_TOGGLE", "ColorPickerFrame",
}

-- The game's own functions and tables. Some are only in one client: the code checks for those first.
read_globals = {
  "APIDocumentation", "AuraContainerInbound", "Ambiguate", "BASE_MOVEMENT_SPEED", "BNET_CLIENT_WOW", "BNGetNumFriends", "BNSendGameData",
  "BugGrabber", "CLASS_SORT_ORDER", "CR_VERSATILITY_DAMAGE_DONE", "CUSTOM_CLASS_COLORS",
  "C_ActionBar", "C_AddOns", "C_BattleNet", "C_ChatInfo", "C_ClassTalents", "C_CombatLog", "C_Container",
  "C_CooldownViewer", "C_CreatureInfo", "C_CurrencyInfo", "C_CurveUtil", "C_EquipmentSet", "C_EventUtils", "C_Item",
  "C_LossOfControl", "C_Map", "C_MythicPlus", "C_NamePlate", "C_PetBattles", "C_PlayerInfo", "C_PvP", "C_Reputation",
  "C_SpecializationInfo", "C_Spell", "C_SpellActivationOverlay", "C_SpellBook", "C_StringUtil", "C_DurationUtil", "C_EncodingUtil", "C_Totem", "GetTotemDuration", "UnitCastingDuration", "UnitChannelDuration", "C_TTSSettings", "C_Timer",
  "C_UnitAuras", "C_VoiceChat", "ChatEdit_GetActiveWindow", "ChatFrameUtil", "ChatFrame_AddMessageEventFilter", "ChatFrame_RemoveMessageEventFilter",
  "ChatFrame_OpenChat", "ChatTypeInfo", "ClearOverrideBindings", "CombatLogGetCurrentEventInfo", "CreateColor",
  "CreateFont", "CreateFrame", "DoEmote", "EnableAddOn", "Enum", "EnumerateFrames", "EventRegistry",
  "FocusFrame", "GameTooltip", "GetActionInfo", "GetAddOnInfo", "GetAddOnMetadata", "GetAvoidance",
  "GetBlockChance", "GetBuildInfo", "GetClassInfo", "GetCombatRatingBonus", "GetContainerItemInfo",
  "GetContainerNumFreeSlots", "GetContainerNumSlots", "GetCritChance", "GetCurrencyInfo", "GetCurrentKeyBoardFocus",
  "GetCursorPosition", "GetDifficultyInfo", "GetDodgeChance", "GetFactionInfoByID", "GetGuildInfo", "GetHaste",
  "GetInstanceInfo", "GetInventoryItemCooldown", "GetInventoryItemDurability", "GetInventoryItemID",
  "GetInventoryItemTexture", "GetItemCooldown", "GetItemCount", "GetItemIcon", "GetItemInfo", "GetItemSetInfo",
  "GetLifesteal", "GetMacroIcons", "GetMacroItemIcons", "GetMasteryEffect", "GetMinimapShape", "GetMinimapZoneText", "GetMoney", "GetMouseFoci",
  "GetMouseFocus", "GetNormalizedRealmName", "GetNumGroupMembers", "GetNumSpecializations",
  "GetNumSpecializationsForClassID", "GetNumTalentTabs", "GetNumTalents", "GetParryChance", "GetPartyAssignment",
  "GetPetActionInfo", "GetRaidTargetIndex", "GetRealZoneText", "GetRealmName", "GetShapeshiftForm",
  "GetShapeshiftFormInfo", "GetSpecialization", "GetSpecializationInfo", "GetSpecializationInfoForClassID",
  "GetSpecializationRole", "GetSpellBonusDamage", "GetSpellBookItemName", "GetSpellBookItemTexture",
  "GetSpellCharges", "GetSpellCooldown", "GetSpellInfo", "GetSpellTexture", "GetSubZoneText", "GetTalentInfo",
  "GetTime", "GetTotemInfo", "GetUnitPowerBarStrings", "GetUnitSpeed", "GetVersatilityBonus", "GetWatchedFactionInfo",
  "GetWeaponEnchantInfo", "GetXPExhaustion", "GetZoneText", "InCombatLockdown", "IsAddOnLoaded", "IsAltKeyDown",
  "IsControlKeyDown", "IsEncounterInProgress", "IsEquippedItem", "IsEquippedItemType", "IsInGroup", "IsInGuild",
  "IsInInstance", "IsInRaid", "IsModifiedClick", "IsMounted", "IsMouseButtonDown", "IsPlayerSpell", "IsResting",
  "IsShiftKeyDown", "IsModifierKeyDown", "IsSpellInRange", "IsSpellKnown", "IsSpellOverlayed", "IsUsableSpell", "ItemRefTooltip",
  "LE_PARTY_CATEGORY_HOME", "LE_PARTY_CATEGORY_INSTANCE", "LOCALIZED_CLASS_NAMES_MALE", "LibStub", "LoadAddOn",
  "MAX_TOTEMS", "Minimap", "NUM_BAG_SLOTS", "NUM_PET_ACTION_SLOTS", "NUM_TOTAL_EQUIPPED_BAG_SLOTS",
  "OpacitySliderFrame", "PartyFrame", "PetFrame", "PlaySound", "PlaySoundFile", "PlayerFrame", "RAID_CLASS_COLORS",
  "RaidNotice_AddMessage", "RaidWarningFrame", "ReloadUI", "SCROLLING_MESSAGE_FRAME_INSERT_MODE_TOP",
  "STANDARD_TEXT_FONT", "SendChatMessage", "SetOverrideBindingClick", "Settings", "StopSound", "TargetFrame",
  "TooltipDataProcessor", "UIErrorsFrame", "UIParent", "UISpecialFrames", "UnitAffectingCombat", "UnitArmor",
  "UnitAttackPower", "UnitAttackSpeed", "UnitAura", "UnitCanAttack", "UnitCastingInfo", "UnitChannelInfo",
  "UnitClass", "UnitClassification", "UnitDetailedThreatSituation", "UnitExists", "UnitFactionGroup", "UnitFullName",
  "UnitGUID", "UnitGroupRolesAssigned", "UnitHealth", "UnitHealthMax", "UnitInParty", "UnitInRaid", "UnitInVehicle",
  "UnitIsConnected", "UnitIsDeadOrGhost", "UnitIsGroupAssistant", "UnitIsGroupLeader", "UnitIsPVP", "UnitIsPlayer",
  "UnitIsUnit", "UnitLevel", "UnitName", "UnitPower", "UnitPowerMax", "UnitRace", "UnitRangedDamage", "UnitReaction",
  "UnitStat", "UnitXP", "UnitXPMax", "WorldFrame", "date", "debugprofilestop", "debugstack", "geterrorhandler",
  "hooksecurefunc", "issecretvalue", "C_Secrets", "seterrorhandler", "strsplit", "strtrim", "time", "wipe",
}
