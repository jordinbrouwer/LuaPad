local LP = LuaPad
local K = LP.Look
local F = LP.Fields
local B = LP.Builder
local R = LP.RuleState
local Parts = LP.Parts

local function Cond(i) return function() return R.cfg.conditions and R.cfg.conditions[i] end end

local COLOUR = { icon = "icon.tint", bar = "bar.color", texture = "texture.color", progress = "progress.color", text = "texts.1.color" }

local CHIPS = {
  { label = "Colour", path = function() return COLOUR[R.cfg.kind] end },
  { label = "Glow", path = function() return "glow.shown" end, value = true },
  { label = "Fade", path = function() return "alpha" end, test = function(v) return v ~= 0 end },
  { label = "Bigger", path = function() return "scale" end },
  { label = "Hide", path = function() return "alpha" end, value = 0, test = function(v) return v == 0 end },
}

local function ChangeAt(c, path)
  for i, ch in ipairs(c.changes or {}) do if ch.path == path then return ch, i end end
end

local function ChipOn(c, chip)
  local path = chip.path()
  local ch = path and ChangeAt(c, path)
  return ch ~= nil and (not chip.test or chip.test(ch.value))
end

function Parts.ChangeCore(i)
  local c = Cond(i)
  local specs = {
    { label = "When", kind = "custom", make = Parts.CheckControl(function() local x = c() return x and x.checks and x.checks[1] end) },
    { label = "Then", kind = "custom", make = function(parent)
      local list = {}
      for _, chip in ipairs(CHIPS) do
        if chip.path() then list[#list + 1] = K.Chip(parent, chip.label, function() return c() and ChipOn(c(), chip) or false end, function()
          local x = c()
          local path = chip.path()
          if not x or not path then return end
          x.changes = x.changes or {}
          local ch, at = ChangeAt(x, path)
          if ch and (not chip.test or chip.test(ch.value)) then
            table.remove(x.changes, at)
          else
            if ch then table.remove(x.changes, at) end
            local new = B.NewChange(path)
            if chip.value ~= nil then new.value = chip.value end
            table.insert(x.changes, new)
          end
          F.changed()
        end) end
      end
      local f = K.Chips(parent, list, 330)
      f.tall = true
      return f
    end },
  }
  for _, chip in ipairs({ CHIPS[1], CHIPS[3], CHIPS[4] }) do
    specs[#specs + 1] = { label = chip.label, kind = "custom",
      show = function()
        local x = c()
        if not x then return false end
        for _, first in ipairs({ CHIPS[1], CHIPS[3], CHIPS[4] }) do
          if ChipOn(x, first) then return first == chip end
        end
        return false
      end,
      make = function(parent)
        local root = function() local x = c() return x and ChangeAt(x, chip.path() or "") end
        return Parts.ChangeControl(root, true)(parent)
      end }
  end
  return specs, "change:core:" .. i
end

function Parts.ChangeParts()
  local out = {}
  for i, cond in ipairs(R.cfg.conditions or {}) do
    local c = Cond(i)
    local specs = {
      { label = "Match", kind = "choice", seg = true, items = { { value = "all", label = "All checks" }, { value = "any", label = "Any check" } },
        get = function() return c().match or "all" end, set = function(v) c().match = v F.changed() end,
        show = function() return #(c().checks or {}) > 1 end },
    }
    for n in ipairs(cond.checks or {}) do
      specs[#specs + 1] = { label = n == 1 and "When" or "and", kind = "custom", make = Parts.CheckControl(function() return c().checks[n] end),
        show = function() return c().checks[n] ~= nil end }
    end
    specs[#specs + 1] = { label = "", kind = "button", text = "+ And", onClick = function()
      local x = c() x.checks = x.checks or {}
      table.insert(x.checks, B.NewCheck("trigger", R.cfg.triggers)) F.changed()
    end }
    for n in ipairs(cond.changes or {}) do
      specs[#specs + 1] = { label = n == 1 and "Then" or "", kind = "custom", make = Parts.ChangeControl(function() return c().changes[n] end),
        show = function() return c().changes[n] ~= nil end }
    end
    specs[#specs + 1] = { label = "", kind = "button", text = "+ Change more", onClick = function()
      local x = c() x.changes = x.changes or {}
      local list = B.ConditionChanges(R.cfg)
      table.insert(x.changes, B.NewChange(list[1] and list[1].value or "alpha")) F.changed()
    end }
    specs[#specs + 1] = { label = "Line up with others", kind = "bool", get = function() return c().always and true or false end,
      set = function(v) c().always = v or nil F.changed() end }
    specs[#specs + 1] = { label = "", kind = "button", text = "Delete", confirm = true, onClick = function()
      table.remove(R.cfg.conditions, i) R.optPart = nil R.openItem = nil F.changed()
    end }
    out[#out + 1] = { name = "Change " .. i, key = "change:" .. i .. ":" .. #(cond.checks or {}) .. ":" .. #(cond.changes or {}), specs = specs }
  end
  out[#out + 1] = { name = "+ Add a change", dim = true, onClick = function()
    R.cfg.conditions = R.cfg.conditions or {}
    table.insert(R.cfg.conditions, B.NewCondition(R.cfg.triggers))
    R.optPart = "Change " .. #R.cfg.conditions
    F.changed()
  end }
  return out
end
