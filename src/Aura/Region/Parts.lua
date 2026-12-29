local LP = LuaPad
local Num = LP.Util.Num
local Region = LP.Aura.Region

function Region.Fraction(state)
  local left, dur = Region.Remaining(state), Num(state.duration, 0)
  if left and dur > 0 then return Region.Clamp(left / dur, 0, 1) end
  if type(state.value) == "number" and type(state.max) == "number" and state.max > 0 then
    return Region.Clamp(state.value / state.max, 0, 1)
  end
  return 1
end

function Region.LayoutProgress(r, d, ov)
  local p = d.progress or {}
  local pr = r.prog
  pr.round = p.mode ~= "linear"
  pr.dir = p.direction or "RIGHT"
  pr.inverse = p.inverse and true or false
  pr.bg:SetTexture(tonumber(p.bgTexture) or p.bgTexture or Region.DISC)
  pr.bg:SetVertexColor(Region.RGBA(p.bg, { 0, 0, 0, 0.5 }))
  pr.bg:SetShown(p.bgShown ~= false)
  local cr, cg, cb, ca = Region.RGBA(ov.barColor or p.color, { 0.2, 0.6, 1, 1 })
  local texture = tonumber(p.texture) or p.texture
  if pr.round then
    pr.fg:Hide()
    local cd = pr.cd
    if cd.SetSwipeTexture then cd:SetSwipeTexture(texture or Region.DISC) end
    if cd.SetSwipeColor then cd:SetSwipeColor(cr, cg, cb, ca) end
    if cd.SetDrawSwipe then cd:SetDrawSwipe(true) end
    cd:Show()
  else
    pr.cd:Hide()
    pr.fg:SetTexture(texture or Region.WHITE)
    pr.fg:SetVertexColor(cr, cg, cb, ca)
    pr.fg:Show()
  end
  pr:Show()
end

local FILL = { RIGHT = { "HORIZONTAL", false }, LEFT = { "HORIZONTAL", true }, UP = { "VERTICAL", false }, DOWN = { "VERTICAL", true } }

-- A bar for a straight progress with a time only the game may read.
function Region.ProgressBar(r)
  local pr = r.prog
  local sb = pr.sb
  if not sb then
    sb = CreateFrame("StatusBar", nil, pr)
    sb:SetAllPoints()
    pr.sb = sb
  end
  local p = r.cfg.display.progress or {}
  local fill = FILL[pr.dir] or FILL.RIGHT
  sb:SetFrameLevel(pr:GetFrameLevel() + 1)
  sb:SetStatusBarTexture(tonumber(p.texture) or p.texture or Region.WHITE)
  sb:SetStatusBarColor(Region.RGBA(r.ov.barColor or p.color, { 0.2, 0.6, 1, 1 }))
  sb:SetOrientation(fill[1])
  sb:SetReverseFill(fill[2])
  sb:Show()
  pr.fg:Hide()
  return sb
end

function Region.TimeProgress(r, dur)
  local pr = r.prog
  pr.timed = false
  if dur and pr.round then
    if pr.cd.SetReverse then pr.cd:SetReverse(pr.inverse) end
    pr.timed = pr.cd.SetCooldownFromDurationObject ~= nil and pcall(pr.cd.SetCooldownFromDurationObject, pr.cd, dur, true)
    if pr.timed then r.progKey = nil pr.cd:Show() end
  elseif dur then
    local sb = Region.ProgressBar(r)
    pr.timed = sb.SetTimerDuration ~= nil and pcall(sb.SetTimerDuration, sb, dur, nil, Region.BarDirection(pr))
  end
  if pr.sb and (pr.round or not pr.timed) then pr.sb:Hide() end
end

-- A value is a very long cooldown set to the right spot, so it stands still.
function Region.TickProgress(r, state)
  local pr = r.prog
  if pr.timed then return end
  if pr.round then
    local left, dur = Region.Remaining(state), Num(state.duration, 0)
    local start, length, key
    if left and dur > 0 then
      start, length = state.expires - dur, dur
      key = "t" .. start .. ":" .. dur
    else
      local p = Region.Fraction(state)
      length = 100000
      start = GetTime() - (1 - p) * length
      key = ("v%.3f"):format(p)
    end
    if key ~= r.progKey then
      r.progKey = key
      if pr.cd.SetReverse then pr.cd:SetReverse(pr.inverse) end
      pr.cd:SetCooldown(start, length)
      pr.cd:Show()
    end
    return
  end
  local p = Region.Fraction(state)
  if pr.inverse then p = 1 - p end
  local fg = pr.fg
  if p <= 0 then fg:Hide() return end
  fg:Show()
  fg:ClearAllPoints()
  local w, h = r.w or 1, r.h or 1
  local dir = pr.dir
  if dir == "LEFT" then
    fg:SetPoint("TOPRIGHT") fg:SetPoint("BOTTOMRIGHT") fg:SetWidth(w * p) fg:SetTexCoord(1 - p, 1, 0, 1)
  elseif dir == "UP" then
    fg:SetPoint("BOTTOMLEFT") fg:SetPoint("BOTTOMRIGHT") fg:SetHeight(h * p) fg:SetTexCoord(0, 1, 1 - p, 1)
  elseif dir == "DOWN" then
    fg:SetPoint("TOPLEFT") fg:SetPoint("TOPRIGHT") fg:SetHeight(h * p) fg:SetTexCoord(0, 1, 0, p)
  else
    fg:SetPoint("TOPLEFT") fg:SetPoint("BOTTOMLEFT") fg:SetWidth(w * p) fg:SetTexCoord(0, p, 0, 1)
  end
end

local function Camera(f)
  local m = f.camera or {}
  if f.SetPortraitZoom then f:SetPortraitZoom(Region.Clamp(Num(m.zoom, 0), 0, 1)) end
  if f.SetCamDistanceScale then f:SetCamDistanceScale(Region.Clamp(Num(m.distance, 1), 0.1, 10)) end
  if f.SetPosition then f:SetPosition(Num(m.z, 0), Num(m.x, 0), Num(m.y, 0)) end
  if f.SetFacing then f:SetFacing(math.rad(Num(m.rotation, 0))) end
end

-- Loading makes a model blink, so only when its id changes; a unit may be someone else now.
function Region.LayoutModel(r, d)
  local m = d.model or {}
  if not r.model then
    local ok, f = pcall(CreateFrame, "PlayerModel", nil, r)
    if not ok or not f then return end
    f:SetAllPoints()
    -- The camera settings only stick once the model has loaded.
    f:SetScript("OnModelLoaded", Camera)
    r.model = f
  end
  local f = r.model
  f:SetFrameLevel(r:GetFrameLevel() + 1)
  local source, id = m.source or "display", tonumber(m.id)
  local key = source ~= "unit" and (source .. ":" .. tostring(id)) or nil
  if key == nil or key ~= f.key then
    f.key = key
    if f.ClearModel then f:ClearModel() end
    if source == "unit" then
      f.unitGUID = UnitGUID and UnitGUID(m.unit or "player")
      pcall(f.SetUnit, f, m.unit or "player")
    elseif id and id > 0 then
      if source == "file" then pcall(f.SetModel, f, id)
      elseif source == "creature" then pcall(f.SetCreature, f, id)
      else pcall(f.SetDisplayInfo, f, id) end
    end
  end
  f.camera = m
  Camera(f)
  f:Show()
end

local FROM = { RIGHT = "LEFT", LEFT = "RIGHT", UP = "BOTTOM", DOWN = "TOP" }

function Region.TickArea(r)
  local d = r.cfg and r.cfg.display or {}
  local w, h = r.w or 1, r.h or 1
  if r.kind == "bar" then
    local bar = d.bar or {}
    local vertical = bar.orientation == "VERTICAL"
    local side = bar.icon ~= false and math.min(w, h) or 0
    if vertical then return r.bar, "BOTTOM", h - side, w, bar.inverse end
    return r.bar, "LEFT", w - side, h, bar.inverse
  elseif r.kind == "progress" and not r.prog.round then
    local from = FROM[r.prog.dir] or "LEFT"
    local vertical = from == "BOTTOM" or from == "TOP"
    return r.prog, from, vertical and h or w, vertical and w or h, r.prog.inverse
  end
end

function Region.LayoutTicks(r, d)
  local list = d.ticks or {}
  local area = Region.TickArea(r)
  for i, t in ipairs(list) do
    local tex = r.ticks[i] or r.top:CreateTexture(nil, "OVERLAY", nil, -1)
    r.ticks[i] = tex
    tex:SetColorTexture(Region.RGBA(t.color))
    tex.cfg = area and t.shown ~= false and t or nil
    tex:SetShown(tex.cfg ~= nil)
  end
  for i = #list + 1, #r.ticks do
    r.ticks[i]:Hide()
    r.ticks[i].cfg = nil
  end
end

function Region.PlaceTicks(r, state)
  if not r.ticks[1] then return end
  local area, from, len, cross, inverse = Region.TickArea(r)
  if not area then return end
  local dur, left = Num(state.duration, 0), Region.Remaining(state)
  for _, tex in ipairs(r.ticks) do
    local t = tex.cfg
    if t then
      local pos
      if t.mode == "value" then
        local v = Num(t.value, 0)
        if left and dur > 0 then pos = v / dur
        elseif state.span then pos = v / state.span
        elseif type(state.max) == "number" and state.max > 0 then pos = v / state.max end
        if pos and inverse then pos = 1 - pos end
      else
        pos = Num(t.value, 50) / 100
      end
      tex:SetShown(pos ~= nil)
      if pos then
        local off = Region.Clamp(pos, 0, 1) * len
        local thick = Region.Clamp(Num(t.thickness, 2), 1, 64)
        local length = Num(t.length, 0)
        if length <= 0 then length = cross end
        tex:ClearAllPoints()
        if from == "BOTTOM" or from == "TOP" then
          tex:SetSize(length, thick)
          tex:SetPoint("CENTER", area, from, 0, from == "BOTTOM" and off or -off)
        else
          tex:SetSize(thick, length)
          tex:SetPoint("CENTER", area, from, from == "LEFT" and off or -off, 0)
        end
      end
    end
  end
end
