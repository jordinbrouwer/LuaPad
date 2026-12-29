local LP = LuaPad
local Secret = LP.Util.Secret
local Region = LP.Aura.Region

function Region.Nameplate(unit)
  local get = C_NamePlate and C_NamePlate.GetNamePlateForUnit
  if not get then return nil end
  local ok, plate = pcall(get, unit)
  return ok and type(plate) == "table" and plate or nil
end

local ADDON_FRAMES = { "^ElvUF_", "^Grid2", "^Cell", "^Vd%d", "^VuhDo", "^SUFUnit", "^SUFHeader", "^PitBull4_" }
-- Only when asked: going through every frame is slow in a full raid.
local frames
local first = {}

local function Scan()
  local list = {}
  local f = EnumerateFrames and EnumerateFrames()
  while f do
    local ok, name = pcall(f.GetName, f)
    if ok and type(name) == "string" then
      for _, p in ipairs(ADDON_FRAMES) do
        if name:find(p) then
          list[#list + 1] = f
          break
        end
      end
    end
    f = EnumerateFrames(f)
  end
  for _, b in pairs({ PlayerFrame, TargetFrame, FocusFrame, PetFrame }) do list[#list + 1] = b end
  for i = 1, 4 do
    list[#list + 1] = _G["PartyMemberFrame" .. i]
    list[#list + 1] = PartyFrame and PartyFrame["MemberFrame" .. i]
  end
  for i = 1, 5 do list[#list + 1] = _G["CompactPartyFrameMember" .. i] end
  for i = 1, 40 do list[#list + 1] = _G["CompactRaidFrame" .. i] end
  frames = list
end

function Region.ForgetUnitFrames()
  frames, first = nil, {}
end

local function Shows(f, unit)
  local fu = type(f) == "table" and (f.unit or (f.GetAttribute and f:GetAttribute("unit")))
  if type(fu) ~= "string" or not f:IsVisible() then return false end
  if fu == unit then return true end
  local ok, same = pcall(UnitIsUnit, fu, unit)
  return ok and not Secret(same) and same and true or false
end

function Region.UnitFrames(unit)
  if not frames then Scan() end
  local out = {}
  for _, f in ipairs(frames) do
    if Shows(f, unit) then out[#out + 1] = f end
  end
  return out
end

function Region.UnitFrame(unit)
  local f = first[unit]
  if f and frames and Shows(f, unit) then return f end
  if not frames then Scan() end
  f = nil
  for _, x in ipairs(frames) do
    if Shows(x, unit) then
      f = x
      break
    end
  end
  first[unit] = f
  return f
end
