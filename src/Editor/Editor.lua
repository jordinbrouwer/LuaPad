local LP = LuaPad
local CE = LP.CodeEditor

function CE.LineCount()
  return CE.lineCount
end

function CE.SetShown(show)
  CE.area:SetShown(show and true or false)
end

function CE.IsShown()
  return CE.area and CE.area:IsVisible() or false
end

function CE.SetReadOnly(flag)
  CE.readOnly = flag and true or false
  if not CE.edit then return end
  -- The edit box stays enabled so text can be copied; typing is undone in OnTextChanged.
  if CE.edit.SetEnabled then CE.edit:SetEnabled(true) end
end

function CE.Focus()
  CE.edit:SetFocus()
end

function CE.ClearFocus()
  CE.edit:ClearFocus()
end

function CE.AttachTo(frame)
  if not CE.area or CE.area:GetParent() == frame then
    if CE.area then
      CE.area:ClearAllPoints()
      CE.area:SetAllPoints(frame)
    end
    return
  end
  CE.area:SetParent(frame)
  CE.area:ClearAllPoints()
  CE.area:SetAllPoints(frame)
end

CE.API = {}
function CE.API.Plain() return CE.lastPlain end
function CE.API.LineH() return CE.lineH end
function CE.API.LineCount() return CE.lineCount end
function CE.API.Locate(x, y) return CE.Locate(x, y) end

function CE.API.MouseInText()
  local x, y = GetCursorPosition()
  local s = CE.scroll:GetEffectiveScale()
  return x / s - CE.scroll:GetLeft() + CE.scroll:GetHorizontalScroll() - 8,
    CE.scroll:GetTop() - y / s + CE.scroll:GetVerticalScroll() - 6
end
function CE.API.CursorPlain() return CE.CursorPlain() end

function CE.API.CursorSpot()
  return (CE.curX or 0) - CE.scroll:GetHorizontalScroll() + CE.GUTTER_W,
    (CE.curY or 0) + (CE.curH or CE.lineH) - CE.scroll:GetVerticalScroll() + CE.TOP + 2
end

function CE.Build(frame, parent)
  -- The theme is applied after this file loaded.
  CE.Font:SetTextColor(unpack(LP.Look.C.ink))
  CE.area = CreateFrame("Frame", nil, parent)
  CE.area:SetAllPoints(parent)
  CE.inner = CreateFrame("Frame", nil, CE.area)
  CE.inner:SetPoint("TOPLEFT", CE.area, "TOPLEFT", 0, 0)
  CE.inner:SetPoint("BOTTOMRIGHT", CE.area, "BOTTOMRIGHT", 0, 0)

  CE.BuildGutter()
  CE.BuildEditBox()
  CE.BuildScrollbars()
  CE.BuildFind()

  -- Shown again, the scroll frame can keep a range of 0 and draw no text; hiding the child makes it measure again.
  local function Remeasure()
    if not CE.area:IsVisible() then return end
    CE.content:Hide()
    CE.content:Show()
    if CE.scroll.UpdateScrollChildRect then CE.scroll:UpdateScrollChildRect() end
    CE.MeasureLineHeight()
    CE.Relayout(true)
    CE.scroll:SetVerticalScroll(math.min(CE.scroll:GetVerticalScroll(), CE.scroll:GetVerticalScrollRange()))
  end
  CE.area:SetScript("OnShow", function()
    C_Timer.After(0, Remeasure)
    C_Timer.After(0.1, Remeasure)
  end)

  CE.measure = frame:CreateFontString(nil, "ARTWORK")
  CE.measure:SetFontObject(CE.Font)
  CE.measure:SetText("Ag")
  CE.MeasureLineHeight()
  if CE.FontSize() ~= CE.FONT_DEFAULT then CE.SetFontSize(CE.FontSize()) end
  CE.API.edit, CE.API.scroll, CE.API.area, CE.API.content = CE.edit, CE.scroll, CE.area, CE.content
  return CE.area
end
