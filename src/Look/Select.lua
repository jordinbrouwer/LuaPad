local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
function K.Boxed(f)
  f.plate = K.Plate(f, K.R, C.field, C.line)
  return f
end

local lastSound
function K.PreviewSound(id)
  id = tonumber(id)
  if not (id and PlaySound) then return end
  if lastSound and StopSound then pcall(StopSound, lastSound) end
  local ok, _, handle = pcall(PlaySound, id, LP.Setting and LP.Setting("soundChannel") or "Master")
  lastSound = ok and handle or nil
end

function K.Select(parent, items, get, set, width, preview)
  local b = K.Boxed(CreateFrame("Button", nil, parent))
  b:SetHeight(K.CTRL_H)
  b.label = K.Text(b, "")
  b.label:SetPoint("LEFT", 10, 0)
  b.sw = K.Swatches(b, 4)
  b.sw:SetPoint("LEFT", 10, 0)
  b.sw:Hide()
  b.arrow = K.Glyph(b, "down", C.dim)
  b.arrow:SetPoint("RIGHT", -10, -1)
  local function list() return type(items) == "function" and items() or items end
  function b:Refresh()
    local v, text, sw = get(), nil, nil
    for _, it in ipairs(list()) do if it.value == v then text, sw = it.label, it.swatches end end
    if v == nil and not text then text = "Choose\226\128\166" self.empty = true else self.empty = nil end
    self.label:SetText(text or tostring(v))
    local c = self.empty and C.dim or C.ink
    self.label:SetTextColor(c[1], c[2], c[3], 1)
    self.sw:SetShown(sw ~= nil)
    if sw then self.sw:SetColors(sw) end
    local lx = sw and 10 + self.sw:GetWidth() + 8 or 10
    self.label:ClearAllPoints()
    self.label:SetPoint("LEFT", lx, 0)
    self.label:SetWidth(0)
    local w = math.max(width or 80, math.ceil(self.label:GetStringWidth()) + lx + 28)
    w = math.min(w, self.room or math.max(width or 0, 260))
    self:SetWidth(w)
    self.label:SetWidth(w - lx - 24)
  end
  function b:Fit(room) self.room = room self:Refresh() end
  b:SetScript("OnClick", function(self)
    local out = {}
    for _, it in ipairs(list()) do
      out[#out + 1] = { text = it.label, on = it.value == get(), swatches = it.swatches, tag = it.tag, onClick = function() set(it.value) self:Refresh() end,
        preview = preview and tonumber(it.value) and function() preview(it.value) end or nil }
    end
    K.Menu(self, out, self:GetWidth())
  end)
  K.Hover(b, function(self) self.plate:SetColors(C.itemOn, C.hotEdge) end, function(self) self.plate:SetColors(C.field, C.line) end)
  b:Refresh()
  return b
end

function K.MultiSelect(parent, items, isOn, toggle, width)
  local b
  local function list() return type(items) == "function" and items() or items end
  b = K.Select(parent, {}, function() end, function() end, width or 220)
  local function words()
    local on = {}
    for _, it in ipairs(list()) do if isOn(it.value) then on[#on + 1] = it.label end end
    return #on == 0 and "Any" or table.concat(on, ", "), #on == 0
  end
  function b:Refresh()
    local text, none = words()
    local c = none and C.dim or C.ink
    self.label:SetText(text)
    self.label:SetTextColor(c[1], c[2], c[3], 1)
    local w = math.min(width or 220, self.room or 1e4)
    self:SetWidth(w)
    self.label:SetWidth(w - 34)
  end
  b:SetScript("OnClick", function(self)
    K.Menu(self, function()
      local out = {}
      for _, it in ipairs(list()) do
        local on = isOn(it.value) and true or false
        out[#out + 1] = { text = it.label, on = on, icon = on and "check" or "blank", keep = true, onClick = function() toggle(it.value) self:Refresh() end }
      end
      return out
    end, self:GetWidth())
  end)
  b:Refresh()
  return b
end
