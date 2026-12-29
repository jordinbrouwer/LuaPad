LuaPad.Extensions.Add("LuaPad_FramePicker", function()
  local LP = LuaPad

  local Inspector = {}
  LP.Inspector = Inspector

  local label, keys, shield
  local current, wasOpen, reopenAfterFight

  -- Frames the game keeps from addons raise an error when touched.
  local function Allowed(f)
    if f and f.IsForbidden and f:IsForbidden() then return nil end
    return f
  end

  local function MouseFrame()
    if GetMouseFoci then
      for _, f in ipairs(GetMouseFoci() or {}) do
        if f ~= shield then return Allowed(f) end
      end
      return nil
    end
    return Allowed(GetMouseFocus and GetMouseFocus())
  end

  function Inspector.PathOf(f)
    if not f or f == WorldFrame then return nil end
    local parts, cur = {}, f
    for _ = 1, 8 do
      local name = cur.GetName and cur:GetName()
      if name then
        table.insert(parts, 1, name)
        return table.concat(parts, ".")
      end
      local parent = Allowed(cur.GetParent and cur:GetParent())
      if not parent then return nil end
      local key = cur.GetParentKey and cur:GetParentKey()
      if not key then
        for k, v in pairs(parent) do
          if v == cur and type(k) == "string" then key = k break end
        end
      end
      if not key then return nil end
      table.insert(parts, 1, key)
      cur = parent
    end
  end

  local function Stop(pick)
    label:Hide()
    shield:Hide()
    keys:Hide()
    keys:EnableKeyboard(false)
    if wasOpen and not LP.IsEditorShown() then
      LP.ToggleEditor()
      if not pick and LP.CodeEditor.IsShown() then LP.CodeEditor.Focus() end
    end
    if pick then
      if current then
        if not LP.CodeEditor.InsertAtCursor(current) then
          LP.Notice(current, "Open a snippet with your own code first, then the name goes right into it.", "info", 10)
        end
      else
        LP.Notice("That has no name", "You can't use that part of the screen in your code.", "warn")
      end
    end
  end

  local function Build()
    local L = LP.Look
    label = CreateFrame("Frame", nil, UIParent)
    label:SetFrameStrata("TOOLTIP")
    label:SetSize(10, 10)
    L.Plate(label, L.R_PANEL, L.C.field, L.C.line)
    label.Text = L.Text(label, "", "body")
    label.Text:SetPoint("TOPLEFT", label, "TOPLEFT", 8, -6)
    label.Text:SetJustifyH("LEFT")
    label.Box = CreateFrame("Frame", nil, UIParent)
    label.Box:SetFrameStrata("TOOLTIP")
    L.Edge(label.Box, L.C.lime, 2)
    label:Hide()
    label:HookScript("OnHide", function() label.Box:Hide() end)
    label:SetScript("OnUpdate", function(self)
      local x, y = GetCursorPosition()
      local s = UIParent:GetEffectiveScale()
      self:ClearAllPoints()
      self:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / s + 18, y / s + 8)
      local f = MouseFrame()
      current = Inspector.PathOf(f)
      local grey, key = L.Hex("dim"), L.Hex("amber")
      local shown = current or (f and f ~= WorldFrame and grey .. "(unnamed frame)|r") or grey .. "(the game world)|r"
      self.Text:SetText(shown .. "\n" .. key .. "Click|r" .. grey .. " or |r" .. key .. "Ctrl|r" .. grey .. ": insert in code   ·   |r" .. key .. "Esc|r" .. grey .. ": stop|r")
      self:SetSize(self.Text:GetStringWidth() + 16, self.Text:GetStringHeight() + 12)
      if f and f ~= WorldFrame and f.GetLeft and f:GetLeft() then
        label.Box:ClearAllPoints()
        label.Box:SetAllPoints(f)
        label.Box:Show()
      else
        label.Box:Hide()
      end
    end)

    shield = L.ClickShield()
    shield:SetScript("OnMouseUp", function(self, button)
      if button == "LeftButton" and self:IsShown() then Stop(true) end
    end)
    shield:SetMouseMotionEnabled(false) -- a mouse script may switch it on again

    keys = CreateFrame("Frame", nil, UIParent)
    keys:Hide()
    -- In combat an addon can't keep a key from the game, so a pick ends when a fight starts.
    keys:RegisterEvent("PLAYER_REGEN_DISABLED")
    keys:RegisterEvent("PLAYER_REGEN_ENABLED")
    keys:SetScript("OnEvent", function(self, event)
      if event == "PLAYER_REGEN_ENABLED" then
        if reopenAfterFight and not LP.IsEditorShown() then LP.ToggleEditor() end
        reopenAfterFight = nil
      elseif self:IsShown() then
        if wasOpen then wasOpen, reopenAfterFight = false, true end
        Stop(false)
      end
    end)
    keys:SetScript("OnKeyDown", function(self, key)
      if InCombatLockdown() then return end
      if key == "LCTRL" or key == "RCTRL" then
        Stop(true)
      elseif key == "ESCAPE" then
        -- Passed on, this Esc would close LuaPad again or open the game menu.
        self:SetPropagateKeyboardInput(false)
        Stop(false)
      else
        self:SetPropagateKeyboardInput(true)
      end
    end)
  end

  function Inspector.Start()
    if InCombatLockdown() then
      LP.Notice("Not while you fight", "You can use this again after the fight.", "warn")
      return
    end
    if not label then Build() end
    wasOpen = LP.IsEditorShown()
    if wasOpen then LP.ToggleEditor() end
    current = nil
    keys:Show()
    keys:EnableKeyboard(true)
    keys:SetPropagateKeyboardInput(true)
    shield:Show()
    label:Show()
  end
end)
