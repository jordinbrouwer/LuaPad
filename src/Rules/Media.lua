local LP = LuaPad
local B = LP.Builder

B.BUILTIN_FONTS = {
  { value = "Default", path = function() return STANDARD_TEXT_FONT end },
  { value = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF" },
  { value = "Arial Narrow", path = "Fonts\\ARIALN.TTF" },
  { value = "Morpheus", path = "Fonts\\MORPHEUS.TTF" },
  { value = "Skurri", path = "Fonts\\SKURRI.TTF" },
}
local ELLESMERE_EXPRESSWAY = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Expressway.TTF"

local function Media()
  return LibStub and LibStub("LibSharedMedia-3.0", true)
end

local function AddonLoaded(name)
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  return f and f(name) and true or false
end

function B.FontPath(name)
  for _, f in ipairs(B.BUILTIN_FONTS) do
    if f.value == name then return type(f.path) == "function" and f.path() or f.path end
  end
  local lsm = Media()
  local path = lsm and name and lsm:IsValid("font", name) and lsm:Fetch("font", name)
  if path then return path end
  if name == "Expressway" and AddonLoaded("EllesmereUI") then return ELLESMERE_EXPRESSWAY end
  return STANDARD_TEXT_FONT
end

function B.FontList()
  local list, seen = {}, {}
  local function Add(name)
    if name and not seen[name] then
      seen[name] = true
      list[#list + 1] = { value = name, label = name }
    end
  end
  for _, f in ipairs(B.BUILTIN_FONTS) do Add(f.value) end
  if AddonLoaded("EllesmereUI") then Add("Expressway") end
  local lsm = Media()
  if lsm then
    local names = lsm:List("font") or {}
    for _, name in ipairs(names) do Add(name) end
  end
  return list
end

B.OUTLINES = {
  { value = "outline", label = "Outline", flags = "OUTLINE" },
  { value = "thick", label = "Thick outline", flags = "THICKOUTLINE" },
  { value = "shadow", label = "Shadow", flags = "", shadow = true },
  { value = "mono", label = "Pixel (sharp)", flags = "OUTLINE, MONOCHROME" },
  { value = "none", label = "None", flags = "" },
}

function B.StyleText(fs, size, font, outline)
  local o = B.Find(B.OUTLINES, outline or "outline") or B.OUTLINES[1]
  if not fs:SetFont(B.FontPath(font), size, o.flags) then
    fs:SetFont(STANDARD_TEXT_FONT, size, o.flags)
  end
  if o.shadow then
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetShadowOffset(2, -2)
  else
    fs:SetShadowOffset(0, 0)
  end
end

B.BUILTIN_BAR_TEXTURES = {
  { value = "Blizzard", path = "Interface\\TargetingFrame\\UI-StatusBar" },
  { value = "Flat", path = "Interface\\Buttons\\WHITE8X8" },
  { value = "Raid", path = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
  { value = "Skills", path = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar" },
}

function B.BarTexturePath(name)
  for _, t in ipairs(B.BUILTIN_BAR_TEXTURES) do
    if t.value == name then return t.path end
  end
  local lsm = Media()
  local path = lsm and name and lsm:IsValid("statusbar", name) and lsm:Fetch("statusbar", name)
  return path or B.BUILTIN_BAR_TEXTURES[1].path
end

function B.BAR_TEXTURES()
  local list, seen = {}, {}
  for _, t in ipairs(B.BUILTIN_BAR_TEXTURES) do
    seen[t.value] = true
    list[#list + 1] = { value = t.value, label = t.value }
  end
  local lsm = Media()
  for _, name in ipairs(lsm and lsm:List("statusbar") or {}) do
    if not seen[name] then
      seen[name] = true
      list[#list + 1] = { value = name, label = name }
    end
  end
  return list
end
