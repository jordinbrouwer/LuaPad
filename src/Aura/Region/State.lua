local LP = LuaPad
local Num = LP.Util.Num
local Secret = LP.Util.Secret
local Region = LP.Aura.Region

local function IconTexture(r, state)
  local icon = r.cfg.display and r.cfg.display.icon or {}
  if icon.source == "fixed" then return LP.IconPath(icon.texture) or 134400 end
  if state.secret and Secret(state.secret.icon) then return state.secret.icon end
  return LP.IconPath(state.icon) or LP.IconPath(icon.texture) or 134400
end

-- The game's own timer bars fill up unless told otherwise.
function Region.BarDirection(bar)
  local D = Enum and Enum.StatusBarTimerDirection
  if not D then return nil end
  return bar and bar.inverse and D.ElapsedTime or D.RemainingTime
end

-- Where a bar ends is a secret too, but the light can hang on the end of it.
function Region.FollowSpark(r)
  local spark = r.bar.spark
  spark:ClearAllPoints()
  spark:SetPoint("CENTER", r.bar:GetStatusBarTexture(), "RIGHT")
  spark:SetShown(r.bar.sparkOn)
end

function Region.SetState(r, state, states)
  state = state or {}
  r.state = state
  if states then r.states = states end
  local cfg = r.cfg
  if not cfg then return end
  local icon = cfg.display and cfg.display.icon or {}
  if r.kind == "icon" or r.kind == "bar" then
    r.icon:SetTexture(IconTexture(r, state))
    local grey = icon.desaturate or (icon.desaturateInactive and state.inactive)
    if r.ov.desaturate ~= nil then grey = r.ov.desaturate end
    Region.Desaturate(r.icon, grey and Region.Clamp(Num(icon.desaturation, 1), 0, 1) or 0)
  end
  if r.kind == "icon" and state.dur and r.cd.SetCooldownFromDurationObject then
    local runs = icon.swipe ~= false or (icon.numbers and r.cd.SetDrawSwipe)
    r.cdKey = nil
    if runs and pcall(r.cd.SetCooldownFromDurationObject, r.cd, state.dur, true) then r.cd:Show() else r.cd:Hide() end
  elseif r.kind == "icon" then
    local start, dur = nil, Num(state.duration, 0)
    local runs = icon.swipe ~= false or (icon.numbers and r.cd.SetDrawSwipe)
    if runs and dur > 0 and Num(state.expires, 0) > 0 then start = state.expires - dur end
    local key = start and (start .. ":" .. dur) or ""
    if key ~= r.cdKey then
      r.cdKey = key
      if start then
        r.cd:SetCooldown(start, dur)
        r.cd:Show()
      else
        if r.cd.Clear then r.cd:Clear() end
        r.cd:Hide()
      end
    end
  end
  if r.kind == "model" and r.model then
    local m = cfg.display and cfg.display.model or {}
    if m.source == "unit" and UnitGUID then
      local guid = UnitGUID(m.unit or "player")
      if not Secret(guid) and not Secret(r.model.unitGUID) and guid ~= r.model.unitGUID then
        r.model.unitGUID = guid
        if r.model.ClearModel then r.model:ClearModel() end
        pcall(r.model.SetUnit, r.model, m.unit or "player")
      end
    end
  end
  if r.kind == "bar" then
    local timed = state.dur and r.bar.SetTimerDuration and pcall(r.bar.SetTimerDuration, r.bar, state.dur, nil, Region.BarDirection(cfg.display.bar)) or false
    if r.barTimer and not timed then r.bar:SetMinMaxValues(0, 1) end
    r.barTimer = timed
    if timed then Region.FollowSpark(r) end
  end
  if r.kind == "progress" then Region.TimeProgress(r, state.dur) end
  Region.Gate(r, state)
  Region.PlaceTicks(r, state)
  Region.Tick(r)
end

-- shortcut: one gate, from the info trigger only; several secret triggers would need nested frames.
function Region.Gate(r, state)
  local a = r.alpha or 1
  if state.game and not state.under then -- drawn in a frame of its own on top
    r:SetAlpha(0)
    r.gated = true
  elseif state.gated and r.SetAlphaFromBoolean then
    if state.gateShow then r:SetAlphaFromBoolean(state.gate, a, 0) else r:SetAlphaFromBoolean(state.gate, 0, a) end
    r.gated = true
  elseif r.gated then
    r.gated = false
    r:SetAlpha(a)
  end
end

local curves = {}

local function WarnCurve(warn, cr, cg, cb, ca)
  local key = table.concat({ warn, cr, cg, cb, ca }, ":")
  if curves[key] == nil then
    curves[key] = false
    local ok, c = pcall(function()
      local curve = C_CurveUtil.CreateColorCurve()
      local red, base = CreateColor(1, 0.2, 0.2, ca), CreateColor(cr, cg, cb, ca)
      curve:AddPoint(0, red)
      curve:AddPoint(warn, red)
      curve:AddPoint(warn + 0.05, base)
      return curve
    end)
    if ok then curves[key] = c end
  end
  return curves[key]
end

local function Warn(r, state)
  if not (state.warn and state.dur) and not r.warned then return end
  local d = r.cfg.display or {}
  local bar = r.kind == "bar" and r.barTimer
  local tex = bar and r.bar or r.icon
  local cr, cg, cb, ca
  if bar then cr, cg, cb, ca = Region.RGBA(r.ov.barColor or (d.bar or {}).color, { 0.2, 0.6, 1, 1 })
  else cr, cg, cb, ca = Region.RGBA(r.ov.iconTint or (d.icon or {}).tint) end
  local on = state.warn and state.dur and C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor
    and state.dur.EvaluateRemainingDuration
  local curve = on and WarnCurve(state.warn, cr, cg, cb, ca)
  local ok, color = false, nil
  if curve then ok, color = pcall(state.dur.EvaluateRemainingDuration, state.dur, curve) end
  if ok and color and color.GetRGBA then
    if bar then r.bar:SetStatusBarColor(color:GetRGBA()) else r.icon:SetVertexColor(color:GetRGBA()) end
    r.warned = tex
  elseif r.warned then
    if r.warned == r.bar then r.bar:SetStatusBarColor(cr, cg, cb, ca) else r.icon:SetVertexColor(cr, cg, cb, ca) end
    r.warned = nil
  end
end

function Region.Tick(r)
  local state = r.state or {}
  if r.kind == "bar" and not r.barTimer then
    local p = Region.Fraction(state)
    local bar = r.cfg.display.bar or {}
    if bar.inverse then p = 1 - p end
    r.bar:SetValue(p)
    local spark = r.bar.spark
    if r.bar.sparkOn and p > 0 and p < 1 then
      spark:ClearAllPoints()
      spark:SetPoint("CENTER", r.bar, "LEFT", r.bar:GetWidth() * p, 0)
      spark:Show()
    else
      spark:Hide()
    end
  end
  if r.kind == "progress" then Region.TickProgress(r, state) end
  if r.kind == "icon" or r.kind == "bar" then Warn(r, state) end
  local states = r.states or {}
  for _, fs in ipairs(r.texts) do
    if fs.raw and fs:IsShown() then fs:SetText(Region.Expand(fs.raw, fs.trigger and states[fs.trigger] or state, fs.el)) end
  end
end
