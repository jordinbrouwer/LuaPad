local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local L = LP.LuaScreen

local status, helpSig, gotoBtn, copyErrBtn, errLineNow, errTextNow
local lastCode, lastErr, lastLine

function L.RefreshStatus()
  local st = LP.State[L.snippet.id]
  local code = (not L.IsRule()) and L.CE().GetCode() or L.snippet.code or ""
  if code ~= lastCode then lastCode, lastErr, lastLine = code, LP.CheckSyntax(code) end
  local err, line = lastErr, lastLine
  local color, text, help = C.dim
  if err then
    text, color = (line and ("Line " .. line .. ": ") or "") .. tostring(err), C.red
  elseif st and st.err then
    line = st.line
    text, color = (line and ("Line " .. line .. ": ") or "") .. tostring(st.err), C.red
    if (st.total or 0) > 1 then text = text .. ("   " .. LP.Look.Hex("dim") .. "\195\151%d|r"):format(st.total) end
  elseif L.ranMsg and L.ranMsg.id == L.snippet.id and GetTime() - L.ranMsg.at < 4 then
    text, color = L.ranMsg.text, C.lime
  else
    help = not L.IsRule() and L.codeHost:IsShown() and L.HelpAt(L.CE().GetCode(), L.CE().API.CursorPlain())
    if help then text = help[2]
    elseif L.IsRule() then text = "This is the Lua code of your snippet. You change it in the steps."
    else local _, t = LP.Status(L.snippet) text = t or "" end
  end
  if not (err or (st and st.err)) then line = nil end
  errLineNow = line
  errTextNow = (err or (st and st.err)) and text or nil
  -- With the console open the error is already there.
  local told = L.console:IsShown() and errTextNow ~= nil and L.ConsoleHas(tostring(err or st.err))
  L.ConsoleGo(told and not L.IsRule() and line or nil)
  if told then text = "" end
  L.CE().SetErrLine(line)
  copyErrBtn:SetShown(errTextNow ~= nil and not told)
  helpSig:SetShown(help and true or false)
  helpSig:SetText(help and help[1] or "")
  status:ClearAllPoints()
  status:SetPoint("LEFT", help and helpSig or status:GetParent(), help and "RIGHT" or "LEFT", help and 10 or 0, help and 0 or -3)
  if copyErrBtn:IsShown() then status:SetPoint("RIGHT", copyErrBtn, "LEFT", -10, 0) else status:SetPoint("RIGHT", L.consoleBtn, "LEFT", -10, 0) end
  status:SetText(text)
  status:SetTextColor(color[1], color[2], color[3])
  local go = line ~= nil and not L.IsRule() and not told
  gotoBtn:SetShown(go)
  if go then
    local w = math.min(status:GetStringWidth() or 0, status:GetWidth() or 0)
    gotoBtn:ClearAllPoints()
    gotoBtn:SetPoint("LEFT", status, "LEFT", 0, 0)
    gotoBtn:SetSize(math.max(1, w), 18)
    gotoBtn.under:SetWidth(math.max(1, w))
  end
end

function L.JumpToError() if errLineNow then L.CE().GotoLine(errLineNow) end end

local function CopyError()
  if not errTextNow then return end
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local version = meta and meta("LuaPad", "Version") or "?"
  L.console:Show()
  W.screens.lua.Refresh()
  L.console.copy:SetText(("%s, %s\nLuaPad %s"):format(L.snippet.name or "?", errTextNow, version))
  L.console.copyBox:Show()
  L.console.copy:SetFocus()
  L.console.copy:HighlightText()
end

function L.BuildStatus(frame)
  local line = CreateFrame("Frame", nil, frame)
  line:SetPoint("BOTTOMLEFT") line:SetPoint("BOTTOMRIGHT")
  line:SetHeight(28)
  L.BuildConsoleButton(line)
  copyErrBtn = K.IconButton(line, "copy", "Copy error", function() CopyError() end, "Copies the error, so you can ask for help")
  copyErrBtn.forceWord = true copyErrBtn:Arrange()
  copyErrBtn:SetPoint("RIGHT", L.consoleBtn, "LEFT", -2, 0)
  copyErrBtn:Hide()
  gotoBtn = CreateFrame("Button", nil, line)
  gotoBtn:SetFrameLevel(line:GetFrameLevel() + 3)
  gotoBtn.under = K.Hair(gotoBtn, C.red)
  gotoBtn.under:SetHeight(1)
  gotoBtn.under:SetPoint("BOTTOMLEFT", 0, 1)
  gotoBtn:SetScript("OnClick", L.JumpToError)
  K.Tip(gotoBtn, function() return errLineNow and ("Go to line " .. errLineNow) or "Go to the line" end, nil, function()
    local st = L.snippet and LP.State[L.snippet.id]
    return st and (st.total or 0) > 1 and (st.total .. " times since login") or nil
  end)
  gotoBtn:Hide()
  helpSig = K.Text(line, "", "body", C.lime)
  helpSig:SetPoint("LEFT", 0, -3)
  helpSig:Hide()
  status = K.Text(line, "", "body", C.dim)
  status:SetPoint("LEFT", 0, -3)
  status:SetPoint("RIGHT", -80, -3)
end
