local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
function K.Tip(frame, text, key, body)
  local function v(x) if type(x) == "function" then return x() end return x end
  function frame:ShowTip()
    local t = v(text)
    if not t then return end
    local k = v(key)
    LP.Tooltip.Show(self, self.tipAt or "RIGHT", k and (t .. "   " .. LP.Look.Hex("dim") .. k .. "|r") or t, v(body))
  end
  frame:HookScript("OnEnter", function(self) self:ShowTip() end)
  frame:HookScript("OnLeave", function(self) LP.Tooltip.Hide(self) end)
  return frame
end

local bubble
function K.FirstTip(frame, key, text)
  if not (frame and key and LuaPadDB) then return end
  LuaPadDB.tipsSeen = LuaPadDB.tipsSeen or {}
  if LuaPadDB.tipsSeen[key] or not frame:IsVisible() then return end
  if bubble and bubble:IsShown() and bubble.key ~= key then return end
  if not bubble then
    bubble = CreateFrame("Frame", nil, UIParent)
    bubble:SetFrameStrata("DIALOG")
    bubble:EnableMouse(true)
    bubble:SetClampedToScreen(true)
    bubble.plate = K.Plate(bubble, K.R_PANEL, C.field, C.line)
    bubble.text = K.Text(bubble, "")
    bubble.text:SetPoint("LEFT", 10, 0)
    bubble.ok = K.Button(bubble, "Got it", function()
      LuaPadDB.tipsSeen[bubble.key] = true
      bubble:Hide()
    end, "lime")
    bubble.ok:SetPoint("LEFT", bubble.text, "RIGHT", 10, 0)
    bubble:Hide()
  end
  bubble.key = key
  bubble.text:SetText(text)
  bubble:SetSize(math.ceil(bubble.text:GetStringWidth()) + bubble.ok:GetWidth() + 30, K.CTRL_H + 8)
  bubble:SetScale(K.WindowScale())
  bubble:ClearAllPoints()
  bubble:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 0, -4)
  if bubble.owner ~= frame then
    bubble.owner = frame
    if not frame.firstTipHooked then
      frame.firstTipHooked = true
      frame:HookScript("OnHide", function(self) if bubble.owner == self then bubble:Hide() end end)
    end
  end
  bubble:Show()
  return bubble
end
function K.TipDone(key)
  if not LuaPadDB then return end
  LuaPadDB.tipsSeen = LuaPadDB.tipsSeen or {}
  LuaPadDB.tipsSeen[key] = true
  if bubble and bubble.key == key then bubble:Hide() end
end

function K.HideFirstTip() if bubble then bubble:Hide() end end
