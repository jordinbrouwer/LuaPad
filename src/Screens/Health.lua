local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local UI = LP.UI
local RANK = { ["Error"] = 1, ["Slows your game down"] = 2, ["Not finished"] = 3, ["Not needed now"] = 4 }

local function Problem(s)
  local title, body, color = W.StateWords(s)
  if not RANK[title] then return nil end
  local st = title == "Error" and LP.State[s.id]
  if st and st.err then
    return title, ((st.line and ("Line " .. st.line .. ": ") or "") .. tostring(st.err):match("^[^\n]*"):gsub("|", "||")), color
  end
  local short = (tostring(body):match("^(.-)%. ") or tostring(body):gsub("%.$", ""))
  return title, short, color
end

-- How many, and red when one of them is a real error. live: only what is on and not being made right now.
function W.ProblemCount(live)
  local n, color = 0, C.amber
  for _, s in ipairs(LuaPadDB.snippets) do
    local title = (not live or s.enabled and not LP.App.Adding(s)) and Problem(s)
    if title then n = n + 1 end
    if title == "Error" then color = C.red end
  end
  return n, color
end

local list = {}
local function Problems()
  list = {}
  for _, s in ipairs(LuaPadDB.snippets or {}) do
    local title, short, color = Problem(s)
    if title then list[#list + 1] = { s = s, title = title, short = short, color = color } end
  end
  table.sort(list, function(a, b)
    if RANK[a.title] ~= RANK[b.title] then return RANK[a.title] < RANK[b.title] end
    return tostring(a.s.name):lower() < tostring(b.s.name):lower()
  end)
  return list
end

local function Summary()
  local n = #Problems()
  if n == 0 then return "All good. There are no problems." end
  return (n == 1 and "1 snippet has a problem." or n .. " snippets have a problem.") .. " Click one to open it."
end
local function Color(item) return item.color end

-- A page of the settings.
function W.ProblemsPage(show)
  return UI.Col { show = show, pad = 6,
    UI.Text { Summary, h = 24, color = function() return #list == 0 and C.lime or C.dim end },
    UI.Each { items = function() return list end, row = UI.Row { line = true, top = 10, least = K.LINE_H, pad = 8, padEnd = 8, space = 8, onClick = function(item) LP.SelectSnippet(item.s.id) end,
      UI.Dot { color = Color },
      UI.Text { function(item) return item.s.name or "?" end, w = 150 },
      UI.Text { function(item) return item.title .. "  \194\183  " .. item.short end, color = Color, wrap = true, grow = true },
    } },
  }
end
