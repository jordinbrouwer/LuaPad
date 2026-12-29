local LP = LuaPad
local A = LP.Aura
local Num = LP.Util.Num
local Region = LP.Aura.Region
local Aura = LP.Aura.Instance

function Aura:Arranged()
  return self.cloning and A.Group ~= nil and A.Group.Arrange ~= nil and (self.mode == "preview" or not self.unitAnchored)
end

function Aura:PlaceRegion()
  local r = self.region
  if not r then return end
  local eff, ov = self:Effective(), self.extraOv or {}
  if self.mode == "preview" then
    local d, parent = eff.display or {}, r:GetParent()
    local k = self.parent and self.parent.fitK or self.fit or 1
    r:SetScale(math.max(0.1, Num(ov.scale or d.scale, 1)) * k)
    r:SetFrameLevel(parent:GetFrameLevel() + 2)
    if self.parent and self:Arranged() then return end
    r:ClearAllPoints()
    r:SetPoint("CENTER", parent, "CENTER", self.fitX or 0, self.fitY or 0)
  elseif Aura.Owned(r) then
    local before = r:GetScale()
    Region.Scale(r, eff, ov)
    if r:GetScale() ~= before then Aura.GroupChanged(self) end
  elseif self.parent and self:Arranged() then
    Region.Scale(r, eff, ov)
  else
    local home = Region.Place(r, eff, ov, self:Unit(self:Info()))
    if self.mode == "edit" and (not self.parent or self.key == 1) then home = true end
    if self.unitAnchored and home == self.homeless then
      self.homeless = not home
      if self.shown then
        r:SetShown(self:OnScreen())
        Aura.GroupChanged(self)
      end
    end
  end
end

function Aura:Place()
  if self.cloning and not self.parent then
    for _, c in pairs(self.cloneMap) do
      c.eff = false
      c:PlaceRegion()
    end
    self:LayoutClones()
  else
    self.eff = nil
    self:PlaceRegion()
  end
end

function Aura:LayoutClones()
  if not self:Arranged() then return end
  local entries = {}
  for _, e in ipairs(self:CloneEntries()) do
    if not Aura.Owned(e.region) then entries[#entries + 1] = e end
  end
  local d = self.cfg.display or {}
  if self.mode == "preview" then return self:FitClones(entries, d.clones) end
  local own, w, h = d.anchorPoint or "CENTER", Num(d.width, 56) * Num(d.scale, 1), Num(d.height, 56) * Num(d.scale, 1)
  local ox = own:find("LEFT") and -w / 2 or own:find("RIGHT") and w / 2 or 0
  local oy = own:find("BOTTOM") and -h / 2 or own:find("TOP") and h / 2 or 0
  for _, e in ipairs(entries) do
    local c = self.cloneMap[e.key]
    local cd = c and c:Effective().display or d
    e.dx, e.dy = Num(cd.x, 0) - Num(d.x, 0), Num(cd.y, 0) - Num(d.y, 0)
  end
  local anchor = { frame = Region.AnchorTarget(d) or UIParent, point = d.point or "CENTER", x = Num(d.x, 0) - ox, y = Num(d.y, 0) - oy }
  A.Group.Arrange(entries, d.clones, anchor)
end

A.PREVIEW_MIN = 0.4

local function FitShare(box, w, h)
  local bw, bh = Num(box:GetWidth(), 0) - 16, Num(box:GetHeight(), 0) - 16
  if bw <= 0 or bh <= 0 or w <= 0 or h <= 0 then return 1 end
  return math.max(A.PREVIEW_MIN, math.min(1, bw / w, bh / h))
end

function Aura:FitPreview()
  local r = self.region
  if not r or self.parent or self.mode ~= "preview" then return self.fitK or self.fit or 1 end
  local main = self.cfg.anim and self.cfg.anim.main
  local grows = main and (main.preset == "pulse" or main.preset == "spiralpulse")
  local s = Num(r:GetScale(), 1) / (self.fit or 1) * (grows and 1.12 or 1)
  local x1, x2, y2, y1 = Region.Bounds(r)
  self.fit = FitShare(self.parentFrame, (x2 - x1) * s, (y2 - y1) * s)
  local box = self.parentFrame
  if self.cfg.kind == "text" and self.fit >= 1 and x2 > x1 and y2 > y1 then
    self.fit = math.max(1, math.min(2, 0.7 * box:GetHeight() / ((y2 - y1) * s), 0.9 * box:GetWidth() / ((x2 - x1) * s)))
  end
  self.fitX, self.fitY = -(x1 + x2) / 2, -(y1 + y2) / 2
  self:PlaceRegion()
  return self.fit
end

function Aura:FitClones(entries, settings)
  local box, G = self.parentFrame, A.Group
  local s = {}
  for k, v in pairs(type(settings) == "table" and settings or {}) do s[k] = v end
  s.animate = false
  self.fitK = 1
  for _, e in ipairs(entries) do e.region.lpOwner:PlaceRegion() end
  local placed = G.Arrange(entries, s, { frame = box, point = "CENTER" })
  if #placed == 0 then return end
  local x1, y1, x2, y2 = math.huge, math.huge, -math.huge, -math.huge
  for _, r in ipairs(placed) do
    local at, sc = r.lpGroupAt, Num(r:GetScale(), 1)
    local l, rt, t, b = Region.Bounds(r)
    x1, x2 = math.min(x1, at.x + l * sc), math.max(x2, at.x + rt * sc)
    y1, y2 = math.min(y1, at.y + b * sc), math.max(y2, at.y + t * sc)
  end
  local k = FitShare(box, x2 - x1, y2 - y1)
  self.fitK = k
  for _, e in ipairs(entries) do e.region.lpOwner:PlaceRegion() end
  for _, key in ipairs({ "space", "radius", "stagger" }) do s[key] = Num(s[key], G.DEFAULTS[key] or 0) * k end
  G.Arrange(entries, s, { frame = box, point = "CENTER", x = -(x1 + x2) / 2 * k, y = -(y1 + y2) / 2 * k })
end
