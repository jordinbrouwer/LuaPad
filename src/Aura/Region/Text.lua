local LP = LuaPad
local Percent = LP.Util.Percent
local Secret = LP.Util.Secret
local Num = LP.Util.Num
local Region = LP.Aura.Region

-- How many decimals a text shows, and under how many seconds. 0 seconds is the whole time.
local function Decimals(el)
  el = el or {}
  local n = Region.Clamp(math.floor(Num(el.decimals, 1)), 0, 2)
  local under = Region.Clamp(Num(el.decimalsUnder, 3), 0, 60)
  return n, n == 0 and 0 or under == 0 and 60 or under
end

function Region.FormatTime(left, el)
  if not left or left <= 0 then return "" end
  local n, under = Decimals(el)
  if left < under then return ("%." .. n .. "f"):format(left) end
  if left < 60 then return tostring(math.ceil(left)) end
  local s = math.ceil(left)
  if s < 3600 then return ("%d:%02d"):format(math.floor(s / 60), s % 60) end
  return ("%dh"):format(math.ceil(s / 3600))
end

local function Formatter(rules)
  local ok, f = pcall(function()
    local new = C_StringUtil.CreateNumericRuleFormatter()
    new:SetBreakpoints(rules(Enum.NumericRuleFormatRounding))
    new:FormatNumber(61)
    return new
  end)
  return ok and f or nil
end

-- The same words as FormatTime, for a time only the game may read.
local timeFormats = {}
function Region.TimeFormatter(el)
  local n, under = Decimals(el)
  local key = n .. ":" .. under
  if timeFormats[key] == nil then
    timeFormats[key] = Formatter(function(round)
      local rules = {
        { threshold = 60, step = 1, rounding = round.Up, format = "%d:%02d", components = {
          { div = 60, step = 1, rounding = round.Down }, { mod = 60 } } },
        { threshold = 3600, format = "%dh", components = { { div = 3600, step = 1, rounding = round.Up } } },
      }
      if under < 60 then table.insert(rules, 1, { threshold = under, step = 1, rounding = round.Up, format = "%d" }) end
      if under > 0 then table.insert(rules, 1, { threshold = 0, step = 10 ^ -n, rounding = round.Nearest, format = "%." .. n .. "f" }) end
      return rules
    end) or false
  end
  return timeFormats[key] or nil
end

-- Stacks with the words around them; like %stacks, no number at 0.
function Region.StacksFormatter(before, after)
  before, after = before:gsub("%%", "%%%%"), after:gsub("%%", "%%%%")
  return Formatter(function(round)
    return { { threshold = 0, rounding = round.Nearest, format = before .. after },
      { threshold = 1, rounding = round.Nearest, format = before .. "%d" .. after } }
  end)
end

local function Number(v)
  if type(v) ~= "number" then return "" end
  if v == math.floor(v) then return ("%d"):format(v) end
  return ("%.1f"):format(v)
end

function Region.Remaining(info)
  if type(info.expires) == "number" and info.expires > 0 then return math.max(0, info.expires - GetTime()) end
end

local PLACEHOLDERS = {
  name = function(i) return type(i.name) == "string" and i.name or "" end,
  icon = function(i)
    local tex = LP.IconPath(i.icon)
    return tex and ("|T" .. tostring(tex) .. ":0|t") or ""
  end,
  stacks = function(i) return (type(i.stacks) == "number" and i.stacks > 0) and Number(i.stacks) or "" end,
  remaining = function(i, el) return Region.FormatTime(Region.Remaining(i), el) end,
  duration = function(i, el) return (type(i.duration) == "number" and i.duration > 0) and Region.FormatTime(i.duration, el) or "" end,
  value = function(i) return Number(i.value) end,
  max = function(i) return Number(i.max) end,
  percent = function(i)
    local p = Percent(i)
    return p and ("%d"):format(math.floor(p + 0.5)) or ""
  end,
}
PLACEHOLDERS.time = PLACEHOLDERS.remaining

function Region.Known(key) return PLACEHOLDERS[key] ~= nil end

-- gsub can't take a secret, joining with .. can; the result may be secret, so only SetText takes it.
local function ExpandSecret(text, secret, info, el)
  local out, pos = "", 1
  for at, key, after in text:gmatch("()%%(%a+)()") do
    out = out .. text:sub(pos, at - 1)
    local f = PLACEHOLDERS[key]
    if secret[key] then out = out .. secret[key]() elseif f then out = out .. f(info, el) else out = out .. "%" .. key end
    pos = after
  end
  return out .. text:sub(pos)
end

-- el: the text it is for, which says how the time looks.
function Region.Expand(text, info, el)
  text = tostring(text or "")
  if not text:find("%", 1, true) then return text end
  info = info or {}
  local secret = Region.SecretTexts(info, el)
  if secret then return ExpandSecret(text, secret, info, el) end
  return (text:gsub("%%(%a+)", function(key)
    local f = PLACEHOLDERS[key]
    if f then return f(info, el) end
  end))
end

function Region.SecretTexts(info, el)
  local dur, secret = info.dur, info.secret
  local timeSecret = dur and dur.HasSecretValues and dur:HasSecretValues()
  if not timeSecret and not secret then return nil end
  local out = {}
  if timeSecret then
    local format = Region.TimeFormatter(el)
    out.duration = function()
      local ok, s = pcall(dur.FormatTotalDuration, dur, format)
      return ok and s or ""
    end
    out.remaining = function()
      if format and dur.FormatRemainingDuration then
        local ok, s = pcall(dur.FormatRemainingDuration, dur, format)
        if ok and (issecretvalue and issecretvalue(s) or type(s) == "string") then return s end
      end
      local ok, left = pcall(dur.GetRemainingDuration, dur)
      return ok and string.format("%.0f", left) or ""
    end
    out.time = out.remaining
  end
  for key, v in pairs(secret or {}) do
    if Secret(v) then out[key] = function() if key == "icon" then return "|T" .. v .. ":0|t" end return v end end
  end
  return out
end

local function TextTicks(text)
  return type(text) == "string" and (text:find("%remaining", 1, true) or text:find("%time", 1, true)) and true or false
end

function Region.ShowsTime(text) return TextTicks(text) or type(text) == "string" and text:find("%duration", 1, true) ~= nil end

-- Two decimals need a new text more often.
function Region.Fast(cfg)
  if cfg.kind == "bar" or cfg.kind == "progress" then return true end
  for _, t in ipairs(cfg.display and cfg.display.texts or {}) do
    if t.shown ~= false and TextTicks(t.text) and Decimals(t) == 2 then return true end
  end
  return false
end

function Region.Ticks(cfg)
  if cfg.kind == "none" then return false end
  if cfg.kind == "bar" or cfg.kind == "progress" then return true end
  for _, t in ipairs(cfg.display and cfg.display.texts or {}) do
    if t.shown ~= false and TextTicks(t.text) then return true end
  end
  return false
end
