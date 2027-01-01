local LP = LuaPad

local B = {}
LP.Builder = B

B.COLORS = {
  { value = "white", label = "White", rgb = { 1, 1, 1 } },
  { value = "red", label = "Red", rgb = { 1, 0.25, 0.25 } },
  { value = "orange", label = "Orange", rgb = { 1, 0.6, 0.15 } },
  { value = "yellow", label = "Yellow", rgb = { 1, 0.9, 0.2 } },
  { value = "green", label = "Green", rgb = { 0.35, 0.9, 0.4 } },
  { value = "cyan", label = "Cyan", rgb = { 0.3, 0.85, 1 } },
  { value = "blue", label = "Blue", rgb = { 0.35, 0.5, 1 } },
  { value = "purple", label = "Purple", rgb = { 0.7, 0.45, 1 } },
  { value = "pink", label = "Pink", rgb = { 1, 0.5, 0.8 } },
}

B.POSITIONS = {
  { value = "top", label = "Top" }, { value = "center", label = "Centre" }, { value = "bottom", label = "Lower" },
  { value = "custom", label = "Custom" },
}
B.TEXT_Y = { top = 230, center = 90, bottom = -40 }

B.SOUNDS = {
  { value = 8959, label = "Raid warning" },
  { value = 8960, label = "Ready check" },
  { value = 12867, label = "Alarm clock" },
  { value = 3175, label = "Map ping" },
  { value = 888, label = "Level up" },
  { value = 878, label = "Quest complete" },
  { value = 5274, label = "Auction bell" },
  { value = 3081, label = "Whisper" },
  { value = "custom", label = "Custom sound ID..." },
}
B.TIMER_Y = { top = 230, center = 150, bottom = -40 }

B.DONE_SOUNDS = { { value = 0, label = "No sound" } }
for _, s in ipairs(B.SOUNDS) do
  if s.value ~= "custom" then B.DONE_SOUNDS[#B.DONE_SOUNDS + 1] = s end
end

B.CHAT_MATCH = {
  { value = "contains", label = "Contains" },
  { value = "exact", label = "Is exactly" },
}

B.CHAT_FROM = {
  { value = "any", label = "In any chat" },
  { value = "whisper", label = "In whispers only" },
  { value = "hidden", label = "As a hidden message from another LuaPad" },
}

B.AURATYPES = {
  { value = "HELPFUL", label = "Buff" },
  { value = "HARMFUL", label = "Debuff" },
}

B.RESOURCES = {
  { value = "COMBO_POINTS", label = "Combo Points", enum = "ComboPoints" },
  { value = "HOLY_POWER", label = "Holy Power", enum = "HolyPower" },
  { value = "SOUL_SHARDS", label = "Soul Shards", enum = "SoulShards" },
  { value = "CHI", label = "Chi", enum = "Chi" },
  { value = "ARCANE_CHARGES", label = "Arcane Charges", enum = "ArcaneCharges" },
  { value = "ESSENCE", label = "Essence", enum = "Essence" },
}

B.TRIGGERS = {
  { value = "always", label = "Always" },
  { header = "Combat" },
  { value = "combat_start", label = "I enter combat", event = "PLAYER_REGEN_DISABLED" },
  { value = "combat_end", label = "I leave combat", event = "PLAYER_REGEN_ENABLED" },
  { value = "health_low", label = "My health drops below a percentage..." },
  { value = "target_cast", label = "My target starts casting" },
  { value = "dead", label = "I die", event = "PLAYER_DEAD" },
  { header = "Buffs and debuffs" },
  { value = "aura_while", label = "While a buff or debuff is active..." },
  { value = "aura_missing", label = "While a buff or debuff is missing..." },
  { value = "aura_gain", label = "A buff or debuff appears..." },
  { value = "aura_lose", label = "A buff or debuff fades..." },
  { header = "Spells" },
  { value = "cast", label = "I cast a spell..." },
  { value = "cd_ready", label = "A spell comes off cooldown..." },
  { value = "cd_ready_while", label = "While a spell is ready..." },
  { value = "cd_cooldown_while", label = "While a spell is on cooldown..." },
  { header = "Items" },
  { value = "item_while", label = "While I have an item equipped..." },
  { value = "equip", label = "I equip an item..." },
  { value = "unequip", label = "I take off an item..." },
  { header = "Resources" },
  { value = "resource_reach", label = "A class resource reaches a number..." },
  { value = "resource_gain", label = "I gain a class resource point..." },
  { header = "World" },
  { value = "world", label = "A loading screen ends", event = "PLAYER_ENTERING_WORLD" },
  { value = "login", label = "I log in or reload", event = "PLAYER_LOGIN" },
  { value = "zone", label = "I change zone", event = "ZONE_CHANGED_NEW_AREA" },
  { value = "city", label = "I enter a city or place..." },
  { value = "target", label = "I change target", event = "PLAYER_TARGET_CHANGED" },
  { value = "mount", label = "I mount or dismount", event = "PLAYER_MOUNT_DISPLAY_CHANGED" },
  { header = "Group and chat" },
  { value = "group", label = "My group changes", event = "GROUP_ROSTER_UPDATE" },
  { value = "readycheck", label = "A ready check starts", event = "READY_CHECK" },
  { value = "chat_word", label = "A chat message contains a word..." },
  { header = "Quests and levels" },
  { value = "quest_accept", label = "I accept a quest", event = "QUEST_ACCEPTED" },
  { value = "quest_done", label = "I turn in a quest", event = "QUEST_TURNED_IN" },
  { value = "levelup", label = "I level up", event = "PLAYER_LEVEL_UP" },
  { header = "Time" },
  { value = "timer", label = "Every few seconds..." },
  { header = "Your own" },
  { value = "code", label = "My own code (Lua)..." },
}

B.ALL_ACTIONS = {
  { value = "sound", label = "Play a sound" },
  { value = "text", label = "Show text on screen" },
  { value = "timer", label = "Show a countdown" },
  { value = "flash", label = "Flash the screen" },
  { value = "chat", label = "Show a message only to me" },
  { value = "say", label = "Send a chat message" },
  { value = "speak", label = "Read text out loud" },
  { value = "emote", label = "Do an emote" },
  { value = "glow", label = "Make a spell button glow" },
  { value = "code", label = "Run my own code" },
}
B.ACTION_EXT = { sound = "Screen effects", text = "Screen effects", flash = "Screen effects",
  glow = "Screen effects", speak = "Speech" }
B.ACTIONS = {}
local extOn = {}

local function RebuildActions()
  for i = #B.ACTIONS, 1, -1 do B.ACTIONS[i] = nil end
  for _, item in ipairs(B.ALL_ACTIONS) do
    local ext = B.ACTION_EXT[item.value]
    if not ext or extOn[ext] then B.ACTIONS[#B.ACTIONS + 1] = item end
  end
end
RebuildActions()

function B.SetExtensionActions(title, on)
  extOn[title] = on and true or false
  RebuildActions()
end

B.CHANNELS = {
  { value = "GROUP", label = "My group (party, raid, instance)" },
  { value = "SAY", label = "Say" },
  { value = "YELL", label = "Yell" },
  { value = "PARTY", label = "Party" },
  { value = "RAID", label = "Raid" },
  { value = "INSTANCE_CHAT", label = "Instance group" },
  { value = "GUILD", label = "Guild" },
  { value = "OFFICER", label = "Officers" },
  { value = "CHANNEL", label = "A channel with a number..." },
  { value = "HIDDEN", label = "Hidden message to other LuaPads" },
}

B.EMOTES = {
  { value = "WAVE", label = "Wave" }, { value = "CHEER", label = "Cheer" }, { value = "DANCE", label = "Dance" },
  { value = "LAUGH", label = "Laugh" }, { value = "BOW", label = "Bow" }, { value = "ROAR", label = "Roar" },
  { value = "THANK", label = "Thank" }, { value = "SIT", label = "Sit" }, { value = "APPLAUD", label = "Applaud" },
  { value = "FLEX", label = "Flex" },
}

B.CHAT_EVENTS = {
  "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
  "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
  "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_CHANNEL",
}
B.WHISPER_EVENTS = { "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER" }

function B.Find(list, value)
  for _, item in ipairs(list) do
    if value ~= nil and item.value == value then return item end
  end
end

B.KINDS = {
  { value = "icon", label = "Icon" },
  { value = "bar", label = "Bar" },
  { value = "text", label = "Text" },
  { value = "texture", label = "Picture", aliases = "texture" },
  { value = "none", label = "Nothing on screen" },
}

B.POINTS = {
  { value = "TOPLEFT", label = "Top left" }, { value = "TOP", label = "Top" }, { value = "TOPRIGHT", label = "Top right" },
  { value = "LEFT", label = "Left" }, { value = "CENTER", label = "Centre" }, { value = "RIGHT", label = "Right" },
  { value = "BOTTOMLEFT", label = "Bottom left" }, { value = "BOTTOM", label = "Bottom" }, { value = "BOTTOMRIGHT", label = "Bottom right" },
}

B.STRATA = {
  { value = "BACKGROUND", label = "Background" }, { value = "LOW", label = "Low" }, { value = "MEDIUM", label = "Medium" },
  { value = "HIGH", label = "High" }, { value = "DIALOG", label = "Dialog" }, { value = "FULLSCREEN", label = "Fullscreen" },
  { value = "FULLSCREEN_DIALOG", label = "Fullscreen dialog" }, { value = "TOOLTIP", label = "Tooltip" },
}

B.ORIENTATIONS = {
  { value = "HORIZONTAL", label = "Horizontal" },
  { value = "VERTICAL", label = "Vertical" },
}

B.BLEND_MODES = {
  { value = "BLEND", label = "Normal" }, { value = "ADD", label = "Glowing" },
  { value = "MOD", label = "Darkening" }, { value = "ALPHAKEY", label = "Cut-out" },
}

B.GLOW_STYLES = {
  { value = "pixel", label = "Pixel lines" },
  { value = "button", label = "Action button" },
  { value = "autocast", label = "Sparkles" },
}

B.ANIM_START = {
  { value = "none", label = "None" }, { value = "fade", label = "Fade in" },
  { value = "grow", label = "Grow" }, { value = "slide", label = "Slide in" },
}

B.ANIM_MAIN = {
  { value = "none", label = "None" }, { value = "pulse", label = "Pulse" }, { value = "spin", label = "Spin" },
  { value = "bounce", label = "Bounce" }, { value = "flash", label = "Flash" },
}

B.ANIM_FINISH = {
  { value = "none", label = "None" }, { value = "fade", label = "Fade out" },
  { value = "shrink", label = "Shrink" }, { value = "slide", label = "Slide out" },
}

B.COND_PROPS = {
  { value = "remaining", label = "Time left (sec)", number = true },
  { value = "stacks", label = "Stacks", number = true },
  { value = "value", label = "Value", number = true },
  { value = "percent", label = "Percent", number = true },
  { value = "active", label = "What it watches is true" },
  { value = "incombat", label = "I am in combat" },
}

B.OPS = {
  { value = "<", label = "less than" }, { value = "<=", label = "at most" }, { value = "==", label = "exactly" },
  { value = ">=", label = "at least" }, { value = ">", label = "more than" }, { value = "~=", label = "not" },
}
B.LOAD_COMBAT = { { value = "any", label = "Always" }, { value = "yes", label = "In combat" }, { value = "no", label = "Out of combat" } }

B.LOAD_GROUP = {
  { value = "any", label = "Always" }, { value = "solo", label = "Solo" }, { value = "group", label = "In any group" },
  { value = "party", label = "In a party" }, { value = "raid", label = "In a raid" },
}
B.LOAD_YESNO = { { value = "any", label = "Always" }, { value = "yes", label = "Yes" }, { value = "no", label = "No" } }

B.AURA_WHEN = { { value = "present", label = "Is there" }, { value = "missing", label = "Is missing" } }
B.CD_WHEN = {
  { value = "ready", label = "Is ready" }, { value = "cooldown", label = "Is on cooldown" }, { value = "always", label = "Always" },
}
B.CDM_WHEN = {
  { value = "active", label = "Is up / cooling down" }, { value = "inactive", label = "Is ready / gone" }, { value = "always", label = "Always" },
}
B.CAST_UNITS = { { value = "target", label = "My target" }, { value = "player", label = "Me" }, { value = "focus", label = "My focus" } }

B.HEALTH_UNITS = {
  { value = "player", label = "Me" }, { value = "target", label = "My target" },
  { value = "focus", label = "My focus" }, { value = "pet", label = "My pet" },
}

B.POWER_TYPES = { { value = "main", label = "Main power" } }
for _, p in ipairs({ { "Mana", "Mana" }, { "Rage", "Rage" }, { "Energy", "Energy" }, { "Focus", "Focus" },
  { "RunicPower", "Runic Power" }, { "ComboPoints", "Combo Points" }, { "HolyPower", "Holy Power" },
  { "SoulShards", "Soul Shards" }, { "Chi", "Chi" }, { "ArcaneCharges", "Arcane Charges" },
  { "Essence", "Essence" }, { "Insanity", "Insanity" }, { "Maelstrom", "Maelstrom" }, { "Fury", "Fury" },
  { "LunarPower", "Astral Power" } }) do
  local id = Enum and Enum.PowerType and Enum.PowerType[p[1]]
  if id then B.POWER_TYPES[#B.POWER_TYPES + 1] = { value = id, label = p[2] } end
end

B.EVENT_KEYS = {}
do
  local extra = { cast = true, resource_gain = true, city = true, timer = true }
  local header
  for _, t in ipairs(B.TRIGGERS) do
    if t.header then
      header = t
    elseif t.event or extra[t.value] then
      if header then B.EVENT_KEYS[#B.EVENT_KEYS + 1], header = header, nil end
      B.EVENT_KEYS[#B.EVENT_KEYS + 1] = t
    end
  end
end
