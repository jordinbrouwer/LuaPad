local LP = LuaPad

local Share = {}
LP.Share = Share

Share.PREFIX = "!LP1!"
local MAX_DEPTH = 30
Share.MAX_SIZE = 2 * 1024 * 1024

local function Serializable(v)
  local t = type(v)
  if t == "number" then return v == v and v ~= math.huge and v ~= -math.huge end
  return t == "string" or t == "boolean" or t == "table"
end

function Share.Ser(v, out, depth)
  local t = type(v)
  if t == "string" then
    out[#out + 1] = "s" .. #v .. ":" .. v
  elseif t == "number" then
    out[#out + 1] = "n" .. string.format("%.17g", v) .. ";"
  elseif t == "boolean" then
    out[#out + 1] = v and "T" or "F"
  else
    if depth > MAX_DEPTH then error("too deeply nested") end
    out[#out + 1] = "{"
    for k, val in pairs(v) do
      if type(k) ~= "table" and Serializable(k) and Serializable(val) then
        Share.Ser(k, out, depth + 1)
        Share.Ser(val, out, depth + 1)
      end
    end
    out[#out + 1] = "}"
  end
end

function Share.De(s, i, depth)
  local c = s:sub(i, i)
  if c == "s" then
    local colon = s:find(":", i + 1, true)
    local len = colon and tonumber(s:sub(i + 1, colon - 1))
    if not len or len < 0 or len % 1 ~= 0 then error("bad string") end
    local last = colon + len
    if last > #s then error("truncated") end
    return s:sub(colon + 1, last), last + 1
  elseif c == "n" then
    local semi = s:find(";", i + 1, true)
    local num = semi and tonumber(s:sub(i + 1, semi - 1))
    if not num or num ~= num or num == math.huge or num == -math.huge then error("bad number") end
    return num, semi + 1
  elseif c == "T" then
    return true, i + 1
  elseif c == "F" then
    return false, i + 1
  elseif c == "{" then
    if depth > MAX_DEPTH then error("too deeply nested") end
    local tbl = {}
    i = i + 1
    while true do
      if s:sub(i, i) == "}" then return tbl, i + 1 end
      if i > #s then error("truncated") end
      local k, v
      k, i = Share.De(s, i, depth + 1)
      if type(k) ~= "string" and type(k) ~= "number" then error("bad key") end
      v, i = Share.De(s, i, depth + 1)
      tbl[k] = v
    end
  end
  error("unexpected data")
end
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_INDEX = {}
for i = 1, #B64 do B64_INDEX[B64:byte(i)] = i - 1 end

function Share.Encode(data)
  local out = {}
  for i = 1, #data, 3 do
    local a, b, c = data:byte(i, i + 2)
    local n = a * 65536 + (b or 0) * 256 + (c or 0)
    local c1 = math.floor(n / 262144) % 64
    local c2 = math.floor(n / 4096) % 64
    local c3 = math.floor(n / 64) % 64
    local c4 = n % 64
    out[#out + 1] = B64:sub(c1 + 1, c1 + 1) .. B64:sub(c2 + 1, c2 + 1)
      .. (b and B64:sub(c3 + 1, c3 + 1) or "=") .. (c and B64:sub(c4 + 1, c4 + 1) or "=")
  end
  return table.concat(out)
end

function Share.Decode(text)
  text = text:gsub("[%s=]", "")
  if text:find("[^A-Za-z0-9+/]") then error("not a LuaPad string") end
  local out = {}
  for i = 1, #text, 4 do
    local chunk = text:sub(i, i + 3)
    local n, count = 0, #chunk
    if count < 2 then error("truncated") end
    for j = 1, 4 do
      n = n * 64 + (B64_INDEX[chunk:byte(j)] or 0)
    end
    local b1, b2, b3 = math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256
    out[#out + 1] = string.char(b1)
    if count > 2 then out[#out + 1] = string.char(b2) end
    if count > 3 then out[#out + 1] = string.char(b3) end
  end
  return table.concat(out)
end
