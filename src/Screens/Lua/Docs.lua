local LP = LuaPad
local L = LP.LuaScreen

local DOCS = {
  Sound = { "Sound(soundKitID)", "plays a game sound" },
  Text = { "Text(message, color, size, seconds)", "big text in the middle of the screen" },
  Flash = { "Flash(color, seconds)", "flashes the edges of the screen" },
  Glow = { "Glow(spellID, seconds)", "makes the action buttons with this spell glow" },
}
for line in (LP.TEMPLATE or ""):gmatch("[^\n]+") do
  local sig, desc = line:match("^%-%-%s+(.-)%s%s+(%S.*)$")
  for one in (sig or ""):gmatch("[^/]+") do
    one = one:match("^%s*(.-)%s*$")
    local name = one:match("^([%a_]+)")
    if name and not DOCS[name] then DOCS[name] = { one, desc } end
  end
end

function L.HelpAt(plain, pos)
  local start = pos
  while start > 0 and plain:sub(start, start) ~= "\n" do start = start - 1 end
  local before = plain:sub(start + 1, pos)
  local word = (before .. (plain:sub(pos + 1):match("^[%w_]*") or "")):match("([%a_][%w_]*)$")
  if word and DOCS[word] then return DOCS[word] end
  local found
  for name in before:gmatch("([%a_][%w_]*)%s*%(") do if DOCS[name] then found = DOCS[name] end end
  return found
end

local WOW_API = {
  { "UnitHealth(unit)", "Current health of a unit: \"player\", \"target\", \"party1\"..." },
  { "UnitHealthMax(unit)", "Most health the unit can have." },
  { "UnitPower(unit, type)", "Mana, rage, energy... of a unit. Leave type out for its main power." },
  { "UnitPowerMax(unit, type)", "Most power the unit can have." },
  { "UnitName(unit)", "The unit's name (and realm, for players from other realms)." },
  { "UnitClass(unit)", "The class name, then the English class word like \"PRIEST\"." },
  { "UnitLevel(unit)", "The unit's level." },
  { "UnitExists(unit)", "true when there is such a unit, like a target." },
  { "UnitIsDead(unit)", "true when the unit is dead." },
  { "UnitIsPlayer(unit)", "true for players, false for NPCs." },
  { "UnitAffectingCombat(unit)", "true while the unit is in combat." },
  { "UnitCastingInfo(unit)", "What the unit is casting now, or nil." },
  { "UnitAura(unit, i, filter)", "The i-th buff or debuff (older clients). filter: \"HELPFUL\" or \"HARMFUL\"." },
  { "C_UnitAuras.GetAuraDataByIndex(unit, i, filter)", "The i-th buff or debuff as a table (newer clients). Gives an error in combat." },
  { "GetSpellCooldown(spell)", "Start and duration of a spell's cooldown (older clients)." },
  { "C_Spell.GetSpellCooldown(spell)", "A spell's cooldown as a table (newer clients)." },
  { "GetSpellInfo(spell)", "Name and icon of a spell (older clients)." },
  { "C_Spell.GetSpellInfo(spell)", "A spell's name, icon and more as a table (newer clients)." },
  { "IsSpellKnown(spellID)", "true when you know the spell." },
  { "GetItemCount(item)", "How many of an item are in your bags." },
  { "GetTime()", "Seconds since the game started, with decimals. Good for timing." },
  { "time()", "The real clock in seconds." },
  { "date(format)", "The date or time as text, like date(\"%H:%M\")." },
  { "IsInGroup()", "true in a party or raid." },
  { "IsInRaid()", "true in a raid." },
  { "IsInInstance()", "true inside a dungeon, raid, battleground or arena." },
  { "IsResting()", "true in an inn or city." },
  { "IsMounted()", "true while mounted." },
  { "InCombatLockdown()", "true in combat: some things can't be changed then." },
  { "GetZoneText()", "The name of the zone you are in." },
  { "GetMoney()", "Your gold, in copper." },
  { "PlaySound(soundKitID)", "Plays a game sound." },
  { "PlaySoundFile(file)", "Plays a sound file." },
  { "SendChatMessage(text, chatType)", "Writes in chat. chatType: \"SAY\", \"PARTY\", \"RAID\", \"GUILD\"..." },
  { "C_Timer.After(seconds, func)", "Runs func once, after the given seconds." },
  { "C_Timer.NewTicker(seconds, func)", "Runs func again and again. :Cancel() stops it." },
  { "CreateFrame(type, name, parent)", "Makes a new frame, like CreateFrame(\"Frame\")." },
  { "hooksecurefunc(name, func)", "Runs func after a game function runs, without breaking it." },
  { "DoEmote(token)", "Does an emote, like DoEmote(\"SIT\")." },
  { "GetNumGroupMembers()", "How many are in your group." },
  { "UnitGUID(unit)", "A unique id for the unit." },
  { "print(...)", "Writes to the LuaPad console of this snippet." },
}

function L.RefList()
  local list, names = {}, {}
  for name in pairs(DOCS) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do list[#list + 1] = { DOCS[name][1], DOCS[name][2] } end
  for _, e in ipairs(WOW_API) do list[#list + 1] = { e[1], e[2] } end
  for _, e in ipairs(list) do e[3] = e[1]:match("^([%w_%.:]+)") end
  return list
end
