local LP = LuaPad

SLASH_LUAPAD1 = "/lp"
SLASH_LUAPAD2 = "/luapad"
SlashCmdList.LUAPAD = function(msg)
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  if msg == "events" or msg == "spy" then
    LP.ShowView("events")
  elseif msg == "pick" then
    if LP.Window and LP.Window.StartPicker then
      LP.Window.StartPicker()
    else
      UIErrorsFrame:AddMessage("LuaPad: this only works in your own code. Open a snippet with code first.", 1, 0.42, 0.42)
    end
  elseif msg == "where" then
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local parts = {}
    for _ = 1, 6 do
      if not map or map == 0 then break end
      local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
      parts[#parts + 1] = ("%s (%d)"):format(info and info.name or "?", map)
      map = info and info.parentMapID
    end
    print("|cffe6c34aLuaPad|r map: " .. (#parts > 0 and table.concat(parts, " < ") or "unknown"))
  elseif msg == "extensions" or msg == "ext" then
    LP.ShowView("extensions")
  elseif msg == "new" or msg == "settings" or msg == "trash" or msg == "import" then
    LP.ShowView(msg)
  elseif msg ~= "" then
    local best, bestScore
    for _, s in ipairs(LuaPadDB.snippets) do
      local name = (s.name or ""):lower()
      local score = name == msg and 1 or name:sub(1, #msg) == msg and 2 or name:find(msg, 1, true) and 3 or nil
      if score and (not bestScore or score < bestScore) then best, bestScore = s, score end
    end
    if best then LP.OpenSnippet(best.id)
    else print(LP.Look.Hex("lime") .. "LuaPad|r: no snippet called \"" .. msg .. "\". Try /lp new or /lp settings.") end
  else
    LP.ToggleEditor()
  end
end

BINDING_HEADER_LUAPAD = "LuaPad"
BINDING_NAME_LUAPAD_TOGGLE = "Open or close LuaPad"