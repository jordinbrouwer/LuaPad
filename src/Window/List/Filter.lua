local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local List = LP.List

local CHIPS = { { "rules", "No code" }, { "lua", "Own code" }, { "off", "Disabled" }, { "errors", "Errors" } }
function List.Chosen() LuaPadDB.listFilter2 = LuaPadDB.listFilter2 or {} return LuaPadDB.listFilter2 end

local function PassChips(s)
  local f = List.Chosen()
  if (f.rules or f.lua) and not ((f.rules and s.mode == "simple") or (f.lua and s.mode ~= "simple")) then return false end
  if f.off or f.errors then
    local err = s.enabled and LP.Status(s) == "error"
    if not ((f.off and not s.enabled) or (f.errors and err)) then return false end
  end
  return true
end

local function Highlight(text)
  local a, b = text:lower():find(List.filter, 1, true)
  if not a then return text end
  return text:sub(1, a - 1) .. K.Hex(C.lime) .. text:sub(a, b) .. "|r" .. text:sub(b + 1)
end

function List.Match(s)
  if not K.Simple() and not PassChips(s) then return false end
  if List.filter == "" or (s.name or ""):lower():find(List.filter, 1, true) then return true end
  if #List.filter < 3 then return false end
  local code = s.draft or s.code or ""
  local at = code:lower():find(List.filter, 1, true)
  if not at then return false end
  local frag
  for q in code:gmatch('"([^"\n]*)"') do
    if q:lower():find(List.filter, 1, true) then frag = q break end
  end
  if not frag then
    local from = code:sub(1, at):match(".*\n()") or 1
    frag = strtrim(code:sub(from, (code:find("\n", at, true) or #code + 1) - 1))
  end
  local i = math.max(1, (frag:lower():find(List.filter, 1, true) or 1) - 8)
  if #frag > 24 and i > 1 then frag = "\226\128\166" .. frag:sub(i):gsub("^[\128-\191]+", "") end
  return true, Highlight(frag)
end

local STATE_RANK = { error = 1, heavy = 2, ok = 3 }

local function StateRank(s)
  if not s.enabled then return 9 end
  local kind = LP.Status(s)
  if kind ~= "error" and s.mode == "simple" and LP.Incomplete and LP.Incomplete(s) then return 2 end
  return STATE_RANK[kind] or 5
end

function List.Sorted(list)
  local how = LuaPadDB.sort2
  if not how or K.Simple() then return list end
  local recent, pos = {}, {}
  for i, id in ipairs(LuaPadDB.recent2 or {}) do recent[id] = i end
  for i, s in ipairs(list) do pos[s] = i end
  local key
  if how == "name" then key = function(s) return (s.name or ""):lower() end
  elseif how == "state" then key = function(s) return StateRank(s) end
  else key = function(s) return recent[s.id] or 1e6 end end
  local out = { unpack(list) }
  table.sort(out, function(a, b)
    local ka, kb = key(a), key(b)
    if ka ~= kb then return ka < kb end
    return pos[a] < pos[b]
  end)
  return out
end

function List.FilterMenu(anchorFrame)
  local count = {}
  for _, it in ipairs(CHIPS) do count[it[1]] = 0 end
  for _, s in ipairs(LuaPadDB.snippets) do
    count[s.mode == "simple" and "rules" or "lua"] = count[s.mode == "simple" and "rules" or "lua"] + 1
    if not s.enabled then count.off = count.off + 1 elseif LP.Status(s) == "error" then count.errors = count.errors + 1 end
  end
  local items = {}
  for _, it in ipairs(CHIPS) do
    local key = it[1]
    items[#items + 1] = { text = it[2] .. "   " .. K.Hex(C.dim) .. count[key] .. "|r", on = List.Chosen()[key] and true or nil,
      icon = List.Chosen()[key] and "check" or nil,
      onClick = function() List.Chosen()[key] = (not List.Chosen()[key]) or nil W.RefreshList() end }
  end
  if next(List.Chosen()) then items[#items + 1] = { text = "Show everything", dim = true, onClick = function() wipe(List.Chosen()) W.RefreshList() end } end
  K.Menu(anchorFrame, items, 160)
end

function List.SortMenu(anchorFrame)
  local items = {}
  for _, it in ipairs({ { nil, "Your own order" }, { "recent", "Recently opened" }, { "name", "Name" }, { "state", "Problems first" } }) do
    items[#items + 1] = { text = it[2], on = LuaPadDB.sort2 == it[1] or nil, icon = LuaPadDB.sort2 == it[1] and "check" or nil,
      onClick = function() LuaPadDB.sort2 = it[1] W.RefreshList() end }
  end
  K.Menu(anchorFrame, items, 160)
end
