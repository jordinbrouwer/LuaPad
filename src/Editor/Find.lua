local LP = LuaPad
local CE = LP.CodeEditor
local BoxText = LP.Util.BoxText

local replaceEdit, findCount, matchTex
local matchAt
CE.findPad = 0

function CE.ForgetMatch()
  matchAt = nil
  if matchTex then matchTex:Hide() end
end

local function FindAll(needle)
  local found = {}
  if needle == "" then return found end
  local hay, low = CE.lastPlain:lower(), needle:lower()
  local i = 1
  while #found < 5000 do
    local s = hay:find(low, i, true)
    if not s then break end
    found[#found + 1] = s
    i = s + #low
  end
  return found
end

local function ShowMatch(s, len)
  local before = CE.lastPlain:sub(1, s - 1)
  local line = select(2, before:gsub("\n", "")) + 1
  local lineStart = (before:match(".*\n()") or 1)
  local x = 8 + CE.Width(CE.lastPlain:sub(lineStart, s - 1))
  matchTex:ClearAllPoints()
  matchTex:SetPoint("TOPLEFT", CE.content, "TOPLEFT", x, -(6 + (line - 1) * CE.lineH))
  matchTex:SetSize(math.max(2, CE.Width(CE.lastPlain:sub(s, s + len - 1))), CE.lineH)
  matchTex:Show()
  -- Moving the cursor scrolls the match into view without taking focus from the find box.
  CE.edit:SetCursorPosition(LP.MapToColored(CE.edit:GetText(), s + len - 1))
end

function CE.RefreshMarks()
  if matchAt and matchTex:IsShown() then ShowMatch(matchAt, #BoxText(CE.findEdit)) end
  CE.UpdateBrackets()
  CE.PlaceCurLine()
end

local function FindNext(back)
  local needle = BoxText(CE.findEdit)
  local found = FindAll(needle)
  if #found == 0 then
    CE.ForgetMatch()
    findCount:SetText(needle == "" and "" or "|cffff6b6bnot found|r")
    return
  end
  local pos = CE.CursorPlain()
  local pick
  if back then
    for i = #found, 1, -1 do if found[i] + #needle - 1 < pos - #needle + 1 then pick = i break end end
    pick = pick or #found
  else
    for i, s in ipairs(found) do if s > pos - #needle + 1 then pick = i break end end
    pick = pick or 1
  end
  matchAt = found[pick]
  findCount:SetText(("%d / %d"):format(pick, #found))
  ShowMatch(found[pick], #needle)
end

local function ReplaceOne()
  if CE.readOnly then return end
  local needle, with = BoxText(CE.findEdit), BoxText(replaceEdit)
  local s = matchAt
  if not s or needle == "" or CE.lastPlain:sub(s, s + #needle - 1):lower() ~= needle:lower() then FindNext() return end
  CE.ReplacePlain(CE.lastPlain:sub(1, s - 1) .. with .. CE.lastPlain:sub(s + #needle), s - 1 + #with)
  CE.findEdit:SetFocus()
  FindNext()
end

local function ReplaceAll()
  if CE.readOnly then return end
  local needle, with = BoxText(CE.findEdit), BoxText(replaceEdit)
  local found = FindAll(needle)
  if #found == 0 then return end
  local out, last = {}, 1
  for _, s in ipairs(found) do
    out[#out + 1] = CE.lastPlain:sub(last, s - 1)
    out[#out + 1] = with
    last = s + #needle
  end
  out[#out + 1] = CE.lastPlain:sub(last)
  CE.ReplacePlain(table.concat(out), 0)
  CE.ForgetMatch()
  findCount:SetText(("replaced %d"):format(#found))
  CE.findEdit:SetFocus()
end

local function SetFindPad(pad)
  CE.findPad = pad
  CE.scroll:SetPoint("TOPLEFT", CE.area, "TOPLEFT", CE.GUTTER_W, -CE.TOP - pad)
  CE.gutterClip:SetPoint("TOPLEFT", CE.area, "TOPLEFT", -CE.MARK_W, -CE.TOP - pad)
  CE.Relayout()
end

function CE.OpenFind()
  if not CE.findBar then return end
  CE.findBar:Show()
  SetFindPad(CE.findBar:GetHeight())
  CE.findEdit:SetFocus()
  CE.findEdit:HighlightText()
end

function CE.CloseFind()
  CE.findBar:Hide()
  SetFindPad(0)
  CE.ForgetMatch()
  findCount:SetText("")
  CE.edit:SetFocus()
end

function CE.BuildFind()
  CE.findBar = CreateFrame("Frame", nil, CE.area)
  CE.findBar:SetPoint("TOPLEFT", CE.area, "TOPLEFT", CE.GUTTER_W, -CE.TOP)
  CE.findBar:SetPoint("TOPRIGHT", CE.area, "TOPRIGHT", -(LP.Look.BAR + 1), -CE.TOP)
  CE.findBar:SetHeight(32)
  CE.findBar:SetFrameLevel(CE.area:GetFrameLevel() + 25)
  CE.findBar:EnableMouse(true)
  local Look = LP.Look
  local bg = CE.findBar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  CE.Tint(bg, "field")
  local line = Look.Hair(CE.findBar)
  line:SetHeight(1)
  line:SetPoint("BOTTOMLEFT") line:SetPoint("BOTTOMRIGHT")

  local function Field(w)
    local box = Look.Input(CE.findBar, w, function() return "" end, function() end)
    box.edit:SetScript("OnEditFocusLost", nil)
    return box.edit, box
  end
  local function Btn(text, fn) return Look.Button(CE.findBar, text, fn, "quiet") end
  local findBox, replaceBox
  CE.findEdit, findBox = Field(150)
  findBox:SetPoint("LEFT", CE.findBar, "LEFT", 6, 0)
  CE.findEdit:SetScript("OnEnterPressed", function() FindNext(IsShiftKeyDown()) end)
  CE.findEdit:SetScript("OnEscapePressed", CE.CloseFind)
  CE.findEdit:SetScript("OnTextChanged", function(_, user) if user then FindNext() end end)
  CE.findEdit:SetScript("OnTabPressed", function() replaceEdit:SetFocus() end)
  replaceEdit, replaceBox = Field(130)
  replaceBox:SetPoint("LEFT", findBox, "RIGHT", 6, 0)
  replaceEdit:SetScript("OnEnterPressed", ReplaceOne)
  replaceEdit:SetScript("OnEscapePressed", CE.CloseFind)
  replaceEdit:SetScript("OnTabPressed", function() CE.findEdit:SetFocus() end)
  for _, e in ipairs({ { CE.findEdit, "Find", findBox }, { replaceEdit, "Replace with", replaceBox } }) do
    local hint = e[3].hint
    hint:SetText(e[2])
    hint:Show()
    e[1]:HookScript("OnTextChanged", function(self) hint:SetShown(self:GetText() == "") end)
  end
  local nextBtn = Btn("Next", function() FindNext() end)
  nextBtn:SetPoint("LEFT", replaceBox, "RIGHT", 10, 0)
  local repBtn = Btn("Replace", ReplaceOne)
  repBtn:SetPoint("LEFT", nextBtn, "RIGHT", 8, 0)
  local allBtn = Btn("Replace all", ReplaceAll)
  allBtn:SetPoint("LEFT", repBtn, "RIGHT", 8, 0)
  local close = Btn("Close", CE.CloseFind)
  close:SetPoint("RIGHT", CE.findBar, "RIGHT", -6, 0)
  findCount = Look.Text(CE.findBar, "", "body", Look.C.dim)
  Look.Tip(nextBtn, "Next match", "Enter", "Shift Enter goes back.")
  Look.Tip(repBtn, "Replace this one and go to the next")
  Look.Tip(allBtn, "Replace every match", nil, "Ctrl Z undoes it.")
  Look.Tip(close, "Close", "Esc")
  local function Arrange()
    local w = CE.findBar:GetWidth() or 0
    local buttons, wide = { close, allBtn, repBtn, nextBtn }, 6
    for _, b in ipairs(buttons) do wide = wide + b:GetWidth() + 4 end
    local two = w - wide - 64 < 220
    CE.findBar:SetHeight(two and 62 or 32)
    SetFindPad(CE.findBar:IsShown() and CE.findBar:GetHeight() or 0)
    local y1, y2 = two and 15 or 0, two and -15 or 0
    for _, b in ipairs(buttons) do b:ClearAllPoints() end
    close:SetPoint("RIGHT", CE.findBar, "RIGHT", -6, y1)
    if two then
      nextBtn:SetPoint("RIGHT", close, "LEFT", -4, 0)
      allBtn:SetPoint("RIGHT", CE.findBar, "RIGHT", -6, y2)
      repBtn:SetPoint("RIGHT", allBtn, "LEFT", -4, 0)
    else
      allBtn:SetPoint("RIGHT", close, "LEFT", -4, 0)
      repBtn:SetPoint("RIGHT", allBtn, "LEFT", -4, 0)
      nextBtn:SetPoint("RIGHT", repBtn, "LEFT", -4, 0)
    end
    local field = two and math.max(96, w - 60 - close:GetWidth() - nextBtn:GetWidth() - 20) or math.floor((w - wide - 64 - 18) / 2)
    findBox:SetWidth(math.min(260, field)) replaceBox:SetWidth(math.min(260, field))
    findBox:ClearAllPoints() findBox:SetPoint("LEFT", CE.findBar, "LEFT", 6, y1)
    replaceBox:ClearAllPoints()
    if two then replaceBox:SetPoint("LEFT", CE.findBar, "LEFT", 6, y2) else replaceBox:SetPoint("LEFT", findBox, "RIGHT", 6, 0) end
    findCount:ClearAllPoints() findCount:SetPoint("LEFT", two and findBox or replaceBox, "RIGHT", 8, 0)
  end
  CE.findBar:SetScript("OnShow", Arrange)
  CE.findBar:SetScript("OnSizeChanged", Arrange)
  CE.findBar:Hide()

  matchTex = CE.content:CreateTexture(nil, "BACKGROUND")
  CE.Tint(matchTex, "amber", 0.35)
  matchTex:Hide()
end
