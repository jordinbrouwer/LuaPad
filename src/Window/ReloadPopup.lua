local LP = LuaPad

local popup, shade

local function StillHere()
  C_Timer.After(1, function() LP.Notice("The game blocked the reload", "Type /reload in chat.", "warn", 12) end)
end

-- Only reached without a mouse click on the button: with the keyboard or from a menu. The game refuses a reload from there.
function LP.Reload()
  if InCombatLockdown() then return LP.Notice("Can't reload in combat", "Try again after combat, or type /reload in chat.", "warn", 12) end
  LP.Notice("Click Reload with your mouse", "Or type /reload in chat.", "warn", 12)
end

-- The game refuses a reload from an addon, also after a real click. So while the mouse is on one of our reload buttons, an
-- unseen button of the game's own kind lies over it, which types /reload. It is not attached to our frames: they would get locked in combat.
local cover
local function Uncover()
  if not cover or not cover.over or InCombatLockdown() then return end
  local b = cover.over
  cover.over = nil
  cover:Hide()
  b:Paint(false)
end

local function Cover(b)
  if InCombatLockdown() or not b:GetLeft() then return end
  if not cover then
    cover = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    cover:SetFrameStrata("TOOLTIP")
    cover:RegisterForClicks("AnyUp", "AnyDown")
    cover:SetAttribute("useOnKeyDown", false)
    cover:SetAttribute("type", "macro")
    cover:SetAttribute("macrotext", "/reload")
    cover:SetScript("PostClick", function(_, _, down) if not down then StillHere() end end)
    cover:SetScript("OnUpdate", function(self) if self.over and not (self.over:IsVisible() and self.over:IsMouseOver()) then Uncover() end end)
    cover:RegisterEvent("PLAYER_REGEN_DISABLED")
    cover:SetScript("OnEvent", Uncover)
  end
  local k = b:GetEffectiveScale() / UIParent:GetEffectiveScale()
  cover:ClearAllPoints()
  cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", b:GetLeft() * k, b:GetBottom() * k)
  cover:SetSize(b:GetWidth() * k, b:GetHeight() * k)
  cover.over = b
  cover:Show()
  b:Paint(true)
end

-- when: for a button that only reloads sometimes.
function LP.ReloadButton(b, when)
  b:HookScript("OnEnter", function() if not when or when() then Cover(b) end end)
  return b
end

-- Scripts set or hooked on a frame the snippet didn't make stay until a reload.
function LP.NeedsReload(code)
  code = (code or ""):gsub("%-%-%[(=*)%[.-%]%1%]", ""):gsub("%-%-[^\n]*", "")
  local own = { self = true }
  for name in code:gmatch("([%a_][%w_%.]*)%s*=%s*CreateFrame%s*%(") do own[name] = true end
  for name in code:gmatch("local%s+([%a_][%w_]*)%s*=%s*CreateFrame%s*%(") do own[name] = true end
  for recv, call in code:gmatch("([%a_][%w_%.]*)%s*:%s*([%a]+Script)%s*%(") do
    if (call == "HookScript" or call == "SetScript") and not own[recv] then
      return recv .. ":" .. call
    end
  end
end

local function Build()
  local K = LP.Look
  local C = K.C
  shade = CreateFrame("Button", nil, UIParent)
  shade:SetAllPoints(UIParent)
  shade:SetFrameStrata("FULLSCREEN_DIALOG")
  shade:SetFrameLevel(200)
  K.Shade(shade)
  shade:Hide()
  K.OnEscape(shade, shade.Hide, function(_, key)
    if key == "TAB" then return K.Focus.Step(IsShiftKeyDown() and -1 or 1) end
  end)
  K.Focus.Modal(shade)
  popup = CreateFrame("Frame", "LuaPadReloadPopup", shade)
  popup:SetSize(440, 180)
  popup:SetPoint("CENTER", shade, "CENTER", 0, 20)
  popup:EnableMouse(true)
  K.Plate(popup, K.R_PANEL, C.panel, C.line)
  local title = K.Text(popup, "Reload your game first", "h")
  title:SetPoint("TOPLEFT", 20, -16)
  popup.Text = K.Text(popup, "", "body", C.dim)
  popup.Text:SetPoint("TOPLEFT", 20, -48)
  popup.Text:SetPoint("RIGHT", popup, "RIGHT", -20, 0)
  popup.Text:SetWordWrap(true)
  popup.Text:SetJustifyV("TOP")
  local now = LP.ReloadButton(K.Button(popup, "Reload now", LP.Reload, "on"))
  now:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -20, 16)
  local later = K.Button(popup, "Later", function() shade:Hide() end, "quiet")
  later:SetPoint("RIGHT", now, "LEFT", -14, 0)
end

function LP.AskReload(text)
  if not popup then Build() end
  popup.Text:SetText(text)
  local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  if focus and focus.ClearFocus then focus:ClearFocus() end
  shade:Show()
end

function LP.CheckReload(code)
  local call = LP.NeedsReload(code)
  if not call then return end
  LP.AskReload(("This snippet changes a part of the game with |cfff0b040%s|r. The old version keeps running until you reload.\n\nTip: write HookScript(frame, \"OnShow\", fn) instead, then you don't need to reload."):format(call))
end
