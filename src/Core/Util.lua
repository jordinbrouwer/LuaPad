LuaPad = LuaPad or {}
local LP = LuaPad
local U = {}
LP.Util = U

function U.Num(v, default)
  v = tonumber(v)
  if not v or v ~= v or v == math.huge or v == -math.huge then return default end
  return v
end

function U.Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

function U.Secret(v) return issecretvalue ~= nil and issecretvalue(v) and true or false end

function U.Plain(v)
  if U.Secret(v) then return nil end
  return v
end

function U.Percent(state)
  if type(state.percent) == "number" then return state.percent end
  if type(state.value) == "number" and type(state.max) == "number" and state.max > 0 then return state.value / state.max * 100 end
end

function U.Version()
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ok, v = pcall(function() return meta and meta("LuaPad", "Version") end)
  return ok and v ~= "" and v or nil
end

function U.Blank(v) return strtrim(tostring(v or "")) == "" end

-- An edit box gives a typed | back as ||.
function U.BoxText(edit) return ((edit:GetText() or ""):gsub("||", "|")) end

function U.EscapePipes(text) return (text:gsub("|", "||")) end

function U.Items(pairs_)
  local out = {}
  for i, p in ipairs(pairs_) do out[i] = { value = p[1], label = p[2] } end
  return out
end

function U.Find(list, value)
  for _, it in ipairs(list or {}) do if it.value == value then return it end end
end

function LP.DeepCopy(v)
  if type(v) ~= "table" then return v end
  local copy = {}
  for k, val in pairs(v) do copy[k] = LP.DeepCopy(val) end
  return copy
end
