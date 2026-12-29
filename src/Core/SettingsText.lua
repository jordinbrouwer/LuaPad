local LP = LuaPad
local Prefs = LP.Prefs
local SET_PREFIX = "!LP2SET!"
local WINDOW_KEYS = { listW2 = "number", sort2 = "string" }
local function Enc(v)
  local t = type(v)
  if t == "number" then return "n" .. v end
  if t == "boolean" then return v and "b1" or "b0" end
  if t == "string" then return "s" .. v:gsub("[%%;=\n]", function(c) return ("%%%02X"):format(c:byte()) end) end
end
local function Dec(x)
  local k, r = x:sub(1, 1), x:sub(2)
  if k == "n" then return tonumber(r) end
  if k == "b" then return r == "1" end
  if k == "s" then return (r:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
end
local function Allowed(def, v)
  if def.values then
    for _, x in ipairs(def.values) do if x == v then return true end end
    return false
  end
  return type(v) == type(def.default)
end

function Prefs.Export()
  local parts = {}
  for _, def in ipairs(Prefs.LIST) do
    if def.kind ~= "button" then
      local e = Enc(Prefs.Value(def))
      if e then parts[#parts + 1] = "p." .. def.key .. "=" .. e end
    end
  end
  for key, kind in pairs(WINDOW_KEYS) do
    local v = LuaPadDB and LuaPadDB[key]
    if type(v) == kind then parts[#parts + 1] = "w." .. key .. "=" .. Enc(v) end
  end
  table.sort(parts)
  return SET_PREFIX .. table.concat(parts, ";")
end

function Prefs.Parse(text)
  text = strtrim(tostring(text or ""))
  if text:sub(1, #SET_PREFIX) ~= SET_PREFIX then return nil, "This text has no LuaPad settings in it." end
  local out = { prefs = {}, win = {}, skipped = 0 }
  for item in text:sub(#SET_PREFIX + 1):gmatch("[^;]+") do
    local scope, key, val = item:match("^([pw])%.([%w_]+)=(.+)$")
    local v = val and Dec(val)
    local def = scope == "p" and Prefs.Get(key)
    if def and def.kind ~= "button" and v ~= nil and Allowed(def, v) then out.prefs[#out.prefs + 1] = { def, v }
    elseif scope == "w" and WINDOW_KEYS[key] and type(v) == WINDOW_KEYS[key] then out.win[key] = v
    else out.skipped = out.skipped + 1 end
  end
  if #out.prefs == 0 and not next(out.win) then return nil, "This text has no LuaPad settings in it." end
  return out
end

function Prefs.Import(data)
  for _, pv in ipairs(data.prefs) do pcall(Prefs.Put, pv[1], pv[2]) end
  for key, v in pairs(data.win) do LuaPadDB[key] = v end
  if LP.Screen.Relayout then LP.Screen.Relayout() end
  if LP.Notice then
    LP.Notice("Settings imported", (#data.prefs .. " settings") .. (data.skipped > 0 and (", " .. data.skipped .. " skipped") or ""), nil, 5)
  end
end
