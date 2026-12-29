local LP = LuaPad
local Region = LP.Aura.Region

local function CustomGlow()
  return LibStub and LibStub("LibCustomGlow-1.0", true)
end

Region.GLOW_PLAIN = {
  pixel = { size = 2, low = 0.55, seconds = 0.5 },
  button = { size = 4, low = 0.2, seconds = 0.6 },
  autocast = { size = 2, low = 0, seconds = 0.2 },
  proc = { size = 6, low = 0.35, seconds = 0.3 },
}

local function PlainGlow(style)
  return Region.GLOW_PLAIN[style] or Region.GLOW_PLAIN.pixel
end

local function FallbackGlow(r, style)
  local g = r.glowFrame
  if not g then
    g = CreateFrame("Frame", nil, r)
    g:SetAllPoints()
    g.edges = Region.Edges(g, "OVERLAY")
    for _, e in ipairs(g.edges) do
      e:SetTexture(Region.WHITE)
      e:SetBlendMode("ADD")
    end
    g.anim = g:CreateAnimationGroup()
    g.anim:SetLooping("BOUNCE")
    g.fade = g.anim:CreateAnimation("Alpha")
    g.fade:SetFromAlpha(1)
    r.glowFrame = g
  end
  local look = PlainGlow(style)
  Region.PlaceEdges(g.edges, g, look.size, look.size)
  g.fade:SetToAlpha(look.low)
  g.fade:SetDuration(look.seconds)
  g.outset = look.size
  return g
end

local function StopGlow(r)
  local lib = CustomGlow()
  if lib and r.glowLib then
    if r.glowLib == "button" then lib.ButtonGlow_Stop(r)
    elseif r.glowLib == "autocast" then lib.AutoCastGlow_Stop(r, "LuaPad")
    else lib.PixelGlow_Stop(r, "LuaPad") end
  end
  r.glowLib = nil
  if r.glowFrame then
    r.glowFrame.anim:Stop()
    r.glowFrame:Hide()
  end
end

-- plain: without the glow library, whose scripts never run in a frame of the game.
function Region.SetGlow(r, on, glow, plain)
  glow = glow or {}
  local style = glow.style or "pixel"
  local cr, cg, cb, ca = Region.RGBA(glow.color, { 1, 0.8, 0.2, 1 })
  local key = on and table.concat({ style, cr, cg, cb, ca }, ":") or nil
  if r.glowKey == key then return end
  r.glowKey = key
  StopGlow(r)
  if not on then return end
  local lib = not plain and CustomGlow()
  local color = { cr, cg, cb, ca }
  if lib then
    r.glowLib = style
    if style == "button" then lib.ButtonGlow_Start(r, color)
    elseif style == "autocast" then lib.AutoCastGlow_Start(r, color, nil, nil, nil, nil, nil, "LuaPad")
    else lib.PixelGlow_Start(r, color, nil, nil, nil, nil, nil, nil, nil, "LuaPad") end
    return
  end
  local g = FallbackGlow(r, style)
  g:SetFrameLevel(r.top:GetFrameLevel() + 1)
  for _, e in ipairs(g.edges) do e:SetVertexColor(cr, cg, cb, ca) end
  g:Show()
  g.anim:Play()
end
