local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local menu, subMenu
local function NewMenuFrame()
  local m = CreateFrame("Frame", nil, UIParent)
  m:SetFrameStrata("FULLSCREEN_DIALOG")
  m:EnableMouse(true)
  m.plate = K.Plate(m, K.R_PANEL, C.field, C.line)
  m.items, m.seps = {}, {}
  m.scroll = K.Scroll(m)
  m.scroll:SetPoint("TOPLEFT", 0, -5)
  m:Hide()
  K.FadeIn(m)
  return m
end
local OpenSub
local function Mark(m, i)
  local old = m.sel and m.items[m.sel]
  if old and m.sel ~= i then old:Hot(false) end
  m.sel = i
end
local function Step(m, by)
  local n, at = #m.items, m.sel or by > 0 and 0 or #m.items + 1
  for _ = 1, n do
    at = (at + by - 1) % n + 1
    if m.items[at]:IsShown() then break end
  end
  local b = m.items[at]
  Mark(m, at)
  b:Hot(true)
  local _, _, _, _, y = b:GetPoint(1)
  local top, room, now = -(y or 0), m.scroll:GetHeight(), m.scroll:GetVerticalScroll()
  if top < now then m.scroll:SetVerticalScroll(top) elseif top + b:GetHeight() > now + room then m.scroll:SetVerticalScroll(top + b:GetHeight() - room) end
  m.scroll:Update()
end
local function MenuKey(_, key)
  local inSub = subMenu and subMenu:IsShown() and subMenu.sel ~= nil
  local m = inSub and subMenu or menu
  local b = m.sel and m.items[m.sel]
  if key == "TAB" then key = IsShiftKeyDown() and "UP" or "DOWN" end
  if key == "UP" or key == "DOWN" then Step(m, key == "UP" and -1 or 1)
  elseif b and b.subItems and (key == "ENTER" or key == "RIGHT") then OpenSub(b) Step(subMenu, 1)
  elseif key == "ENTER" and b then b:Click()
  elseif key == "LEFT" and inSub then subMenu:Hide() b = menu.items[menu.sel] if b then b:Hot(true) end
  else return false end
  return true
end
local function MenuFrame()
  if menu then return menu end
  menu = NewMenuFrame()
  menu:HookScript("OnHide", function() if subMenu then subMenu:Hide() end end)
  K.OnEscape(menu, menu.Hide, MenuKey)
  K.CloseOutside(menu, function() return subMenu and subMenu:IsShown() and subMenu:IsMouseOver() end)
  return menu
end

function K.CloseMenu() if menu then menu:Hide() end end
function K.MenuOpen() return menu ~= nil and menu:IsShown() end

local FillMenu
OpenSub = function(b)
  if not b.subItems then return end
  if not subMenu then
    subMenu = NewMenuFrame()
    subMenu:SetFrameLevel(menu:GetFrameLevel() + 10)
    subMenu:HookScript("OnHide", function(self) if self.row then self.row:Hot(false) self.row = nil end end)
  end
  if subMenu.row and subMenu.row ~= b then subMenu.row:Hot(false) end
  subMenu.row = b
  subMenu.sel = nil
  subMenu:SetScale(K.WindowScale())
  FillMenu(subMenu, b.subItems, 150, UIParent:GetHeight() / K.WindowScale() - 16)
  K.Place(subMenu, b, "side")
  subMenu:Show()
end

local MENU_MAX = 340
FillMenu = function(m, items, width, maxH)
  local y, w, nSep = 0, width or 150, 0
  local page = m.scroll.content
  local anyIcon = false
  local anySw = false
  for _, it in ipairs(items) do if it.icon then anyIcon = true end if it.swatches then anySw = true end end
  local tx = anySw and 70 or anyIcon and 30 or 12
  for _, sp in ipairs(m.seps) do sp:Hide() end
  for i, it in ipairs(items) do
    local b = m.items[i]
    if not b then
      b = CreateFrame("Button", nil, page)
      b.icon = K.LineIcon(b, "plus", 12)
      b.icon:SetPoint("TOPLEFT", 11, -8)
      b.text = K.Text(b, "")
      b.sub = K.Text(b, "", "body", C.dim)
      b.sub:SetPoint("TOPLEFT", b.text, "BOTTOMLEFT", 0, -2)
      b.sub:SetWordWrap(true)
      b.play = K.LineIcon(b, "bell", 12)
      b.play:SetPoint("TOPRIGHT", -8, -8)
      b.more = K.LineIcon(b, "chevr", 12)
      b.more:SetPoint("TOPRIGHT", -8, -8)
      b.sw = K.Swatches(b, 4)
      b.sw:SetPoint("TOPLEFT", 11, -9)
      b.tag = K.Text(b, "", "body", C.dim)
      b.tag:SetPoint("LEFT", b.text, "RIGHT", 8, 0)
      b.check = K.LineIcon(b, "check", 12, C.lime)
      b.check:SetPoint("TOPRIGHT", -10, -8)
      b.right = K.Text(b, "", "body", C.lime)
      b.right:SetPoint("TOPRIGHT", -10, -8)
      -- Only on the row under the mouse: takes that one row away, the menu stays open.
      b.x = CreateFrame("Button", nil, b)
      b.x:SetSize(20, 20)
      b.x:SetPoint("TOPRIGHT", -4, -4)
      b.x.icon = K.LineIcon(b.x, "close", 10)
      b.x.icon:SetPoint("CENTER")
      b.x:Hide()
      b.x:SetScript("OnEnter", function(self) self.icon:SetColor(C.ink) b:Hot(true) end)
      b.x:SetScript("OnLeave", function(self) self.icon:SetColor(C.dim) if not b:IsMouseOver() then self:Hide() b:Hot(false) end end)
      b.x:SetScript("OnClick", function(self)
        self:Hide()
        b.remove()
        if m.again then m.again() end
      end)
      K.Hover(b, function(self)
        Mark(m, i)
        if self.preview then self.play:SetColor(C.lime) self.preview() end
        if m == menu then if self.subItems then OpenSub(self) elseif subMenu then subMenu:Hide() end end
      end, function(self) self.play:SetColor(C.dim) end)
      K.RowFill(b)
      b:HookScript("OnEnter", function(self) self.x:SetShown(self.remove ~= nil) end)
      b:HookScript("OnLeave", function(self) if not self:IsMouseOver() then self.x:Hide() end end)
      b:HookScript("OnLeave", function(self) if subMenu and subMenu.row == self then self:Hot(true) end end)
      b:SetScript("OnClick", function(self)
        if self.subItems then OpenSub(self) return end
        if self.keep then
          if self.fn then self.fn() end
          if m == menu and m.again then m.again() end
          return
        end
        if menu then menu:Hide() end
        if self.fn then self.fn() end
      end)
      m.items[i] = b
    end
    if it.separator then
      b:Hide()
      nSep = nSep + 1
      local sp = m.seps[nSep]
      if not sp then sp = K.Hair(page) sp:SetHeight(1) m.seps[nSep] = sp end
      sp:ClearAllPoints()
      sp:SetPoint("TOPLEFT", page, "TOPLEFT", 10, y - 4)
      sp:SetPoint("TOPRIGHT", page, "TOPRIGHT", -10, y - 4)
      sp:Show()
      y = y - 9
    else
      local subList = type(it.sub) == "table" and it.sub or nil
      local subText = type(it.sub) == "string" and it.sub or nil
      b:Choose(it.on and not anySw and not it.keep)
      b.fn, b.preview, b.subItems, b.keep, b.remove = it.onClick, it.preview, subList, it.keep, it.onRemove
      b.x:Hide()
      b.right:SetText(it.right or "")
      b.play:SetShown(it.preview ~= nil)
      b.more:SetShown(subList ~= nil)
      b.icon:SetShown(it.icon ~= nil and it.icon ~= "blank")
      if it.icon then b.icon:SetIcon(it.icon) end
      b.sw:SetShown(it.swatches ~= nil)
      if it.swatches then b.sw:SetColors(it.swatches) end
      b.tag:SetText(it.tag or "")
      b.check:SetShown(anySw and it.on and true or false)
      b.text:ClearAllPoints()
      b.text:SetPoint("TOPLEFT", tx, -8)
      b.text:SetText(it.text)
      local c = (it.on and not anySw) and C.lime or it.red and C.red or it.dim and C.dim or C.ink
      b.text:SetTextColor(c[1], c[2], c[3], 1)
      b.icon:SetColor(it.on and C.lime or it.red and C.red or C.dim)
      b.sub:SetText(subText or "")
      b.sub:SetShown(subText ~= nil)
      b.sub:SetWidth(0)
      if b.sub:GetStringWidth() > MENU_MAX - tx - 18 then b.sub:SetWidth(MENU_MAX - tx - 18) end
      local h = subText and 31 + math.max(12, math.ceil(b.sub:GetStringHeight())) or K.ITEM_H
      local tagW = it.tag and (b.tag:GetStringWidth() + 8) or it.right and (b.right:GetStringWidth() + 16) or it.onRemove and 20 or 0
      w = math.max(w, b.text:GetStringWidth() + tagW + tx + ((it.preview or subList or anySw) and 38 or 18), subText and math.min(MENU_MAX, b.sub:GetStringWidth() + tx + 18) or 0)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", page, "TOPLEFT", 5, y)
      b:SetPoint("TOPRIGHT", page, "TOPRIGHT", -5, y)
      b:SetHeight(h)
      b:Show()
      y = y - h
    end
  end
  for i = #items + 1, #m.items do m.items[i]:Hide() end
  local long = -y + 10 > (maxH or 1e4)
  m.scroll:SetPoint("BOTTOMRIGHT", long and -K.BAR or 0, 5)
  if long then w = w + K.BAR end
  m:SetSize(math.min(math.ceil(w), UIParent:GetWidth() / K.WindowScale() - 16), math.min(-y + 10, maxH or 1e4))
  m.scroll:Fit(-y, nil, math.ceil(w) - (long and K.BAR or 0))
end

function K.Menu(anchor, items, width, point)
  local m = MenuFrame()
  if m:IsShown() and m.anchor == anchor then m:Hide() return m end
  m.anchor = anchor
  -- a text box that is being typed in would keep the arrow keys
  local typing = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  if typing and typing.tabStop and not (LP.CodeEditor and typing == LP.CodeEditor.edit) then typing:ClearFocus() end
  if subMenu then subMenu:Hide() end
  LP.Tooltip.Hide()
  m:SetScale(K.WindowScale())
  local list = type(items) == "function" and items() or items
  m.scroll:SetVerticalScroll(0)
  FillMenu(m, list, width, K.RoomAt(anchor))
  m.again = type(items) == "function" and function()
    local now = items()
    if #now == 0 then return m:Hide() end
    FillMenu(m, now, width, K.RoomAt(anchor))
  end or nil
  K.Place(m, anchor, point)
  m:Show()
  m.sel = nil
  for i, it in ipairs(list) do if it.on then m.sel = i break end end
  for i, it in ipairs(list) do
    if it.on and m.items[i] and m.scroll.content:GetHeight() > m.scroll:GetHeight() then
      local _, _, _, _, at = m.items[i]:GetPoint(1)
      m.scroll:SetVerticalScroll(math.max(0, math.min(m.scroll.content:GetHeight() - m.scroll:GetHeight(), -(at or 0) - 60)))
      m.scroll:Update()
      break
    end
  end
  return m
end
