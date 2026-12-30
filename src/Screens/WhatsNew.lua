local LP = LuaPad
local W = LP.Screen
local UI = LP.UI
local C = LP.Look.C
local LOG = LP.Changelog
local REBUILD = "2.0.0"
-- What the rebuild brought: in the changelog it is one line.
local REBUILT = {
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
    "Sharing is always on. You don't have to enable it first.",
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
    "LuaPad can save for you. Enable it in Settings > Snippets.",
    "LuaPad is one addon now. The other LuaPad folders in your AddOns list do nothing any more: you can delete them.",
    "The Extensions page is gone. Each switch now stands in Settings with its own settings, and Events is under Tools.",
  } },
}

local function Num(version)
  local a, b, c = tostring(version):match("^(%d+)%.(%d+)%.(%d+)")
  return a and a * 1e6 + b * 1e3 + c
end

local function After(version)
  local out = {}
  for _, release in ipairs(LOG) do if Num(release[1]) > Num(version) then out[#out + 1] = release end end
  return out
end

-- since: the version you had, after an update. all: also what you already had. visit: another one starts at the top.
local from, since, all, open, visit
local function Updated() return since ~= nil end
local function Releases() return all and LOG or After(since) end
local function IsRebuild(release) return release[1] == REBUILD end
local function Same(text) return text end

UI.Page("whatsnew", { title = "What's new", alone = true,
  enter = function(screen, version) from, since, all, open, visit = screen, version, not version, false, {} end,
  back = function() if from then W.Show(from) else W.OpenSelected() end end,
  UI.Scroll { grow = true, key = function() return visit end,
    UI.Text { function() return since and ("You went from %s to %s."):format(since, LOG[1][1]) end, size = "title", least = 18, show = Updated },
    UI.Text { function()
      local n = since and #After(since) or 0
      return n == 1 and "This is what changed." or ("This is what changed in the %d versions since then."):format(n)
    end, dim = true, wrap = true, least = 14, gap = 4, show = Updated },
    UI.Space { h = 14, show = Updated },
    UI.Each { items = Releases, row = UI.Col {
      UI.Line { show = function(_, i) return i > 1 end },
      UI.Space { h = 12, show = function(_, i) return i > 1 end },
      UI.Row { top = 0, least = 38,
        UI.Col { w = 88,
          UI.Text { function(release) return release[1] end, size = "title", color = C.lime, least = 16 },
          UI.Text { function(release) return release[2] end, dim = true, least = 14, gap = 3 },
        },
        UI.Col { grow = true,
          UI.Each { items = function(release) return release[3] end, row = UI.Col { padEnd = 6,
            UI.Row { top = 0,
              UI.Text { function(line) return line[1] end, w = 56, color = function(line) return line[1] == "New" and C.lime or C.dim end },
              UI.Text { function(line) return line[2] end, wrap = true, grow = true },
            },
          } },
          UI.Row { h = 24, gap = 4, show = IsRebuild,
            UI.Button { function() return open and "Show less" or "Show everything in " .. REBUILD end, onClick = function() open = not open end } },
          UI.Each { gap = 10, show = function(release) return open and IsRebuild(release) end, items = function() return REBUILT end, row = UI.Col { padEnd = 14,
            UI.Text { function(part) return part[1] end, size = "head", least = 14 },
            UI.Each { gap = 4, items = function(part) return part[2] end, row = UI.Col { padEnd = 4,
              UI.Text { Same, wrap = true, bullet = true, least = 14, x = 12 } } },
          } },
        },
      },
      UI.Space { h = 10 },
    } },
    UI.Row { h = 24, gap = 4, show = function() return not all end, UI.Button { "Show older versions", onClick = function() all = true end } },
  },
})

local function Summary(releases)
  local new, fixed, changed = 0, 0, 0
  for _, release in ipairs(releases) do
    for _, line in ipairs(release[3]) do
      if line[1] == "New" then new = new + 1 elseif line[1] == "Fixed" then fixed = fixed + 1 else changed = changed + 1 end
    end
  end
  local out = {}
  for _, x in ipairs({ { new, "new" }, { changed, "changed" }, { fixed, "fixed" } }) do
    if x[1] > 0 then out[#out + 1] = x[1] .. " " .. x[2] end
  end
  return table.concat(out, ", ")
end

LP.WhatsNew = {
  CheckOnOpen = function()
    local v, db = LP.Util.Version(), LuaPadDB
    if not db or not Num(v) or db.seenVersion == v then return end
    local was = db.seenVersion or "1.0.0" -- 1.0.0 did not keep it yet
    db.seenVersion = v
    local releases = Num(was) and After(was) or {}
    if #releases == 0 then return end
    LP.Notice("LuaPad " .. v, Summary(releases), nil, 12, function() W.Show("whatsnew", nil, was) end, "See it all")
  end,
}
