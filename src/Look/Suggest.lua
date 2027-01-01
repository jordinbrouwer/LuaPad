local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local sug
local SUG_H = K.ITEM_H
local function SugRow(i)
  local r = sug.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, sug)
  r:SetHeight(SUG_H)
  K.RowFill(r, true)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(16, 16)
  r.icon:SetPoint("LEFT", 8, 0)
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.text = K.Text(r, "")
  r.text:SetPoint("LEFT", 30, 0)
  r.tag = K.Text(r, "", "body", C.dim)
  r.tag:SetPoint("RIGHT", -8, 0)
  r.text:SetPoint("RIGHT", r.tag, "LEFT", -8, 0)
  r:SetScript("OnEnter", function() sug:Select(i) end)
  r:SetScript("OnClick", function() sug:Pick(i) end)
  sug.rows[i] = r
  return r
end
local function Sug()
  if sug then return sug end
  sug = CreateFrame("Frame", nil, UIParent)
  sug:SetFrameStrata("FULLSCREEN_DIALOG")
  sug:EnableMouse(true)
  sug.plate = K.Plate(sug, K.R_PANEL, C.field, C.line)
  sug.rows = {}
  sug.note = K.Text(sug, "", "body", C.dim)
  sug.note:SetPoint("BOTTOMLEFT", 15, 9)
  sug:Hide()
  K.OnEscape(sug, sug.Hide)
  function sug:Select(i)
    self.sel = i
    for j, r in ipairs(self.rows) do
      r:Choose(j == i)
      local c = j == i and C.lime or self.list[j] and self.list[j].head and C.dim or C.ink
      r.text:SetTextColor(c[1], c[2], c[3], 1)
    end
  end
  function sug:Pick(i)
    local it, owner = self.list and self.list[i], self.owner
    self:Hide()
    if it and owner then owner:Choose(it.value or it.label) end
  end
  function sug:Open(owner, list)
    if #list == 0 and not list.note then if self.owner == owner then self:Hide() end return end
    self.owner, self.list = owner, list
    self:SetScale(K.WindowScale())
    self.note:SetText(list.note or "")
    local w = math.max(owner:GetWidth(), 240)
    for i = 1, math.max(#list, #self.rows) do
      local r = i <= #list and SugRow(i) or self.rows[i]
      local it = list[i]
      r:SetShown(it ~= nil)
      if it then
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 5, -5 - (i - 1) * SUG_H)
        r:SetPoint("TOPRIGHT", -5, -5 - (i - 1) * SUG_H)
        r:EnableMouse(not it.head)
        r.text:SetText(it.label or "")
        r.tag:SetText(it.tag or "")
        r.icon:SetShown(it.icon ~= nil)
        if it.icon then r.icon:SetTexture(it.icon) end
        r.text:SetPoint("LEFT", it.icon and 30 or 10, 0)
      end
    end
    self:SetSize(w, #list * SUG_H + 10 + (list.note and 20 or 0))
    K.Place(self, owner)
    self:Show()
    self:Select(not list.free and 1 or nil)
    K.FirstTip(self, "suggest", "Up and Down to choose, Enter to take it")
  end
  return sug
end
local Suggest = {}
K.Suggest = Suggest
Suggest.MAX = 7
function Suggest.Open(owner, list) Sug():Open(owner, list) end
function Suggest.IsOpen(owner) return sug ~= nil and sug:IsShown() and sug.owner == owner end
function Suggest.Hide() if sug then sug:Hide() end end
function Suggest.Count() return sug.list and #sug.list or 0 end
function Suggest.Chosen() return sug.sel ~= nil and Suggest.Count() > 0 end
function Suggest.Same(text)
  local it = sug.list and sug.list[sug.sel or 1]
  return it ~= nil and tostring(it.value or it.label):lower() == strtrim(text or ""):lower()
end
function Suggest.Take() sug:Pick(sug.sel or 1) end
function Suggest.Move(down)
  local n = math.max(1, Suggest.Count())
  local at = sug.sel or down and 0 or 1
  for _ = 1, n do
    at = (down and at or at - 2) % n + 1
    if not (sug.list[at] and sug.list[at].head) then break end
  end
  sug:Select(at)
end
