LuaPad.Extensions.Add("LuaPad_CodeAssist", function()
  local LP = LuaPad
  local CE = LP.CodeEditor
  local API = CE.API

  local Assist = {}

  local docsTried
  local function Docs(name)
    if not docsTried then
      docsTried = true
      local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
      if load then pcall(load, "Blizzard_APIDocumentationGenerated") end
    end
    if not (APIDocumentation and APIDocumentation.FindAllAPIMatches) then return nil end
    local ok, found = pcall(APIDocumentation.FindAllAPIMatches, APIDocumentation, name)
    if not ok or type(found) ~= "table" then return nil end
    local short = name:match("([%w_]+)$")
    for _, list in pairs(found) do
      if type(list) == "table" then
        for _, info in ipairs(list) do
          if type(info) == "table" and info.Name == short and info.GetSingleOutputLine then
            local ok2, line = pcall(info.GetSingleOutputLine, info)
            if ok2 and type(line) == "string" then return line end
          end
        end
      end
    end
  end

  local function Describe(word)
    if word:find("^%u[%u%d_]+$") and #word > 3 then
      if C_EventUtils and C_EventUtils.IsEventValid then
        local ok, valid = pcall(C_EventUtils.IsEventValid, word)
        if ok and valid then return { "|cff7ec8ff" .. word .. "|r", "A game event. Listen to it with On(\"" .. word .. "\", fn)." } end
      end
      return nil
    end
    local first = word:match("^[%a_][%w_]*")
    if not first or not first:find("^[%u]") and not first:find("^C_") then return nil end
    local value, path = _G, {}
    for part in word:gmatch("[%a_][%w_]*") do
      path[#path + 1] = part
      local ok, v = pcall(function() return value[part] end)
      if not ok or v == nil then
        if #path == 1 and not first:find("^C_") then return nil end
        return { "|cffff6b6b" .. table.concat(path, ".") .. "|r", "Doesn't exist in this version of the game." }
      end
      value = v
      if type(value) ~= "table" then break end
    end
    local name = table.concat(path, ".")
    if type(value) == "function" then
      return { "|cff7ec8ff" .. name .. "|r", Docs(name) or "A game function. It exists in this version." }
    elseif type(value) == "table" then
      local ok, kind = pcall(function() return value.GetObjectType and value:GetObjectType() end)
      kind = ok and kind or nil
      return { "|cff7ec8ff" .. name .. "|r", kind and ("A " .. kind .. " of the game UI.") or "A table of the game." }
    end
    return { "|cff7ec8ff" .. name .. "|r", "Value: " .. tostring(value) }
  end

  local hoverX, hoverY, hoverSince, hoverDone, hoverTip

  local function CancelHover()
    if hoverTip then LP.Tooltip.Hide(API.scroll) end
    hoverTip, hoverDone, hoverX = nil, nil, nil
  end

  local function UpdateHover()
    local scroll = API.scroll
    if not scroll:IsMouseOver() or IsMouseButtonDown() then
      CancelHover()
      return
    end
    local x, y = GetCursorPosition()
    if x ~= hoverX or y ~= hoverY then
      CancelHover()
      hoverX, hoverY, hoverSince = x, y, GetTime()
      return
    end
    if hoverDone or GetTime() - hoverSince < 0.6 then return end
    hoverDone = true
    local rx, ry = API.MouseInText()
    local lineText, _, col, onText = API.Locate(rx, ry)
    if not onText or ry > API.LineCount() * API.LineH() then return end
    local s, e = col + 1, col
    while s > 1 and lineText:sub(s - 1, s - 1):find("[%w_%.]") do s = s - 1 end
    while e < #lineText and lineText:sub(e + 1, e + 1):find("[%w_%.]") do e = e + 1 end
    local word = lineText:sub(s, e):gsub("^%.+", ""):gsub("%.+$", "")
    if word == "" or word:find("^%d") then return end
    local lines = Describe(word)
    if not lines then return end
    LP.Tooltip.Show(scroll, "CURSOR", unpack(lines))
    hoverTip = true
  end

  local complete, completeRows, candidates = nil, {}, {}
  local completePart = ""
  local globalNames
  local pending
  local MAX_SUGGEST = 8
  local LUA_WORDS = {
    "and", "break", "else", "elseif", "end", "false", "for", "function", "local", "nil", "not",
    "repeat", "return", "then", "true", "until", "while",
    "On", "Every", "After", "Print", "Sound", "Text", "Flash", "Status", "Store", "Option", "Watch",
    "Bind", "Require", "HookScript", "Global", "Glow", "Speak",
  }

  local function GlobalNames()
    if globalNames then return globalNames end
    globalNames = {}
    for k, v in pairs(_G) do
      local t = type(v)
      if type(k) == "string" and (t == "function" or t == "table") and k:find("^[%a_][%w_]*$") then
        globalNames[#globalNames + 1] = k
      end
    end
    table.sort(globalNames)
    return globalNames
  end

  local function HideComplete()
    if complete then complete:Hide() end
    wipe(candidates)
  end

  local function AcceptComplete(i)
    local word = candidates[i or 1]
    if not word then return false end
    local typed = word:sub(1, #completePart)
    HideComplete()
    if typed ~= completePart then
      local edit, pos = API.edit, API.CursorPlain()
      local colored = edit:GetText()
      edit:HighlightText(LP.MapToColored(colored, pos - #completePart), edit:GetCursorPosition())
      edit:Insert(word)
    elseif #word > #completePart then
      API.edit:Insert(word:sub(#completePart + 1))
    end
    return true
  end

  local function BuildComplete()
    local area = API.area
    complete = CreateFrame("Frame", nil, area)
    complete:SetFrameLevel(area:GetFrameLevel() + 40)
    complete:SetWidth(240)
    complete:SetClampedToScreen(true)
    local L = LP.Look
    L.Plate(complete, L.R_PANEL, L.C.field, L.C.line)
    for i = 1, MAX_SUGGEST do
      local row = CreateFrame("Button", nil, complete)
      row:SetHeight(L.ROW_S)
      row:SetPoint("TOPLEFT", complete, "TOPLEFT", 5, -5 - (i - 1) * L.ROW_S)
      row:SetPoint("TOPRIGHT", complete, "TOPRIGHT", -5, -5 - (i - 1) * L.ROW_S)
      row.Text = row:CreateFontString(nil, "OVERLAY")
      row.Text:SetFontObject(CE.Font)
      row.Text:SetPoint("LEFT", row, "LEFT", 6, 0)
      row.Text:SetTextColor(L.C.ink[1], L.C.ink[2], L.C.ink[3])
      L.RowFill(row)
      row:SetScript("OnClick", function() API.edit:SetFocus() AcceptComplete(i) end)
      completeRows[i] = row
    end
    local tip = L.Text(complete, LP.Look.Hex("lime") .. "Tab|r use the top one  \194\183  " .. LP.Look.Hex("lime") .. "Esc|r close", "body", L.C.dim)
    tip:SetPoint("TOPLEFT", complete, "BOTTOMLEFT", 2, -4)
    complete:Hide()
  end

  local function Suggest(plain, pos)
    local chain = plain:sub(1, pos):match("([%a_][%w_%.:]*)$")
    if not chain or plain:sub(pos + 1, pos + 1):find("[%w_]") then HideComplete() return end
    local base, part = chain:match("^(.*)[%.:]([%w_]*)$")
    if not base then base, part = nil, chain end
    wipe(candidates)
    local seen = {}
    local function Add(word)
      if #candidates >= MAX_SUGGEST * 3 or seen[word] or word == part then return end
      if word:sub(1, #part):lower() == part:lower() then
        seen[word] = true
        candidates[#candidates + 1] = word
      end
    end
    if base then
      local ok, tbl = pcall(function()
        local v = _G
        for p in base:gmatch("[%a_][%w_]*") do v = v[p] end
        return v
      end)
      if not ok or type(tbl) ~= "table" then HideComplete() return end
      local keys = {}
      pcall(function() for k in pairs(tbl) do if type(k) == "string" then keys[#keys + 1] = k end end end)
      table.sort(keys)
      for _, k in ipairs(keys) do Add(k) end
    else
      if #part < 2 then HideComplete() return end
      for _, w in ipairs(LUA_WORDS) do Add(w) end
      local mine = {}
      for w in plain:gmatch("[%a_][%w_]*") do if #w >= 3 then mine[w] = true end end
      local list = {}
      for w in pairs(mine) do list[#list + 1] = w end
      table.sort(list)
      for _, w in ipairs(list) do Add(w) end
      if #part >= 3 then
        for _, w in ipairs(GlobalNames()) do
          if #candidates >= MAX_SUGGEST * 3 then break end
          Add(w)
        end
      end
    end
    if #candidates == 0 then HideComplete() return end
    table.sort(candidates, function(a, b)
      local ea, eb = a:sub(1, #part) == part, b:sub(1, #part) == part
      if ea ~= eb then return ea end
      if #a ~= #b then return #a < #b end
      return a < b
    end)
    while #candidates > MAX_SUGGEST do table.remove(candidates) end
    completePart = part
    if not complete then BuildComplete() end
    for i = 1, MAX_SUGGEST do
      local row = completeRows[i]
      local word = candidates[i]
      if word then
        row.Text:SetText((i == 1 and (LP.Look.Hex("lime") .. ">|r ") or "  ") .. "|cffffffff" .. word:sub(1, #part) .. "|r" .. word:sub(#part + 1))
        row:Show()
      else
        row:Hide()
      end
    end
    complete:SetHeight(#candidates * LP.Look.ROW_S + 10)
    complete:ClearAllPoints()
    local x, y = API.CursorSpot()
    complete:SetPoint("TOPLEFT", API.area, "TOPLEFT", x, -y)
    complete:Show()
  end

  function Assist.OnTyped(plain, pos, prev)
    CancelHover()
    if #plain == #prev + 1 and plain:sub(pos, pos):find("[%w_%.:]") then
      pending = true
    else
      HideComplete()
    end
  end

  function Assist.OnTab()
    return complete and complete:IsShown() and AcceptComplete(1) or false
  end

  function Assist.OnEscape()
    if complete and complete:IsShown() then
      HideComplete()
      return true
    end
    return false
  end

  function Assist.Hide()
    HideComplete()
  end

  function Assist.Tick()
    if pending then
      pending = false
      if API.edit:HasFocus() then Suggest(API.Plain(), API.CursorPlain()) end
    end
    UpdateHover()
  end

  LP.CodeAssist = Assist
end)
