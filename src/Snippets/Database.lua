local LP = LuaPad

local addonName = ...

local WELCOME = [==[
-- Welcome to LuaPad!
-- Type or paste your Lua code here. If something is wrong,
-- you see it under the code, with the line it is on.
--
-- You can use these in every snippet:
--   On("EVENT", function(event, ...) end)   when something happens in the game
--   Every(seconds, function() end)          again and again
--   After(seconds, function() end)          once, a bit later
--   Print(...)                              shows text in your chat
--
-- Ctrl+S saves it. The switch at the top right enables it.

On("PLAYER_ENTERING_WORLD", function()
  Print("Hello from LuaPad!")
end)
]==]

LP.TEMPLATE = [==[
-- On("EVENT", function(event, ...) end)  when something happens in the game
-- Every(sec, fn)                         does it again and again
-- After(sec, fn)                         does it once, a bit later
-- Print(...)                             shows text in your chat, only you see it
-- Chat("Pull in 5", "PARTY")             says it in a chat channel
-- Speak("Pull in 5")                     reads the text out loud
-- Store.key = value                      is kept, also after /reload
-- Option("Size", 36, 10, 100)            a number you can change in Settings
-- Option("Spot", "a", { "a", "b" })      a list to pick from
-- Option("Colour", { 1, 0.6, 0.15 })     a colour to pick
-- Option("Key", "SPACE", "key")          a key to press
-- Watch("hp", value)                     see it change in Watch
-- Bind("CTRL-F1", fn)                    does it when you press the key
-- Require("Other snippet")               uses the code of another snippet
-- HookScript(frame, "OnShow", fn)        does more when the game does this
-- Global("Name", value)                  macros and other addons can use it

]==]

local function InitDB()
  LuaPadDB = LuaPadDB or {}
  local db = LuaPadDB
  if type(db.snippets) ~= "table" then
    db.snippets = { { id = 1, name = "Welcome", code = WELCOME, enabled = false } }
    db.nextId = 1
    db.selected = 1
    db.seenVersion = ""
  end
  db.nextId = db.nextId or #db.snippets
  db.backup, db.backupEvery, db.shareLog = nil, nil, nil
  -- These had their own switch once. What was off stays off.
  local ext = type(db.ext) == "table" and db.ext or {}
  if ext.LuaPad_EditorExtras == false or ext.LuaPad_Themes == false then
    db.settings = type(db.settings) == "table" and db.settings or {}
    if ext.LuaPad_EditorExtras == false then db.settings.autoClose, db.settings.matchBrackets = 0, 0 end
    if ext.LuaPad_Themes == false then db.settings.theme = nil end
  end
  ext.LuaPad_EditorExtras, ext.LuaPad_Themes, ext.LuaPad_EventSpy, ext.LuaPad_FramePicker = nil, nil, nil, nil
  LP.Prefs.ApplyAll()
  LP.PurgeTrash(db)
  -- Older versions only had a folder name on each snippet and a separate "collapsed" list.
  for _, s in ipairs(db.snippets) do
    local g = LP.GroupOf(s)
    if g and type(db.collapsed) == "table" and db.collapsed[g.name] then g.collapsed = true end
  end
  db.collapsed = nil
  local seen = {}
  for _, s in ipairs(db.snippets) do
    local key = (s.name or ""):lower()
    if seen[key] then s.name = LP.UniqueName(s.name, s.id) end
    seen[(s.name or ""):lower()] = true
  end
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 ~= addonName then return end
    InitDB()
    boot:UnregisterEvent("ADDON_LOADED")
  else
    boot:UnregisterEvent("PLAYER_LOGIN")
    if LP.Extensions and LP.Extensions.LoadEarly then LP.Extensions.LoadEarly() end
    local key = LP.Setting("safeKey")
    local held = (key == "Shift" and IsShiftKeyDown()) or (key == "Ctrl" and IsControlKeyDown())
      or (key == "Alt" and IsAltKeyDown())
    if held then
      LP.safeMode = true
      C_Timer.After(2, function()
        if LP.Notice then
          LP.Notice("Safe start", key .. " was held, so no snippets were started. /reload starts them normally.", "warn", 12)
        end
      end)
      return
    end
    LP.loginPhase = true
    for _, snippet in ipairs(LuaPadDB.snippets) do
      if snippet.enabled then LP.Run(snippet.id) end
    end
    LP.loginPhase = false
    LP.loaded = true
  end
end)
