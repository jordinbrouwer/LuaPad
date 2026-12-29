local LP = LuaPad
local K = LP.Look
local Suggest = K.Suggest
local C = LP.Look.C

-- f.onEnter: what Enter does, like the main button next to the box.
function K.Input(parent, width, get, set, numeric, placeholder, iconFor, suggest)
  local f = K.Boxed(CreateFrame("Frame", nil, parent))
  f:SetSize(width or 190, K.CTRL_H)
  local e = CreateFrame("EditBox", nil, f)
  e:SetPoint("TOPLEFT", 10, 0)
  e:SetPoint("BOTTOMRIGHT", -8, 0)
  if iconFor then
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(16, 16)
    f.icon:SetPoint("LEFT", 6, 0)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.icon:Hide()
  end
  local function icon()
    if not iconFor then return end
    local tex = iconFor(e:GetText() or "")
    f.icon:SetShown(tex ~= nil)
    if tex then f.icon:SetTexture(tex) end
    e:ClearAllPoints()
    e:SetPoint("TOPLEFT", tex and 28 or 10, 0)
    e:SetPoint("BOTTOMRIGHT", -8, 0)
  end
  e:SetAutoFocus(false)
  K.Font(e, "body", C.ink)
  e:SetTextInsets(0, 0, 0, 0)
  f.edit = e
  f.hint = K.Text(f, placeholder or "", "body", C.dim)
  f.hint:SetPoint("LEFT", 10, 0)
  local function hint() f.hint:SetShown((e:GetText() or "") == "") end
  local function commit()
    local t = e:GetText() or ""
    if numeric then
      local n = tonumber(t)
      if n then set(n) else e:SetText(tostring(get() or "")) end
    else
      set(t)
    end
  end
  function f:Choose(text)
    e:SetText(tostring(text))
    if e:HasFocus() then e:ClearFocus() else commit() end
  end
  e:SetScript("OnEnterPressed", function(self)
    if Suggest.IsOpen(f) and Suggest.Count() > 0 then
      local same = Suggest.Same(self:GetText())
      Suggest.Take()
      if not f.onEnter then return end
      if not same then self:SetFocus() return end
    end
    if f.onEnter then f.onEnter() else self:ClearFocus() end
  end)
  e:SetScript("OnEscapePressed", function(self)
    if Suggest.IsOpen(f) then Suggest.Hide() return end
    self:SetText(tostring(get() or "")) self:ClearFocus()
  end)
  e:SetScript("OnKeyDown", function(_, key) if LP.Screen and LP.Screen.CtrlKey then LP.Screen.CtrlKey(key) end end)
  e.tabStop = true
  e:SetScript("OnTabPressed", function() Suggest.Hide() K.Focus.FromBox() end)
  e:SetScript("OnArrowPressed", function(_, key)
    if not Suggest.IsOpen(f) then return end
    if key == "DOWN" or key == "UP" then Suggest.Move(key == "DOWN") end
  end)
  e:SetScript("OnEditFocusGained", function() f.plate:SetColors(nil, C.onEdge) end)
  e:SetScript("OnEditFocusLost", function()
    e:HighlightText(0, 0)
    f.plate:SetColors(nil, C.line) commit()
    -- a moment later, so a click on a suggestion still lands
    if Suggest.IsOpen(f) then C_Timer.After(0.2, function() if Suggest.IsOpen(f) then Suggest.Hide() end end) end
  end)
  e:SetScript("OnTextChanged", function(self, userInput)
    hint() icon()
    if suggest and userInput then f:Suggest() end
  end)
  function f:Suggest()
    local ok, list = pcall(suggest, e:GetText() or "")
    list = ok and type(list) == "table" and list or {}
    local out = { unpack(list, 1, math.min(#list, Suggest.MAX)) }
    out.note = list.note or (#list > Suggest.MAX and (#list - Suggest.MAX) .. " more: keep typing to find them") or nil
    Suggest.Open(f, out)
  end
  local natural = f:GetWidth()
  function f:Fit(room) self:SetWidth(math.max(40, math.min(natural, room))) end
  f:HookScript("OnHide", function() if Suggest.IsOpen(f) then Suggest.Hide() end end)
  function f:Refresh() if not e:HasFocus() then e:SetText(tostring(get() or "")) e:SetCursorPosition(0) end hint() icon() end
  f:Refresh()
  return f
end
