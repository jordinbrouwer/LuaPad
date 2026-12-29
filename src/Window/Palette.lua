local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen

local pal, panel, box, none, keys
local found = {}

local ACTIONS = {
  { "New snippet", function() W.Show("new") end },
  { "New snippet with your own code", function() local s = LP.New("code") LP.SelectSnippet(s.id) end },
  { "Events", function() W.Show("events") end, "LuaPad_EventSpy" },
  { "Trash", function() W.Show("trash") end },
  { "Import", function() W.Show("import") end },
  { "Export everything", function() W.Show("import", "export") end },
  { "Settings", function() W.Show("settings") end },
  { "Problems", function() W.Show("settings", "Problems") end },
  { "New group", function() W.NewGroup() end },
  { "Find a name on screen", function() LP.Window.StartPicker() end, "LuaPad_FramePicker" },
  { "Keys", function() W.ShowKeys() end },
}

local function Score(text, q)
  local at = (text or ""):lower():find(q, 1, true)
  return at and (at == 1 and 1 or 2) or nil
end

function W.PaletteFind(q)
  q = strtrim((q or ""):lower())
  local out = {}
  if q == "" then
    for _, id in ipairs(LuaPadDB.recent2 or {}) do
      local s = #out < 4 and LP.Get(id)
      if s then out[#out + 1] = { label = s.name, icon = s.icon, tag = "Recent", run = function() LP.SelectSnippet(id) end } end
    end
    for _, a in ipairs({ ACTIONS[1], ACTIONS[2], ACTIONS[7] }) do out[#out + 1] = { label = a[1], tag = "Action", run = a[2] } end
    found = out
    return out
  end
  local function add(score, it) if score then it.score, it.n = score, #out out[#out + 1] = it end end
  for _, s in ipairs(LuaPadDB.snippets) do
    add(Score(s.name, q), { label = s.name, icon = s.icon, tag = s.mode == "simple" and "Snippet" or "Own code",
      run = function() LP.SelectSnippet(s.id) end })
  end
  for _, a in ipairs(ACTIONS) do
    if not a[3] or LP.Extensions.Available(a[3]) then add(Score(a[1], q), { label = a[1], tag = "Action", run = a[2] }) end
  end
  for _, def in ipairs(LP.Prefs and LP.Prefs.LIST or {}) do
    if def.label and def.kind ~= "button" and (not def.ext or LP.Extensions.IsEnabled(def.ext)) then
      add(Score(def.label, q), { label = (def.group or "") .. " \194\183 " .. def.label, tag = "Setting",
        run = function() W.Show("settings", def.group, def.label) end })
    end
  end
  table.sort(out, function(a, b) if a.score ~= b.score then return a.score < b.score end return a.n < b.n end)
  found = out
  return out
end

local ROWS, WIDE = 7, 440
local rows, sel = {}, 1

local function Close() if pal then pal:Hide() end end

local function Run(i)
  local it = found[i or sel]
  Close()
  if it then it.run() end
end

local function Select(i)
  sel = i
  for n, r in ipairs(rows) do
    r:Choose(n == i)
    local c = n == i and C.lime or C.ink
    r.text:SetTextColor(c[1], c[2], c[3])
  end
end

local function Row(i)
  local r = CreateFrame("Button", nil, panel)
  r:SetHeight(K.ITEM_H)
  r:SetPoint("TOPLEFT", 7, -K.CTRL_H - 13 - (i - 1) * K.ITEM_H)
  r:SetPoint("RIGHT", -7, 0)
  K.RowFill(r, true)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(16, 16)
  r.icon:SetPoint("LEFT", 9, 0)
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.text = K.Text(r, "")
  r.tag = K.Text(r, "", "body", C.dim)
  r.tag:SetPoint("RIGHT", -10, 0)
  r:SetScript("OnEnter", function() Select(i) end)
  r:SetScript("OnClick", function() Run(i) end)
  return r
end

-- Under the list of results: which key does what, as far as it fits.
local function BuildKeys()
  local keys = CreateFrame("Frame", nil, panel)
  keys:SetPoint("BOTTOMLEFT", 1, 0) keys:SetPoint("BOTTOMRIGHT", -1, 0)
  keys:SetHeight(32)
  K.TopLine(keys, C.line)
  local x = 14
  for _, it in ipairs({ { "\226\134\145 \226\134\147", "choose" }, { "Enter", "open" }, { "Esc", "close" } }) do
    local group = CreateFrame("Frame", nil, keys)
    local key = K.KeyCap(group, it[1])
    key:SetPoint("LEFT")
    local word = K.Text(group, it[2], "body", C.dim)
    word:SetPoint("LEFT", key, "RIGHT", 6, 0)
    group:SetSize(key:GetWidth() + 6 + math.ceil(word:GetStringWidth()), 18)
    group:SetPoint("LEFT", x, 0)
    x = x + group:GetWidth() + 14
    group.right = x
    keys[#keys + 1] = group
  end
  return keys
end

local function Fill()
  if not pal:IsShown() then return end
  local text = box.edit:GetText() or ""
  local slim = W.Mode() == "slim"
  local w = slim and W.ListWidth() or math.min(WIDE, W.frame:GetWidth() - 24)
  W.PaletteFind(text)
  local n = math.min(ROWS, #found)
  box.hint:SetText(slim and "Search everything" or "Search snippets, settings and actions")
  box.hint:SetShown(text == "")
  for i = 1, ROWS do
    local it, r = found[i], rows[i] or Row(i)
    rows[i] = r
    r:SetShown(it ~= nil)
    if it then
      r.icon:SetShown(it.icon ~= nil)
      if it.icon then r.icon:SetTexture(it.icon) end
      r.tag:SetText(slim and "" or it.tag)
      r.text:SetText(it.label)
      r.text:ClearAllPoints()
      r.text:SetPoint("LEFT", it.icon and 32 or 11, 0)
      r.text:SetPoint("RIGHT", r.tag, "LEFT", -8, 0)
    end
  end
  none:SetShown(n == 0)
  for _, g in ipairs(keys) do g:SetShown(g.right <= w) end
  panel:SetSize(w, K.CTRL_H + 19 + math.max(1, n) * K.ITEM_H + 32)
  Select(1)
end

local function Build()
  pal = CreateFrame("Frame", nil, W.frame)
  pal:SetAllPoints(W.frame)
  pal:SetFrameLevel(W.frame:GetFrameLevel() + 60)
  pal:EnableMouse(true)
  pal.shade = K.Shade(pal)
  pal:SetScript("OnMouseDown", Close)
  panel = CreateFrame("Frame", nil, pal)
  panel:SetPoint("TOP", pal, "TOP", 0, -10)
  panel:SetClampedToScreen(true)
  panel:EnableMouse(true)
  K.Plate(panel, K.R_PANEL, C.field, C.line)
  box = K.Input(panel, 100, function() return "" end, function() end)
  box:SetPoint("TOPLEFT", 7, -7) box:SetPoint("TOPRIGHT", -7, -7)
  box.edit:SetPoint("TOPLEFT", 30, 0)
  box.hint:SetPoint("LEFT", 30, 0) box.hint:SetPoint("RIGHT", -8, 0)
  K.LineIcon(box, "search", 14):SetPoint("LEFT", 9, 0)
  box.edit:SetScript("OnTextChanged", Fill)
  box.edit:HookScript("OnEscapePressed", Close)
  box.edit:SetScript("OnEnterPressed", function() Run() end)
  box.edit:SetScript("OnArrowPressed", function(_, key)
    local n = math.min(ROWS, #found)
    if n > 0 and (key == "UP" or key == "DOWN") then Select((sel - 1 + (key == "UP" and -1 or 1)) % n + 1) end
  end)
  none = K.Text(panel, "Nothing found", "body", C.dim)
  none:SetPoint("TOPLEFT", 18, -K.CTRL_H - 21)
  keys = BuildKeys()
  pal:SetScript("OnSizeChanged", Fill)
  pal:Hide()
  K.OnEscape(pal, Close)
  K.Focus.Modal(pal)
end

function W.Palette(text)
  if W.Fighting(function() W.Palette(text) end) then return end
  W.Build()
  W.frame:Show()
  K.CloseMenu()
  if not pal then Build() end
  pal:Show()
  box.edit:SetText(text or "")
  box.edit:SetFocus()
  Fill()
end
