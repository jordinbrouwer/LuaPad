local LP = LuaPad
local Secret = LP.Util.Secret
local Region = LP.Aura.Region
local Aura = LP.Aura.Instance

local glowOwner = {}
local glowStyle = {}
local borders = {}
local GLOW_KEY = "LuaPadExt"

local function GlowLib()
  return LibStub and LibStub("LibCustomGlow-1.0", true)
end

local function Border(f, style)
  local look = Region.GLOW_PLAIN[style] or Region.GLOW_PLAIN.pixel
  local g = borders[f]
  if g then
    g.look = look
    for i, e in ipairs(g.edges) do
      if i <= 2 then e:SetHeight(look.size) else e:SetWidth(look.size) end
    end
    return g
  end
  g = CreateFrame("Frame", nil, f)
  g:SetPoint("TOPLEFT", f, "TOPLEFT", -3, 3)
  g:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 3, -3)
  g.edges, g.look = {}, look
  for i = 1, 4 do
    local e = g:CreateTexture(nil, "OVERLAY")
    e:SetTexture("Interface\\Buttons\\WHITE8X8")
    e:SetBlendMode("ADD")
    g.edges[i] = e
  end
  local t, b, l, r = unpack(g.edges)
  t:SetPoint("TOPLEFT") t:SetPoint("TOPRIGHT") t:SetHeight(look.size)
  b:SetPoint("BOTTOMLEFT") b:SetPoint("BOTTOMRIGHT") b:SetHeight(look.size)
  l:SetPoint("TOPLEFT") l:SetPoint("BOTTOMLEFT") l:SetWidth(look.size)
  r:SetPoint("TOPRIGHT") r:SetPoint("BOTTOMRIGHT") r:SetWidth(look.size)
  g:SetScript("OnUpdate", function(self)
    local k = self.look
    self:SetAlpha(k.low + (1 - k.low) * math.abs(math.cos(GetTime() * math.pi / (2 * k.seconds))))
  end)
  borders[f] = g
  return g
end

function Aura.GlowOff(f)
  local style = glowStyle[f]
  glowStyle[f], glowOwner[f] = nil, nil
  local lib = GlowLib()
  if lib and style and style ~= "border" then
    if style == "button" then pcall(lib.ButtonGlow_Stop, f)
    elseif style == "autocast" then pcall(lib.AutoCastGlow_Stop, f, GLOW_KEY)
    elseif style == "proc" then pcall(lib.ProcGlow_Stop, f, GLOW_KEY)
    else pcall(lib.PixelGlow_Stop, f, GLOW_KEY) end
  end
  if borders[f] then borders[f]:Hide() end
end

function Aura.GlowOn(f, style, color, owner)
  if glowStyle[f] then Aura.GlowOff(f) end
  local lib = GlowLib()
  local c = { Region.RGBA(color, { 0.95, 0.95, 0.32, 1 }) }
  if lib then
    if style == "proc" and not lib.ProcGlow_Start then style = "button" end
    if style == "button" then lib.ButtonGlow_Start(f, c)
    elseif style == "autocast" then lib.AutoCastGlow_Start(f, c, nil, nil, nil, nil, nil, GLOW_KEY)
    elseif style == "proc" then lib.ProcGlow_Start(f, { color = c, key = GLOW_KEY })
    else style = "pixel" lib.PixelGlow_Start(f, c, nil, nil, nil, nil, nil, nil, nil, GLOW_KEY) end
  else
    local g = Border(f, style)
    style = "border"
    g:SetFrameLevel(f:GetFrameLevel() + 5)
    for _, e in ipairs(g.edges) do e:SetVertexColor(c[1], c[2], c[3], c[4]) end
    g:Show()
  end
  glowStyle[f], glowOwner[f] = style, owner
end

local BAR_PREFIXES = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
  "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }

local function SpellButtons(spellID)
  local slots, out = {}, {}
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
      local b = _G[prefix .. i]
      local slot = b and (b.action or (b.GetAttribute and b:GetAttribute("action")))
      if slot and slots[slot] then out[#out + 1] = b end
    end
  end
  return out
end

function Aura:Unit(info)
  if info and type(info.unit) == "string" and not Secret(info.unit) then return info.unit end
  local t = self.cfg.triggers and self.cfg.triggers[Aura.InfoIndex(self.cfg)]
  return type(t) == "table" and type(t.unit) == "string" and t.unit or "player"
end

function Aura:GlowTargets(a, info)
  local target = a.target or "frame"
  if target == "spell" then return SpellButtons(tonumber(a.spell)) end
  if target == "unit" then
    local unit = (a.unit == nil or a.unit == "trigger") and self:Unit(info) or a.unit
    return Region.UnitFrames(unit)
  end
  local f = _G[strtrim(tostring(a.frame or ""))]
  if type(f) == "table" and f.GetObjectType then return { f } end
  return {}
end

function Aura:Unglow()
  for _, s in pairs(self.scopes) do
    for f in pairs(s.glows) do
      if glowOwner[f] == s then Aura.GlowOff(f) end
    end
    s.glows = {}
  end
end

function Aura.GlowOwner(f) return glowOwner[f] end
