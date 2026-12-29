local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local Plain = LP.Util.Plain
local Picker = {}
LP.AuraPicker = Picker
local seen, banner, shield, watcher, onPick, wasDown, hooked

local function Hook()
  if hooked or not (GameTooltip and hooksecurefunc) then return end
  hooked = true
  for name, how in pairs({ SetUnitAura = { "index" }, SetUnitBuff = { "index", "HELPFUL" }, SetUnitDebuff = { "index", "HARMFUL" },
    SetUnitBuffByAuraInstanceID = { "instance", "HELPFUL" }, SetUnitDebuffByAuraInstanceID = { "instance", "HARMFUL" } }) do
    if GameTooltip[name] then
      hooksecurefunc(GameTooltip, name, function(_, unit, a, b)
        seen = { unit = unit, a = a, filter = how[2] or b or "HELPFUL", kind = how[1] }
      end)
    end
  end
  GameTooltip:HookScript("OnHide", function() seen = nil end)
end

local SINGLE = { player = true, target = true, focus = true, pet = true }
local MANY = { party = "group", raid = "group", boss = "boss", arena = "arena", nameplate = "nameplate" }
local function RuleUnit(unit)
  if SINGLE[unit] then return unit end
  return MANY[(unit:match("^(%a+)%d+$"))]
end

function Picker.Read(s)
  if not s then return nil end
  local unit = Plain(s.unit)
  if type(unit) ~= "string" then return nil end
  local ok, a = pcall(function()
    local CU = C_UnitAuras
    if s.kind == "instance" then return CU and CU.GetAuraDataByAuraInstanceID and CU.GetAuraDataByAuraInstanceID(unit, s.a) end
    if CU and CU.GetAuraDataByIndex then return CU.GetAuraDataByIndex(unit, s.a, s.filter) end
    if UnitAura then
      local name, icon, _, _, _, _, _, _, _, id = UnitAura(unit, s.a, s.filter)
      return name and { name = name, icon = icon, spellId = id }
    end
  end)
  if not ok or type(a) ~= "table" then return nil end
  local name = Plain(a.name)
  if type(name) ~= "string" or name == "" then return nil end
  LP.Aura.Container.Learn(name, a.spellId)
  local harm = Plain(a.isHarmful)
  if harm == nil then harm = tostring(s.filter):find("HARMFUL") ~= nil end
  return { name = name, icon = Plain(a.icon), id = Plain(a.spellId), unit = RuleUnit(unit) or "player",
    auraType = harm and "HARMFUL" or "HELPFUL", where = "picked on screen" }
end

function Picker.Stop()
  if banner then banner:Hide() shield:Hide() end
  if watcher then watcher:SetScript("OnUpdate", nil) end
  onPick = nil
  if W.frame and not W.Fighting(function() W.frame:Show() end) then W.frame:Show() end
end

local function Watch()
  local down = IsMouseButtonDown and IsMouseButtonDown("LeftButton")
  if down and not wasDown and seen and GameTooltip:IsShown() and not (banner and banner:IsMouseOver()) then
    local got = Picker.Read(seen)
    if got then
      local fn = onPick
      Picker.Stop()
      if fn then fn(got) end
    end
  end
  wasDown = down
end

function Picker.Start(fn)
  Hook()
  onPick, seen, wasDown = fn, nil, true
  if not banner then
    banner = CreateFrame("Frame", nil, UIParent)
    banner:SetFrameStrata("FULLSCREEN_DIALOG")
    banner:SetFrameLevel(9100)
    banner:SetHeight(40)
    banner:SetPoint("TOP", 0, -60)
    banner:EnableMouse(true)
    K.Plate(banner, K.R_PANEL, C.field, C.line)
    local t = K.Text(banner, "Click a buff or debuff on your screen")
    t:SetPoint("LEFT", 14, 0)
    local stop = K.Button(banner, "Stop", Picker.Stop, "quiet")
    stop:SetPoint("RIGHT", -10, 0)
    banner:SetWidth(math.ceil(t:GetStringWidth()) + stop:GetWidth() + 40)
    banner:SetScript("OnKeyDown", function(self, key)
      if InCombatLockdown and InCombatLockdown() then return end
      self:SetPropagateKeyboardInput(key ~= "ESCAPE")
      if key == "ESCAPE" then Picker.Stop() end
    end)
    watcher = CreateFrame("Frame")
    shield = K.ClickShield()
  end
  -- Passing keys on may not change in combat, so they are only listened to out of combat.
  if banner.EnableKeyboard and not (InCombatLockdown and InCombatLockdown()) then banner:EnableKeyboard(true) end
  banner:Show()
  shield:Show()
  watcher:SetScript("OnUpdate", Watch)
  if W.frame then W.frame:Hide() end
end
