local LP = LuaPad
local A = LP.Aura
local Region = LP.Aura.Region

local Pool = {}
LP.Aura.Pool = Pool

-- Frames can't be destroyed, so they are used again.
local spareRegions, spareFrames = {}, {}

function Pool.TakeRegion(parent)
  local r = table.remove(spareRegions)
  if r then
    r:SetParent(parent)
  else
    r = Region.New(parent)
  end
  return r
end

local function StopAnims(r)
  for _, g in pairs(r.anims or {}) do g:Stop() end
end

function Pool.ReleaseRegion(r)
  StopAnims(r)
  r:SetScript("OnUpdate", nil)
  Region.SetGlow(r, false)
  r:Hide()
  r.state, r.cfg, r.lpOwner, r.lpGroupAt, r.since = nil, nil, nil, nil, nil
  if A.Group and A.Group.Forget then A.Group.Forget(r) end
  r:SetParent(UIParent)
  spareRegions[#spareRegions + 1] = r
end

function Pool.TakeFrame()
  return table.remove(spareFrames) or CreateFrame("Frame")
end

function Pool.ReleaseFrame(f)
  f:UnregisterAllEvents()
  f:SetScript("OnEvent", nil)
  spareFrames[#spareFrames + 1] = f
end
