local LP = LuaPad
local C = LP.Look.C
local W = LP.Screen

local List = {}
LP.List = List

List.NO_ICON = 134400 -- the game's question mark
List.rows = {}
List.filter = ""
List.rawFilter = ""
List.picked = {}
List.WHY_H = 15
List.ROW_H = 34
List.TOP = 38

function W.StateWords(s)
  if not s.enabled then return "Disabled", "It does nothing now. Open it to enable it.", C.dim end
  local kind, text = LP.Status(s)
  if kind == "error" then return "Error", text .. ". Open it to see what went wrong.", C.red end
  local problem = s.mode == "simple" and LP.Incomplete and LP.Incomplete(s)
  if problem then return "Not finished", problem, C.amber end
  if kind == "heavy" then return "Slows your game down", text .. ". Look at what it does and how often.", C.amber end
  if kind == "ok" then return "Running", text ~= "Active" and text or "", C.lime end
  if text == "Not needed now" then
    local why = LP.LoadProblem and LP.LoadProblem(s)
    return "Not needed now", why or "It starts by itself when it is needed.", C.blue
  end
  return "Waiting", text, C.blue
end

function List.CharTag(s)
  local chars = s.load and s.load.chars
  if type(chars) ~= "table" or not next(chars) then return nil end
  local names = {}
  for key in pairs(chars) do names[#names + 1] = (tostring(key):match("^[^%-]+")) end
  table.sort(names)
  local text = "only " .. names[1] .. (names[2] and (", " .. names[2]) or "")
  if #names > 2 then text = text .. " +" .. (#names - 2) end
  return text
end
