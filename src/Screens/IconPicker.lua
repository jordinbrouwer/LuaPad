local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local B = LP.Builder
local List = LP.List

local Picker = {}
LP.IconPicker = Picker
local Plain = LP.Util.Plain
local COLS, CELL, MAX = 8, 36, 400
local LAST_SPELL, PER_FRAME, GEAR = 1500000, 2000, 136243 -- the gear is on spells without a picture of their own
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

-- The game can't search spells by a part of the name, so go past all of them once, a few every frame while this is open.
local names, icons, last, at = {}, {}, {}, 0

local function Scan()
  for id = at + 1, at + PER_FRAME do
    if C_Spell.DoesSpellExist(id) then
      local name, icon = Plain(C_Spell.GetSpellName(id)), Plain((C_Spell.GetSpellTexture(id)))
      if name and name ~= "" and icon and icon ~= GEAR and last[icon] ~= name then
        last[icon] = name
        names[#names + 1], icons[#icons + 1] = name, icon
      end
    end
  end
  at = at + PER_FRAME
end

local function Scanning() return at < LAST_SPELL and C_Spell ~= nil and C_Spell.DoesSpellExist ~= nil end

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
  local inside = {}
  for i, name in ipairs(names) do
    local from = name:lower():find(low, 1, true)
    if from == 1 then Add(icons[i], name) elseif from then inside[#inside + 1] = i end
  end
  for _, i in ipairs(inside) do Add(icons[i], names[i]) end
  return out
end

function Picker.Fill(text)
  text = strtrim(text or "")
  shown = (#text > 1 or tonumber(text)) and Search(text) or All()
  f.none:SetShown(#shown == 0)
  f.none:SetText(shown == all and "Type the name of a spell to find its icon." or Scanning() and "Searching all spells..." or "Nothing found. Try another word.")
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
    function b:Paint() self.plate:SetColors(nil, (self.over or self.on) and C.lime or C.line) end
    K.Hover(b, function(self) self.over = true self:Paint() end, function(self) self.over = false self:Paint() end)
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
      b:Paint()
    end
  end
end

local function Under()
  if not f.grid:IsMouseOver() then return end
  for _, row in ipairs(f.grid.rows) do
    if row:IsShown() and row:IsMouseOver() then
      for _, b in ipairs(row.cells) do if b:IsShown() and b:IsMouseOver() then return b end end
    end
  end
end

-- Looks every frame: the game sends no OnEnter when a cell under the mouse gets another icon.
local cell, item
local function Follow()
  local b = Under()
  if b == cell and (b and b.item) == item then return end
  if cell then
    cell.over = false
    cell:Paint()
    LP.Tooltip.Hide(cell)
  end
  cell, item = b, b and b.item
  if b then
    b.over = true
    b:Paint()
    b:ShowTip()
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
  f.grid:SetScript("OnUpdate", Follow)
  f.none = K.Text(f, "", "body", C.dim)
  f.none:SetPoint("TOPLEFT", 14, -100)
  local wait = 0
  f:SetScript("OnUpdate", function(self, elapsed)
    if Scanning() then Scan() end
    wait = wait + elapsed
    if wait < 0.5 and Scanning() then return end
    if #shown > 0 and self.grid:IsMouseOver() then return end -- or the icon you are about to click moves away
    wait = 0
    if shown ~= all and #shown < MAX then Picker.Fill(self.search.edit:GetText()) end
    if not Scanning() then self:SetScript("OnUpdate", nil) end
  end)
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
