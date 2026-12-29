LuaPad.Extensions.Add("LuaPad_Effects", function()
  local LP = LuaPad
  local B = LP.Builder
  local TEXT_Y = B.TEXT_Y

  local Fx = LP.Fx

  local RGB = Fx.RGB

  function Fx.Sound(id)
    id = tonumber(id)
    if id then PlaySound(id, LP.Setting("soundChannel")) end
  end

  local textFrames = {}

  local function TextFrame(i)
    local f = textFrames[i]
    if f then return f end
    f = CreateFrame("Frame", nil, UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetSize(2, 2)
    f.fade = 0.5
    f.Text = f:CreateFontString(nil, "OVERLAY")
    f.Text:SetPoint("CENTER")
    f:Hide()
    f:SetScript("OnUpdate", function(self)
      local left = self.expire - GetTime()
      if left <= 0 then
        self:Hide()
      elseif self.fade > 0 and left < self.fade then
        self:SetAlpha(left / self.fade)
      end
    end)
    textFrames[i] = f
    return f
  end

  function Fx.Text(message, color, size, duration, pos, font, outline, x, y)
    x, y = Fx.Spot({ pos = pos, x = x, y = y })
    local spot = x .. ":" .. y
    size = tonumber(size) or LP.Setting("textSize")
    local maxTexts = LP.Setting("maxTexts")
    local pick, oldest
    for i = 1, maxTexts do
      local f = TextFrame(i)
      if not f:IsShown() then pick = pick or f
      elseif not oldest or f.expire < oldest.expire then oldest = f end
    end
    local f = pick or oldest
    f:Hide()
    for i = 1, maxTexts do
      local other = textFrames[i]
      if other and other ~= f and other:IsShown() and other.spot == spot then
        y = math.min(y, other.y - other.size * 1.25)
      end
    end
    local rgb = RGB(color)
    B.StyleText(f.Text, size, font, outline)
    f.Text:SetTextColor(rgb[1], rgb[2], rgb[3], 1)
    f.Text:SetText(tostring(message or ""))
    f.spot, f.size, f.y = spot, size, y
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", x, y)
    f.expire = GetTime() + (tonumber(duration) or LP.Setting("textDuration"))
    f.fade = LP.Setting("textFade")
    f:SetAlpha(1)
    f:Show()
  end

  local statusFrames = {}

  local function StatusFrame(key)
    local f = statusFrames[key]
    if f then return f end
    f = CreateFrame("Frame", nil, UIParent)
    f:SetFrameStrata("HIGH")
    f:SetSize(10, 10)
    f.Icon = f:CreateTexture(nil, "ARTWORK")
    f.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.Text = f:CreateFontString(nil, "OVERLAY")
    f.Bar = CreateFrame("StatusBar", nil, f)
    f.Bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    f.Bar:SetHeight(8)
    f.Bar:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -4)
    f.Bar:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -4)
    f.BarBg = f.Bar:CreateTexture(nil, "BACKGROUND")
    f.BarBg:SetAllPoints(f.Bar)
    f.BarBg:SetColorTexture(0, 0, 0, 0.55)
    f.Bar:Hide()
    f:Hide()
    statusFrames[key] = f
    return f
  end

  local function FormatTime(s)
    if s >= 60 then return ("%d:%02d"):format(math.floor(s / 60), math.floor(s % 60)) end
    if s >= 10 then return tostring(math.floor(s)) end
    return ("%.1f"):format(s)
  end

  local function ExpandText(text, info)
    text = tostring(text or "")
    if not text:find("%%") then return text end
    info = info or {}
    local stacks = (type(info.stacks) == "number" and info.stacks > 0) and tostring(info.stacks) or ""
    local time = ""
    if type(info.expires) == "number" and info.expires > 0 then
      time = FormatTime(math.max(0, info.expires - GetTime()))
    end
    local name = type(info.name) == "string" and info.name or ""
    text = text:gsub("%%stacks", function() return stacks end)
    text = text:gsub("%%time", function() return time end)
    text = text:gsub("%%name", function() return name end)
    return text
  end

  local function RefreshStatus(f)
    local info = f.info
    f.Text:SetText(ExpandText(f.raw, info))
    local tw, th = f.Text:GetStringWidth(), f.Text:GetStringHeight()
    local isz = f.iconSize or 0
    local w, h
    if f.iconPos == "only" then
      w, h = isz, isz
    elseif f.iconPos == "top" or f.iconPos == "bottom" then
      w, h = math.max(isz, tw), isz + math.floor((f.size or 36) * 0.2) + th
    else
      w, h = (f.iconW or 0) + tw, math.max((f.size or 36) * 1.1, th)
    end
    w = math.max(10, w)
    if f.keepW and f.keepW > w then w = f.keepW end
    f.keepW = w
    f:SetSize(w, h)
    if f.barOn and info and type(info.expires) == "number" and type(info.duration) == "number" and info.duration > 0 then
      local left = math.max(0, math.min(info.duration, info.expires - GetTime()))
      f.Bar:SetMinMaxValues(0, info.duration)
      f.Bar:SetValue(left)
      f.Bar:Show()
    else
      f.Bar:Hide()
    end
  end

  local function StatusTick(f, elapsed)
    f.acc = (f.acc or 0) + elapsed
    if f.acc < 0.1 then return end
    f.acc = 0
    RefreshStatus(f)
  end

  local function DrawStatus(f, text, color, size, x, y, icon, info, bar, font, outline, iconPos)
    size = tonumber(size) or 36
    local rgb = RGB(color)
    f.raw, f.info, f.size, f.barOn = text, info, size, bar and true or false
    B.StyleText(f.Text, size, font, outline)
    f.Text:SetTextColor(rgb[1], rgb[2], rgb[3], 1)
    f.Bar:SetStatusBarColor(rgb[1], rgb[2], rgb[3], 1)
    f.Text:SetText(ExpandText(text, info))
    f.Text:ClearAllPoints()
    f.Icon:ClearAllPoints()
    local iconW = 0
    f.iconPos, f.iconSize = nil, 0
    if icon then
      local isz = math.floor(size * 1.1)
      local gap = math.floor(size * 0.3)
      local vgap = math.floor(size * 0.2)
      f.Icon:SetTexture(icon)
      f.Icon:SetSize(isz, isz)
      f.Icon:Show()
      f.iconSize = isz
      f.Text:Show()
      if iconPos == "only" then
        f.iconPos = "only"
        f.Text:Hide()
        f.Icon:SetPoint("CENTER", f, "CENTER", 0, 0)
      elseif iconPos == "right" then
        f.iconPos = "right"
        f.Icon:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        f.Text:SetPoint("RIGHT", f.Icon, "LEFT", -gap, 0)
        iconW = isz + gap
      elseif iconPos == "top" then
        f.iconPos = "top"
        f.Icon:SetPoint("TOP", f, "TOP", 0, 0)
        f.Text:SetPoint("TOP", f.Icon, "BOTTOM", 0, -vgap)
      elseif iconPos == "bottom" then
        f.iconPos = "bottom"
        f.Text:SetPoint("TOP", f, "TOP", 0, 0)
        f.Icon:SetPoint("TOP", f.Text, "BOTTOM", 0, -vgap)
      else
        f.Icon:SetPoint("LEFT", f, "LEFT", 0, 0)
        f.Text:SetPoint("LEFT", f.Icon, "RIGHT", gap, 0)
        iconW = isz + gap
      end
    else
      f.Icon:Hide()
      f.Text:Show()
      f.Text:SetPoint("LEFT", f, "LEFT", 0, 0)
    end
    f.iconW = iconW
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", tonumber(x) or 0, tonumber(y) or TEXT_Y.top)
    RefreshStatus(f)
    local ticking = type(info) == "table" and type(info.expires) == "number" and info.expires > 0
    f:SetScript("OnUpdate", ticking and StatusTick or nil)
  end

  function Fx.Status(owner, slot, on, text, color, size, x, y, icon, info, bar, font, outline, iconPos)
    local key = tostring(owner) .. ":" .. tostring(slot)
    if not on then
      local f = statusFrames[key]
      if f then
        f.keepW = nil
        f:Hide()
      end
      return
    end
    local f = StatusFrame(key)
    f.owner = owner
    DrawStatus(f, text, color, size, x, y, icon, info, bar, font, outline, iconPos)
    f:Show()
  end

  function Fx.HideOwner(owner)
    for _, f in pairs(statusFrames) do
      if f.owner == owner then
        f.keepW = nil
        f:Hide()
      end
    end
  end

  function Fx.Preview(a, icon, onMoved)
    local f = StatusFrame("preview")
    if not a then
      f:Hide()
      return
    end
    if not f.Hl then
      f.Hl = f:CreateTexture(nil, "BACKGROUND")
      f.Hl:SetPoint("TOPLEFT", f, "TOPLEFT", -8, 8)
      f.Hl:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 8, -8)
      local c = LP.Look.C.lime
      f.Hl:SetColorTexture(c[1], c[2], c[3], 0.25)
      f.Hint = LP.Look.Text(f, nil, "body", LP.Look.C.lime)
      f.Hint:SetPoint("TOP", f, "BOTTOM", 0, -12)
      f.Hint:SetText("Drag me where you want. Click Done in LuaPad when finished.")
      f:SetFrameStrata("FULLSCREEN_DIALOG")
      f:SetMovable(true)
      f:SetClampedToScreen(true)
      f:EnableMouse(true)
      f:RegisterForDrag("LeftButton")
      f:SetScript("OnDragStart", f.StartMoving)
      f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local cx, cy = self:GetCenter()
        local ux, uy = UIParent:GetCenter()
        local t = self.target
        if t and cx then
          t.x, t.y = math.floor(cx - ux + 0.5), math.floor(cy - uy + 0.5)
        end
        if self.onMoved then self.onMoved() end
      end)
    end
    f.target, f.onMoved = a, onMoved
    local text = (a.text and a.text ~= "") and a.text or "Your text"
    f.keepW = nil
    DrawStatus(f, text, a.color, a.size, a.x, a.y or TEXT_Y[a.pos or "top"], icon, LP.Fx.SampleInfo(), a.bar == "bar",
      a.font, a.outline, a.icon)
    f:Show()
  end

  local flashFrame
  function Fx.Flash(color, duration)
    if not flashFrame then
      flashFrame = CreateFrame("Frame", nil, UIParent)
      flashFrame:SetFrameStrata("FULLSCREEN_DIALOG")
      flashFrame:SetAllPoints(UIParent)
      flashFrame.Tex = flashFrame:CreateTexture(nil, "BACKGROUND")
      flashFrame.Tex:SetAllPoints(flashFrame)
      flashFrame.Tex:SetColorTexture(1, 1, 1, 1)
      flashFrame:Hide()
      flashFrame:SetScript("OnUpdate", function(self)
        local left = self.expire - GetTime()
        if left <= 0 then self:Hide() else self:SetAlpha(self.strength * left / self.duration) end
      end)
    end
    local rgb = RGB(color)
    flashFrame.Tex:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)
    flashFrame.duration = math.max(0.1, tonumber(duration) or 1)
    flashFrame.expire = GetTime() + flashFrame.duration
    flashFrame.strength = LP.Setting("flashStrength") / 100
    flashFrame:SetAlpha(flashFrame.strength)
    flashFrame:Show()
  end

  -- A separate frame on top: the action buttons themselves are protected.
  local BAR_PREFIXES = {
    "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
    "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button",
  }
  local glows = {}
  local GLOW_COLORS = {
    gold = { 1, 0.82, 0.2 }, red = { 1, 0.25, 0.25 }, green = { 0.35, 0.9, 0.4 },
    blue = { 0.35, 0.6, 1 }, white = { 1, 1, 1 },
  }

  local function GlowFrame(button)
    local g = glows[button]
    if g then return g end
    local thick = LP.Setting("glowThickness")
    local rgb = GLOW_COLORS[LP.Setting("glowColor")] or GLOW_COLORS.gold
    g = CreateFrame("Frame", nil, UIParent)
    g:SetFrameStrata("HIGH")
    g:SetPoint("TOPLEFT", button, "TOPLEFT", -thick, thick)
    g:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", thick, -thick)
    local function Edge(p1, p2, w, h)
      local t = g:CreateTexture(nil, "OVERLAY")
      t:SetColorTexture(rgb[1], rgb[2], rgb[3], 1)
      t:SetPoint(p1, g, p1, 0, 0)
      t:SetPoint(p2, g, p2, 0, 0)
      if w then t:SetWidth(w) else t:SetHeight(h) end
    end
    Edge("TOPLEFT", "TOPRIGHT", nil, thick)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, thick)
    Edge("TOPLEFT", "BOTTOMLEFT", thick, nil)
    Edge("TOPRIGHT", "BOTTOMRIGHT", thick, nil)
    g:SetScript("OnUpdate", function(self)
      local left = self.expire - GetTime()
      if left <= 0 then self:Hide() return end
      self:SetAlpha(0.55 + 0.45 * math.abs(math.sin(GetTime() * 4)))
    end)
    g:Hide()
    glows[button] = g
    return g
  end

  function Fx.Glow(spellID, seconds)
    spellID = tonumber(spellID)
    if not spellID then return end
    local slots = {}
    if C_ActionBar and C_ActionBar.FindSpellActionButtons then
      for _, slot in ipairs(C_ActionBar.FindSpellActionButtons(spellID) or {}) do slots[slot] = true end
    elseif GetActionInfo then
      for slot = 1, 120 do
        local ok, kind, id = pcall(GetActionInfo, slot)
        if ok and kind == "spell" and id == spellID then slots[slot] = true end
      end
    end
    for _, prefix in ipairs(BAR_PREFIXES) do
      for i = 1, 12 do
        local button = _G[prefix .. i]
        local slot = button and (button.action or (button.GetAttribute and button:GetAttribute("action")))
        if slot and slots[slot] and button:IsVisible() then
          local g = GlowFrame(button)
          g.expire = GetTime() + (tonumber(seconds) or 3)
          g:Show()
        end
      end
    end
  end

  local TITLE = "Screen effects"
  B.SetExtensionActions(TITLE, LP.Extensions.IsEnabled("LuaPad_Effects"))
  LP.Extensions.OnToggle("LuaPad_Effects", function(on) B.SetExtensionActions(TITLE, on) end)
end)
