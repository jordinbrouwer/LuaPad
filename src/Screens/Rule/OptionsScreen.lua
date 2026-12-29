local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local F = LP.Fields
local R = LP.RuleState
local Parts = LP.Parts
local ui = LP.RuleState.ui

local function PartId(p) return p.id or p.name end

function R.PickPart(p)
  R.optPart = PartId(p)
  ui.scroll:SetVerticalScroll(0)
  W.current.Layout()
end

local function SubItem(i)
  local b = ui.subItems[i]
  if b then return b end
  b = CreateFrame("Button", nil, ui.nav.content)
  b:SetHeight(K.ITEM_H)
  b.text = K.Text(b, "")
  b.text:SetPoint("LEFT", R.PAD, 0)
  b.text:SetPoint("RIGHT", -6, 0)
  K.Tip(b, function()
    local n = b.changes or 0
    local words = n > 0 and (n == 1 and "1 thing changed here" or n .. " things changed here") or nil
    if b.part and b.text:IsTruncated() then return b.part.name .. (words and "  \194\183  " .. words or "") end
    return words
  end)
  b.sep = K.Hair(b)
  b.sep:SetHeight(1)
  b.sep:SetPoint("LEFT", 0, 0) b.sep:SetPoint("RIGHT", 0, 0)
  b:SetScript("OnClick", function(self)
    local p = self.part
    if p.onClick then p.onClick(self) return end
    R.PickPart(p)
  end)
  K.RowFill(b)
  ui.subItems[i] = b
  return b
end

local function Shown(sp) return not sp.show or sp.show() end

local function Changes(p)
  local n = 0
  for _, sp in ipairs(p.specs or {}) do
    if sp.keys and Shown(sp) and F.IsChanged(sp) then
      local v = sp.kind == "multi" and sp.get()
      if type(v) == "table" then for _ in pairs(v) do n = n + 1 end else n = n + 1 end
    end
  end
  return n
end

local function LayoutCrumbs(key, part)
  local words = { R.s.name or "", R.STEP_NAME[key], part }
  local room = ui.root:GetWidth() - ui.optSearch:GetWidth() - 28
  for i = 1, #words do
    ui.crumbs[i].label:SetWidth(0)
    ui.crumbs[i]:SetText(words[i])
    room = room - ui.crumbs[i]:GetWidth() - 16
  end
  for _, i in ipairs({ 1, #words }) do
    if room < 0 then
      local was = ui.crumbs[i]:GetWidth()
      local w = math.max(40, was + room)
      ui.crumbs[i].label:SetWidth(w - 4) ui.crumbs[i]:SetWidth(w)
      room = room + was - w
    end
  end
  local x = -2
  for i = 1, 3 do
    local c = ui.crumbs[i]
    c:SetShown(words[i] ~= nil)
    c.sep:SetShown(words[i] ~= nil and i > 1)
    if words[i] then
      if i > 1 then c.sep:ClearAllPoints() c.sep:SetPoint("LEFT", ui.root, "TOPLEFT", x + 2, ui.y - K.CTRL_H / 2) x = x + 12 end
      c:SetStyle(i == 3 and "lime" or "quiet")
      c:ClearAllPoints() c:SetPoint("TOPLEFT", ui.root, "TOPLEFT", x, ui.y)
      x = x + c:GetWidth() + 4
    end
  end
end

function R.PartMenu(anchor)
  local items = {}
  for _, p in ipairs(Parts.For(R.opt)) do
    if p.sep then items[#items + 1] = { separator = true }
    else
      local n = p.specs and Changes(p) or 0
      items[#items + 1] = { text = p.name, dim = p.dim,
        on = p.specs and PartId(p) == R.optPart or nil, tag = n > 0 and tostring(n) or nil,
        onClick = function() if p.onClick then p.onClick(anchor) else R.PickPart(p) end end }
    end
  end
  K.Menu(anchor, items, 180)
end

local function NavMore()
  local at, view, n = ui.nav:GetVerticalScroll() or 0, ui.nav:GetHeight() or 0, 0
  for _, r in ipairs(ui.nav.rows or {}) do if r[2] > at + view + 1 then n = n + 1 end end
  ui.navMore:SetPoint("BOTTOMLEFT", 0, R.Bottom())
  ui.navMore:SetShown(ui.nav:IsShown() and n > 0)
  ui.navMore.text:SetText(n .. " more")
end

function R.NavTo(at)
  local top = 0
  for _, r in ipairs(ui.nav.rows) do if r[1] <= at + 1 then top = r[1] end end
  ui.nav:SetVerticalScroll(math.min(top, ui.nav.maxS))
  ui.nav:Update()
  NavMore()
end

local function Mark(text, search)
  local a, b = text:lower():find(search, 1, true)
  if not a then return text end
  return text:sub(1, a - 1) .. LP.Look.Hex("lime") .. text:sub(a, b) .. "|r" .. text:sub(b + 1)
end

function R.LayoutOptions(at)
  ui.y = at
  local key = R.opt
  ui.optSearch:Show() ui.optSep:Show()
  ui.optSearch:ClearAllPoints() ui.optSearch:SetPoint("TOPRIGHT", ui.root, "TOPLEFT", ui.root:GetWidth(), ui.y)
  local parts = Parts.For(key)
  local search = (R.optSearch or ""):lower()
  local sel
  for _, p in ipairs(parts) do if p.specs and (PartId(p) == R.optPart or p.name == R.optPart) then sel = p break end end
  if not sel then for _, p in ipairs(parts) do if p.specs then sel = p break end end end
  R.optPart = sel and PartId(sel)
  LayoutCrumbs(key, search == "" and sel and sel.name or nil)
  ui.y = ui.y - K.CTRL_H - 12
  local narrow = ui.root:GetWidth() < 480
  ui.crumbs[3].down:SetShown(narrow)
  local subW = narrow and 0 or R.SUB_W
  ui.nav:SetShown(not narrow) ui.optSep:SetShown(not narrow)
  local nRows, nSeps = 0, 0
  for _, p in ipairs(parts) do if p.sep then nSeps = nSeps + 1 else nRows = nRows + 1 end end
  local view = (ui.root:GetHeight() or 0) + ui.y - R.Bottom()
  local rowH = nRows * K.ITEM_H + nSeps * 11 > view and K.ROW_S or K.ITEM_H
  local over = nRows * rowH + nSeps * 11 > view
  if over then view = math.max(rowH, math.floor((view - K.ROW_S) / rowH) * rowH) end
  ui.nav:ClearAllPoints() ui.nav:SetPoint("TOPLEFT", ui.root, "TOPLEFT", 0, ui.y) ui.nav:SetSize(math.max(1, subW - K.BAR), math.max(1, view))
  ui.nav.rows = {}
  local sy, selRow = 0, nil
  for i, p in ipairs(parts) do
    local b = SubItem(i)
    b.part = p
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", ui.nav.content, "TOPLEFT", 0, sy)
    b:SetWidth(R.SUB_W - 8)
    if p.sep then
      b.text:SetText("") b:Choose(false) b.sep:Show() b:SetHeight(11) b:EnableMouse(false)
      sy = sy - 11
    else
      b.sep:Hide() b:SetHeight(rowH) b:EnableMouse(true)
      local n = p.specs and Changes(p) or 0
      b.changes = n
      b.text:SetText(n > 0 and (p.name .. "  " .. LP.Look.Hex("lime") .. n .. "|r") or p.name)
      local on = p == sel and search == ""
      b:Choose(on)
      local c = on and C.lime or p.dim and C.dim or C.ink
      b.text:SetTextColor(c[1], c[2], c[3])
      ui.nav.rows[#ui.nav.rows + 1] = { -sy, -sy + rowH }
      if p == sel then selRow = ui.nav.rows[#ui.nav.rows] end
      sy = sy - rowH
    end
    b:Show()
  end
  for i = #parts + 1, #ui.subItems do ui.subItems[i]:Hide() end
  ui.optSep:ClearAllPoints()
  ui.optSep:SetPoint("TOPLEFT", ui.root, "TOPLEFT", subW, ui.y) ui.optSep:SetPoint("BOTTOMLEFT", ui.root, "BOTTOMLEFT", subW, R.Bottom())
  ui.nav.maxS = 0
  if over then
    for _, r in ipairs(ui.nav.rows) do if r[1] >= -sy - view then ui.nav.maxS = r[1] break end end
  end
  ui.nav.content:SetSize(R.SUB_W - K.BAR, math.max(1, over and ui.nav.maxS + view or -sy))
  local at = ui.nav:GetVerticalScroll() or 0
  if selRow and ui.nav.sel ~= R.optPart then
    if selRow[1] < at then at = selRow[1] elseif selRow[2] > at + view then at = selRow[2] - view + rowH - 1 end
  end
  ui.nav.sel = R.optPart
  R.NavTo(at)
  local x = 0
  local left = narrow and 0 or subW + 16
  local w = ui.root:GetWidth() - left
  ui.scroll:ClearAllPoints()
  ui.scroll:SetPoint("TOPLEFT", ui.root, "TOPLEFT", left, ui.y) ui.scroll:SetPoint("BOTTOMRIGHT", 0, R.Bottom())
  ui.content:SetWidth(w)
  ui.y = 0
  if search == "" then
    if sel then ui.y = ui.y - R.PlaceForm(sel.key, sel.specs, x, w, R.OPT_LABEL_W) end
  else
    for _, p in ipairs(parts) do
      if p.specs then
        local keep = {}
        for _, s in ipairs(p.specs) do
          if ((s.label or "") .. "\n" .. (LP.Fields.HELP[s.label] or "")):lower():find(search, 1, true) or p.name:lower():find(search, 1, true) then
            keep[#keep + 1] = setmetatable({ label = LP.Look.Hex("dim") .. p.name .. " \194\183|r " .. Mark(s.label or "", search) }, { __index = s })
          end
        end
        if #keep > 0 then
          local h = R.PlaceForm(p.key .. "?" .. search, keep, x, w, R.OPT_LABEL_W)
          ui.y = ui.y - h
        end
      end
    end
  end
end
