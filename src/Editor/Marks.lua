local LP = LuaPad
local CE = LP.CodeEditor

local errTex

function CE.PlaceErrLine()
  if CE.errDot then
    CE.errDot:SetShown(CE.errLine ~= nil and CE.errLine <= CE.lineCount)
    if CE.errLine then
      CE.errDot:ClearAllPoints()
      CE.errDot:SetPoint("TOPLEFT", CE.gutter, "TOPLEFT", -CE.MARK_W + 1, -((CE.errLine - 1) * CE.lineH + (CE.lineH - 6) / 2))
      CE.errDot.shape:SetColor(CE.errWarn and LP.Look.C.amber or LP.Look.C.red)
    end
  end
  if CE.errLine and CE.errLine <= CE.lineCount then
    local y = -(6 + (CE.errLine - 1) * CE.lineH)
    errTex:ClearAllPoints()
    errTex:SetPoint("TOPLEFT", CE.content, "TOPLEFT", 0, y)
    errTex:SetPoint("TOPRIGHT", CE.content, "TOPRIGHT", 40, y)
    errTex:SetHeight(CE.lineH)
    CE.Tint(errTex, CE.errWarn and "amber" or "red", 0.16)
    errTex:Show()
  else
    errTex:Hide()
  end
end

function CE.CursorLine()
  if not CE.curLine and CE.edit then
    local plain, pos = LP.Strip(CE.edit:GetText(), CE.edit:GetCursorPosition())
    CE.curLine = select(2, plain:sub(1, pos):gsub("\n", "")) + 1
  end
  return CE.curLine
end

function CE.SetErrLine(line, warn)
  CE.errLine = line
  CE.errWarn = line and warn or nil
  CE.UpdateGutter()
  CE.PlaceErrLine()
end
local notes = {}

function CE.SetLineNotes(map)
  if not CE.content then return end
  local n = 0
  if map and next(map) then
    local lines, i = {}, 0
    for l in (CE.lastPlain .. "\n"):gmatch("(.-)\n") do i = i + 1 lines[i] = l end
    for line, text in pairs(map) do
      if lines[line] then
        n = n + 1
        local fs = notes[n]
        if not fs then
          fs = CE.content:CreateFontString(nil, "ARTWORK")
          fs:SetFontObject(CE.Font)
          local c = LP.Look.C.dim
          fs:SetTextColor(c[1], c[2], c[3])
          notes[n] = fs
        end
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", CE.content, "TOPLEFT", 8 + CE.Width(lines[line]) + 18, -(6 + (line - 1) * CE.lineH))
        fs:SetText("-- " .. LP.Util.EscapePipes(tostring(text)))
        fs:Show()
      end
    end
  end
  for i = n + 1, #notes do notes[i]:Hide() end
end
local bracketA, bracketB, pairsFor, pairsMap

local function PlaceBracket(tex, idx)
  local before = CE.lastPlain:sub(1, idx - 1)
  local line = select(2, before:gsub("\n", "")) + 1
  local lineStart = (before:match(".*\n()") or 1)
  local x = 8 + CE.Width(CE.lastPlain:sub(lineStart, idx - 1))
  tex:ClearAllPoints()
  tex:SetPoint("TOPLEFT", CE.content, "TOPLEFT", x, -(6 + (line - 1) * CE.lineH))
  tex:SetSize(math.max(2, CE.Width(CE.lastPlain:sub(idx, idx))), CE.lineH)
  tex:Show()
end

function CE.UpdateBrackets()
  if not bracketA then return end
  bracketA:Hide()
  bracketB:Hide()
  if not LP.EditorExtras or LP.Setting("matchBrackets") ~= 1 or not CE.edit:HasFocus() or #CE.lastPlain > 30000 then return end
  if pairsFor ~= CE.lastPlain then
    pairsMap = LP.EditorExtras.BracketPairs(CE.lastPlain)
    pairsFor = CE.lastPlain
  end
  local pos = CE.CursorPlain()
  for _, idx in ipairs({ pos, pos + 1 }) do
    local other = pairsMap[idx]
    if other then
      PlaceBracket(bracketA, idx)
      PlaceBracket(bracketB, other)
      return
    end
  end
end

local curTex

function CE.PlaceCurLine()
  if not (CE.edit:HasFocus() and LP.Setting("highlightLine") == 1) then return end
  curTex:ClearAllPoints()
  local plain, bytePos = LP.Strip(CE.edit:GetText(), CE.edit:GetCursorPosition())
  local _, before = plain:sub(1, bytePos):gsub("\n", "")
  local ty = -(6 + before * CE.lineH)
  curTex:SetPoint("TOPLEFT", CE.content, "TOPLEFT", 0, ty)
  curTex:SetPoint("TOPRIGHT", CE.content, "TOPRIGHT", 40, ty)
  curTex:SetHeight(CE.lineH)
  curTex:Show()
end

function CE.HideMarks()
  curTex:Hide()
  bracketA:Hide()
  bracketB:Hide()
end

function CE.BuildMarks()
  errTex = CE.content:CreateTexture(nil, "BACKGROUND")
  CE.Tint(errTex, "red", 0.16)
  errTex:Hide()
  curTex = CE.content:CreateTexture(nil, "BACKGROUND")
  CE.Tint(curTex, "itemOn")
  curTex:Hide()
  bracketA = CE.content:CreateTexture(nil, "BACKGROUND")
  CE.Tint(bracketA, "lime", 0.35)
  bracketA:Hide()
  bracketB = CE.content:CreateTexture(nil, "BACKGROUND")
  CE.Tint(bracketB, "lime", 0.35)
  bracketB:Hide()
end
