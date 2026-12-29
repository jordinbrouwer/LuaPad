local LP = LuaPad
local Num = LP.Util.Num

LP.Aura = LP.Aura or {}
local Region = {}
LP.Aura.Region = Region

Region.WHITE = "Interface\\Buttons\\WHITE8X8"
Region.DISC = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local SPARK = "Interface\\CastingBar\\UI-CastingBar-Spark"

function Region.Clamp(v, lo, hi)
  if v < lo then return lo elseif v > hi then return hi end
  return v
end

function Region.RGBA(c, fallback)
  c = type(c) == "table" and c or fallback or { 1, 1, 1, 1 }
  return Num(c[1], 1), Num(c[2], 1), Num(c[3], 1), Num(c[4], 1)
end

function Region.Edges(parent, layer)
  local list = {}
  for i = 1, 4 do list[i] = parent:CreateTexture(nil, layer) end
  return list
end

function Region.PlaceEdges(list, frame, size, outset)
  local o = outset or 0
  local top, bottom, left, right = list[1], list[2], list[3], list[4]
  for _, e in ipairs(list) do e:ClearAllPoints() end
  top:SetPoint("TOPLEFT", frame, "TOPLEFT", -o, o)
  top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", o, o)
  top:SetHeight(size)
  bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -o, -o)
  bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", o, -o)
  bottom:SetHeight(size)
  left:SetPoint("TOPLEFT", frame, "TOPLEFT", -o, o)
  left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -o, -o)
  left:SetWidth(size)
  right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", o, o)
  right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", o, -o)
  right:SetWidth(size)
end

function Region.New(parent)
  local r = CreateFrame("Frame", nil, parent or UIParent)
  r:Hide()
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints()
  r.bg:SetTexture(Region.WHITE)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.tex = r:CreateTexture(nil, "ARTWORK")
  r.tex:SetAllPoints()
  r.cd = CreateFrame("Cooldown", nil, r, "CooldownFrameTemplate")
  r.cd:SetAllPoints(r.icon)
  if r.cd.SetHideCountdownNumbers then r.cd:SetHideCountdownNumbers(true) end
  if r.cd.SetDrawBling then r.cd:SetDrawBling(false) end
  r.bar = CreateFrame("StatusBar", nil, r)
  r.bar:SetMinMaxValues(0, 1)
  r.bar.bg = r.bar:CreateTexture(nil, "BACKGROUND")
  r.bar.bg:SetAllPoints()
  r.bar.spark = r.bar:CreateTexture(nil, "OVERLAY")
  r.bar.spark:SetTexture(SPARK)
  r.bar.spark:SetBlendMode("ADD")
  r.prog = CreateFrame("Frame", nil, r)
  r.prog:SetAllPoints()
  r.prog.bg = r.prog:CreateTexture(nil, "BACKGROUND", nil, 1)
  r.prog.bg:SetAllPoints()
  r.prog.fg = r.prog:CreateTexture(nil, "ARTWORK")
  r.prog.cd = CreateFrame("Cooldown", nil, r.prog, "CooldownFrameTemplate")
  r.prog.cd:SetAllPoints()
  if r.prog.cd.SetHideCountdownNumbers then r.prog.cd:SetHideCountdownNumbers(true) end
  if r.prog.cd.SetDrawBling then r.prog.cd:SetDrawBling(false) end
  if r.prog.cd.SetDrawEdge then r.prog.cd:SetDrawEdge(false) end
  r.prog:Hide()
  r.top = CreateFrame("Frame", nil, r)
  r.top:SetAllPoints()
  r.border = Region.Edges(r.top, "OVERLAY")
  r.texts = {}
  r.ticks = {}
  r.extras = {}
  return r
end

-- Older clients only know SetGradientAlpha.
function Region.Gradient(tex, dir, c1, c2)
  if not tex then return end
  local r1, g1, b1, a1 = Region.RGBA(c1, { 0.2, 0.6, 1, 1 })
  local r2, g2, b2, a2 = Region.RGBA(c2, { 1, 0.2, 0.2, 1 })
  dir = dir == "VERTICAL" and "VERTICAL" or "HORIZONTAL"
  if tex.SetGradient and CreateColor then
    if pcall(tex.SetGradient, tex, dir, CreateColor(r1, g1, b1, a1), CreateColor(r2, g2, b2, a2)) then return end
  end
  if tex.SetGradientAlpha then tex:SetGradientAlpha(dir, r1, g1, b1, a1, r2, g2, b2, a2) end
end

function Region.Desaturate(tex, amount)
  if tex.SetDesaturation then tex:SetDesaturation(amount) else tex:SetDesaturated(amount > 0) end
end
