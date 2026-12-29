local LP = LuaPad
local Num = LP.Util.Num
local A = LP.Aura or {}
LP.Aura = A
local Anim = {}
A.Anim = Anim

local function Part(g, kind, order, weight, setup)
  local an = g:CreateAnimation(kind)
  an:SetOrder(order)
  an.weight = weight
  if setup then setup(an) end
  g.parts[#g.parts + 1] = an
  return an
end

local function ScaleXY(an, fx, fy, tx, ty)
  if an.SetScaleFrom then
    an:SetScaleFrom(fx, fy)
    an:SetScaleTo(tx, ty)
  elseif an.SetFromScale then
    an:SetFromScale(fx, fy)
    an:SetToScale(tx, ty)
  else
    an:SetScale(tx / fx, ty / fy)
  end
  an:SetOrigin("CENTER", 0, 0)
end

local function Scale(an, from, to) ScaleXY(an, from, from, to, to) end

local function Fade(an, from, to)
  an:SetFromAlpha(from)
  an:SetToAlpha(to)
end

local function Move(g, order, weight, x, y, smoothing)
  return Part(g, "Translation", order, weight, function(an)
    an:SetOffset(x, y)
    if smoothing then an:SetSmoothing(smoothing) end
  end)
end

-- The texture turns: frames can't rotate.
local function Turn(t, order, weight, degrees, smoothing)
  if not t then return end
  Part(t, "Rotation", order, weight, function(an)
    an:SetDegrees(degrees)
    an:SetOrigin("CENTER", 0, 0)
    if smoothing then an:SetSmoothing(smoothing) end
  end)
end

local DIST = 40

local function SlideIn(x, y)
  return function(g)
    Move(g, 1, 0, x, y)
    Move(g, 2, 1, -x, -y, "OUT")
    Part(g, "Alpha", 2, 1, function(an) Fade(an, 0, 1) end)
  end
end

local function SlideOut(x, y)
  return function(g)
    Move(g, 1, 1, x, y, "IN")
    Part(g, "Alpha", 1, 1, function(an) Fade(an, 1, 0) end)
  end
end

local SHAKE = { 10, -20, 16, -12, 8, -4, 2 }

local BUILD = {
  ["start:fade"] = function(g) Part(g, "Alpha", 1, 1, function(an) Fade(an, 0, 1) end) end,
  ["start:grow"] = function(g)
    Part(g, "Scale", 1, 1, function(an) Scale(an, 0.2, 1) end)
    Part(g, "Alpha", 1, 1, function(an) Fade(an, 0, 1) end)
  end,
  ["start:shrink"] = function(g)
    Part(g, "Scale", 1, 1, function(an) Scale(an, 2, 1) an:SetSmoothing("OUT") end)
    Part(g, "Alpha", 1, 1, function(an) Fade(an, 0, 1) end)
  end,
  ["start:slide"] = function(g)
    Move(g, 1, 0, 0, -30)
    Move(g, 2, 1, 0, 30, "OUT")
    Part(g, "Alpha", 2, 1, function(an) Fade(an, 0, 1) end)
  end,
  ["start:slidetop"] = SlideIn(0, DIST),
  ["start:slidebottom"] = SlideIn(0, -DIST),
  ["start:slideleft"] = SlideIn(-DIST, 0),
  ["start:slideright"] = SlideIn(DIST, 0),
  ["start:spiral"] = function(g, t)
    Part(g, "Scale", 1, 1, function(an) Scale(an, 0.2, 1) end)
    Part(g, "Alpha", 1, 1, function(an) Fade(an, 0, 1) end)
    Turn(t, 1, 1, -360, "OUT")
  end,
  ["start:bounce"] = function(g)
    Move(g, 1, 0, 0, 50)
    Part(g, "Alpha", 2, 0.3, function(an) Fade(an, 0, 1) end)
    Move(g, 2, 0.5, 0, -50, "IN")
    Move(g, 3, 0.25, 0, 12, "OUT")
    Move(g, 4, 0.25, 0, -12, "IN")
  end,
  ["start:starshake"] = function(g)
    Part(g, "Alpha", 1, 1 / #SHAKE, function(an) Fade(an, 0, 1) end)
    for i, x in ipairs(SHAKE) do Move(g, i, 1 / #SHAKE, x, 0) end
  end,

  ["finish:fade"] = function(g) Part(g, "Alpha", 1, 1, function(an) Fade(an, 1, 0) end) end,
  ["finish:shrink"] = function(g)
    Part(g, "Scale", 1, 1, function(an) Scale(an, 1, 0.2) end)
    Part(g, "Alpha", 1, 1, function(an) Fade(an, 1, 0) end)
  end,
  ["finish:grow"] = function(g)
    Part(g, "Scale", 1, 1, function(an) Scale(an, 1, 2) an:SetSmoothing("IN") end)
    Part(g, "Alpha", 1, 1, function(an) Fade(an, 1, 0) end)
  end,
  ["finish:slide"] = SlideOut(0, 30),
  ["finish:slidetop"] = SlideOut(0, DIST),
  ["finish:slidebottom"] = SlideOut(0, -DIST),
  ["finish:slideleft"] = SlideOut(-DIST, 0),
  ["finish:slideright"] = SlideOut(DIST, 0),
  ["finish:spiral"] = function(g, t)
    Part(g, "Scale", 1, 1, function(an) Scale(an, 1, 0.2) end)
    Part(g, "Alpha", 1, 1, function(an) Fade(an, 1, 0) end)
    Turn(t, 1, 1, -360, "IN")
  end,
  ["finish:bounce"] = function(g)
    Move(g, 1, 0.25, 0, 12, "OUT")
    Move(g, 2, 0.75, 0, -52, "IN")
    Part(g, "Alpha", 2, 0.75, function(an) Fade(an, 1, 0) end)
  end,
  ["finish:starshake"] = function(g)
    local n = #SHAKE
    for i, x in ipairs(SHAKE) do Move(g, i, 0.6 / (n - 1), x, 0) end
    g.parts[n].weight = 0.4
    Part(g, "Alpha", n, 0.4, function(an) Fade(an, 1, 0) end)
  end,

  ["main:pulse"] = function(g)
    g:SetLooping("BOUNCE")
    Part(g, "Scale", 1, 0.5, function(an) Scale(an, 1, 1.12) an:SetSmoothing("IN_OUT") end)
  end,
  ["main:bounce"] = function(g)
    g:SetLooping("BOUNCE")
    Move(g, 1, 0.4, 0, 8, "OUT")
  end,
  ["main:flash"] = function(g)
    g:SetLooping("BOUNCE")
    Part(g, "Alpha", 1, 0.4, function(an) Fade(an, 1, 0.25) end)
  end,
  ["main:spin"] = function(g, t)
    g:SetLooping("REPEAT")
    Turn(t, 1, 2, -360)
  end,
  ["main:rotateright"] = function(g, t)
    g:SetLooping("REPEAT")
    Turn(t, 1, 2, -360)
  end,
  ["main:rotateleft"] = function(g, t)
    g:SetLooping("REPEAT")
    Turn(t, 1, 2, 360)
  end,
  ["main:shake"] = function(g)
    g:SetLooping("REPEAT")
    for i, x in ipairs({ 3, -6, 6, -3 }) do Move(g, i, 0.06, x, 0) end
  end,
  ["main:flip"] = function(g)
    g:SetLooping("BOUNCE")
    Part(g, "Scale", 1, 0.5, function(an) ScaleXY(an, 1, 1, 0.05, 1) an:SetSmoothing("IN") end)
  end,
  ["main:wobble"] = function(g, t)
    g:SetLooping("REPEAT")
    Turn(t, 1, 0.25, 12, "OUT")
    Turn(t, 2, 0.5, -24, "IN_OUT")
    Turn(t, 3, 0.25, 12, "IN")
  end,
  ["main:spiralpulse"] = function(g, t)
    g:SetLooping("REPEAT")
    Part(g, "Scale", 1, 1, function(an) Scale(an, 1, 1.12) an:SetSmoothing("IN_OUT") end)
    Part(g, "Scale", 2, 1, function(an) Scale(an, 1.12, 1) an:SetSmoothing("IN_OUT") end)
    Turn(t, 1, 2, -360)
  end,
  ["main:orbit"] = function(g)
    g:SetLooping("REPEAT")
    local R, N = 12, 12
    local px, py = 0, 0
    for i = 1, N do
      local a = 2 * math.pi * i / N
      local x, y = R * math.cos(a) - R, R * math.sin(a)
      Move(g, i, 2 / N, x - px, y - py)
      px, py = x, y
    end
  end,
}

Anim.CUSTOM_DEFAULTS = {
  start = { alpha = true, alphaFrom = 0, alphaTo = 1, translate = false, x = 0, y = -30, scale = false, scaleFrom = 0.5,
    scaleTo = 1, rotate = false, degrees = 360, color = false, colorFrom = { 1, 1, 1, 1 }, colorTo = { 1, 1, 1, 1 },
    smoothing = "OUT" },
  main = { alpha = true, alphaFrom = 1, alphaTo = 0.4, translate = false, x = 0, y = 6, scale = false, scaleFrom = 1,
    scaleTo = 1.1, rotate = false, degrees = 360, color = false, colorFrom = { 1, 1, 1, 1 }, colorTo = { 1, 0.3, 0.3, 1 },
    smoothing = "IN_OUT", loop = "BOUNCE" },
  finish = { alpha = true, alphaFrom = 1, alphaTo = 0, translate = false, x = 0, y = 30, scale = false, scaleFrom = 1,
    scaleTo = 0.5, rotate = false, degrees = -360, color = false, colorFrom = { 1, 1, 1, 1 }, colorTo = { 1, 1, 1, 1 },
    smoothing = "IN" },
}

local function Custom(phase, animCfg)
  local c = type(animCfg) == "table" and type(animCfg.custom) == "table" and animCfg.custom or {}
  local def = Anim.CUSTOM_DEFAULTS[phase] or Anim.CUSTOM_DEFAULTS.start
  return function(key)
    local v = c[key]
    if v == nil then return def[key] end
    return v
  end
end

local function CustomSig(get)
  return (get("alpha") and "a" or "") .. (get("translate") and "t" or "") .. (get("scale") and "s" or "")
    .. (get("rotate") and "r" or "") .. (get("color") and "c" or "")
end

local function BuildCustom(sig)
  return function(g, t)
    if sig:find("a") then g.alpha = Part(g, "Alpha", 1, 1) end
    if sig:find("t") then g.move = Part(g, "Translation", 1, 1) end
    if sig:find("s") then g.scale = Part(g, "Scale", 1, 1) end
    if sig:find("r") and t then g.turn = Part(t, "Rotation", 1, 1) end
  end
end

local function ColorTargets(r)
  local list = {}
  if r.kind == "icon" or r.kind == "bar" then list[#list + 1] = r.icon end
  if r.kind == "texture" then list[#list + 1] = r.tex end
  if r.kind == "bar" and r.bar.GetStatusBarTexture then list[#list + 1] = r.bar:GetStatusBarTexture() end
  if r.kind == "progress" then list[#list + 1] = r.prog.fg end
  for _, fs in ipairs(r.texts or {}) do
    if fs:IsShown() then list[#list + 1] = fs end
  end
  return list
end

local function Paint(target, c1, c2, p)
  local function L(i) return (c1[i] or 1) + ((c2[i] or 1) - (c1[i] or 1)) * p end
  if target.SetTextColor then target:SetTextColor(L(1), L(2), L(3), L(4))
  elseif target.SetVertexColor then target:SetVertexColor(L(1), L(2), L(3), L(4)) end
end

local function SetupCustom(r, g, phase, get)
  local smooth = get("smoothing") or "NONE"
  if g.alpha then Fade(g.alpha, Num(get("alphaFrom"), 0), Num(get("alphaTo"), 1)) end
  if g.move then g.move:SetOffset(Num(get("x"), 0), Num(get("y"), 0)) end
  if g.scale then Scale(g.scale, math.max(0.01, Num(get("scaleFrom"), 1)), math.max(0.01, Num(get("scaleTo"), 1))) end
  if g.turn then
    g.turn:SetDegrees(Num(get("degrees"), 360))
    g.turn:SetOrigin("CENTER", 0, 0)
  end
  for _, an in ipairs(g.parts) do an:SetSmoothing(smooth) end
  if g.twin then
    for _, an in ipairs(g.twin.parts) do an:SetSmoothing(smooth) end
  end
  local loop = "NONE"
  if phase == "main" then loop = get("loop") == "REPEAT" and "REPEAT" or "BOUNCE" end
  g:SetLooping(loop)
  if g.twin then g.twin:SetLooping(loop) end
  local colored = get("color")
  local c1, c2 = get("colorFrom") or {}, get("colorTo") or {}
  local carrier = g.parts[1]
  g:SetScript("OnUpdate", colored and function()
    local p = carrier.GetSmoothProgress and carrier:GetSmoothProgress() or carrier:GetProgress() or 0
    for _, target in ipairs(ColorTargets(r)) do Paint(target, c1, c2, p) end
  end or nil)
  local function Restore()
    if colored and r.cfg then A.Region.Layout(r, r.cfg, r.ov) end
  end
  g:SetScript("OnFinished", Restore)
  g:SetScript("OnStop", function()
    if g.twin then g.twin:Stop() end
    Restore()
  end)
end

local function TurnTarget(r)
  if r.kind == "texture" then return r.tex, "tex" end
  if r.kind == "icon" or r.kind == "bar" then return r.icon, "icon" end
end

local TURN_ONLY = { ["main:spin"] = true, ["main:rotateleft"] = true, ["main:rotateright"] = true, ["main:wobble"] = true }

function Anim.Shows(kind, phase, preset)
  if kind == "texture" or kind == "icon" or kind == "bar" then return true end
  return not TURN_ONLY[tostring(phase) .. ":" .. tostring(preset)]
end

function Anim.Choices(list, kind, phase, keep, noCustom)
  local out = {}
  for _, item in ipairs(type(list) == "table" and list or {}) do
    local v = type(item) == "table" and item.value
    if v == keep or (Anim.Shows(kind, phase, v) and not (noCustom and v == "custom")) then out[#out + 1] = item end
  end
  return out
end

local function Group(r, key, build)
  local target, tname = TurnTarget(r)
  local slot = key .. ":" .. tostring(tname)
  r.anims = r.anims or {}
  local g = r.anims[slot]
  if g then return g end
  g = r:CreateAnimationGroup()
  g.parts = {}
  local t
  if target then
    t = target:CreateAnimationGroup()
    t.parts = {}
  end
  build(g, t)
  if #g.parts == 0 or key:find(":custom:") then
    local carrier = Part(g, "Animation", 1, 1)
    table.remove(g.parts)
    table.insert(g.parts, 1, carrier)
  end
  if t and #t.parts > 0 then
    t:SetLooping(g:GetLooping() or "NONE")
    g.twin = t
    r.anims[slot .. ":turn"] = t
    g:SetScript("OnStop", function() t:Stop() end)
  end
  r.anims[slot] = g
  return g
end

function Anim.Play(r, phase, preset, seconds, animCfg, slot)
  if not preset or preset == "none" then return nil end
  seconds = math.max(0.01, Num(seconds, 0.2))
  local key, build, get = phase .. ":" .. preset, BUILD[phase .. ":" .. preset], nil
  if preset == "custom" then
    get = Custom(phase, animCfg)
    local sig = CustomSig(get)
    key = key .. ":" .. sig
    build = BuildCustom(sig)
  end
  if not build then return nil end
  if slot then key = key .. ":" .. slot end
  local g = Group(r, key, build)
  -- A pooled region may still carry the finish handler of the aura that used it before.
  g:SetScript("OnFinished", nil)
  if get then SetupCustom(r, g, phase, get) end
  for _, an in ipairs(g.parts) do an:SetDuration(an.weight * seconds) end
  local t = g.twin
  if t then
    for _, an in ipairs(t.parts) do an:SetDuration(an.weight * seconds) end
    t:Stop()
  end
  g:Stop()
  g:Play()
  if t then t:Play() end
  return g
end

function Anim.Preview(phase, animCfg)
  local r = A.Region.preview
  if not (r and r.cfg and r:GetParent() ~= UIParent and r:IsShown()) then return false end
  animCfg = type(animCfg) == "table" and animCfg or {}
  local seconds
  if phase == "main" then
    seconds = 1 / math.max(0.05, Num(animCfg.speed, 1))
  else
    seconds = Num(animCfg.duration, 0.2)
  end
  return Anim.Play(r, phase, animCfg.preset, seconds, animCfg) ~= nil
end
