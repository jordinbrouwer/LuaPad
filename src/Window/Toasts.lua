local LP = LuaPad

LP.TOAST_DEFAULT = 10

local WIDTH, PAD, INDENT, TOP_OFFSET, MAX = 300, 12, 34, 80, 4
local MUTE_SECONDS = 600
local card
local queue = {}
local mutedUntil = {}

function LP.ErrorPopupEnabled()
  return not (LuaPadDB and LuaPadDB.errorPopup == false)
end

function LP.ErrorPopupTime()
  return tonumber(LuaPadDB and LuaPadDB.errorPopupTime) or LP.TOAST_DEFAULT
end

local function Window()
  local W = LP.Screen
  return W and W.list and W.frame:IsShown() and W.frame or nil
end

-- How much of the bottom of the list a message takes.
function LP.NoticeRoom() return card and card:IsShown() and card.docked and card:GetHeight() - PAD or 0 end

local function Take(n)
  for i, x in ipairs(queue) do if x == n then table.remove(queue, i) break end end
  LP.PlaceToasts()
end

local function OnUpdate(self, elapsed)
  local n = self.n
  if not n or not n.left or self:IsMouseOver() then return end
  n.left = n.left - elapsed
  if n.left <= 0 then return Take(n) end
  self.bar:SetWidth(math.max(1, self.track:GetWidth() * n.left / n.seconds))
end

local function Create()
  local K = LP.Look
  local C = K.C
  local f = CreateFrame("Frame", nil, UIParent)
  f:Hide()
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f.loose = CreateFrame("Frame", nil, f)
  f.loose:SetAllPoints()
  K.Plate(f.loose, K.R_PANEL, C.field, C.line)
  f.logo = K.Logo(f.loose)
  f.logo:SetPoint("TOPLEFT", PAD, -9)
  f.name = K.Text(f.loose, "LuaPad", "head")
  f.name:SetPoint("LEFT", f.logo, "RIGHT", 8, 0)
  f.line = K.Hair(f.loose, C.line, "ARTWORK")
  f.line:SetPoint("TOPLEFT", 1, -34) f.line:SetPoint("TOPRIGHT", -1, -34)
  f.line:SetHeight(1)
  f.dock = CreateFrame("Frame", nil, f)
  f.dock:SetAllPoints()
  f.shape = K.Round(f.dock, K.R_PANEL - 1, C.itemOn)
  f.shape:Square("TOPLEFT", true) f.shape:Square("TOPRIGHT", true)

  local top = CreateFrame("Frame", nil, f)
  top:SetAllPoints()
  f.top = top
  f.track = K.Hair(top, C.track, "OVERLAY")
  f.track:SetHeight(2)
  f.bar = top:CreateTexture(nil, "OVERLAY", nil, 2)
  f.bar:SetTexture("Interface\\Buttons\\WHITE8X8")
  f.bar:SetHeight(2)
  f.bar:SetPoint("LEFT", f.track)
  f.icon = K.LineIcon(top, "info", 14, C.lime)
  f.title = K.Text(top, "", "head", C.ink)
  f.msg = K.Text(top, "", "body", C.dim)
  for _, t in ipairs({ f.title, f.msg }) do
    t:SetWordWrap(true)
    t:SetJustifyV("TOP")
    if t.SetNonSpaceWrap then t:SetNonSpaceWrap(true) end
  end
  f.more = CreateFrame("Frame", nil, top)
  f.more:SetHeight(14)
  K.Round(f.more, 7, C.track)
  f.more.text = K.Text(f.more, "", "body", C.dim)
  f.more.text:SetPoint("CENTER")
  f.close = K.IconButton(top, "close", "", function() Take(f.n) end, "Close this message")
  f.close.forceIcon = true f.close:Arrange()
  f.act = K.Button(top, "", function()
    local n = f.n
    Take(n)
    if n.onClick then pcall(n.onClick) end
  end, "lime")
  LP.ReloadButton(f.act, function() return f.n and f.n.onClick == LP.Reload end)
  f.second = K.Button(top, "", function()
    local n = f.n
    Take(n)
    pcall(n.onSecond)
  end, "quiet")
  f.mute = K.Button(top, "Mute", function()
    local n = f.n
    mutedUntil[n.muteId] = GetTime() + MUTE_SECONDS
    for i = #queue, 1, -1 do if queue[i].muteId == n.muteId then table.remove(queue, i) end end
    LP.ShowNotice({ key = "muted", title = "Muted for 10 minutes", msg = n.title, icon = "bell", seconds = 6, quiet = true, word = "Undo", onClick = function()
      mutedUntil[n.muteId], n.quiet = nil, true
      LP.ShowNotice(n)
    end })
  end, "quiet")
  K.Tip(f.mute, "Mute", nil, "No messages about this for 10 minutes.")
  f:SetScript("OnUpdate", OnUpdate)
  return f
end

local function Place(win)
  local W, K, f = LP.Screen, LP.Look, card
  f:SetParent(win or UIParent)
  f:SetFrameStrata(win and win:GetFrameStrata() or "FULLSCREEN_DIALOG")
  local level = win and win:GetFrameLevel() + 25 or 500
  f:SetFrameLevel(level)
  f.dock:SetFrameLevel(level) f.loose:SetFrameLevel(level) f.top:SetFrameLevel(level + 1)
  f:SetScale(win and 1 or K.WindowScale())
  f:ClearAllPoints()
  if win then
    local whole = W.Mode() == "slim" or W.Alone()
    local right = W.OpensRight()
    f:SetPoint(right and "BOTTOMLEFT" or "BOTTOMRIGHT", win, right and "BOTTOMLEFT" or "BOTTOMRIGHT", right and 1 or -1, 1)
    f:SetWidth(W.DockWidth())
    f.shape:Square("BOTTOMLEFT", not whole and not right) f.shape:Square("BOTTOMRIGHT", not whole and right)
  else
    f:SetPoint("TOP", UIParent, "TOP", 0, -TOP_OFFSET)
    f:SetWidth(WIDTH)
  end
  f.dock:SetShown(win ~= nil) f.loose:SetShown(not win)
  f.docked = win ~= nil
end

local function Fill(n)
  local K, f = LP.Look, card
  local wide, top = f:GetWidth(), f.docked and 0 or 34
  local inset = f.docked and 0 or K.R_PANEL
  f.n = n
  f.track:ClearAllPoints()
  f.track:SetPoint("TOPLEFT", inset, 0) f.track:SetWidth(wide - 2 * inset)
  K.Paint(f.bar, n.color)
  f.bar:SetWidth(math.max(1, (wide - 2 * inset) * (n.progress or n.left and n.left / n.seconds or 0)))
  f.bar:SetShown((n.progress or n.left) ~= nil)
  f.icon:SetIcon(n.icon) f.icon:SetColor(n.color)
  f.icon:ClearAllPoints() f.icon:SetPoint("TOPLEFT", PAD, -(top + 12))
  f.close:ClearAllPoints() f.close:SetPoint("TOPRIGHT", -7, -7)
  local more = #queue - 1
  f.more:SetShown(more > 0)
  f.more.text:SetText("+" .. more)
  f.more:SetWidth(math.ceil(f.more.text:GetStringWidth()) + 12)
  f.more:ClearAllPoints()
  if f.docked then f.more:SetPoint("RIGHT", f.close, "LEFT", -4, 0) else f.more:SetPoint("LEFT", f.name, "RIGHT", 8, 0) end
  f.title:ClearAllPoints() f.title:SetPoint("TOPLEFT", INDENT, -(top + 12))
  f.title:SetWidth(wide - INDENT - (f.docked and 32 + (more > 0 and f.more:GetWidth() + 6 or 0) or PAD))
  f.title:SetText(n.title)
  local y = top + 12 + math.ceil(f.title:GetStringHeight())
  f.msg:SetShown(n.msg ~= "")
  if n.msg ~= "" then
    f.msg:ClearAllPoints() f.msg:SetPoint("TOPLEFT", INDENT, -(y + 3))
    f.msg:SetWidth(wide - INDENT - PAD)
    f.msg:SetMaxLines(4)
    f.msg:SetText(n.msg)
    y = y + 3 + math.ceil(f.msg:GetStringHeight())
  end
  f.act:SetShown(n.onClick ~= nil) f.mute:SetShown(n.muteId ~= nil) f.second:SetShown(n.onSecond ~= nil)
  if n.onClick then
    f.act:SetText(n.word or "Open")
    f.act:ClearAllPoints() f.act:SetPoint("TOPLEFT", INDENT - 2, -(y + 4))
    f.mute:ClearAllPoints() f.mute:SetPoint("LEFT", f.act, "RIGHT", 14, 0)
    f.second:SetText(n.second or "")
    f.second:ClearAllPoints() f.second:SetPoint("LEFT", f.act, "RIGHT", 14, 0)
    y = y + 4 + K.CTRL_H - 4
  end
  f:SetHeight(y + 12)
end

-- Shows the newest message: under the list, or at the top of the screen while LuaPad is closed.
function LP.PlaceToasts()
  local n, was = queue[1], LP.NoticeRoom()
  if n then
    card = card or Create()
    Place(Window())
    Fill(n)
    card:Show()
  elseif card then
    card.n = nil
    card:Hide()
  end
  if was ~= LP.NoticeRoom() and LP.Screen and LP.Screen.RefreshBar then LP.Screen.RefreshBar() end
end

-- What you did in the window is old news once you close it. Errors stay.
function LP.WindowClosed()
  for i = #queue, 1, -1 do if queue[i].inside and not queue[i].muteId and not queue[i].keep and queue[i].left then table.remove(queue, i) end end
  LP.PlaceToasts()
end

LP.NoticeLog, LP.NoticeUnread = LP.NoticeLog or {}, LP.NoticeUnread or 0
local function Remember(title, msg, onClick)
  local log = LP.NoticeLog
  if #log > 0 and log[#log].title == title and title == "Window size" then table.remove(log) end
  log[#log + 1] = { title = title, msg = msg, onClick = onClick, time = time and time() }
  if #log > 30 then table.remove(log, 1) end
  LP.NoticeUnread = math.min(30, LP.NoticeUnread + 1)
  if LP.Screen and LP.Screen.RefreshNotices then LP.Screen.RefreshNotices() end
end

local ICONS = { done = "check", warn = "warn", fail = "warn", trash = "trash" }

-- key: a new message with the same key takes the place of the old one. No seconds: it stays until HideNotice.
-- second, onSecond: another button. keep: it also stays when you close the window. update: only if the old one is still there.
function LP.ShowNotice(n)
  local C = LP.Look.C
  n.title, n.msg = n.title or "LuaPad", n.msg or ""
  n.color = n.kind == "warn" and C.amber or n.kind == "fail" and C.red or C.lime
  n.icon = n.icon or ICONS[n.kind] or "info"
  n.left, n.inside = n.seconds, Window() ~= nil
  local at
  for i, x in ipairs(queue) do if x.key == n.key then at = i end end
  if n.update and not at then return end
  if at then queue[at] = n else table.insert(queue, 1, n) end
  if #queue > MAX then table.remove(queue) end
  LP.PlaceToasts()
  if not n.quiet then Remember(n.title, n.msg, n.onSecond or n.onClick) end
end

function LP.HideNotice(key)
  for _, n in ipairs(queue) do if n.key == key then return Take(n) end end
end

function LP.Notice(title, msg, kind, seconds, onClick, word)
  LP.ShowNotice({ key = "notice:" .. tostring(title) .. (kind == "trash" and tostring(msg) or ""), title = title, msg = msg, kind = kind,
    seconds = seconds or 6, onClick = onClick, word = word })
end

function LP.ShowErrorToast(snippet, line, text)
  if not LP.ErrorPopupEnabled() then return end
  if LP.IsShowingSnippet and LP.IsShowingSnippet(snippet.id) then return end
  local id = snippet.id
  if mutedUntil[id] and GetTime() < mutedUntil[id] then return end
  local name = (snippet.name and snippet.name ~= "") and snippet.name or "Untitled"
  local msg = (line and ("Line " .. line .. ": ") or "") .. (LP.Explain and LP.Explain(text) or tostring(text))
  LP.ShowNotice({ key = "error:" .. tostring(id), title = name, msg = msg, kind = "fail", seconds = LP.ErrorPopupTime(), muteId = id, onClick = function()
    if LP.OpenSnippet then LP.OpenSnippet(id) end
    if line and LP.CodeEditor and LP.CodeEditor.GotoLine then
      LP.CodeEditor.GotoLine(line)
    end
  end })
end
