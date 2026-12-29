local LP = LuaPad

local Prefs = {}
LP.Prefs = Prefs

local function Seconds(v) return v == 0 and "right away" or (v .. " sec") end
local function OnOff(v) return v == 1 and "On" or "Off" end

local function Appearance()
  if LP.Window and LP.Window.ApplyAppearance then LP.Window.ApplyAppearance() end
end

local function Relayout()
  if LP.Look and LP.Look.RefreshIcons then LP.Look.RefreshIcons() end
  if LP.Screen and LP.Screen.Relayout and LP.Screen.frame then LP.Screen.Relayout() end
end

local function Escape()
  if LP.Window and LP.Window.ApplyEscape then LP.Window.ApplyEscape() end
end
local function TextSpot(name)
  return function(v)
    if LP.Builder and LP.Builder.TEXT_Y then LP.Builder.TEXT_Y[name] = v end
  end
end

local ERROR_SOUNDS = { [0] = "Off", [8959] = "Raid warning", [12867] = "Alarm clock", [3175] = "Map ping", [888] = "Level up" }

Prefs.CATEGORIES = { "Interface", "Snippets", "Looks and sounds", "Safety and startup", "Code" }

local function Voices()
  local list = { { value = "default", label = "Game setting (default)" } }
  if LP.Fx and LP.Fx.TtsVoices then
    for _, v in ipairs(LP.Fx.TtsVoices()) do list[#list + 1] = { value = v.id, label = v.name } end
  end
  return list
end

local DOES = { toggle = "Open or close LuaPad", search = "Search everything", new = "New snippet", settings = "Settings", problems = "Problems",
  switch = "Switch a snippet or group", events = "Events", reload = "Reload the game", hide = "Hide this button", none = "Nothing" }
-- What a click on the minimap button does. The code of it is in Extras/Minimap.lua.
local function Click(key, keys, does)
  return { key = key, ext = "LuaPad_Minimap", group = "Interface", label = "Minimap: " .. keys:lower(), keys = keys, default = does, width = 190,
    values = { "toggle", "search", "new", "settings", "problems", "switch", "events", "reload", "hide", "none" }, format = function(v) return DOES[v] end }
end

Prefs.LIST = {
  { key = "windowScale", group = "Interface", label = "Window size", values = { 70, 80, 90, 100, 110, 125, 150 },
    default = 100, unit = "%", apply = Appearance, note = "Makes the whole LuaPad window bigger or smaller." },
  { key = "windowAlpha", group = "Interface", label = "Window visibility", values = { 60, 70, 80, 90, 100 },
    default = 100, unit = "%", apply = Appearance, note = "With a lower number you can see the game through the window." },

  { key = "openSide", group = "Interface", label = "A snippet opens to the", values = { "left", "right" }, default = "left",
    format = function(v) return v == "right" and "Right" or "Left" end, apply = Relayout,
    note = "The list stays where it is. The snippet opens on this side of it." },
  { key = "buttonLabels", group = "Interface", label = "Buttons show", values = { 1, 2, 3 }, default = 1,
    format = function(v) return v == 1 and "Icons" or v == 2 and "Icons + words" or "Words" end, apply = Relayout,
    note = "Show icons, words or both. With only icons, point at one to see what it does." },
  { key = "simpleMode", group = "Interface", label = "How many options", values = { 1, 0 }, default = 1,
    format = function(v) return v == 1 and "Simple" or "Everything" end, apply = Relayout,
    note = "Simple hides what you don't need often, like sorting and filters." },
  { key = "lockWindow", group = "Interface", label = "Lock the window", values = { 0, 1 }, default = 0, format = OnOff,
    get = function() return LuaPadDB.locked2 and 1 or 0 end,
    set = function(v) LuaPadDB.locked2 = v == 1 or nil end,
    note = "You can't move the window or change its size by accident." },
  { key = "showKeys", kind = "button", group = "Interface", label = "Keys", button = "Show all keys",
    action = function() LP.Screen.ShowKeys() end,
    note = "All the keys you can use, in one list. Ctrl / opens it too." },
  Click("minimapLeft", "Left click", "toggle"),
  Click("minimapRight", "Right click", "settings"),
  Click("minimapMiddle", "Middle click", "search"),
  Click("minimapShift", "Shift Left click", "hide"),
  Click("minimapCtrl", "Ctrl Left click", "new"),
  Click("minimapAlt", "Alt Left click", "none"),
  { key = "minimapReset", ext = "LuaPad_Minimap", kind = "button", group = "Interface", label = "Drag it to move it", button = "Put it back to how it was", style = "lime",
    action = function()
      for _, def in ipairs(Prefs.LIST) do if def.keys then Prefs.Put(def, def.default) end end
    end },
  { key = "theme", ext = "LuaPad_Themes", group = "Interface", label = "Theme",
    values = { "luapad", "arcane", "fel", "frost", "alliance", "horde", "nord" }, default = "luapad",
    format = function(v) return ({ luapad = "LuaPad", arcane = "Arcane", fel = "Fel", frost = "Frost",
      alliance = "Alliance", horde = "Horde", nord = "Nord" })[v] or v end,
    tag = function(v) return ({ luapad = "lime", arcane = "purple", fel = "green", frost = "blue",
      alliance = "gold on navy", horde = "red on brown", nord = "blue-grey" })[v] end,
    swatches = function(v) return LP.Themes and LP.Themes.Swatches(v) end,
    apply = function(v) if LP.Themes then LP.Themes.Use(v) end end,
    note = "Gives LuaPad other colours. You see it after a reload." },

  { key = "fadeAway", group = "Interface", label = "Fade when I'm not using it", values = { 0, 45, 60, 80 },
    default = 0, format = function(v) return v == 0 and "Off" or (v .. "%") end,
    note = "You can see through the window when your mouse is not on it." },

  { key = "escapeCloses", group = "Interface", label = "Escape closes it", values = { 0, 1 },
    default = 1, format = OnOff, apply = Escape, note = "Press Escape to close the LuaPad window." },

  { key = "trashDays", group = "Snippets", label = "Keep deleted snippets for", values = { 1, 3, 7, 14, 30, 60, 90 },
    default = 7, unit = " days",
    note = "How long you can get a deleted snippet back. After that it is gone for good." },
  { key = "newOnAtSave", group = "Snippets", label = "New snippets start on", values = { 0, 1 },
    default = 1, format = function(v) return v == 1 and "On" or "Off" end,
    note = "A new snippet is on right away, also one that someone shares with you." },
  { key = "autoSave", group = "Snippets", label = "Auto-save", values = { 0, 10, 30, 60, 120, 300 },
    default = 0, format = function(v) return v == 0 and "Off" or ("after " .. v .. " sec") end,
    note = "Saves your changes for you. It waits if you are typing, in combat, or if something is not finished." },
  { key = "versionsKept", group = "Snippets", label = "Saved versions", values = { 3, 5, 10, 20, 50 },
    default = 10, note = "How many old versions you can go back to." },
  { key = "consoleLines", group = "Snippets", label = "Console lines", values = { 100, 300, 1000, 3000 },
    default = 300, note = "How many lines the console remembers." },

  { key = "autoOffErrors", group = "Safety and startup", label = "Switch off after errors", values = { 0, 10, 25, 50, 100, 200 },
    default = 50, format = function(v) return v == 0 and "never" or tostring(v) end,
    note = "A snippet switches itself off after this many errors in one second." },
  { key = "heavyMs", group = "Safety and startup", label = "Too heavy above", values = { 1, 2, 5, 10, 20, 50 },
    default = 10, unit = " ms/s", ext = "LuaPad_PerfMonitor", apply = function(v) LP.HEAVY_MS = v end,
    note = "A snippet that slows your game down more than this turns orange." },

  { key = "safeKey", group = "Safety and startup", label = "Safe start key", values = { "Shift", "Ctrl", "Alt", "off" },
    default = "Shift", format = function(v) return v == "off" and "Off" or v end,
    note = "Hold this key while the game loads and no snippet starts. Handy if one of them breaks your screen." },
  { key = "errorSound", group = "Safety and startup", label = "Sound on error", values = { 0, 8959, 12867, 3175, 888 },
    default = 0, format = function(v) return ERROR_SOUNDS[v] or tostring(v) end,
    note = "Plays a sound when a snippet has a new error." },

  { key = "textColor", ext = "LuaPad_Effects", group = "Looks and sounds", label = "New text: colour",
    values = { "white", "red", "orange", "yellow", "green", "cyan", "blue", "purple", "pink" },
    default = "yellow", format = function(v) return v:sub(1, 1):upper() .. v:sub(2) end,
    note = "What a new text starts with. You can change it in each snippet." },
  { key = "textFont", ext = "LuaPad_Effects", group = "Looks and sounds", label = "New text: font",
    values = { "Default", "Friz Quadrata", "Arial Narrow", "Morpheus", "Skurri" }, default = "Default",
    note = "What a new text starts with. You can change it in each snippet." },
  { key = "textOutline", ext = "LuaPad_Effects", group = "Looks and sounds", label = "New text: edge",
    values = { "outline", "thick", "shadow", "mono", "none" }, default = "outline",
    format = function(v) return v == "outline" and "Outline" or v == "thick" and "Thick" or v == "shadow" and "Shadow"
      or v == "mono" and "Pixel" or "None" end,
    note = "The edge around the letters. You can change it in each snippet." },
  { key = "textFade", ext = "LuaPad_Effects", group = "Looks and sounds", label = "Text fades away in", values = { 0, 0.25, 0.5, 1, 2 },
    default = 0.5, format = function(v) return v == 0 and "none" or (v .. " sec") end,
    note = "How long it takes for a text to disappear." },
  { key = "speechRate", ext = "LuaPad_Speech", group = "Looks and sounds", label = "New speech: speed", values = { -4, 0, 3 },
    default = 0, format = function(v) return v < 0 and "Slow" or v > 0 and "Fast" or "Normal" end,
    note = "How fast the voice talks in a new snippet." },
  { key = "textTop", ext = "LuaPad_Effects", group = "Looks and sounds", label = "Top text: how high", values = { 130, 180, 230, 280, 330 },
    default = 230, apply = TextSpot("top"), note = "Where a text at \"Top\" shows. Higher number, higher on your screen." },
  { key = "textCenter", ext = "LuaPad_Effects", group = "Looks and sounds", label = "Middle text: how high", values = { 40, 90, 140, 190 },
    default = 90, apply = TextSpot("center"), note = "Where a text at \"Centre\" shows. Higher number, higher on your screen." },
  { key = "textLower", ext = "LuaPad_Effects", group = "Looks and sounds", label = "Low text: how high", values = { -140, -90, -40, 10 },
    default = -40, apply = TextSpot("bottom"), note = "Where a text at \"Lower\" shows. Below zero is under the middle of your screen." },
  { key = "soundChannel", ext = "LuaPad_Effects", group = "Looks and sounds", label = "Volume it follows", values = { "Master", "SFX", "Music", "Dialog" },
    default = "Master", note = "Which volume slider of the game changes these sounds. With Master you also hear them when sound effects are off." },
  { key = "flashColor", ext = "LuaPad_Effects", group = "Looks and sounds", label = "New flash: colour",
    values = { "white", "red", "orange", "yellow", "green", "cyan", "blue", "purple", "pink" },
    default = "red", format = function(v) return v:sub(1, 1):upper() .. v:sub(2) end,
    note = "What a new screen flash starts with." },
  { key = "glowColor", ext = "LuaPad_Effects", group = "Looks and sounds", label = "Glow colour", values = { "gold", "red", "green", "blue", "white" },
    default = "gold", format = function(v) return v:sub(1, 1):upper() .. v:sub(2) end,
    note = "The colour of a glowing button. You see it after a reload." },
  { key = "glowThickness", ext = "LuaPad_Effects", group = "Looks and sounds", label = "Glow thickness", values = { 2, 3, 4, 6 },
    default = 3, unit = " px", note = "How thick the glow around a button is. You see it after a reload." },
  { key = "maxTexts", ext = "LuaPad_Effects", group = "Looks and sounds", label = "Most texts at once", values = { 1, 2, 3, 5, 8, 10 },
    default = 5, note = "How many texts you can see at the same time." },
  { key = "textDuration", ext = "LuaPad_Effects", group = "Looks and sounds", label = "New text: how long", values = { 1, 2, 3, 5, 8, 10 },
    default = 3, unit = " sec", note = "What a new text starts with. You can change it in each snippet." },
  { key = "textSize", ext = "LuaPad_Effects", group = "Looks and sounds", label = "New text: size", values = { 24, 36, 52, 72 },
    default = 36, format = function(v) return v == 24 and "Small" or v == 36 and "Medium" or v == 52 and "Large" or "Huge" end,
    note = "What a new text starts with. You can change it in each snippet." },
  { key = "flashStrength", ext = "LuaPad_Effects", group = "Looks and sounds", label = "Flash strength", values = { 10, 20, 35, 50, 70 },
    default = 35, unit = "%", note = "How bright the screen flash gets." },
  { key = "glowSeconds", ext = "LuaPad_Effects", group = "Looks and sounds", label = "New glow: how long", values = { 1, 2, 3, 5, 10 },
    default = 3, unit = " sec", note = "How long a new button glow stays on." },

  { key = "testFiresEvents", group = "Code", label = "Run once also tests events", values = { 0, 1 },
    default = 1, format = OnOff,
    note = "\"Run once\" also runs the code inside every On(\"EVENT\", ...) one time, so you can test it without waiting for the event." },
  { key = "tabWidth", group = "Code", label = "Size of a tab", values = { 2, 3, 4, 8 },
    default = 2, unit = " spaces", note = "How many spaces the Tab key adds." },
  { key = "autoClose", ext = "LuaPad_EditorExtras", group = "Code", label = "Close brackets", values = { 0, 1 },
    default = 1, format = OnOff,
    note = "Type ( and the ) comes by itself. Also for [ { and quotes." },
  { key = "matchBrackets", ext = "LuaPad_EditorExtras", group = "Code", label = "Show the other bracket", values = { 0, 1 },
    default = 1, format = OnOff, note = "Shows which brackets belong together." },
  { key = "highlightLine", group = "Code", label = "Light up the line I'm on", values = { 0, 1 },
    default = 1, format = OnOff, note = "Gives the line you are typing on a light background." },
  { key = "undoSteps", group = "Code", label = "Undo steps", values = { 50, 100, 300, 1000 },
    default = 300, note = "How many times you can press Ctrl Z." },
  { key = "watchMax", group = "Code", label = "Most Watch values", values = { 10, 20, 40, 80 },
    default = 40, note = "How many Watch() values you can see at once." },

  { key = "loginDelay", group = "Safety and startup", label = "Start extras after", values = { 0, 2, 5, 10, 30 },
    default = 5, format = Seconds,
    note = "The speed check and the minimap button wait this long after you log in, so your game loads faster." },

  { key = "errorPopup", group = "Safety and startup", label = "Show errors on screen", values = { 0, 1 }, default = 1, format = OnOff,
    get = function() return LP.ErrorPopupEnabled() and 1 or 0 end,
    set = function(v) LuaPadDB.errorPopup = v == 1 end,
    note = "Shows a small message when a snippet has an error. Click it to see where." },
  { key = "errorPopupTime", group = "Safety and startup", label = "How long you see an error", values = { 3, 5, 8, 10, 15, 20, 30, 60 },
    default = 10, unit = " sec",
    get = function() return LP.ErrorPopupTime() end,
    set = function(v) LuaPadDB.errorPopupTime = v end,
    note = "How long the message stays on your screen." },
  { key = "codeFontSize", group = "Code", label = "Code font size", values = { 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20 },
    default = 12, unit = " pt",
    get = function() return LP.CodeEditor.FontSize() end,
    set = function(v) LP.CodeEditor.SetFontSize(v) end,
    note = "Ctrl + mouse wheel in the editor changes it too." },
  { key = "ttsVoice", ext = "LuaPad_Speech", kind = "choice", group = "Looks and sounds", label = "Voice", default = "default",
    choices = Voices,
    get = function() return LuaPadDB.ttsVoice ~= nil and LuaPadDB.ttsVoice or "default" end,
    set = function(v) LuaPadDB.ttsVoice = v ~= "default" and v or nil end,
    note = "The voice that reads your texts. The voices come from your computer." },
  { key = "ttsVolume", ext = "LuaPad_Speech", group = "Looks and sounds", label = "Voice volume", values = { 10, 25, 50, 75, 100 },
    default = 100, unit = "%",
    get = function() return tonumber(LuaPadDB.ttsVolume) or 100 end,
    set = function(v) LuaPadDB.ttsVolume = v ~= 100 and v or nil end,
    note = "How loud the voice is." },
  { key = "testVoice", ext = "LuaPad_Speech", kind = "button", group = "Looks and sounds", label = "Test the voice", button = "Test voice",
    action = function()
      if not LP.Fx.Speak("This is your LuaPad voice.", 0) then
        UIErrorsFrame:AddMessage("LuaPad: the game can't read text out loud here.", 1, 0.42, 0.42)
      end
    end,
    note = "Lets you hear the voice." },
  { key = "toolEvents", kind = "button", group = "Tools", label = "Events", button = "Open",
    action = function() LP.Screen.Show("events") end, note = "Shows live what happens in the game." },
  { key = "toolFind", kind = "button", group = "Tools", label = "Find a name on screen", button = "Start",
    action = function() LP.Window.StartPicker() end, note = "Click on your screen to get a name for your code." },
}

local byKey = {}
for _, def in ipairs(Prefs.LIST) do byKey[def.key] = def end

local function Saved()
  if not LuaPadDB then return nil end
  if type(LuaPadDB.settings) ~= "table" then return nil end
  return LuaPadDB.settings
end

local function Allowed(def, value)
  for _, v in ipairs(def.values) do
    if v == value then return true end
  end
  return false
end

function LP.Setting(key)
  local def = byKey[key]
  if not def then return nil end
  local saved = Saved()
  local value = saved and saved[key]
  if value ~= nil and Allowed(def, value) then return value end
  return def.default
end

function Prefs.Get(key)
  return byKey[key]
end

function Prefs.Value(def)
  if def.get then return def.get() end
  return LP.Setting(def.key)
end

function Prefs.IsChanged(def)
  if def.kind == "button" then return false end
  return Prefs.Value(def) ~= def.default
end

function Prefs.Format(key, value)
  local def = byKey[key]
  if not def then return tostring(value) end
  if value == nil then value = Prefs.Value(def) end
  if def.format then return def.format(value) end
  return tostring(value) .. (def.unit or "")
end

function Prefs.Put(def, value)
  if def.set then
    def.set(value)
    if def.apply then def.apply(value) end
  else
    Prefs.Set(def.key, value)
  end
end

function Prefs.Set(key, value)
  local def = byKey[key]
  if not def or not LuaPadDB or not Allowed(def, value) then return end
  if type(LuaPadDB.settings) ~= "table" then LuaPadDB.settings = {} end
  LuaPadDB.settings[key] = value ~= def.default and value or nil
  if not next(LuaPadDB.settings) then LuaPadDB.settings = nil end
  if def.apply then def.apply(LP.Setting(key)) end
end

function Prefs.ApplyAll()
  if LuaPadDB and LuaPadDB.trashDays ~= nil then
    local old = tonumber(LuaPadDB.trashDays)
    LuaPadDB.trashDays = nil
    if old and Allowed(byKey.trashDays, old) then Prefs.Set("trashDays", old) end
  end
  for _, def in ipairs(Prefs.LIST) do
    if def.apply and not def.set then def.apply(LP.Setting(def.key)) end
  end
end
