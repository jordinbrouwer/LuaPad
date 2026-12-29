local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
function K.Hover(btn, onEnter, onLeave)
  btn:SetScript("OnEnter", onEnter)
  btn:SetScript("OnLeave", onLeave)
end

function K.Button(parent, text, onClick, style)
  local b = CreateFrame("Button", nil, parent)
  b.label = K.Text(b, text)
  b.label:SetPoint("CENTER")
  b.style = style or "btn"
  local edged = b.style == "btn" or b.style == "on" or b.style == "red"
  if edged then b.plate = K.Plate(b, K.R, C.panel, C.line) end
  function b:SetText(t)
    self.label:SetText(t)
    self:SetSize(math.ceil(self.label:GetStringWidth()) + (edged and 24 or 4), K.CTRL_H)
  end
  function b:Paint(hot)
    local s = self.style
    local c = (s == "on" or s == "lime") and C.lime or s == "red" and C.red or (s == "quiet" and not hot) and C.dim or C.ink
    self.label:SetTextColor(c[1], c[2], c[3], 1)
    if self.plate then self.plate:SetColors(hot and C.itemOn or C.panel, s == "on" and C.onEdge or s == "red" and C.redEdge or hot and C.hotEdge or C.line) end
  end
  function b:SetStyle(s) self.style = s self:Paint(false) end
  b:SetText(text)
  b:Paint(false)
  K.Hover(b, function(self) self:Paint(true) end, function(self) self:Paint(false) end)
  b:SetScript("OnClick", function(self, ...)
    LP.Tooltip.Hide(self)
    if onClick then onClick(self, ...) end
  end)
  function b:SetUsable(on) self:EnableMouse(on) self:SetAlpha(on and 1 or K.OFF) end
  return b
end

function K.ConfirmButton(parent, text, onClick, style)
  local b, sure
  b = K.Button(parent, text, function(self, ...)
    if sure then sure = nil self:SetText(text) self:Paint(false) return onClick(self, ...) end
    local mine = {}
    sure = mine
    self:SetText("Sure? Click again")
    self.label:SetTextColor(C.red[1], C.red[2], C.red[3], 1)
    C_Timer.After(3, function() if sure == mine then sure = nil self:SetText(text) self:Paint(false) end end)
  end, style)
  b:HookScript("OnHide", function(self) if sure then sure = nil self:SetText(text) self:Paint(false) end end)
  return b
end

local iconButtons = setmetatable({}, { __mode = "k" })
function K.IconButton(parent, icon, label, onClick, tip, key, style)
  local b = CreateFrame("Button", nil, parent)
  b.icon = K.LineIcon(b, icon, 14)
  b.label = K.Text(b, label or "")
  b.style, b.word = style, label
  b.dot = K.Dot(b, C.lime)
  b.dot:SetPoint("TOPRIGHT", -1, -2) b.dot:Hide()
  b.dotShape = b.dot.shape
  function b:Arrange()
    local mode = K.LabelMode()
    local showIcon, showWord = mode ~= "words", mode ~= "icons" and (self.word or "") ~= ""
    if self.forceIcon then showIcon, showWord = true, false elseif self.forceBoth then showIcon, showWord = true, true
    elseif self.forceWord then showIcon, showWord = false, true end
    self.icon:SetShown(showIcon) self.label:SetShown(showWord)
    self.icon:ClearAllPoints() self.label:ClearAllPoints()
    if showIcon and showWord then
      self.icon:SetPoint("LEFT", 5, 0) self.label:SetPoint("LEFT", self.icon, "RIGHT", 5, 0)
      self:SetSize(5 + 14 + 5 + math.ceil(self.label:GetStringWidth()) + 6, K.CTRL_H)
    elseif showWord then
      self.label:SetPoint("CENTER") self:SetSize(math.ceil(self.label:GetStringWidth()) + 10, K.CTRL_H)
    else
      self.icon:SetPoint("CENTER") self:SetSize(K.CTRL_H, K.CTRL_H)
    end
  end
  function b:Paint(hot)
    local s = self.style
    local c = (s == "lime" or s == "on" or self.active) and C.lime or s == "red" and C.red or (hot or s == "ink") and C.ink or C.dim
    self.icon:SetColor(c) self.label:SetTextColor(c[1], c[2], c[3], 1)
  end
  function b:SetActive(on) self.active = on and true or nil self:Paint(false) end
  function b:SetBadge(col) if col then self.dotShape:SetColor(col) end self.dot:SetShown(col ~= nil) end
  function b:SetIcon(n) self.icon:SetIcon(n) end
  function b:SetText(t) self.word = t self.label:SetText(t or "") self:Arrange() end
  function b:SetStyle(s) self.style = s self:Paint(false) end
  b:Arrange() b:Paint(false)
  K.Tip(b, tip or label, key)
  local enter, leave = b:GetScript("OnEnter"), b:GetScript("OnLeave")
  b:SetScript("OnEnter", function(self, ...) self:Paint(true) if enter then enter(self, ...) end end)
  b:SetScript("OnLeave", function(self, ...) self:Paint(false) if leave then leave(self, ...) end end)
  K.RowFill(b)
  b:SetScript("OnClick", function(self, ...)
    LP.Tooltip.Hide(self)
    if onClick then onClick(self, ...) end
  end)
  iconButtons[b] = true
  return b
end
function K.RefreshIcons() for b in pairs(iconButtons) do b:Arrange() end end

function K.Dots(parent, onClick, tip)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(22, K.CTRL_H)
  b.glyph = K.Glyph(b, "dots", C.dim)
  b.glyph:SetPoint("CENTER")
  K.Hover(b, function(self) self.glyph:SetColor(C.ink) end, function(self) self.glyph:SetColor(C.dim) end)
  b:SetScript("OnClick", function(self, ...) if onClick then onClick(self, ...) end end)
  K.Tip(b, tip or "More", nil, tip == nil and "Copy, share, delete and more" or nil)
  return b
end

function K.PlayButton(parent, onClick, word)
  word = word or "Play"
  local b = K.Button(parent, word, onClick)
  b.play = K.LineIcon(b, "play", 11, C.ink)
  b.label:ClearAllPoints()
  b.label:SetPoint("CENTER", 7, 0)
  b.play:SetPoint("RIGHT", b.label, "LEFT", -5, 0)
  b.stop = K.Hair(b, C.ink, "ARTWORK")
  b.stop:SetSize(7, 7)
  b.stop:SetPoint("CENTER", b.play)
  local set = b.SetText
  function b:SetText(t)
    if t == self.said then return end
    self.said = t
    set(self, t)
    self:SetWidth(self:GetWidth() + 12)
    self.play:SetShown(t ~= "Stop")
    self.stop:SetShown(t == "Stop")
  end
  b:SetText(word .. " ") b:SetText(word)
  return b
end

function K.TestButton(parent, onClick)
  local b = K.Button(parent, "Test", onClick, "lime")
  b.play = K.Glyph(b, "right", C.lime)
  b.play:SetPoint("RIGHT", b.label, "LEFT", -5, 0)
  b:SetWidth(b:GetWidth() + 10)
  b.label:ClearAllPoints()
  b.label:SetPoint("RIGHT", -2, 0)
  K.Tip(b, "Try it now")
  return b
end

function K.Switch(parent, get, set, big)
  local w, h, pad = 28, 14, 2
  if big then w, h, pad = 42, K.CTRL_H, 3 end
  local d = h - 2 * pad
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b.track = K.Round(b, h / 2, C.swOff, 0, "ARTWORK", 0)
  b.knob = CreateFrame("Frame", nil, b)
  b.knob:SetSize(d, d)
  b.dot = K.Round(b.knob, d / 2, C.knobOff, 0, "ARTWORK", 2)
  function b:Refresh()
    local on = get() and true or false
    self.track:SetColor(on and C.swOn or C.swOff)
    self.dot:SetColor(on and C.lime or C.knobOff)
    self.knob:ClearAllPoints()
    self.knob:SetPoint("LEFT", self, "LEFT", on and w - d - pad or pad, 0)
  end
  b:SetScript("OnClick", function(self)
    set(not get())
    self:Refresh()
    if self:IsMouseOver() then self:ShowTip() end
  end)
  K.Tip(b, function() return get() and "Enabled" or "Disabled" end, nil, function() return get() and "Click to disable it." or "Click to enable it." end)
  b:Refresh()
  return b
end
