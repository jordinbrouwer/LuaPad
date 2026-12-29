local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local B = LP.Builder
local List = LP.List

local Picker = {}
LP.IconPicker = Picker
local COLS, CELL, MAX = 8, 36, 80
local f, all, shown, now

local function Set(s, icon)
  if LP.Get(s.id) ~= s then return end
  if s.mode ~= "simple" then
    s.icon = icon
    return LP.App.Refresh()
  end
  local cfg = B.EnsureCfg(s)
  local d = cfg.display.icon
  d.source, d.texture = icon and "fixed" or "trigger", icon or B.DefaultCfg(cfg.kind).display.icon.texture
  LP.Canvas.PutBack(s, cfg)
  W.RefreshList()
end

local function All()
  if all then return all end
  all = {}
  for _, get in ipairs({ GetMacroIcons or false, GetMacroItemIcons or false }) do
    local list = {}
    local ok, got = pcall(get or error, list)
    for _, icon in ipairs(ok and type(got) == "table" and got or list) do all[#all + 1] = { icon = icon } end
  end
  return all
end

local function Search(text)
  local out, seen = {}, {}
  local function Add(icon, name)
    if not icon or icon == List.NO_ICON or seen[icon] or #out >= MAX then return end
    seen[icon] = true
    out[#out + 1] = { icon = icon, name = name }
  end
  local id, low = tonumber(text), text:lower()
  if id then Add(id) end
  for _, kind in ipairs({ "aura", "spell", "item" }) do
    for _, r in ipairs(LP.Aura.Search(kind, text, MAX)) do Add(r.icon, r.label or r.name) end
  end
  for name, ids in pairs(LuaPadDB.auraIds or {}) do
    if name:find(low, 1, true) then
      for known in pairs(ids) do
        local real, icon = LP.Aura.Triggers.SpellInfo(known)
        Add(icon, real)
      end
    end
  end
  return out
end

function Picker.Fill(text)
  text = strtrim(text or "")
  shown = (#text > 1 or tonumber(text)) and Search(text) or All()
  f.none:SetShown(#shown == 0)
  f.none:SetText(shown == all and "Type the name of a spell to find its icon." or "Nothing found. Try the whole name of the spell.")
  f.grid:SetCount(math.ceil(#shown / COLS), text)
end

local function Row(parent)
  local row = CreateFrame("Frame", nil, parent)
  row.cells = {}
  for i = 1, COLS do
    local b = CreateFrame("Button", nil, row)
    b:SetSize(CELL - 6, CELL - 6)
    b:SetPoint("TOPLEFT", (i - 1) * CELL + 1, -1)
    b.plate = K.Plate(b, 4, C.field, C.line)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2) b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    function b:Paint(hot) self.plate:SetColors(nil, (hot or self.on) and C.lime or C.line) end
    K.Hover(b, function(self) self:Paint(true) end, function(self) self:Paint(false) end)
    K.Tip(b, function() return b.item and b.item.name end)
    b:SetScript("OnClick", function(self) f:Hide() Set(f.s, self.item.icon) end)
    row.cells[i] = b
  end
  return row
end

local function FillRow(row, n)
  for i, b in ipairs(row.cells) do
    local item = shown[(n - 1) * COLS + i]
    b:SetShown(item ~= nil)
    if item then
      b.item = item
      local icon = LP.IconPath(item.icon)
      b.icon:SetTexture(icon)
      b.on = now ~= nil and icon == now
      b:Paint(b:IsMouseOver())
    end
  end
end

local function Build()
  f = CreateFrame("Frame", nil, W.frame)
  Picker.frame = f
  f:Hide()
  f:SetSize(COLS * CELL + K.BAR + 24, 320)
  f:SetFrameStrata("DIALOG")
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  K.OnEscape(f, f.Hide)
  K.CloseOutside(f)
  K.Focus.Modal(f)
  K.Plate(f, K.R_PANEL, C.field, C.line)
  f.search = K.Input(f, COLS * CELL - 6, function() return f.text end, function(v) f.text = v end, false, "Search a spell, or type a number")
  f.search:SetPoint("TOPLEFT", 12, -12)
  f.search.edit:HookScript("OnTextChanged", function(self, user) if user then Picker.Fill(self:GetText()) end end)
  f.auto = CreateFrame("Button", nil, f)
  f.auto:SetPoint("TOPLEFT", 8, -46) f.auto:SetSize(COLS * CELL + 2, 40)
  K.RowFill(f.auto)
  f.auto.icon = f.auto:CreateTexture(nil, "ARTWORK")
  f.auto.icon:SetSize(24, 24) f.auto.icon:SetPoint("LEFT", 6, 0)
  f.auto.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.auto.text = K.Text(f.auto, "Automatic")
  f.auto.sub = K.Text(f.auto, "", "body", C.dim)
  f.auto:SetScript("OnClick", function() f:Hide() Set(f.s, nil) end)
  f.grid = K.Rows(f, CELL, Row, FillRow)
  f.grid:SetPoint("TOPLEFT", 12, -94) f.grid:SetPoint("BOTTOMRIGHT", -12 - K.BAR, 10)
  f.none = K.Text(f, "", "body", C.dim)
  f.none:SetPoint("TOPLEFT", 14, -100)
end

function Picker.Open(anchor, s)
  if not f then Build() end
  if f:IsShown() and f.anchor == anchor then f:Hide() return end
  f.anchor, f.s, f.text = anchor, s, ""
  now = List.OwnIcon(s)
  local auto, name = List.AutoIcon(s)
  f.auto.icon:SetShown(auto ~= nil)
  if auto then f.auto.icon:SetTexture(auto) end
  f.auto.text:ClearAllPoints() f.auto.text:SetPoint("TOPLEFT", auto and 38 or 6, -5)
  f.auto.sub:ClearAllPoints() f.auto.sub:SetPoint("TOPLEFT", auto and 38 or 6, -21)
  f.auto.sub:SetText(name or auto and "The icon it was made with" or "No icon of its own")
  f.auto:Choose(now == nil)
  f:Show()
  K.Place(f, anchor)
  f.search.edit:SetText("")
  Picker.Fill("")
end

function Picker.Button(parent, get)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(24, 24)
  List.BuildThumb(b)
  b.thumb:SetAllPoints()
  b.thumb:EnableMouse(false)
  K.Tip(b, "Change the icon")
  b:SetScript("OnClick", function(self) LP.Tooltip.Hide(self) Picker.Open(self, get()) end)
  function b:Refresh() List.DrawThumb(self, get()) end
  return b
end
