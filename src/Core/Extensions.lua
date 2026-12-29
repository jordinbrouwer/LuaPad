local LP = LuaPad

local Ext = {}
LP.Extensions = Ext

Ext.LIST = {
  {
    addon = "LuaPad_CodeAssist", title = "Code help", eager = true,
    desc = "Suggestions and warnings while you type code.",
  },
  {
    addon = "LuaPad_EventSpy", title = "Events", always = true,
    desc = "Shows live what happens in the game.",
  },
  {
    addon = "LuaPad_FramePicker", title = "Find a name on screen", always = true,
    desc = "Click on your screen to get a name for your code.",
  },
  {
    addon = "LuaPad_Sharing", title = "Sharing", early = true, always = true,
    desc = "Links in chat, or send it to your group.",
  },
  {
    addon = "LuaPad_PerfMonitor", title = "Speed check", autoLoad = true,
    desc = "Shows which snippets slow your game down.",
  },
  {
    addon = "LuaPad_Effects", title = "Screen effects", early = true, defaultOn = true,
    desc = "Text, flashes, sounds and glows.",
  },
  {
    addon = "LuaPad_Speech", title = "Speech", early = true, defaultOn = true,
    desc = "Reads your text out loud.",
  },
  {
    addon = "LuaPad_EditorExtras", title = "Easier typing", early = true, always = true,
    desc = "Closes brackets and quotes for you.",
  },
  {
    addon = "LuaPad_Themes", title = "Themes", early = true, always = true,
    desc = "Other colours for LuaPad.",
  },
  {
    addon = "LuaPad_Minimap", title = "Minimap button", early = true,
    desc = "A button on the minimap. You choose what each click does.",
  },
}

local byAddon = {}
for _, e in ipairs(Ext.LIST) do byAddon[e.addon] = e end

-- Each part is in the files of LuaPad, but its code only starts when it is on and needed.
local parts, loaded = {}, {}
function Ext.Add(addon, run)
  parts[addon] = parts[addon] or {}
  table.insert(parts[addon], run)
end

function Ext.Get(addon)
  return byAddon[addon]
end

function Ext.IsLoaded(addon)
  return loaded[addon] == true
end

local GLOBALS = {
  LuaPad_CodeAssist = { "CodeAssist", "Lint" },
  LuaPad_EventSpy = { "EventSpy" },
  LuaPad_FramePicker = { "Inspector" },
  LuaPad_EditorExtras = { "EditorExtras" },
}
local parked = {}

local function Settings()
  LuaPadDB.ext = type(LuaPadDB.ext) == "table" and LuaPadDB.ext or {}
  return LuaPadDB.ext
end

function Ext.IsEnabled(addon)
  if not LuaPadDB then return false end
  if byAddon[addon] and byAddon[addon].always then return true end
  local v = Settings()[addon]
  if v == nil then
    local e = byAddon[addon]
    return e and e.defaultOn and true or false
  end
  return v and true or false
end

local toggles = {}
function Ext.OnToggle(addon, fn)
  toggles[addon] = fn
end

function Ext.SetEnabled(addon, on)
  on = on and true or false
  Settings()[addon] = on
  local keys = GLOBALS[addon] or {}
  if on then
    for key, value in pairs(parked[addon] or {}) do LP[key] = value end
    parked[addon] = nil
    if toggles[addon] then pcall(toggles[addon], true) end
    local e = byAddon[addon]
    local now = not e or e.autoLoad or e.eager or e.early
    if now and not Ext.IsLoaded(addon) then Ext.Load(addon) end
  else
    for _, key in ipairs(keys) do
      if LP[key] ~= nil then
        if key == "CodeAssist" and LP[key].Hide then pcall(LP[key].Hide) end
        parked[addon] = parked[addon] or {}
        parked[addon][key], LP[key] = LP[key], nil
      end
    end
    if toggles[addon] then pcall(toggles[addon], false) end
  end
end

function Ext.Load(addon)
  if not Ext.IsEnabled(addon) then return false end
  if loaded[addon] then return true end
  if not parts[addon] then return false end
  loaded[addon] = true
  -- An error in one file does not stop the files after it.
  for _, run in ipairs(parts[addon]) do xpcall(run, geterrorhandler()) end
  return true
end

Ext.Available = Ext.IsEnabled

-- window: the window is being built, so what only it uses starts too.
function Ext.LoadBackground(window)
  for _, e in ipairs(Ext.LIST) do
    if (e.autoLoad or window and e.eager) and not Ext.IsLoaded(e.addon) and Ext.Available(e.addon) then Ext.Load(e.addon) end
  end
end

function Ext.LoadEarly()
  for _, e in ipairs(Ext.LIST) do
    if e.early and not Ext.IsLoaded(e.addon) and Ext.Available(e.addon) then Ext.Load(e.addon) end
  end
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self)
  self:UnregisterEvent("PLAYER_LOGIN")
  local delay = LP.Setting("loginDelay")
  if delay <= 0 then Ext.LoadBackground() else C_Timer.After(delay, function() Ext.LoadBackground() end) end
end)

function Ext.Use(addon, fn)
  if Ext.Load(addon) then
    fn()
    return true
  end
  return false
end
