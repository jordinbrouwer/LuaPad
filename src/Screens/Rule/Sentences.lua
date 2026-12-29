local LP = LuaPad
local B = LP.Builder
local R = LP.RuleState
local Parts = LP.Parts

local function ColourWord(c)
  if type(c) ~= "table" then return "another colour" end
  local r, g, b = tonumber(c[1]) or 0, tonumber(c[2]) or 0, tonumber(c[3]) or 0
  local hi, lo = math.max(r, g, b), math.min(r, g, b)
  if hi - lo < 0.15 then return hi > 0.75 and "white" or hi < 0.25 and "black" or "grey" end
  if hi == r then
    if g > 0.75 * r then return "yellow" elseif g > 0.4 * r then return "orange" elseif b > 0.6 * r then return "pink" end
    return "red"
  elseif hi == g then return (b > 0.75 * g) and "cyan" or "green"
  end
  return (r > 0.6 * b) and "purple" or "blue"
end

local function ChangeWords(ch)
  local def = B.ChangeDef and B.ChangeDef(ch.path)
  local v = ch.value
  if def and def.type == "color" then return ColourWord(v) end
  if ch.path == "glow.shown" then return v == false and "not glowing" or "glowing" end
  if ch.path == "scale" and tonumber(v) then
    local p = math.floor((tonumber(v) - 1) * 100 + 0.5)
    return p >= 0 and (p .. "% bigger") or (-p .. "% smaller")
  end
  if ch.path == "alpha" and tonumber(v) then return "faded to " .. math.floor(tonumber(v) * 100 + 0.5) .. "%" end
  if def and def.type == "bool" then return (v == false and "no " or "") .. (def.plain or def.label or ch.path):lower() end
  return ((def and (def.plain or def.label)) or tostring(ch.path)):lower()
end

local function Join(words)
  if #words <= 1 then return words[1] or "" end
  return table.concat(words, ", ", 1, #words - 1) .. " and " .. words[#words]
end

local function CheckSentence(ch)
  if B.CheckSource(ch) == "trigger" then
    local n = tonumber(ch.value)
    if ch.prop == "remaining" and n then
      if ch.op == "<" or ch.op == "<=" then return ("under %s sec left"):format(n) end
      if ch.op == ">" or ch.op == ">=" then return ("over %s sec left"):format(n) end
    elseif ch.prop == "stacks" and n and ch.op == ">=" then
      return ("at %s+ stacks"):format(n)
    end
  end
  return B.CheckLine(ch, R.cfg.triggers)
end

function Parts.ConditionLine(c)
  c = B.ReadCondition and B.ReadCondition(c) or c
  local checks = {}
  for _, ch in ipairs(c.checks or {}) do checks[#checks + 1] = CheckSentence(ch) end
  local words = {}
  for _, ch in ipairs(c.changes or {}) do words[#words + 1] = ChangeWords(ch) end
  local when = #checks > 0 and table.concat(checks, c.match == "any" and " or " or " and ") or "always"
  return ("%s: %s"):format((when:gsub("^%l", string.upper)), #words > 0 and Join(words) or "nothing yet")
end
