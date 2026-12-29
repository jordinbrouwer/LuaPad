local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local App = LP.App
local List = LP.List

local iconCache = {}

local function WatchedIcon(name)
  if iconCache[name] == nil then
    local T = LP.Aura.Triggers
    local ok, _, icon = pcall(T.SpellInfo, tonumber(name) or name)
    if not (ok and icon) then
      -- the game only knows the names of your own spells, but every spell by its number
      local found, ids = pcall(LP.Aura.Container.Ids, { names = name })
      ok, _, icon = pcall(T.SpellInfo, found and next(ids) or nil)
    end
    iconCache[name] = ok and icon ~= List.NO_ICON and icon or false
  end
  return iconCache[name] or nil
end

function List.OwnIcon(s)
  if s.mode ~= "simple" then return LP.IconPath(s.icon) end
  local icon = s.cfg and s.cfg.display and s.cfg.display.icon
  return icon and icon.source == "fixed" and LP.IconPath(icon.texture) or nil
end

function List.AutoIcon(s)
  if s.mode ~= "simple" then return nil end
  local t = s.cfg and s.cfg.triggers and s.cfg.triggers[1]
  local name = t and (t.names or t.spell or t.spells)
  name = name and strtrim((tostring(name)):match("^[^,]*") or "") or ""
  local icon = name ~= "" and WatchedIcon(name)
  if icon then return icon, name end
  return s.icon
end

function List.Icon(s) return List.OwnIcon(s) or (List.AutoIcon(s)) end

local WORDS = { sound = "Sound", speak = "Sound", chat = "Chat", say = "Chat", emote = "Chat" }

local function DoesWord(s)
  if s.mode ~= "simple" then return "Code" end
  for _, list in pairs(s.cfg and s.cfg.actions or {}) do
    for _, a in ipairs(type(list) == "table" and list or {}) do if WORDS[a.type] then return WORDS[a.type] end end
  end
end

function List.BuildThumb(r)
  r.thumb = CreateFrame("Frame", nil, r)
  r.thumb:SetSize(20, 20)
  K.Plate(r.thumb, 4, C.field, C.line)
  r.icon = r.thumb:CreateTexture(nil, "ARTWORK")
  r.icon:SetPoint("TOPLEFT", 1, -1) r.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.aa = K.Text(r.thumb, "Aa", 10)
  r.aa:SetPoint("CENTER")
  r.glyph = K.LineIcon(r.thumb, "code", 12, C.dim)
  r.glyph:SetPoint("CENTER")
end

function List.DrawThumb(r, s)
  local sees, text = LP.Canvas.Sees(s)
  local icon = List.OwnIcon(s) or sees and not text and List.AutoIcon(s)
  if icon then text = nil end
  r.icon:SetShown(icon and true or false)
  r.aa:SetShown(text ~= nil)
  local word = not icon and not text and DoesWord(s)
  r.glyph:SetShown(not icon and not text)
  if icon then r.icon:SetTexture(icon)
  elseif text then local c = LP.Fx.RGB(text.color) r.aa:SetTextColor(c[1], c[2], c[3])
  else r.glyph:SetIcon(word == "Code" and "code" or word == "Sound" and "sound" or word == "Chat" and "chat" or "box") end
  r.thumb:SetAlpha(s.enabled and 1 or K.OFF)
  r.thumb:Show()
  return sees, word
end

local DrawRight

local function RowEnter(self)
  self:Hot(true)
  if self.snippet then DrawRight(self) end
  if self.group and not List.dragging then
    self.count:Hide() self.switch:SetShown(self.hasSwitch)
    if self.hasSwitch then self.text:SetPoint("RIGHT", self.switch, "LEFT", -6, 0) end
    local on, total = LP.GroupCount(self.group)
    LP.Tooltip.Show(self, "SIDE", self.group, (total or 0) > 0 and ("%d of %d enabled"):format(on, total) or "Nothing in it yet")
  end
  if self.snippet and not List.dragging then
    local s = self.snippet
    local title, body, color = W.StateWords(s)
    local more = {}
    if App.IsDirty(s) then more[#more + 1] = K.Hex(C.amber) .. "Not saved|r" end
    local chars = List.CharTag(s)
    if chars then more[#more + 1] = "Runs " .. chars end
    if s.mode ~= "simple" then more[#more + 1] = "Made with your own code" end
    if s.pinned then more[#more + 1] = "Pinned to the top" end
    local head = K.Hex(color) .. title .. "|r"
    if #more > 0 then body = (body ~= "" and body .. "\n" or "") .. table.concat(more, " \194\183 ") end
    LP.Tooltip.Show(self, "SIDE", head, body ~= "" and body or nil)
  end
end

local function RowLeave(self)
  if self.group and self.switch:IsShown() and self.switch:IsMouseOver() then return end
  self:Hot(false)
  if self.snippet then DrawRight(self) end
  if self.group then self.switch:Hide() self.count:Show() self.text:SetPoint("RIGHT", self.count, "LEFT", -6, 0) end
  LP.Tooltip.Hide(self)
end

local function LinkInChat(item)
  local T = LP.Transfer
  if not (T and IsModifiedClick("CHATLINK") and T.ChatBox()) then return false end
  T.InsertLink(item)
  List.kb = nil
  return true
end

local function OnGroupName(r)
  local x = GetCursorPosition() / r:GetEffectiveScale()
  return x <= r.text:GetLeft() + math.min(r.text:GetStringWidth(), r.text:GetWidth()) + 6
end

local function ClickGroup(self, button)
  if button == "RightButton" then return W.GroupMenu(self, self.group) end
  if LinkInChat({ group = self.group }) then return end
  local all = IsAltKeyDown and IsAltKeyDown()
  if not all and not OnGroupName(self) then return W.Show("group", self.group) end
  local g = LP.Group(self.group)
  if g then g.collapsed = not g.collapsed or nil end
  if g and all then
    for _, x in ipairs(LP.Groups()) do x.collapsed = g.collapsed end
  end
  W.RefreshList()
end

local function PickRange(s)
  local inside, known = false, false
  wipe(List.picked)
  for _, r in ipairs(List.rows) do known = known or (r:IsShown() and r.snippet == List.anchor) end
  if not known then List.anchor = s end
  for _, r in ipairs(List.rows) do
    local x = r:IsShown() and r.snippet
    if x then
      local edge = x == List.anchor or x == s
      if edge or inside then List.picked[x] = true end
      if edge and List.anchor ~= s then inside = not inside end
    end
  end
  List.picked[s] = true
  W.RefreshList()
end

local function ClickSnippet(self, button)
  local s = self.snippet
  if button == "LeftButton" and LinkInChat(s) then return end
  if button == "RightButton" then
    if List.picked[s] then return W.PickedMenu(self) end
    return W.SnippetMenu(self, s)
  end
  if IsControlKeyDown() or IsAltKeyDown() then
    local cur = not next(List.picked) and App.Current()
    if cur then List.picked[cur] = true end
    List.picked[s] = (not List.picked[s]) or nil
    List.anchor = s
    return W.RefreshList()
  end
  if IsShiftKeyDown() and List.anchor then return PickRange(s) end
  local several = next(List.picked) ~= nil
  if not (List.picked[s] and next(List.picked, next(List.picked))) then wipe(List.picked) end
  if s == App.Current() and (W.currentName == "rule" or W.currentName == "lua") then
    List.kb = nil
    if several then return W.RefreshList() end
    -- The second click of a double click does not close what the first one opened.
    if GetTime() - (List.openedAt or 0) > 0.4 then App.Close() end
    return
  end
  List.anchor, List.kb, List.openedAt = s, nil, GetTime()
  LP.SelectSnippet(s.id)
end

local function Row(i)
  local r = List.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, List.scroll.content)
  r:SetHeight(K.ITEM_H)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:RegisterForDrag("LeftButton")
  K.RowFill(r, true)
  r.dot = K.Dot(r, C.red)
  r.dotShape = r.dot.shape
  List.BuildThumb(r)
  r.thumb:SetPoint("LEFT", r, "TOPLEFT", 8, -List.ROW_H / 2)
  r.word = K.Text(r, "", "body", C.dim)
  r.edit = K.Text(r, "Edit", "body", C.lime)
  r.eye = K.IconButton(r, "eye", "", function() LP.Canvas.Toggle(r.snippet) end,
    function() return LP.Canvas.IsOn(r.snippet) and "Hide it on your screen" or "Show it on your screen" end)
  r.eye.forceIcon = true r.eye:Arrange()
  r.chars = K.LineIcon(r, "user", 11, C.dim)
  r.pin = K.LineIcon(r, "pin", 11, C.dim)
  r.text = K.Text(r, "")
  r.why = K.Text(r, "", "body", C.dim)
  r.why:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -2)
  r.why:SetPoint("RIGHT", r, "RIGHT", -8, 0)
  r.count = K.Text(r, "", "body", C.dim)
  r.unsaved = K.LineIcon(r, "save", 12, C.amber)
  r.switch = K.Switch(r, function()
    local on, total = LP.GroupCount(r.group)
    return total and total > 0 and on == total
  end, function(v)
    for _, s in ipairs(LP.GroupSnippets(r.group)) do
      if (s.enabled and true or false) ~= v then App.SetEnabled(s, v) end
    end
    W.RefreshList()
  end)
  r.switch:SetPoint("RIGHT", r, "RIGHT", -10, 0)
  r.line = K.Hair(r, C.lime, "OVERLAY")
  r.line:SetHeight(2)
  r.line:Hide()
  r:SetScript("OnEnter", RowEnter)
  r:SetScript("OnLeave", RowLeave)
  r.switch:HookScript("OnLeave", function() if not r:IsMouseOver() then RowLeave(r) end end)
  r.eye:HookScript("OnEnter", function() r:Hot(true) end)
  r.eye:HookScript("OnLeave", function() if not r:IsMouseOver() then r:Hot(false) end end)
  r:SetScript("OnClick", function(self, button)
    if self.group then ClickGroup(self, button) elseif self.snippet then ClickSnippet(self, button) end
  end)
  r:SetScript("OnDragStart", function(self)
    if not self.snippet or List.filter ~= "" then return end
    LP.Tooltip.Hide(self)
    W.ListDragStart(self.snippet)
  end)
  r:SetScript("OnDragStop", W.ListDragStop)
  List.rows[i] = r
  return r
end

local function RightSide(r, items)
  local x = -6
  for _, it in ipairs(items) do
    it:ClearAllPoints()
    it:SetPoint("RIGHT", r, "TOPRIGHT", it == r.eye and x + 4 or x - 2, -List.ROW_H / 2)
    it:Show()
    x = x - ((it.GetStringWidth and it:GetStringWidth()) or it:GetWidth() or 0) - 6
  end
  return -x
end

local function DrawGroup(r, name)
  local g = LP.Group(name)
  r.text:SetPoint("LEFT", r, "LEFT", 22, 0)
  r.text:SetText(name)
  r.arrow = r.arrow or K.Glyph(r, "down", C.dim)
  r.arrowR = r.arrowR or K.Glyph(r, "right", C.dim)
  r.arrow:SetPoint("LEFT", r, "LEFT", 10, 0)
  r.arrowR:SetPoint("LEFT", r, "LEFT", 11, 0)
  r.arrow:SetShown(not (g and g.collapsed))
  r.arrowR:SetShown(g and g.collapsed and true or false)
  K.Font(r.text, "body", C.dim)
  local on, total = LP.GroupCount(name)
  r.countText = (total or 0) == 0 and "empty" or on < total and (on .. "/" .. total) or ""
  r.count:SetText(r.countText)
  r.count:SetWidth(0)
  r.switch:Refresh()
  r:SetHeight(K.ITEM_H)
  r.switch:ClearAllPoints()
  r.switch:SetPoint("RIGHT", r, "RIGHT", -10, 0)
  r.hasSwitch = total and total > 0
  r.switch:SetShown(r.hasSwitch and r:IsMouseOver() and true or false)
  r.count:ClearAllPoints()
  r.count:SetPoint("RIGHT", r, "RIGHT", -10, 0)
  r.count:SetShown(not r.switch:IsShown())
  r.text:SetPoint("RIGHT", (r.switch:IsShown() and r.switch or r.count), "LEFT", -6, 0)
  return K.ITEM_H
end

local function Marked(s, state)
  return state == C.red or state == C.amber or state == C.blue and LP.Status(s) == "paused"
end

function DrawRight(r)
  local s, state = r.snippet, App.Dot(r.snippet)
  local right = {}
  for _, it in ipairs({ r.eye, r.word, r.edit, r.dot, r.unsaved, r.chars, r.pin }) do it:Hide() end
  local editing = LP.Canvas.Editing()
  if not editing and r:IsMouseOver() then right[1] = r.edit
  elseif editing and r.sees then
    local on = LP.Canvas.IsOn(s)
    r.eye:SetIcon(on and "eye" or "eyeoff")
    r.eye:SetActive(on)
    right[1] = r.eye
  elseif r.does then r.word:SetText(r.does) right[1] = r.word end
  if Marked(s, state) then right[#right + 1] = r.dot end
  if App.IsDirty(s) then right[#right + 1] = r.unsaved end
  if List.CharTag(s) then right[#right + 1] = r.chars end
  if s.pinned then right[#right + 1] = r.pin end
  r.text:SetPoint("RIGHT", r, "TOPRIGHT", -RightSide(r, right) - 2, -List.ROW_H / 2)
end

local function DrawSnippet(r, s, why)
  local h = List.ROW_H + (why and List.WHY_H or 0)
  r:SetHeight(h)
  if r.arrow then r.arrow:Hide() r.arrowR:Hide() end
  local state = App.Dot(s)
  r.dotShape:SetColor(state)
  r.sees, r.does = List.DrawThumb(r, s)
  r.text:SetPoint("LEFT", r, "TOPLEFT", 38, -List.ROW_H / 2)
  r.text:SetText(s.name or "")
  K.Font(r.text, "body", state == C.red and C.red or r.on and C.lime or (s.enabled and C.ink or C.dim))
  DrawRight(r)
  if why then
    r.why:SetText(why)
    r.why:Show()
  end
  return h
end

local function DrawHead(r, text)
  if r.arrow then r.arrow:Hide() r.arrowR:Hide() end
  r.text:SetPoint("LEFT", r, "LEFT", 10, 0) r.text:SetPoint("RIGHT", -10, 0)
  r.text:SetText(text)
  K.Font(r.text, "body", C.dim)
  r:SetHeight(K.ITEM_H)
  return K.ITEM_H
end

function List.DrawRow(i, it, y, on)
  local r, s = Row(i), it.snippet
  r.snippet, r.group, r.top, r.on = s, it.group, -y, on
  r:ClearAllPoints()
  r:SetPoint("TOPLEFT", List.scroll.content, "TOPLEFT", 0, y)
  r:SetPoint("TOPRIGHT", List.scroll.content, "TOPRIGHT", 0, y)
  r:Choose(on)
  r.line:Hide()
  r.unsaved:Hide() r.switch:Hide() r.count:Hide() r.why:Hide() r.thumb:Hide() r.dot:Hide() r.chars:Hide() r.pin:Hide()
  r.eye:Hide() r.word:Hide() r.edit:Hide()
  r:EnableMouse(it.head == nil)
  r:Hot(it.head == nil and r:IsMouseOver() or s ~= nil and s == List.kb)
  r.text:ClearAllPoints() r.text:SetAlpha(1)
  local h = it.head and DrawHead(r, it.head) or it.group and DrawGroup(r, it.group) or DrawSnippet(r, s, it.why)
  r:Show()
  return h
end
