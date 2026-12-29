local LP = LuaPad
local Num = LP.Util.Num
local Region = LP.Aura.Region

local function IconCoords(tex, zoom, keepAspect, w, h)
  local inset = Region.Clamp(Num(zoom, 0.3), 0, 1) * 0.25
  local l, r, t, b = inset, 1 - inset, inset, 1 - inset
  if keepAspect and w > 0 and h > 0 and w ~= h then
    local span = 1 - 2 * inset
    if w > h then
      local cut = span * (1 - h / w) / 2
      t, b = t + cut, b - cut
    else
      local cut = span * (1 - w / h) / 2
      l, r = l + cut, r - cut
    end
  end
  tex:SetTexCoord(l, r, t, b)
end

local function LayoutBar(r, d, ov, w, h)
  local bar = d.bar or {}
  local vertical = bar.orientation == "VERTICAL"
  local iconOn = bar.icon ~= false
  local side = math.min(w, h)
  r.bar:ClearAllPoints()
  r.icon:ClearAllPoints()
  if iconOn then
    r.icon:SetSize(side, side)
    if vertical then
      local atTop = bar.iconSide == "RIGHT"
      r.icon:SetPoint(atTop and "TOP" or "BOTTOM", r, atTop and "TOP" or "BOTTOM")
      r.bar:SetPoint("LEFT", r, "LEFT")
      r.bar:SetPoint("RIGHT", r, "RIGHT")
      r.bar:SetPoint(atTop and "TOP" or "BOTTOM", r.icon, atTop and "BOTTOM" or "TOP")
      r.bar:SetPoint(atTop and "BOTTOM" or "TOP", r, atTop and "BOTTOM" or "TOP")
    else
      local right = bar.iconSide == "RIGHT"
      r.icon:SetPoint(right and "RIGHT" or "LEFT", r, right and "RIGHT" or "LEFT")
      r.bar:SetPoint("TOP", r, "TOP")
      r.bar:SetPoint("BOTTOM", r, "BOTTOM")
      r.bar:SetPoint(right and "RIGHT" or "LEFT", r.icon, right and "LEFT" or "RIGHT")
      r.bar:SetPoint(right and "LEFT" or "RIGHT", r, right and "LEFT" or "RIGHT")
    end
    IconCoords(r.icon, d.icon and d.icon.zoom, true, side, side)
  else
    r.bar:SetAllPoints()
  end
  r.icon:SetShown(iconOn)
  local path = LP.Builder.BarTexturePath(bar.texture)
  r.bar:SetStatusBarTexture(path)
  r.bar:SetOrientation(vertical and "VERTICAL" or "HORIZONTAL")
  r.bar:SetStatusBarColor(Region.RGBA(ov.barColor or bar.color, { 0.2, 0.6, 1, 1 }))
  if bar.gradient then
    Region.Gradient(r.bar:GetStatusBarTexture(), bar.gradientDir, ov.barColor or bar.color, bar.color2)
  end
  r.bar.bg:SetTexture(path)
  r.bar.bg:SetVertexColor(Region.RGBA(bar.bg, { 0, 0, 0, 0.5 }))
  r.bar.vertical = vertical
  r.bar.sparkOn = bar.spark ~= false and not vertical
  r.bar.spark:SetSize(12, h * 2)
  r.bar:Show()
end

-- r.since: when it appeared, so a text can go away before the icon does.
local function Over(r, el)
  local seconds = Num(el.seconds, 0)
  return seconds > 0 and r.since ~= nil and GetTime() >= r.since + seconds
end

function Region.EndTexts(r)
  for i, el in ipairs(r.cfg and r.cfg.display and r.cfg.display.texts or {}) do
    if r.texts[i] and Over(r, el) then r.texts[i]:Hide() end
  end
end

local function PlaceText(r, fs, el)
  fs:ClearAllPoints()
  local point = el.point or "CENTER"
  fs:SetPoint(point, r, el.relPoint or point, Num(el.x, 0), Num(el.y, 0))
end

local PLACE = { "point", "relPoint", "x", "y", "loose" }
function Region.MoveText(r, i, el)
  local mine = r.cfg.display.texts[i]
  for _, key in ipairs(PLACE) do mine[key] = el[key] end
  PlaceText(r, r.texts[i], mine)
end

local function LayoutTexts(r, d, ov)
  local list = d.texts or {}
  for i, el in ipairs(list) do
    local fs = r.texts[i] or r.top:CreateFontString(nil, "OVERLAY")
    r.texts[i] = fs
    local size = Region.Clamp(Num(ov.textSize or el.size, 14), 4, 128)
    LP.Builder.StyleText(fs, size, el.font, el.outline)
    if el.shadow then
      fs:SetShadowColor(Region.RGBA(el.shadowColor, { 0, 0, 0, 1 }))
      fs:SetShadowOffset(Num(el.shadowX, 1), Num(el.shadowY, -1))
    end
    fs:SetTextColor(Region.RGBA(ov.textColor or el.color))
    PlaceText(r, fs, el)
    fs:SetWidth(Region.Clamp(Num(el.width, 0), 0, 2048))
    fs:SetWordWrap(el.wrap ~= false)
    fs:SetJustifyH(el.justify or "CENTER")
    fs.raw, fs.el = el.text, el
    fs.trigger = tonumber(el.trigger)
    fs:SetShown(el.shown ~= false and not Over(r, el))
  end
  for i = #list + 1, #r.texts do
    r.texts[i]:Hide()
    r.texts[i].raw = nil
  end
end

local function LayoutExtras(r, d)
  local used = {}
  for i, e in ipairs(d.extras or {}) do
    local key = i .. (e.above and "a" or "b")
    local tex = r.extras[key]
    if not tex then
      if e.above then tex = r.top:CreateTexture(nil, "OVERLAY", nil, -2) else tex = r:CreateTexture(nil, "BACKGROUND", nil, 2) end
      r.extras[key] = tex
    end
    used[key] = true
    tex:SetTexture(tonumber(e.path) or e.path or Region.WHITE)
    tex:SetVertexColor(Region.RGBA(e.color))
    tex:SetBlendMode(e.blend or "BLEND")
    tex:SetSize(Region.Clamp(Num(e.width, 64), 1, 2048), Region.Clamp(Num(e.height, 64), 1, 2048))
    tex:ClearAllPoints()
    local point = e.point or "CENTER"
    tex:SetPoint(point, r, e.relPoint or point, Num(e.x, 0), Num(e.y, 0))
    if tex.SetRotation then tex:SetRotation(math.rad(Num(e.rotation, 0))) end
    tex:SetShown(e.shown ~= false)
  end
  for key, tex in pairs(r.extras) do
    if not used[key] then tex:Hide() end
  end
end

function Region.Layout(r, cfg, ov)
  ov = ov or {}
  local d = cfg.display or {}
  local kind = cfg.kind or "icon"
  r.cfg, r.ov, r.kind = cfg, ov, kind
  if r:GetParent() ~= UIParent then Region.preview = r end
  local w, h = Region.Clamp(Num(d.width, 56), 1, 2048), Region.Clamp(Num(d.height, 56), 1, 2048)
  r:SetSize(w, h)
  r.w, r.h = w, h
  r.alpha = Region.Clamp(Num(ov.alpha or d.alpha, 1), 0, 1)
  r:SetAlpha(r.alpha)
  local level = r:GetFrameLevel()
  r.cd:SetFrameLevel(level + 1)
  r.bar:SetFrameLevel(level + 1)
  r.prog:SetFrameLevel(level + 1)
  r.prog.cd:SetFrameLevel(level + 2)
  if r.model then r.model:SetFrameLevel(level + 1) end
  r.top:SetFrameLevel(level + 3)

  local bg = d.background or {}
  r.bg:SetShown(bg.shown and true or false)
  r.bg:SetVertexColor(Region.RGBA(bg.color, { 0, 0, 0, 0.5 }))

  local border = d.border or {}
  local bsize = Region.Clamp(Num(border.size, 1), 0, 32)
  Region.PlaceEdges(r.border, r, bsize)
  for _, e in ipairs(r.border) do
    e:SetColorTexture(Region.RGBA(border.color, { 0, 0, 0, 1 }))
    e:SetShown(border.shown and bsize > 0 and kind ~= "text" and true or false)
  end

  local icon = d.icon or {}
  r.icon:SetVertexColor(Region.RGBA(ov.iconTint or icon.tint))
  r.bar:Hide()
  r.cd:Hide()
  r.tex:Hide()
  r.icon:Hide()
  r.prog:Hide()
  if r.model then r.model:Hide() end
  r.progKey = nil
  if kind == "icon" then
    r.icon:ClearAllPoints()
    r.icon:SetAllPoints()
    IconCoords(r.icon, icon.zoom, icon.keepAspect ~= false, w, h)
    r.icon:Show()
    if r.cd.SetReverse then r.cd:SetReverse(icon.reverse and true or false) end
    if r.cd.SetDrawSwipe then r.cd:SetDrawSwipe(icon.swipe ~= false) end
    if r.cd.SetDrawEdge then r.cd:SetDrawEdge(icon.edge and icon.swipe ~= false and true or false) end
    if r.cd.SetHideCountdownNumbers then r.cd:SetHideCountdownNumbers(not icon.numbers) end
  elseif kind == "bar" then
    LayoutBar(r, d, ov, w, h)
  elseif kind == "texture" then
    local t = d.texture or {}
    r.tex:SetTexture(tonumber(t.path) or t.path or Region.WHITE)
    if t.mirror then r.tex:SetTexCoord(1, 0, 0, 1) else r.tex:SetTexCoord(0, 1, 0, 1) end
    if r.tex.SetRotation then r.tex:SetRotation(math.rad(Num(t.rotation, 0))) end
    r.tex:SetVertexColor(Region.RGBA(t.color))
    r.tex:SetBlendMode(t.blend or "BLEND")
    r.tex:Show()
  elseif kind == "progress" then
    Region.LayoutProgress(r, d, ov)
  elseif kind == "model" then
    Region.LayoutModel(r, d)
  end
  Region.LayoutTicks(r, d)
  LayoutExtras(r, d)
  LayoutTexts(r, d, ov)
  local glow = d.glow or {}
  local glowOn = glow.shown
  if ov.glow ~= nil then glowOn = ov.glow end
  Region.SetGlow(r, glowOn and kind ~= "none" and true or false, glow)
  r.cdKey = nil
  if r.state then Region.SetState(r, r.state) end
end

function Region.Scale(r, cfg, ov)
  local d = cfg.display or {}
  local s = Region.Clamp(Num(ov and ov.scale or d.scale, 1), 0.1, 10)
  r:SetScale(s)
  r:SetFrameStrata(d.strata or "MEDIUM")
  local level = Num(d.frameLevel, nil)
  if level then r:SetFrameLevel(Region.Clamp(math.floor(level), 0, 10000)) end
  return s
end

function Region.Place(r, cfg, ov, unit)
  local d = cfg.display or {}
  local s = Region.Scale(r, cfg, ov)
  r:ClearAllPoints()
  local own, point, x, y = d.anchorPoint or "CENTER", d.point or "CENTER", Num(d.x, 0) / s, Num(d.y, 0) / s
  local target = Region.AnchorTarget(d, r, unit)
  if not target or target == UIParent or not pcall(r.SetPoint, r, own, target, point, x, y) then
    r:ClearAllPoints()
    r:SetPoint(own, UIParent, point, x, y)
  end
  return target ~= nil
end

function Region.AnchorTarget(d, self, unit)
  local to = d and d.anchorTo
  if to == "unitframe" or to == "nameplate" then
    if type(unit) ~= "string" then return nil end
    if to == "nameplate" then return Region.Nameplate(unit) end
    return Region.UnitFrame(unit)
  end
  local name = d and d.anchorFrame
  if to == "screen" or type(name) ~= "string" or name == "" then return UIParent end
  local f
  for part in name:gmatch("[^%.]+") do
    if f == nil then f = rawget(_G, part) elseif type(f) == "table" then f = rawget(f, part) end
  end
  if type(f) ~= "table" or type(f.GetObjectType) ~= "function" or f == self then return UIParent end
  return f
end

local function Corner(point)
  point = type(point) == "string" and point or "CENTER"
  return point:find("LEFT") and -1 or point:find("RIGHT") and 1 or 0, point:find("TOP") and 1 or point:find("BOTTOM") and -1 or 0
end

-- The middle and the size of a text, from the middle of the icon.
function Region.TextBox(r, i)
  local el, fs = r.cfg and r.cfg.display and (r.cfg.display.texts or {})[i], r.texts and r.texts[i]
  if not (el and fs and fs.raw and fs:IsShown()) then return nil end
  local w, h = Num(el.width, 0), Num(fs:GetStringHeight(), 0)
  if w <= 0 then w = Num(fs:GetStringWidth(), 0) end
  if w <= 0 then return nil end
  local px, py = Corner(el.point)
  local rx, ry = Corner(el.relPoint or el.point)
  return rx * r:GetWidth() / 2 + Num(el.x, 0) - px * w / 2, ry * r:GetHeight() / 2 + Num(el.y, 0) - py * h / 2, w, h
end

-- Where the middle of a text of this size would be on a spot, and the point of the icon it sits on.
function Region.SpotAt(r, spot, w, h)
  local px, py = Corner(spot.point)
  local rx, ry = Corner(spot.rel)
  local x, y = rx * r:GetWidth() / 2, ry * r:GetHeight() / 2
  return x + spot.x - px * w / 2, y + spot.y - py * h / 2, x, y
end

-- inner: without the texts that have a line of their own.
function Region.Bounds(r, inner)
  local W, H = Num(r:GetWidth(), 0) / 2, Num(r:GetHeight(), 0) / 2
  local left, right, top, bottom = -W, W, H, -H
  local function Add(el, w, h)
    local px, py = Corner(el.point)
    local rx, ry = Corner(el.relPoint or el.point)
    local cx, cy = rx * W + Num(el.x, 0) - px * w / 2, ry * H + Num(el.y, 0) - py * h / 2
    left, right = math.min(left, cx - w / 2), math.max(right, cx + w / 2)
    top, bottom = math.max(top, cy + h / 2), math.min(bottom, cy - h / 2)
  end
  local d = r.cfg and r.cfg.display or {}
  for i, el in ipairs(d.texts or {}) do
    local _, _, w, h = Region.TextBox(r, i)
    if w and not (inner and el.own) then Add(el, w, h) end
  end
  for _, e in ipairs(d.extras or {}) do
    if e.shown ~= false then
      local w, h = Region.Clamp(Num(e.width, 64), 1, 2048), Region.Clamp(Num(e.height, 64), 1, 2048)
      if Num(e.rotation, 0) % 180 ~= 0 then w = math.sqrt(w * w + h * h) h = w end
      Add(e, w, h)
    end
  end
  local area, from = Region.TickArea(r)
  for _, tex in ipairs(area and r.ticks or {}) do
    local half = tex.cfg and Num(tex.cfg.length, 0) / 2 or 0
    if from == "BOTTOM" or from == "TOP" then
      left, right = math.min(left, -half), math.max(right, half)
    else
      top, bottom = math.max(top, half), math.min(bottom, -half)
    end
  end
  if r.glowKey then
    local m = r.glowLib == "button" and 0.2 or 0
    local out = not r.glowLib and r.glowFrame and r.glowFrame.outset or 3
    local mx, my = math.max(out, W * 2 * m), math.max(out, H * 2 * m)
    left, right, top, bottom = left - mx, right + mx, top + my, bottom - my
  end
  return left, right, top, bottom
end
