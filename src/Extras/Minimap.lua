LuaPad.Extensions.Add("LuaPad_Minimap", function()
  local LP = LuaPad

  local ADDON = "LuaPad_Minimap"
  local button

  local ROUND = {
    ["ROUND"] = { true, true, true, true },
    ["SQUARE"] = { false, false, false, false },
    ["CORNER-TOPLEFT"] = { false, false, false, true },
    ["CORNER-TOPRIGHT"] = { false, false, true, false },
    ["CORNER-BOTTOMLEFT"] = { false, true, false, false },
    ["CORNER-BOTTOMRIGHT"] = { true, false, false, false },
    ["SIDE-LEFT"] = { false, true, false, true },
    ["SIDE-RIGHT"] = { true, false, true, false },
    ["SIDE-TOP"] = { false, false, true, true },
    ["SIDE-BOTTOM"] = { true, true, false, false },
    ["TRICORNER-TOPLEFT"] = { false, true, true, true },
    ["TRICORNER-TOPRIGHT"] = { true, false, true, true },
    ["TRICORNER-BOTTOMLEFT"] = { true, true, false, true },
    ["TRICORNER-BOTTOMRIGHT"] = { true, true, true, false },
  }
  local ownX, ownY

  -- An addon that collects minimap buttons puts it somewhere else: then it stays there.
  local function MovedByOthers()
    if not ownX then return false end
    if button:GetParent() ~= Minimap then return true end
    local point, to, toPoint, x, y = button:GetPoint(1)
    if point ~= "CENTER" or to ~= Minimap or toPoint ~= "CENTER" then return true end
    return math.abs((x or 0) - ownX) > 0.5 or math.abs((y or 0) - ownY) > 0.5
  end

  local function Place()
    if MovedByOthers() then return end
    local angle = math.rad(tonumber(LuaPadDB and LuaPadDB.minimapAngle) or 215)
    local w, h = Minimap:GetWidth() / 2 + 5, Minimap:GetHeight() / 2 + 5
    local x, y = math.cos(angle), math.sin(angle)
    local quarter = 1 + (x < 0 and 1 or 0) + (y > 0 and 2 or 0)
    if (ROUND[GetMinimapShape and GetMinimapShape() or "ROUND"] or ROUND.ROUND)[quarter] then
      x, y = x * w, y * h
    else
      x = math.max(-w, math.min(w, x * (math.sqrt(2 * w ^ 2) - 10)))
      y = math.max(-h, math.min(h, y * (math.sqrt(2 * h ^ 2) - 10)))
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
    ownX, ownY = x, y
  end

  local function Hide()
    LP.Tooltip.Hide()
    LP.Extensions.SetEnabled(ADDON, false)
    LP.Window.ExtensionsChanged()
    if LP.Notice then
      LP.Notice("Minimap button hidden", "Switch it on again under Settings > Interface.", "info", 6)
    end
  end

  local function SwitchItems()
    local items = {}
    for _, g in ipairs(LP.Groups()) do
      local on, total = LP.GroupCount(g.name)
      if total > 0 then
        items[#items + 1] = { text = g.name, tag = on .. "/" .. total, on = on > 0, onClick = function() LP.SetGroupEnabled(g.name, on == 0) LP.App.Refresh() end }
      end
    end
    if #items > 0 then items[#items + 1] = { separator = true } end
    for _, s in ipairs(LuaPadDB.snippets) do
      items[#items + 1] = { text = s.name or "Untitled", on = s.enabled, onClick = function() LP.App.SetEnabled(s, not s.enabled) end }
    end
    return items
  end

  local DO = {
    toggle = LP.ToggleEditor,
    search = function() LP.Screen.Palette() end,
    new = function() LP.ShowView("new") end,
    settings = function() LP.ShowView("settings") end,
    problems = function() LP.Screen.Show("settings", "Problems") end,
    switch = function() if #LuaPadDB.snippets > 0 then LP.Look.Menu(button, SwitchItems(), 200) end end,
    events = function() LP.ShowView("events") end,
    reload = function() LP.AskReload("Do you want to reload the game?") end,
    hide = Hide,
  }
  local function Setting(mouse)
    if mouse == "RightButton" then return "minimapRight" end
    if mouse == "MiddleButton" then return "minimapMiddle" end
    if mouse ~= "LeftButton" then return nil end
    return IsShiftKeyDown() and "minimapShift" or IsControlKeyDown() and "minimapCtrl" or IsAltKeyDown() and "minimapAlt" or "minimapLeft"
  end

  local function Build()
    button = CreateFrame("Button", "LuaPadMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 5)
    button:RegisterForClicks("AnyUp")
    button:RegisterForDrag("LeftButton")
    local logo = LP.Look.Logo(button)
    logo:SetScale(22 / 18)
    button.icon = logo.icon
    -- Other addons change the icon of a minimap button: this puts our logo back.
    local function Look()
      logo:ClearAllPoints()
      logo:SetPoint("CENTER")
      logo:SetAlpha(1)
      logo:Show()
      logo.icon:ClearAllPoints()
      logo.icon:SetPoint("CENTER")
      logo.icon:SetSize(12, 12)
      logo.icon:SetTexCoord(0, 1, 0, 1)
      logo.icon:SetAlpha(1)
      logo.icon:Show()
    end
    Look()
    button:HookScript("OnShow", Look)
    local dragging, skipClick, startX, startY
    button:SetScript("OnClick", function(_, mouse)
      C_Timer.After(0, Look)
      C_Timer.After(0.3, Look)
      if mouse == "LeftButton" and skipClick then
        skipClick = false
        return
      end
      local does = DO[LP.Setting(Setting(mouse))]
      if does then does() end
    end)
    button:SetScript("OnEnter", function(self)
      logo.icon:SetColor(LP.Look.C.ink)
      local key = LP.Look.Hex("amber")
      local lines = {}
      for _, def in ipairs(LP.Prefs.LIST) do
        local does = def.keys and LP.Setting(def.key)
        if does and does ~= "none" then lines[#lines + 1] = key .. def.keys:gsub(" (%u)", " + %1") .. "|r: " .. def.format(does) end
      end
      lines[#lines + 1] = key .. "Drag|r: move this button"
      LP.Tooltip.Show(self, "LEFT", "LuaPad", unpack(lines))
    end)
    button:SetScript("OnLeave", function(self)
      logo.icon:SetColor(LP.Look.C.lime)
      LP.Tooltip.Hide(self)
    end)
    button:SetScript("OnDragStart", function(self)
      dragging = false
      startX, startY = GetCursorPosition()
      self:SetScript("OnUpdate", function()
        local cx, cy = GetCursorPosition()
        if not dragging then
          if math.abs(cx - startX) + math.abs(cy - startY) < 6 then return end
          dragging = true
        end
        local mx, my = Minimap:GetCenter()
        if not mx then return end
        local scale = Minimap:GetEffectiveScale()
        LuaPadDB.minimapAngle = math.floor(math.deg(math.atan2(cy / scale - my, cx / scale - mx))) % 360
        Place()
      end)
    end)
    button:SetScript("OnDragStop", function(self)
      self:SetScript("OnUpdate", nil)
      if dragging then
        skipClick = true
        C_Timer.After(0, function() skipClick = false end)
      end
      dragging = false
    end)
    -- The minimap gets its size and shape late at login.
    button:RegisterEvent("PLAYER_ENTERING_WORLD")
    button:SetScript("OnEvent", Place)
    Place()
  end

  local function Refresh(on)
    if on == nil then on = LP.Extensions.IsEnabled(ADDON) end
    if on and not button and Minimap then Build() end
    if button then button:SetShown(on and true or false) end
  end

  LP.Extensions.OnToggle(ADDON, Refresh)
  Refresh()
end)
