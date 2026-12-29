local LP = LuaPad
local CE = LP.CodeEditor
local Clamp = LP.Util.Clamp

local vbar, hbar

local lastGutterN, lastGutterErr

function CE.UpdateGutter(force)
  local key = CE.errLine and (CE.errLine .. (CE.errWarn and "w" or "e"))
  if not force and lastGutterN == CE.lineCount and lastGutterErr == key then return end
  lastGutterN, lastGutterErr = CE.lineCount, key
  local mark = LP.Look.Hex(CE.errWarn and "amber" or "red")
  local t = {}
  for i = 1, CE.lineCount do
    t[i] = i == CE.errLine and (mark .. i .. "|r") or ("|cff4a4f5a" .. i .. "|r")
  end
  CE.gutter:SetText(table.concat(t, "\n"))
end

local function FitGutter()
  if not CE.measure then return end
  CE.measure:SetText(("0"):rep(math.max(2, #tostring(CE.lineCount))))
  local w = math.ceil(CE.measure:GetStringWidth()) + 6
  CE.measure:SetText("Ag")
  if w == CE.GUTTER_W then return end
  CE.GUTTER_W = w
  CE.gutterClip:SetWidth(CE.MARK_W + w)
  CE.gutter:SetWidth(w)
  CE.scroll:SetPoint("TOPLEFT", CE.area, "TOPLEFT", w, -CE.TOP - CE.findPad)
  hbar:SetPoint("BOTTOMLEFT", CE.inner, "BOTTOMLEFT", w, 1)
  CE.findBar:SetPoint("TOPLEFT", CE.area, "TOPLEFT", w, -CE.TOP)
end

-- The bar at the bottom has its own strip, so it never lies over the code.
local function PlaceLane()
  local lane = hbar:IsShown() and (LP.Look.BAR + 1) or 1
  if lane ~= CE.bottomLane then
    CE.bottomLane = lane
    CE.scroll:ClearAllPoints()
    CE.scroll:SetPoint("TOPLEFT", CE.area, "TOPLEFT", CE.GUTTER_W, -CE.TOP - CE.findPad)
    CE.scroll:SetPoint("BOTTOMRIGHT", CE.inner, "BOTTOMRIGHT", -(LP.Look.BAR + 1), lane)
    CE.gutterClip:ClearAllPoints()
    CE.gutterClip:SetPoint("TOPLEFT", CE.area, "TOPLEFT", -CE.MARK_W, -CE.TOP - CE.findPad)
    CE.gutterClip:SetPoint("BOTTOMLEFT", CE.inner, "BOTTOMLEFT", -CE.MARK_W, lane)
    vbar:ClearAllPoints()
    vbar:SetPoint("TOPRIGHT", CE.area, "TOPRIGHT", -1, -CE.TOP)
    vbar:SetPoint("BOTTOMRIGHT", CE.inner, "BOTTOMRIGHT", -1, lane)
  end
end

local measuredW = 0

function CE.Relayout(quick)
  if not CE.edit then return end
  local _, newlines = CE.lastPlain:gsub("\n", "")
  CE.lineCount = newlines + 1
  FitGutter()
  local viewW, viewH = CE.scroll:GetWidth(), CE.scroll:GetHeight()
  local textW
  if quick then
    textW = measuredW
  else
    CE.overlay:SetText(CE.edit:GetText())
    textW = CE.overlay:GetStringWidth()
    measuredW = textW
  end
  -- From the line count: the measured string can come out taller, which let you scroll past the last line.
  local textH = CE.lineCount * CE.lineH
  CE.content:SetSize(math.max(viewW, textW + 24), math.max(viewH, textH + 12))
  if vbar then
    if CE.scroll.UpdateScrollChildRect then CE.scroll:UpdateScrollChildRect() end
    vbar:SetShown(CE.scroll:GetVerticalScrollRange() > 1)
    hbar:SetShown(CE.scroll:GetHorizontalScrollRange() > 1)
    PlaceLane()
  end
  CE.UpdateGutter()
  CE.PlaceErrLine()
end

local function PlaceGutter(offset)
  CE.gutter:ClearAllPoints()
  CE.gutter:SetPoint("TOPLEFT", CE.gutterClip, "TOPLEFT", CE.MARK_W, -6 + offset)
end

CE.FONT_MIN, CE.FONT_MAX, CE.FONT_DEFAULT = 9, 20, 12

function CE.FontSize()
  return tonumber(LuaPadDB and LuaPadDB.fontSize) or CE.FONT_DEFAULT
end

function CE.SetFontSize(size)
  size = Clamp(math.floor(tonumber(size) or CE.FONT_DEFAULT), CE.FONT_MIN, CE.FONT_MAX)
  if LuaPadDB then LuaPadDB.fontSize = size ~= CE.FONT_DEFAULT and size or nil end
  CE.SetCodeFont(size)
  if not CE.edit then return end
  CE.MeasureLineHeight()
  CE.UpdateGutter(true)
  CE.Relayout()
  CE.RefreshMarks()
end

function CE.MeasureLineHeight()
  local one = CE.measure:GetStringHeight()
  CE.measure:SetText(("Ag\n"):rep(39) .. "Ag")
  local many = CE.measure:GetStringHeight()
  CE.measure:SetText("Ag")
  local h = (many and one and many > one) and (many - one) / 39 or one
  if h and h > 0 then CE.lineH = h end
  if vbar then vbar.step = CE.lineH * 3 end
end

function CE.BuildGutter()
  CE.gutterClip = CreateFrame("Frame", nil, CE.area)
  CE.gutterClip:SetPoint("TOPLEFT", CE.area, "TOPLEFT", -CE.MARK_W, -CE.TOP)
  CE.gutterClip:SetPoint("BOTTOMLEFT", CE.inner, "BOTTOMLEFT", -CE.MARK_W, LP.Look.BAR + 1)
  CE.gutterClip:SetWidth(CE.MARK_W + CE.GUTTER_W)
  CE.gutterClip:SetClipsChildren(true)
  CE.gutter = CE.gutterClip:CreateFontString(nil, "ARTWORK")
  CE.gutter:SetFontObject(CE.Font)
  CE.gutter:SetWidth(CE.GUTTER_W)
  CE.gutter:SetJustifyH("LEFT")
  CE.gutter:SetJustifyV("TOP")
  CE.gutter:SetSpacing(0)
  PlaceGutter(0)
  CE.errDot = LP.Look.Dot(CE.gutterClip, LP.Look.C.red)
  CE.errDot:Hide()
end

function CE.BuildScrollbars()
  local S = LP.Look.BAR
  vbar = LP.Look.Scrollbar(CE.area, true)
  vbar:SetPoint("TOPRIGHT", CE.area, "TOPRIGHT", -3, -CE.TOP - 4)
  vbar:SetPoint("BOTTOMRIGHT", CE.inner, "BOTTOMRIGHT", -3, S + 3)
  vbar.step = CE.lineH * 3
  hbar = LP.Look.Scrollbar(CE.area, false)
  hbar:SetPoint("BOTTOMLEFT", CE.inner, "BOTTOMLEFT", CE.GUTTER_W, 1)
  hbar:SetPoint("BOTTOMRIGHT", CE.inner, "BOTTOMRIGHT", -(S + 3), 1)
  hbar.step = 60
  vbar:Hide()
  hbar:Hide()
  vbar:SetFrameLevel(CE.scroll:GetFrameLevel() + 10)
  hbar:SetFrameLevel(CE.scroll:GetFrameLevel() + 10)

  CE.scroll:SetScript("OnScrollRangeChanged", function(self, xrange, yrange)
    CE.syncing = true
    vbar:SetMinMaxValues(0, yrange)
    hbar:SetMinMaxValues(0, xrange)
    CE.syncing = false
    vbar:SetShown(yrange > 1)
    hbar:SetShown(xrange > 1)
    PlaceLane()
    local vh, vw = self:GetHeight(), self:GetWidth()
    vbar:SetThumbLength(Clamp(vh * vh / (vh + yrange), 24, math.max(24, vh)))
    hbar:SetThumbLength(Clamp(vw * vw / (vw + xrange), 24, math.max(24, vw)))
  end)
  CE.scroll:SetScript("OnVerticalScroll", function(_, offset)
    CE.syncing = true
    vbar:SetValue(offset)
    CE.syncing = false
    PlaceGutter(offset)
  end)
  CE.scroll:SetScript("OnHorizontalScroll", function(_, offset)
    CE.syncing = true
    hbar:SetValue(offset)
    CE.syncing = false
  end)
  CE.scroll:SetScript("OnSizeChanged", function() CE.Relayout() end)
  vbar:SetScript("OnValueChanged", function(_, value) if not CE.syncing then CE.scroll:SetVerticalScroll(value) end end)
  hbar:SetScript("OnValueChanged", function(_, value) if not CE.syncing then CE.scroll:SetHorizontalScroll(value) end end)
  CE.scroll:EnableMouse(true)
  CE.scroll:SetScript("OnMouseDown", function(self, button)
    if button ~= "LeftButton" or CE.readOnly then return end
    if LP.CodeAssist then LP.CodeAssist.Hide() end
    local x, y = GetCursorPosition()
    local s = self:GetEffectiveScale()
    CE.PlaceCursorAt(x / s - self:GetLeft() + self:GetHorizontalScroll() - 8,
      self:GetTop() - y / s + self:GetVerticalScroll() - 6)
  end)
  CE.scroll:EnableMouseWheel(true)
  CE.scroll:SetScript("OnMouseWheel", function(self, delta)
    if IsControlKeyDown() then
      CE.SetFontSize(CE.FontSize() + delta)
    elseif IsShiftKeyDown() then
      self:SetHorizontalScroll(Clamp(self:GetHorizontalScroll() - delta * 60, 0, self:GetHorizontalScrollRange()))
    else
      self:SetVerticalScroll(Clamp(self:GetVerticalScroll() - delta * CE.lineH * 3, 0, self:GetVerticalScrollRange()))
    end
  end)
end
