local LP = LuaPad

local W = {}
LP.Screen = W
W.screens = {}

-- How wide the window is. slim: only the list. low: a snippet next to it. wide: its options, or a page of its own. tall: your own code.
function W.Mode()
  local s = W.current
  if not s or W.currentName == "list" then return "slim" end
  return s.alone and "wide" or s.mode and s.mode() or "tall"
end

-- A page that has the window to itself, without the list.
function W.Alone() return W.current ~= nil and W.current.alone == true end
