local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local L = LP.LuaScreen
local App = LP.App
local Esc = LP.Util.EscapePipes

local faInput, faMore, faList
local hits = {}
local MAX = 200

local function FindAllResults(needle)
  local res = {}
  needle = (needle or ""):lower()
  if needle == "" then return res end
  for _, s in ipairs(LuaPadDB.snippets or {}) do
    local n = 0
    for text in ((s.draft or s.code or "") .. "\n"):gmatch("(.-)\n") do
      n = n + 1
      local at = text:lower():find(needle, 1, true)
      if at then
        res[#res + 1] = { s = s, line = n, text = text, at = at, len = #needle }
        if #res >= MAX then return res end
      end
    end
  end
  return res
end

local function OpenAt(s, line)
  L.findAll:Hide()
  if s.mode == "simple" then
    if s ~= App.Current() then LP.SelectSnippet(s.id) end
    W.Show("lua", s)
  else LP.SelectSnippet(s.id) end
  L.CE().GotoLine(line)
  if C_Timer then C_Timer.After(0, function() L.CE().GotoLine(line) end) end
end

local function MakeRow(parent)
  local r = CreateFrame("Button", nil, parent)
  r.name = K.Text(r, "")
  r.name:SetPoint("LEFT", 6, 0) r.name:SetWidth(130)
  r.line = K.Text(r, "", "body", C.dim)
  r.line:SetPoint("LEFT", 142, 0) r.line:SetWidth(34)
  r.text = K.Text(r, "", "code", C.ink)
  K.Font(r.text, "code", C.ink, true)
  r.text:SetPoint("LEFT", 180, 0)
  K.RowFill(r)
  r:SetScript("OnClick", function(self) if self.hit then OpenAt(self.hit.s, self.hit.line) end end)
  return r
end

local function FillRow(r, i)
  local hit = hits[i]
  r.hit = hit
  if not hit then
    r.name:SetText("") r.line:SetText("")
    r.text:SetText(K.Hex("dim") .. "There are more. Type more letters.|r")
    return
  end
  local t, a, b = hit.text, hit.at, hit.at + hit.len
  local lead = #(t:match("^%s*"))
  r.name:SetText(hit.s.name or "")
  r.line:SetText(tostring(hit.line))
  r.text:SetText(Esc(t:sub(lead + 1, a - 1)) .. K.Hex("lime") .. Esc(t:sub(a, b - 1)) .. "|r" .. Esc(t:sub(b)))
  return 186 + r.text:GetStringWidth()
end

local function RefreshFindAll()
  local text = LP.Util.BoxText(faInput.edit)
  hits = FindAllResults(text)
  faMore:SetText(text == "" and "Type to search the code of every snippet." or #hits == 0 and "Nothing found." or "")
  faList:SetCount(#hits + (#hits >= MAX and 1 or 0), text)
end

function L.OpenFindAll(text)
  L.findAll:Show()
  if text and text ~= "" then faInput.edit:SetText(text) end
  faInput.edit:SetFocus()
  faInput.edit:HighlightText()
  RefreshFindAll()
end

function L.BuildFindAll(frame)
  L.findAll = CreateFrame("Frame", nil, frame)
  L.findAll:SetFrameLevel(frame:GetFrameLevel() + 40)
  L.findAll:EnableMouse(true)
  K.Plate(L.findAll, K.R_PANEL, C.field, C.line)
  local title = K.Text(L.findAll, "Find in all snippets", "body", C.ink)
  title:SetPoint("TOPLEFT", 10, -10)
  faInput = K.Input(L.findAll, 220, function() return "" end, function() end, nil, "Search the code")
  faInput:SetPoint("LEFT", title, "RIGHT", 12, 0)
  faInput.edit:SetScript("OnEditFocusLost", nil)
  faInput.edit:HookScript("OnTextChanged", function() RefreshFindAll() end)
  faInput.edit:SetScript("OnEscapePressed", function() L.findAll:Hide() end)
  faInput.edit:SetScript("OnEnterPressed", function() if hits[1] then OpenAt(hits[1].s, hits[1].line) end end)
  local close = K.Button(L.findAll, "Close", function() L.findAll:Hide() end, "quiet")
  close:SetPoint("TOPRIGHT", -10, -4)
  K.Tip(close, "Close", "Esc")
  faMore = K.Text(L.findAll, "", "body", C.dim)
  faMore:SetPoint("TOPLEFT", 10, -K.CTRL_H - 18)
  faList = K.Rows(L.findAll, K.ROW_S, MakeRow, FillRow)
  faList:SetPoint("TOPLEFT", 4, -K.CTRL_H - 14)
  faList:SetPoint("BOTTOMRIGHT", -12, 5)
  L.findAll:Hide()
end
