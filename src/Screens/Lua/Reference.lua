local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local L = LP.LuaScreen

L.REF_W = 230
local refInput, refScroll, refRows = nil, nil, {}
local REF

function L.RefOpen() return LuaPadDB.luaRef and true or false end

local function RefRow(i)
  if refRows[i] then return refRows[i] end
  local r = CreateFrame("Button", nil, refScroll.content)
  K.TopLine(r)
  r.sig = K.Text(r, "", "body", C.lime)
  K.Font(r.sig, "code", C.lime, true)
  r.sig:SetPoint("TOPLEFT", 8, -8)
  r.sig:SetWordWrap(true)
  r.desc = K.Text(r, "", "body", C.dim)
  r.desc:SetPoint("TOPLEFT", r.sig, "BOTTOMLEFT", 0, -3)
  r.desc:SetWordWrap(true)
  if r.desc.SetMaxLines then r.desc:SetMaxLines(2) end
  K.RowFill(r)
  r:SetScript("OnClick", function(self)
    if not self.e or L.IsRule() then return end
    L.CE().InsertBlock(self.e[3] .. (self.e[1]:find("%(") and ("(" .. L.CURSOR .. ")") or ""))
    if not L.refBeside then LuaPadDB.luaRef = nil end
    W.screens.lua.Refresh()
    L.CE().Focus()
  end)
  refRows[i] = r
  return r
end

function L.RefreshRef()
  if not L.ref or not L.ref:IsShown() then return end
  REF = REF or L.RefList()
  local q = (refInput.edit:GetText() or ""):lower()
  local n, y = 0, 0
  for _, e in ipairs(REF) do
    if q == "" or e[1]:lower():find(q, 1, true) or e[2]:lower():find(q, 1, true) then
      n = n + 1
      local r = RefRow(n)
      r.e = e
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -y) r:SetPoint("RIGHT", refScroll.content, "RIGHT")
      r.sig:SetWidth(L.REF_W - 28)
      r.sig:SetText(e[1])
      r.desc:SetWidth(L.REF_W - 28) -- not laid out yet the first time: the height would be of one line
      r.desc:SetText(e[2])
      local h = math.ceil((r.sig:GetStringHeight() or 12) + (r.desc:GetStringHeight() or 12)) + 20
      r:SetHeight(h)
      y = y + h
      r:Show()
    end
  end
  for i = n + 1, #refRows do refRows[i]:Hide() refRows[i].e = nil end
  L.ref.none:SetShown(n == 0)
  refScroll:Fit(y, q)
end

function L.BuildRef(frame)
  L.ref = CreateFrame("Frame", nil, frame)
  L.ref:SetWidth(L.REF_W)
  L.ref:EnableMouse(true)
  K.Plate(L.ref, K.R_PANEL, C.field, C.line)
  local title = K.Text(L.ref, "Reference", "body", C.ink)
  title:SetPoint("TOPLEFT", 12, -8)
  local close = K.IconButton(L.ref, "close", "", function() LuaPadDB.luaRef = nil W.screens.lua.Refresh() end, "Close the reference", "F1")
  close.forceIcon = true close:Arrange()
  close:SetPoint("TOPRIGHT", -4, -2)
  refInput = K.Input(L.ref, L.REF_W - 24, function() return "" end, function() end, nil, "Search functions")
  refInput:SetPoint("TOPLEFT", 12, -K.CTRL_H - 6)
  refInput.edit:SetScript("OnEditFocusLost", nil)
  refInput.edit:HookScript("OnTextChanged", function() L.RefreshRef() end)
  refInput.edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() LuaPadDB.luaRef = nil W.screens.lua.Refresh() end)
  refInput.edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  refScroll = K.Scroll(L.ref)
  refScroll:SetPoint("TOPLEFT", 4, -2 * K.CTRL_H - 14)
  refScroll:SetPoint("BOTTOMRIGHT", -10, 6)
  L.ref.none = K.Text(L.ref, "Nothing found.", "body", C.dim)
  L.ref.none:SetPoint("TOPLEFT", refScroll, "TOPLEFT", 8, -4)
  L.ref:Hide()
end

function L.ToggleRef()
  if L.IsRule() then return end
  LuaPadDB.luaRef = not L.RefOpen() or nil
  if L.RefOpen() then L.tab = "code" end
  W.screens.lua.Refresh()
end
