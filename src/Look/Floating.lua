local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
function K.WindowScale() local W = LP.Screen return W and W.frame and W.frame:GetScale() or 1 end

local function Edges(f)
  local l, b, w, h = f:GetRect()
  if not l then return nil end
  local s = f:GetEffectiveScale()
  return l * s, (l + w) * s, (b + h) * s, b * s
end

function K.Place(f, anchor, how)
  local l, r, t, b = Edges(anchor)
  f:ClearAllPoints()
  if not l then f:SetPoint("CENTER") return end
  local s, us = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
  local sw, sh = UIParent:GetWidth() * us, UIParent:GetHeight() * us
  local w, h, gap = f:GetWidth() * s, f:GetHeight() * s, 4 * s
  local x, y = how == "right" and r - w or l
  if how == "side" then
    x, y = r + gap, t + 5 * s
    if x + w > sw then x = l - gap - w end
  else
    local below, above = b - gap - h >= 0, t + gap + h <= sh
    local up = (how == "above" and (above or not below)) or (not below and (above or sh - t > b))
    y = up and t + gap + h or b - gap
  end
  x = math.max(4, math.min(sw - w - 4, x))
  y = math.max(h + 4, math.min(sh - 4, y))
  f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
end

function K.RoomAt(anchor)
  local s, us = K.WindowScale() * UIParent:GetEffectiveScale(), UIParent:GetEffectiveScale()
  local sh = UIParent:GetHeight() * us
  local _, _, t, b = Edges(anchor)
  return (t and math.max(b, sh - t) or sh) / s - 12
end

-- Combat locks which keys a frame keeps. So just before it starts, every key goes back to the game.
local keyFrames = {}
local watch = CreateFrame("Frame")
watch:RegisterEvent("PLAYER_REGEN_DISABLED")
watch:RegisterEvent("PLAYER_REGEN_ENABLED")
watch:SetScript("OnEvent", function(_, event)
  for f, listen in pairs(keyFrames) do
    if event == "PLAYER_REGEN_DISABLED" then
      if f.SetPropagateKeyboardInput then f:SetPropagateKeyboardInput(true) end
      f:EnableKeyboard(false)
    elseif f:IsShown() then listen(f) end
  end
end)

-- In combat keys can't be kept from the game: then f does not listen.
-- keys(f, key) may handle more keys: it returns true for a key it used.
function K.OnEscape(f, close, keys)
  if not f.EnableKeyboard then return end
  local function Listen(self)
    local free = not (InCombatLockdown and InCombatLockdown())
    self:EnableKeyboard(free)
    if free and self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(true) end
  end
  f:HookScript("OnShow", Listen)
  keyFrames[f] = Listen
  f:SetScript("OnKeyDown", function(self, key)
    if InCombatLockdown and InCombatLockdown() then return end
    local used = key == "ESCAPE" or keys and keys(self, key) == true
    if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(not used) end
    if key == "ESCAPE" then close(self) end
  end)
  if f:IsShown() then Listen(f) end
end

-- Over the whole screen while you pick something: it takes the clicks, so the game does nothing with them, and lets hovering through.
-- Never there in combat, where you need your clicks.
function K.ClickShield()
  local f = CreateFrame("Frame", nil, UIParent)
  f:Hide()
  f:SetAllPoints(UIParent)
  f:SetFrameStrata("FULLSCREEN_DIALOG")
  f:SetFrameLevel(9000)
  f:EnableMouse(true)
  f:SetMouseMotionEnabled(false)
  f:SetScript("OnShow", function(self) if InCombatLockdown() then self:Hide() end end)
  f:RegisterEvent("PLAYER_REGEN_DISABLED")
  f:SetScript("OnEvent", f.Hide)
  return f
end

function K.CloseOutside(f, alsoInside)
  f:RegisterEvent("GLOBAL_MOUSE_DOWN")
  f:SetScript("OnEvent", function(self)
    if self:IsShown() and not self:IsMouseOver() and not (self.anchor and self.anchor:IsMouseOver())
      and not (alsoInside and alsoInside()) then self:Hide() end
  end)
end

-- Next to the mouse while you drag more than one thing. Nil takes it away.
local chip
function K.DragChip(text)
  if not text then if chip then chip:Hide() end return end
  if not chip then
    chip = CreateFrame("Frame", nil, UIParent)
    chip:SetFrameStrata("TOOLTIP")
    K.Plate(chip, 6, K.C.itemOn, K.C.lime)
    chip.text = K.Text(chip, "", "body", K.C.lime)
    chip.text:SetPoint("CENTER")
  end
  chip.text:SetText(text)
  chip:SetSize(math.ceil(chip.text:GetStringWidth()) + 18, 24)
  local x, y = GetCursorPosition()
  local scale = chip:GetEffectiveScale()
  chip:ClearAllPoints()
  chip:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x / scale + 14, y / scale - 14)
  chip:Show()
end

local MODS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, LMETA = true, RMETA = true }

function K.KeyName(key)
  if type(key) ~= "string" or key == "" then return "No key" end
  local out = {}
  for _, mod in ipairs({ "ALT", "CTRL", "SHIFT", "META" }) do
    if key:sub(1, #mod + 1) == mod .. "-" and #key > #mod + 1 then
      out[#out + 1] = mod:sub(1, 1) .. mod:sub(2):lower()
      key = key:sub(#mod + 2)
    end
  end
  out[#out + 1] = key:sub(1, 1) .. key:sub(2):lower()
  return table.concat(out, " + ")
end

-- A picture of a key.
function K.KeyCap(parent, text)
  local key = CreateFrame("Frame", nil, parent)
  key.plate = K.Plate(key, 5, C.itemOn, C.line)
  key.text = K.Text(key, text, "body", C.dim)
  key.text:SetPoint("CENTER")
  key:SetSize(math.ceil(key.text:GetStringWidth()) + 12, 18)
  return key
end

-- Keys next to each other. A part that starts with a small letter is a word, the rest is a key.
function K.KeyCaps(parent, text)
  local caps, x = CreateFrame("Frame", nil, parent), 0
  for part in text:gmatch("%S+") do
    local it, w
    if part:find("^%l") then
      it = K.Text(caps, part, "body", C.dim)
      w = math.ceil(it:GetStringWidth())
    else
      it = K.KeyCap(caps, part)
      K.Font(it.text, "code", C.ink)
      it.text:SetPoint("CENTER", 0, 0.5)
      it.plate:SetColors(nil, C.hotEdge)
      it.plate.fill.BOTTOMLEFT:SetPoint("BOTTOMLEFT", 1, 2)
      it.plate.fill.BOTTOMRIGHT:SetPoint("BOTTOMRIGHT", -1, 2)
      w = math.max(18, math.ceil(it.text:GetStringWidth()) + 10)
      it:SetSize(w, 17)
    end
    it:SetPoint("LEFT", x, 0)
    x = x + w + 3
  end
  caps:SetSize(x - 3, 17)
  return caps
end

-- Click, then press a key. Escape stops, a right click sets no key.
function K.KeyButton(parent, get, set)
  local b
  local function Stop()
    b.listening = nil
    b:EnableKeyboard(false)
    b:Refresh()
  end
  b = K.Button(parent, "", function(self, button)
    if button == "RightButton" then
      set("")
      return Stop()
    end
    if self.listening then return Stop() end
    self.listening = true
    self:EnableKeyboard(true)
    if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
    self:Refresh()
  end)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  function b:Refresh()
    local key = get()
    self:SetStyle(self.listening and "on" or (key == nil or key == "") and "quiet" or "btn")
    self:SetText(self.listening and "Press a key\226\128\166" or K.KeyName(key))
  end
  b:SetScript("OnKeyDown", function(self, key)
    if MODS[key] then return end
    if key ~= "ESCAPE" then
      set((IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key)
    end
    Stop()
  end)
  b:SetScript("OnHide", Stop)
  K.Tip(b, "Click, then press a key. Right click for no key.")
  b:EnableKeyboard(false)
  b:Refresh()
  return b
end
