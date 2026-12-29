local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen

local function BuildFrame()
  local f = CreateFrame("Frame", "LuaPadWindow", UIParent)
  W.frame = f
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetResizable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) if not LuaPadDB.locked2 then self:StartMoving() end end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    W.SaveSpot()
    W.PlaceWindow()
  end)
  f:Hide()
  K.Plate(f, K.R_PANEL, C.panel, C.line)
  return f
end

local function BuildFade(f)
  local fadeWait = 0
  f:HookScript("OnUpdate", function(self, elapsed)
    fadeWait = fadeWait - elapsed
    if fadeWait > 0 then return end
    fadeWait = 0.15
    local base = (LP.Setting("windowAlpha") or 100) / 100
    local away = (LP.Setting("fadeAway") or 0) > 0 and not self:IsMouseOver() and not W.sizing
      and not (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus())
    local want = away and math.min(base, (LP.Setting("fadeAway") or 45) / 100) or base
    if math.abs((self:GetAlpha() or 1) - want) > 0.01 then self:SetAlpha(want) end
  end)
end

-- In combat the game locks keys and frames, so the window stays closed. open runs after the fight.
local reopen
function W.Fighting(open)
  if not InCombatLockdown() then return false end
  reopen = open
  LP.ShowNotice({ key = "fight", title = "Not in combat", msg = "LuaPad opens when the fight is over.", seconds = 4 })
  return true
end

local watch = CreateFrame("Frame")
watch:RegisterEvent("PLAYER_REGEN_DISABLED")
watch:RegisterEvent("PLAYER_REGEN_ENABLED")
watch:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_REGEN_DISABLED" then
    if not (W.frame and W.frame:IsShown()) then return end
    reopen = function() W.frame:Show() end
    W.frame:Hide()
    LP.ShowNotice({ key = "fight", title = "Closed for combat", msg = "LuaPad opens again when the fight is over.", seconds = 4 })
  else
    LP.HideNotice("fight")
    local open = reopen
    reopen = nil
    if open then open() end
  end
end)

function W.Build()
  if W.frame then return W.frame end
  LP.Extensions.LoadBackground(true)
  local f = BuildFrame()
  W.BuildTopBar(f)
  W.BuildColumn(f)
  W.BuildSplit(f, W.list)
  W.PlaceWindow()
  W.BuildKeys(f)
  f:HookScript("OnShow", function()
    W.CheckUnsaved()
    if LP.WhatsNew and LP.WhatsNew.CheckOnOpen then LP.WhatsNew.CheckOnOpen() end
  end)
  LP.Canvas.Watch(f)
  f:HookScript("OnShow", LP.PlaceToasts)
  f:HookScript("OnHide", LP.WindowClosed)
  BuildFade(f)
  W.BuildSizing(f)
  LP.Window.ApplyEscape()
  LP.Window.ApplyAppearance()
  W.BuildList(W.list)
  for _, s in pairs(W.screens) do
    s.frame = CreateFrame("Frame", nil, W.body)
    s.frame:SetAllPoints(W.body)
    s.frame:Hide()
    s.Build(s.frame)
  end
  return f
end

function W.Register(name, screen) W.screens[name] = screen end

function W.Show(name, arg, arg2)
  if W.Fighting(function() W.Show(name, arg, arg2) end) then return end
  W.Build()
  K.CloseMenu()
  local s = W.screens[name]
  if not s then return end
  if W.current and W.current ~= s then
    if W.current.Hide then W.current.Hide() end
    W.current.frame:Hide()
  end
  W.current, W.currentName = s, name
  if name == "list" then LuaPadDB.selected = nil end
  W.PlaceWindow()
  s.frame:Show()
  if (name == "rule" or name == "lua") and type(arg) == "table" and arg.id then W.Remember(arg) end
  if s.Show then s.Show(arg, arg2) end
  if s.Layout then s.Layout() end
  if W.RefreshList then W.RefreshList() end
  W.frame:Show()
end

function W.Relayout()
  if not W.frame or not W.frame:IsShown() then return end
  W.PlaceWindow()
  if W.sizing then LP.PlaceToasts() W.PlaceBody() end
  if W.current and W.current.Layout then W.current.Layout() end
  if W.RefreshList then W.RefreshList() end
  local CE = LP.CodeEditor
  if CE and CE.Relayout and W.currentName == "lua" then CE.Relayout() end
end

function W.Toggle()
  if W.Fighting(W.Toggle) then return end
  W.Build()
  if W.frame:IsShown() then W.frame:Hide() return end
  W.frame:Show()
  if not W.current then W.Home() end
end

function W.Home() W.Show(#LuaPadDB.snippets == 0 and "new" or "list") end

W.Register("list", { Build = function() end })
