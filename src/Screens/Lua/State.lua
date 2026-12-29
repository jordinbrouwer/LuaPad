local LP = LuaPad
local W = LP.Screen

local L = {}
LP.LuaScreen = L
L.tab = "code"
L.TABS = { { "code", "Code" }, { "load", "Where it works", "Pick your characters and places" }, { "vars", "Settings", "The options in your code: Option(...)" },
  { "watch", "Watch", "See your Watch(...) values while it runs" }, { "notes", "Notes", "Write down anything you like" } }

function L.CE() return LP.CodeEditor end
function L.IsRule() return L.snippet and L.snippet.mode == "simple" end
L.CURSOR = "\194\167"

function L.Say(text)
  L.ranMsg = { text = text, at = GetTime(), id = L.snippet.id }
  if C_Timer then C_Timer.After(4, function() if L.root:IsVisible() then W.screens.lua.Refresh() end end) end
  W.screens.lua.Refresh()
end
