local LP = LuaPad
local K = LP.Look
local W = LP.Screen
local F = LP.Fields
local C = LP.Look.C
local UI = LP.UI
local root, search
local cat = "Interface"
-- A name that starts with LuaPad_ is the switch of that part; its settings come right under it.
local SECTIONS = {
  Interface = { { "Look", "theme", "buttonLabels", "simpleMode" },
    { "Window", "windowScale", "windowAlpha", "fadeAway", "lockWindow", "openSide" },
    { "Behaviour", "escapeCloses", "showKeys" },
    { "Minimap button", "LuaPad_Minimap", "minimapLeft", "minimapRight", "minimapMiddle", "minimapShift", "minimapCtrl", "minimapAlt", "minimapReset" } },
  Snippets = { { "Saving", "autoSave", "newOnAtSave", "versionsKept", "trashDays" }, { "Console", "consoleLines" } },
  ["Looks and sounds"] = { { "Screen effects", "LuaPad_Effects", "soundChannel" },
    { "Text on screen", "textSize", "textColor", "textFont", "textOutline", "textDuration", "textFade", "maxTexts", "textTop", "textCenter", "textLower" },
    { "Glow and flash", "flashColor", "flashStrength", "glowColor", "glowThickness", "glowSeconds" },
    { "Speech", "LuaPad_Speech", "ttsVoice", "ttsVolume", "speechRate", "testVoice" } },
  ["Safety and startup"] = { { "Errors", "errorPopup", "errorPopupTime", "errorSound", "autoOffErrors" },
    { "Speed", "LuaPad_PerfMonitor", "heavyMs" }, { "Startup", "safeKey", "loginDelay" } },
  Code = { { "Typing", "tabWidth", "autoClose", "undoSteps" }, { "Showing", "codeFontSize", "highlightLine", "matchBrackets", "watchMax" },
    { "Help", "LuaPad_CodeAssist" }, { "Running", "testFiresEvents" } },
}
local switches
local function Switches()
  if switches then return switches end
  switches = {}
  for group, secs in pairs(SECTIONS) do
    for _, sec in ipairs(secs) do
      for i = 2, #sec do
        local e = LP.Extensions.Get(sec[i])
        if e then switches[#switches + 1] = { key = sec[i], switch = e, group = group, label = e.title, note = e.desc } end
      end
    end
  end
  return switches
end

local function Visible(def)
  if def.ext and LP.Extensions and not LP.Extensions.IsEnabled(def.ext) then return false end
  return true
end

local function Label(def, q)
  local text = def.label or ""
  if q ~= "" then
    local a, b = text:lower():find(q, 1, true)
    if a then text = text:sub(1, a - 1) .. K.Hex("lime") .. text:sub(a, b) .. "|r" .. text:sub(b + 1) end
    text = K.Hex("dim") .. (def.group or "") .. " \194\183|r " .. text
  end
  if not def.switch and LP.Prefs.IsChanged(def) then text = text .. " " .. K.Hex("lime") .. "\226\128\162|r" end
  return text
end

local function SwitchExtension(e, on)
  LP.Extensions.SetEnabled(e.addon, on)
  if LP.Window.ExtensionsChanged then LP.Window.ExtensionsChanged() end
  UI.Refresh()
  if LP.Notice then LP.Notice(e.title, on and "Switched on" or "Switched off", "done", 4) end
end

local function Query() return (search.edit:GetText() or ""):lower() end

local function Spec(def)
  local P = LP.Prefs
  local s = { label = def.label, def = def, help = def.note, width = def.width, caps = Query() == "" and def.keys or nil }
  if def.switch then
    s.kind = "bool"
    s.get = function() return LP.Extensions.IsEnabled(def.key) end
    s.set = function(v) SwitchExtension(def.switch, v) end
    return s
  end
  if def.kind == "button" then
    s.kind, s.text, s.style, s.onClick = "button", def.button or def.label, def.style, function() if def.action then def.action() UI.Refresh() end end
    return s
  end
  s.get = function() return P.Value(def) end
  s.set = function(v) P.Put(def, v) UI.Refresh() end
  if def.kind == "choice" then
    s.kind, s.items, s.select = "choice", def.choices, true
    return s
  end
  local values = def.values or {}
  if #values == 2 and values[1] == 0 and values[2] == 1 then s.kind = "bool"
    s.get = function() return P.Value(def) == 1 end
    s.set = function(v) P.Put(def, v and 1 or 0) UI.Refresh() end
    return s
  end
  local numeric = type(values[1]) == "number"
  if numeric and #values >= 4 and def.key ~= "errorSound" then
    local function index(v) for i, x in ipairs(values) do if x == v then return i end end return 1 end
    s.kind, s.min, s.max, s.step = "slider", 1, #values, 1
    s.onRelease = def.key == "windowScale"
    s.get = function() return index(P.Value(def)) end
    s.set = function(i) P.Put(def, values[math.max(1, math.min(#values, math.floor(i + 0.5)))]) UI.Refresh() end
    s.fmt = function(i) return P.Format(def.key, values[math.max(1, math.min(#values, math.floor(i + 0.5)))]) end
    return s
  end
  local items = {}
  for i, v in ipairs(values) do
    items[i] = { value = v, label = P.Format(def.key, v), tag = def.tag and def.tag(v), swatches = def.swatches and def.swatches(v) }
  end
  s.kind, s.items, s.select = "choice", items, true
  return s
end

local function PageDefs()
  local out = {}
  for _, def in ipairs(LP.Prefs.LIST) do
    if Visible(def) and def.group == cat and def.kind ~= "button" then out[#out + 1] = def end
  end
  return out
end

local function Go(page)
  if page == "export" or page == "import" then return W.Show("import", { settings = page }) end
  cat = page
  search.edit:SetText("")
end

-- nav: with a line between the parts, for the list on the left.
local function Pages(nav)
  local out = {}
  for _, name in ipairs(LP.Prefs.CATEGORIES) do out[#out + 1] = { value = name, label = name } end
  local n, color = W.ProblemCount()
  if nav then out[#out + 1] = { line = true } end
  out[#out + 1] = { value = "Problems", label = "Problems", count = n > 0 and n or nil, color = color }
  out[#out + 1] = { value = "Tools", label = "Tools" }
  if not K.Simple() then
    if nav then out[#out + 1] = { line = true } end
    out[#out + 1] = { value = "export", label = "Export settings", dim = true, tip = "Copy your settings, to use them somewhere else" }
    out[#out + 1] = { value = "import", label = "Import settings", dim = true, tip = "Use the settings of another account" }
  end
  return out
end

local function Narrow() return root:GetWidth() < 480 end
local function Wide() return not Narrow() end
local function Troubles() return cat == "Problems" and Query() == "" end
local function Chosen(page) return page.value == cat and Query() == "" end

local function Changed()
  if Query() ~= "" then return false end
  for _, def in ipairs(PageDefs()) do if LP.Prefs.IsChanged(def) then return true end end
  return false
end
local function ResetPage()
  for _, def in ipairs(PageDefs()) do
    if LP.Prefs.IsChanged(def) then LP.Prefs.Put(def, def.default) end
  end
end

local function Found(def, q)
  if not Visible(def) then return false end
  if q == "" then return def.group == cat end
  return ((def.label or "") .. "\n" .. (def.note or "")):lower():find(q, 1, true) ~= nil
end

-- The settings of this page, or everything you searched for.
local function Form()
  local q, defs, specs, byKey = Query(), {}, {}, {}
  for _, list in ipairs({ Switches(), LP.Prefs.LIST }) do
    for _, def in ipairs(list) do
      if Found(def, q) then defs[#defs + 1] = def byKey[def.key] = def end
    end
  end
  for _, sec in ipairs(q == "" and SECTIONS[cat] or {}) do
    local head = #specs + 1
    for i = 2, #sec do
      local def = byKey[sec[i]]
      if def then
        -- A part's switch is the head of its own section.
        local lead = i == 2 and def.switch ~= nil
        if not specs[head] and not lead then specs[head] = { kind = "note", head = true, text = sec[1] } end
        local s = Spec(def)
        s.head = lead or nil
        specs[#specs + 1], byKey[sec[i]] = s, nil
      end
    end
  end
  for _, def in ipairs(defs) do if byKey[def.key] then specs[#specs + 1] = Spec(def) end end
  local key = cat .. "?" .. q .. "#" .. #specs
  for _, def in ipairs(Switches()) do key = key .. (LP.Extensions.IsEnabled(def.key) and "1" or "0") end
  return key, specs, q ~= "" and 280 or 136
end

local function Dress(form)
  for _, row in ipairs(form.rows) do
    if row.spec.def then row.label:SetText(Label(row.spec.def, Query())) end
    if row.spec.head and row.label then K.Font(row.label, "head", C.ink) end
  end
end

local function IsLine(page) return page.line end
local function IsPage(page) return not page.line end
local LINE_H, navH = 13, K.ITEM_H
-- A little lower when the window is too small for all of them.
local function Nav()
  local list, n, lines = Pages(true), 0, 0
  for _, page in ipairs(list) do if page.line then lines = lines + 1 else n = n + 1 end end
  navH = math.min(K.ITEM_H, math.max(19, (root:GetHeight() - lines * LINE_H) / n))
  return list
end

UI.Page("settings", { title = "Settings", alone = true, ref = function(f) root = f end,
  enter = function(which, find)
    if type(which) == "string" then cat = which search.edit:SetText(find or "") end
    F.changed = UI.Refresh
  end,
  headEnd = { h = K.CTRL_H, padEnd = 6, space = 12,
    UI.Icon { "reset", word = "Reset this page", auto = true, tip = "Put this page back to how it was", show = Changed, onClick = ResetPage },
    UI.Input { w = 150, hint = "Search", ref = function(f) search = f end },
  },
  UI.Select { items = Pages, get = function() return cat end, set = Go, w = 152, show = Narrow },
  UI.Row { grow = true, tall = true, gap = 8,
    UI.Each { w = 144, show = Wide, items = Nav, row = UI.Row { h = function(page) return page.line and LINE_H or navH end, pad = 8, tip = function(page) return page.tip end,
      chosen = Chosen, off = IsLine, onClick = function(page) Go(page.value) end,
      UI.Line { grow = true, x = -8, show = IsLine },
      UI.Text { function(page) return page.label end, show = IsPage,
        color = function(page) return Chosen(page) and C.lime or page.dim and C.dim or C.ink end },
      UI.Space { grow = true, show = IsPage },
      UI.Text { function(page) return page.count end, color = function(page) return page.color or C.red end },
      UI.Space { w = 8, show = IsPage },
    } },
    UI.Line { gap = 8, show = Wide },
    UI.Scroll { grow = true, gap = 15, key = function() return cat end,
      W.ProblemsPage(Troubles),
      UI.Form { form = Form, dress = Dress, show = function() return not Troubles() end },
    },
  },
})
