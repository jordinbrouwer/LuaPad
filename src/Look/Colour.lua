local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local function SameColour(a, b)
  for i = 1, 3 do if math.abs((a[i] or 0) - (b[i] or 0)) > 0.004 then return false end end
  return true
end
function K.RememberColour(c)
  if not (LuaPadDB and c) then return end
  local list = LuaPadDB.recentColors or {}
  for i = #list, 1, -1 do if SameColour(list[i], c) then table.remove(list, i) end end
  table.insert(list, 1, { c[1], c[2], c[3], c[4] or 1 })
  while #list > 6 do table.remove(list) end
  LuaPadDB.recentColors = list
end

local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE",
  "WARLOCK", "MONK", "DRUID", "DEMONHUNTER", "EVOKER" }
local function ClassColours()
  local out = {}
  local all = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS) or {}
  for _, k in ipairs(CLASS_ORDER) do
    local c = all[k]
    if c and c.r then out[#out + 1] = { c.r, c.g, c.b, 1 } end
  end
  return out
end

local pal
local function Palette(owner, pick, more)
  if not pal then
    pal = CreateFrame("Frame", nil, UIParent)
    pal:SetFrameStrata("FULLSCREEN_DIALOG")
    pal:EnableMouse(true)
    pal.plate = K.Plate(pal, K.R_PANEL, C.field, C.line)
    pal.heads = { K.Text(pal, "Recent", "body", C.dim), K.Text(pal, "Class", "body", C.dim) }
    pal.more = K.Button(pal, "More colours...", function() pal:Hide() if pal.onMore then pal.onMore() end end, "quiet")
    pal.cells = {}
    pal:Hide()
    K.OnEscape(pal, pal.Hide)
    K.Focus.Modal(pal)
    K.CloseOutside(pal)
  end
  if pal:IsShown() and pal.anchor == owner.more then pal:Hide() return end
  pal.anchor, pal.onMore = owner.more, more
  local rows = { LuaPadDB and LuaPadDB.recentColors or {}, ClassColours() }
  local n, y, w = 0, -8, 168
  for r = 1, 2 do
    local head, list = pal.heads[r], rows[r]
    head:SetShown(#list > 0)
    if #list > 0 then
      head:ClearAllPoints()
      head:SetPoint("TOPLEFT", 10, y)
      y = y - 16
      for i, c in ipairs(list) do
        n = n + 1
        local cell = pal.cells[n]
        if not cell then
          cell = CreateFrame("Button", nil, pal)
          cell:SetSize(16, 16)
          cell.plate = K.Plate(cell, 8, C.ink, C.black, "ARTWORK")
          cell:SetScript("OnClick", function(self) pal:Hide() if pal.pick then pal.pick(self.c) end end)
          pal.cells[n] = cell
        end
        cell.c = c
        cell.plate:SetColors(c, C.black)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", 10 + ((i - 1) % 7) * 21, y - math.floor((i - 1) / 7) * 21)
        cell:Show()
      end
      y = y - math.ceil(#list / 7) * 21 - 4
    end
  end
  for i = n + 1, #pal.cells do pal.cells[i]:Hide() end
  pal.pick = pick
  pal.more:ClearAllPoints()
  pal.more:SetPoint("TOPLEFT", 6, y)
  y = y - K.CTRL_H - 6
  pal:SetSize(w, -y)
  pal:SetScale(K.WindowScale())
  K.Place(pal, owner)
  pal:Show()
end
K.Palette = Palette

local picking
local function Pick(r, g, bl, a, apply)
  if not ColorPickerFrame then return end
  if not picking then
    picking = {}
    ColorPickerFrame:HookScript("OnHide", function()
      if picking.last then K.RememberColour(picking.last) end
      picking.last = nil
    end)
  end
  local function take(restore)
    local c = apply(restore)
    picking.last = (not restore) and c or nil
  end
  if ColorPickerFrame.SetupColorPickerAndShow then
    ColorPickerFrame:SetupColorPickerAndShow({ r = r, g = g, b = bl, opacity = a, hasOpacity = true,
      swatchFunc = function() take() end, opacityFunc = function() take() end,
      cancelFunc = function() take({ r, g, bl, a }) end })
  else
    ColorPickerFrame.func, ColorPickerFrame.opacityFunc = function() take() end, function() take() end
    ColorPickerFrame.cancelFunc = function() take({ r, g, bl, a }) end
    ColorPickerFrame.hasOpacity, ColorPickerFrame.opacity = true, 1 - a
    ColorPickerFrame:SetColorRGB(r, g, bl)
    ColorPickerFrame:Hide()
    ColorPickerFrame:Show()
  end
end

function K.Swatch(parent, value, set)
  -- Older colours are saved as a name.
  local function get() local c = value() return type(c) == "string" and LP.Fx.RGB(c) or c end
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(15, 15)
  b.plate = K.Plate(b, 7, C.ink, C.black, "ARTWORK")
  function b:Refresh()
    local c = get() or { 1, 1, 1, 1 }
    self.plate:SetColors(c, C.black)
  end
  b:SetScript("OnClick", function(self)
    local c = get() or { 1, 1, 1, 1 }
    local r, g, bl, a = c[1], c[2], c[3], c[4] or 1
    Pick(r, g, bl, a, function(restore)
      local nr, ng, nb, na
      if restore then nr, ng, nb, na = unpack(restore)
      else
        nr, ng, nb = ColorPickerFrame:GetColorRGB()
        na = (ColorPickerFrame.GetColorAlpha and ColorPickerFrame:GetColorAlpha()) or (OpacitySliderFrame and 1 - OpacitySliderFrame:GetValue()) or a
      end
      local c = { nr, ng, nb, na }
      set(c)
      self:Refresh()
      return c
    end)
  end)
  b.more = CreateFrame("Button", nil, b)
  b.more:SetSize(14, 15)
  b.more:SetPoint("LEFT", b, "RIGHT", 3, 0)
  b.more.glyph = K.Glyph(b.more, "down", C.dim)
  b.more.glyph:SetPoint("CENTER", 0, -1)
  K.Tip(b.more, "Recent and class colours")
  b.more:SetScript("OnClick", function()
    Palette(b, function(c)
      local keep = get() or {}
      local nc = { c[1], c[2], c[3], keep[4] or c[4] or 1 }
      set(nc)
      K.RememberColour(nc)
      b:Refresh()
    end, function() b:Click() end)
  end)
  b:Refresh()
  return b
end
