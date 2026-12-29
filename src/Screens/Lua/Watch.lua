local LP = LuaPad
local L = LP.LuaScreen

local watchFor, watchLines

function L.WatchNotes()
  local st = L.snippet and LP.State[L.snippet.id]
  if not L.snippet or L.IsRule() or L.tab ~= "code" or not (st and st.watch and next(st.watch)) then L.CE().SetLineNotes(nil) return end
  local code = L.CE().GetCode()
  if code ~= watchFor then
    watchFor, watchLines = code, {}
    local n = 0
    for text in (code .. "\n"):gmatch("(.-)\n") do
      n = n + 1
      local label = text:match("Watch%(%s*[\"']([^\"']+)[\"']")
      if label and not watchLines[label] then watchLines[label] = n end
    end
  end
  local map = {}
  for label, line in pairs(watchLines) do
    local v = st.watch[label]
    if v ~= nil then map[line] = tostring(v) end
  end
  L.CE().SetLineNotes(map)
end
