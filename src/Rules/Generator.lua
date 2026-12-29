local LP = LuaPad
local B = LP.Builder
local Num = LP.Util.Num

-- Everything written is a checked number or a %q string, so an imported rule can never smuggle in code.

local function Str(v, default)
  if type(v) == "string" or type(v) == "number" then return tostring(v) end
  return default
end

local function ActionLines(actions, indent)
  local lines = {}
  for n, a in ipairs(actions) do
    local line
    if a.type == "code" then
      -- In its own do ... end, so a "local" or "return" in it can't disturb the lines around it.
      lines[#lines + 1] = indent .. "do"
      lines[#lines + 1] = indent .. "  -- Your own code"
      local code = tostring(a.code or ""):gsub("\r", ""):gsub("%s+$", "")
      for l in (code .. "\n"):gmatch("(.-)\n") do
        lines[#lines + 1] = l == "" and "" or (indent .. "  " .. l)
      end
      lines[#lines + 1] = indent .. "end"
    elseif a.type == "sound" then
      local id = Num(a.sound == "custom" and a.custom or a.sound, 0)
      line = ("Sound(%d)"):format(math.floor(id))
    elseif a.type == "text" then
      local spot = a.pos == "custom" and (", %d, %d"):format(LP.Fx.Spot(a)) or ""
      line = ("Text(%q, %q, %s, %s, %q, %q, %q%s)"):format(Str(a.text, ""), Str(a.color, "white"), tostring(Num(a.size, 36)),
        tostring(Num(a.duration, 3)), Str(a.pos, "top"), Str(a.font, "Default"), Str(a.outline, "outline"), spot)
    elseif a.type == "timer" then
      local img = a.image
      img = tonumber(img) and tostring(math.floor(tonumber(img))) or ("%q"):format(Str(img, "134400"))
      local x = math.floor(Num(a.x, 0))
      local y = math.floor(Num(a.y, B.TIMER_Y[a.pos] or B.TIMER_Y.center))
      line = ("Timer(%d, %s, %q, %s, %d, %d, %d, %q, %d)"):format(n, img, Str(a.text, ""), tostring(math.max(1, Num(a.duration, 60))),
        math.floor(math.max(16, math.min(128, Num(a.size, 48)))), x, y, Str(a.doneText, ""), math.floor(Num(a.doneSound, 0)))
    elseif a.type == "flash" then
      line = ("Flash(%q, %s)"):format(Str(a.color, "red"), tostring(Num(a.duration, 1)))
    elseif a.type == "speak" then
      line = ("Speak(%q, %d)"):format(Str(a.text, ""), math.floor(math.max(-10, math.min(10, Num(a.rate, 0)))))
    elseif a.type == "say" then
      local channel = B.Find(B.CHANNELS, a.channel) and a.channel or "SAY"
      local target = channel == "CHANNEL" and tostring(math.floor(Num(a.channelNum, 1)))
        or channel == "HIDDEN" and ("%q"):format(Str(a.to, "")) or "nil"
      line = ("Chat(%q, %q, %s)"):format(Str(a.text, ""), channel, target)
    elseif a.type == "emote" then
      local emote = B.Find(B.EMOTES, a.token) or B.EMOTES[1]
      line = ("Emote(%q)"):format(emote.value)
    elseif a.type == "glow" then
      line = ("Glow(%d, %s)"):format(math.floor(Num(a.spell, 0)), tostring(Num(a.duration, 3)))
    else
      line = ("Print(%q)"):format(Str(a.text, ""))
    end
    if line then lines[#lines + 1] = indent .. line end
  end
  return lines
end

function B.ActionCode(actions, indent)
  return table.concat(ActionLines(actions or {}, indent or ""), "\n")
end

local RESERVED = {}
for w in ("and break do else elseif end false for function if in local nil not or repeat return then true until while"):gmatch("%a+") do
  RESERVED[w] = true
end
B.RESERVED = RESERVED

local function Key(k)
  if type(k) == "string" and k:find("^[%a_][%w_]*$") and not RESERVED[k] then return k end
  if type(k) == "number" then return "[" .. ("%.17g"):format(k) .. "]" end
  return "[" .. ("%q"):format(k) .. "]"
end

local function Scalar(v)
  local tv = type(v)
  if tv == "number" then
    if v ~= v or v == math.huge or v == -math.huge then return "0" end
    if v == math.floor(v) and math.abs(v) < 2 ^ 31 then return ("%d"):format(v) end
    return ("%.10g"):format(v)
  elseif tv == "string" then
    return (("%q"):format(v):gsub("\\\n", "\\n"):gsub("\r", "\\r"))
  elseif tv == "boolean" then
    return tostring(v)
  end
end

local function SortedKeys(t)
  local n, keys, rest = #t, {}, {}
  for i = 1, n do keys[i] = i end
  for k in pairs(t) do
    local tk = type(k)
    if not (tk == "number" and k >= 1 and k <= n and k == math.floor(k)) and (tk == "number" or tk == "string") then
      rest[#rest + 1] = k
    end
  end
  table.sort(rest, function(a, b)
    if type(a) ~= type(b) then return type(a) == "number" end
    return a < b
  end)
  for _, k in ipairs(rest) do keys[#keys + 1] = k end
  return keys, n
end

local function Literal(v, indent, depth)
  local s = Scalar(v)
  if s then return s end
  if type(v) ~= "table" or depth > 24 then return "nil" end
  local keys, n = SortedKeys(v)
  if #keys == 0 then return "{}" end
  local flat = n == #keys and n <= 8
  for i = 1, n do
    if type(v[i]) == "table" then flat = false end
  end
  local parts = {}
  for i, k in ipairs(keys) do
    local val = Literal(v[k], indent .. "  ", depth + 1)
    if i <= n then
      parts[#parts + 1] = val
    elseif val ~= "nil" then
      parts[#parts + 1] = Key(k) .. " = " .. val
    end
  end
  if #parts == 0 then return "{}" end
  if flat then return "{ " .. table.concat(parts, ", ") .. " }" end
  return "{\n" .. indent .. "  " .. table.concat(parts, ",\n" .. indent .. "  ") .. ",\n" .. indent .. "}"
end
B.Literal = function(v) return Literal(v, "", 0) end

function B.Generate(cfg)
  local out = {
    "-- Made by LuaPad from your snippet.",
    "-- Change it in the steps. LuaPad writes this again after every change.",
    "",
  }
  local problem = B.Validate(cfg)
  if problem then
    problem = B.Problem and B.Problem(cfg) or problem
    out[#out + 1] = "-- Not finished yet: " .. problem:gsub("[\r\n]", " ")
    return table.concat(out, "\n") .. "\n"
  end
  out[#out + 1] = "Aura(" .. Literal(cfg, "", 0) .. ")"
  return table.concat(out, "\n") .. "\n"
end

local function Same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

B.Same = Same
