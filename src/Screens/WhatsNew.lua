local LP = LuaPad
local W = LP.Screen
local UI = LP.UI
local NEWS = {
  { "Finding things", {
    "Ctrl K searches everything: snippets, settings and actions.",
    "Search also looks inside your snippets, and tells you where it found it.",
    "Sort the list, pin the ones you like, select more at once, and go back with Ctrl Tab.",
    "Select more snippets and drag one of them: they all move, also to another group.",
    "LuaPad opens small now, with only your list. A snippet opens next to it.",
    "While you edit a snippet, click the eye of another one to see that on your screen too.",
    "Use Tab, the arrow keys and Enter to reach every button and menu.",
    "Drag the edges of the window or the list to make them bigger or smaller.",
  } },
  { "Combat", {
    "The game now hides buffs and debuffs in combat. Buff and debuff snippets give no errors there any more.",
    "Simple buff and debuff snippets keep working in combat. The game draws them for you.",
    "The time, the stacks, bars and animations look the same in combat as out of it.",
    "A snippet that cannot work in combat hides, and comes back after.",
    "Open a snippet to see which of the two it is.",
    "Spell cooldown snippets work in combat again.",
  } },
  { "Snippets", {
    "Click a snippet to edit it. You see it on your real screen right away.",
    "Drag icons, bars, texts and timers to where you want them. Pull the corner to change the size.",
    "Add a text next to an icon. Drag it close and it sticks to it. Drag it away and it is loose.",
    "Hold Ctrl, Shift or Alt and click more things on your screen. Then drag one, and they all move.",
    "Snippets you select in the list also move together on your screen, and stay selected when you click one.",
    "Right click something on your screen, or a line of a snippet, to copy or delete it.",
    "Choose in Settings if a snippet opens to the left or the right of the list.",
    "Click Play to see what your snippets do. Click Hear it when it is only a sound.",
    "Done closes a snippet and saves it. Going to another snippet saves it too.",
    "Is a line orange? Then something is missing. Click it to fill it in.",
    "Change and Also do are easy to read now, and you can test each one.",
    "You see spells with their icon while you type.",
    "Copy a snippet for another spell. Double-click the name to change it.",
    "Choose how the time left looks: 3, 2.5 or 2.50, the whole time or only the last seconds.",
    "Listen to a sound before you pick it. Find your last colours and class colours faster.",
  } },
  { "Sharing", {
    "Sharing is always on. You don't have to switch it on first.",
    "Typing in chat? Shift + click a snippet or a group in the list to put a link there.",
    "Someone shares with you: choose Add, or look at it first. Nothing opens by itself.",
    "You see who got your snippet, and what to do when it didn't work.",
  } },
  { "Options", {
    "At the top you see where you are. Click it to go back.",
    "A green dot shows what you changed. Point at a word for help.",
    "Esc goes back, Enter is Done and Ctrl S saves.",
  } },
  { "Own code", {
    "Click an error to go to its line. Run once tells you if it worked.",
    "Get help with the function you are typing, and add ready-made code.",
    "Search in all your code, tidy it up, and copy an error to ask for help.",
  } },
  { "Safety", {
    "You can get back deleted snippets and older versions.",
    "See everything that is wrong in Settings > Problems.",
    "LuaPad checks a text before you import it.",
    "LuaPad can save for you. Turn it on in Settings > Snippets.",
    "LuaPad is one addon now. The other LuaPad folders in your AddOns list do nothing any more: you can delete them.",
    "The Extensions page is gone. Each switch now stands in Settings with its own settings, and Events is under Tools.",
  } },
}

local lines = { grow = true }
for i, section in ipairs(NEWS) do
  lines[#lines + 1] = UI.Text { section[1], size = "head", least = 14, gap = i > 1 and 14 or 0 }
  for _, item in ipairs(section[2]) do lines[#lines + 1] = UI.Text { item, wrap = true, bullet = true, least = 14, x = 12, gap = 4 } end
end
UI.Page("whatsnew", { title = "What's new", alone = true, UI.Scroll(lines) })

LP.WhatsNew = {
  CheckOnOpen = function()
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local ok, v = pcall(function() return meta and meta("LuaPad", "Version") end)
    if not ok or not v or v == "" then return end
    local db = LuaPadDB
    if not db or db.seenVersion == v then return end
    local fresh = db.seenVersion == ""
    db.seenVersion = v
    if fresh then return end
    LP.Notice("New in LuaPad", "A small window, and your snippets on your real screen.", nil, 12,
      function() W.Show("whatsnew") end, "See it all")
  end,
}
