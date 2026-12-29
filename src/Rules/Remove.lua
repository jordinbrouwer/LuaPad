local LP = LuaPad
local B = LP.Builder

local function Shift(n, gone)
  if n == gone then return nil end
  return n > gone and n - 1 or n
end

-- Paths look like "texts.2.color"; everything behind the removed one moves up a place.
local function ShiftPath(path, prefix, gone)
  local n, rest = tostring(path):match("^" .. prefix:gsub("%.", "%%.") .. "%.(%d+)(%..*)$")
  if not n then return path end
  n = Shift(tonumber(n), gone)
  return n and prefix .. "." .. n .. rest or nil
end

local function ShiftOptions(cfg, prefix, gone)
  for _, opt in ipairs(cfg.options or {}) do
    if type(opt.bind) == "table" then
      local bind = {}
      for _, path in ipairs(opt.bind) do bind[#bind + 1] = ShiftPath(path, prefix, gone) end
      opt.bind = bind
    end
  end
end

local function ShiftChecks(checks, gone)
  for i = #(checks or {}), 1, -1 do
    local ch = checks[i]
    if ch.checks then
      ShiftChecks(ch.checks, gone)
      if #ch.checks == 0 then table.remove(checks, i) end
    elseif tonumber(ch.trigger) then
      ch.trigger = Shift(tonumber(ch.trigger), gone)
      if not ch.trigger then table.remove(checks, i) end
    end
  end
end

function B.RemoveTrigger(cfg, i)
  table.remove(cfg.triggers, i)
  cfg.infoFrom = Shift(tonumber(cfg.infoFrom) or 1, i) or 1
  for n = #(cfg.conditions or {}), 1, -1 do
    local c = cfg.conditions[n]
    ShiftChecks(c.checks, i)
    if c.checks and #c.checks == 0 then table.remove(cfg.conditions, n) end
  end
  for _, el in ipairs(cfg.display and cfg.display.texts or {}) do
    if tonumber(el.trigger) then el.trigger = Shift(tonumber(el.trigger), i) end
  end
  ShiftOptions(cfg, "triggers", i)
end

function B.RemovePart(cfg, list, i)
  table.remove(cfg.display[list], i)
  for _, c in ipairs(cfg.conditions or {}) do
    for n = #(c.changes or {}), 1, -1 do
      local path = ShiftPath(c.changes[n].path, list, i)
      if path then c.changes[n].path = path else table.remove(c.changes, n) end
    end
  end
  ShiftOptions(cfg, "display." .. list, i)
end
