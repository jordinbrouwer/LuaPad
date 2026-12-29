local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local L = LP.LuaScreen

local consoleText, consoleScroll
local consoleFilter = "all"
local SHOWN, waiting = 200, false
L.seenErrs = 0
local RECOLOR = { ["|cff6b7280"] = "dim", ["|cffff6b6b"] = "red", ["|cff7aa2f7"] = "blue" }
local function IsError(l) return l:find("|cffff6b6b", 1, true) ~= nil end

function L.ConsoleLines()
  local lines = LP.Console and LP.Console.Get and LP.Console.Get(L.snippet.id) or {}
  local all, errs = {}, {}
  for _, l in ipairs(lines) do
    l = type(l) == "table" and (l.text or "") or tostring(l)
    all[#all + 1] = l
    if IsError(l) then errs[#errs + 1] = l end
  end
  return all, errs
end

function L.ConsoleHas(err)
  local _, errs = L.ConsoleLines()
  for _, l in ipairs(errs) do if l:find(err, 1, true) then return true end end
  return false
end

-- The link to the line of the error, under the last thing in the console.
function L.ConsoleGo(line)
  L.console.go:SetShown(line ~= nil)
  if line then L.console.go:SetText("Go to line " .. line) end
  local atEnd = consoleScroll:AtEnd()
  consoleScroll:SetPoint("BOTTOMRIGHT", -12, line and 32 or 10)
  if atEnd then consoleScroll:ToEnd() end
end

function L.RefreshConsole()
  local all, errs = L.ConsoleLines()
  local list = consoleFilter == "errors" and errs or all
  local out, atEnd = {}, consoleScroll:AtEnd()
  for i = math.max(1, #list - SHOWN + 1), #list do out[#out + 1] = (list[i]:gsub("|cff%x%x%x%x%x%x", function(c) return RECOLOR[c] and K.Hex(RECOLOR[c]) end)) end
  consoleText:SetText(#out > 0 and table.concat(out, "\n") or LP.Look.Hex("dim") .. "Nothing here yet. Use Print(...) in your code to write here.|r")
  consoleText:SetWidth(consoleScroll:GetWidth())
  consoleScroll:Fit(consoleText:GetStringHeight())
  local what = L.snippet.id .. consoleFilter
  if atEnd or consoleScroll.of ~= what then consoleScroll.of = what consoleScroll:ToEnd() end
  L.console.filter:SetShown(consoleFilter == "errors" or #errs > 0 and #errs < #all)
  L.console.filter:Refresh()
end

local function CopyConsole()
  local all = L.ConsoleLines()
  local plain = {}
  for i, l in ipairs(all) do plain[i] = l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
  L.console.copy:SetText(table.concat(plain, "\n"))
  L.console.copyBox:Show()
  L.console.copy:SetFocus()
  L.console.copy:HighlightText()
end

function L.BuildConsoleButton(line)
  L.consoleBtn = K.IconButton(line, "terminal", "Console", function()
    L.console:SetShown(not L.console:IsShown())
    if L.console:IsShown() then local _, errs = L.ConsoleLines() L.seenErrs = #errs L.consoleBtn:SetBadge(nil) end
    L.Layout()
  end, "Console: what Print(...) wrote, and errors")
  L.consoleBtn.forceWord = true L.consoleBtn:Arrange()
  L.consoleBtn:SetPoint("RIGHT", 5, -3)
end

function L.BuildConsole(frame)
  L.console = CreateFrame("Frame", nil, frame)
  L.console:SetPoint("BOTTOMLEFT", 0, 34) L.console:SetPoint("BOTTOMRIGHT", 0, 34)
  L.console:SetHeight(142)
  K.Plate(L.console, K.R_PANEL, C.field, C.line)
  L.console.title = K.Text(L.console, "Console", "head")
  L.console.title:SetPoint("TOPLEFT", 12, -11)
  L.console.filter = K.Seg(L.console, { { value = "all", label = "All" }, { value = "errors", label = "Errors" } },
    function() return consoleFilter end, function(v) consoleFilter = v L.RefreshConsole() end)
  L.console.filter:SetPoint("LEFT", L.console.title, "RIGHT", 12, 0)
  local close = K.IconButton(L.console, "close", "", function() L.console:Hide() L.Layout() end, "Close the console")
  close.forceIcon = true close:Arrange()
  close:SetPoint("TOPRIGHT", -6, -4)
  local clear = K.IconButton(L.console, "trash", "Clear", function() if LP.Console then LP.Console.Clear(L.snippet.id) end L.RefreshConsole() L.RefreshStatus() end, "Clear the console")
  clear:SetPoint("RIGHT", close, "LEFT", -2, 0)
  local copy = K.IconButton(L.console, "copy", "Copy", CopyConsole, "Copy all of it")
  copy:SetPoint("RIGHT", clear, "LEFT", -2, 0)
  local sep = K.Hair(L.console)
  sep:SetHeight(1) sep:SetPoint("TOPLEFT", 1, -32) sep:SetPoint("TOPRIGHT", -1, -32)
  consoleScroll = K.Scroll(L.console)
  consoleScroll:SetPoint("TOPLEFT", 12, -40)
  consoleScroll:SetPoint("BOTTOMRIGHT", -12, 10)
  consoleText = K.Text(consoleScroll.content, "", "body", C.ink)
  consoleText:SetPoint("TOPLEFT")
  consoleText:SetWordWrap(true)
  local time = K.Text(L.console, "00:00:00  ", "body", C.ink)
  time:Hide()
  L.console.go = K.Button(L.console, "", function() L.JumpToError() end, "lime")
  L.console.go:SetPoint("BOTTOMLEFT", 10 + time:GetStringWidth(), 6)
  L.console.go:Hide()
  L.console.copyBox = CreateFrame("Frame", nil, L.console)
  L.console.copyBox:SetPoint("TOPLEFT", 6, -4 - K.CTRL_H)
  L.console.copyBox:SetPoint("BOTTOMRIGHT", -6, 4)
  L.console.copyBox:SetFrameLevel(L.console:GetFrameLevel() + 5)
  K.Plate(L.console.copyBox, K.R_PANEL, C.field, C.line)
  local hint = K.Text(L.console.copyBox, "Ctrl C copies, Esc closes", "body", C.dim)
  hint:SetPoint("BOTTOMRIGHT", -8, 4)
  L.console.copy = CreateFrame("EditBox", nil, L.console.copyBox)
  L.console.copy:SetMultiLine(true)
  L.console.copy:SetAutoFocus(false)
  local copyScroll = K.ScrollEdit(L.console.copyBox, L.console.copy)
  copyScroll:SetPoint("TOPLEFT", 6, -4)
  copyScroll:SetPoint("BOTTOMRIGHT", -12, 18)
  copyScroll:SetScript("OnSizeChanged", function(self, w) L.console.copy:SetWidth(w) self:Update() end)
  K.Font(L.console.copy, "code", C.ink, true)
  L.console.copy:SetScript("OnEscapePressed", function() L.console.copyBox:Hide() end)
  L.console.copy:SetScript("OnEditFocusLost", function() L.console.copyBox:Hide() end)
  L.console.copyBox:Hide()
  L.console:Hide()
  if LP.Console then
    -- one time for all lines of the same moment
    LP.Console.OnAdd = function(id)
      if waiting or not (L.snippet and id == L.snippet.id and L.console:IsVisible()) then return end
      waiting = true
      C_Timer.After(0, function() waiting = false if L.snippet and L.console:IsVisible() then L.RefreshConsole() end end)
    end
  end
end
