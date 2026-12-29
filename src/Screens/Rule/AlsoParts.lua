local LP = LuaPad
local F = LP.Fields
local B = LP.Builder
local R = LP.RuleState
local Parts = LP.Parts

local PHASES = { "show", "hide", "init", "load", "unload" }

function Parts.ActionRoot(phase, i) return function() local a = R.cfg.actions and R.cfg.actions[phase] return a and a[i] end end

function Parts.AlsoCore(phase, i)
  local root = Parts.ActionRoot(phase, i)
  local specs = Parts.ActionSpecs(root, true, phase)
  specs[#specs + 1] = { label = "When", kind = "choice", seg = true,
    items = { { value = "show", label = "It appears" }, { value = "hide", label = "It goes away" } },
    show = function() return R.openPhase == "show" or R.openPhase == "hide" end,
    get = function() return R.openPhase end,
    set = function(v)
      if v == R.openPhase then return end
      local from = R.cfg.actions[R.openPhase]
      local a = from and table.remove(from, R.openItem)
      if not a then return end
      if v == "show" and B.CanBeOwnText(R.cfg, a) then
        local _, at = B.TextFromAction(R.cfg, a)
        R.open, R.openPhase, R.openItem = "text", nil, at
        return F.changed()
      end
      R.cfg.actions[v] = R.cfg.actions[v] or {}
      table.insert(R.cfg.actions[v], a)
      R.openPhase, R.openItem = v, #R.cfg.actions[v]
      F.changed()
    end }
  specs[#specs + 1] = Parts.WhereSpec(root)
  return specs, "also:core:" .. phase .. ":" .. i
end

local MOMENT_ICON = { show = "arrin", hide = "arrout", init = "clock", load = "clock", unload = "clock" }

function Parts.AddAction(phase, kind)
  local list = R.cfg.actions[phase] or {}
  R.cfg.actions[phase] = list
  local a = B.ActionDefaults(kind)
  list[#list + 1] = a
  R.Fresh("also", list, a)
  return #list
end

function Parts.AlsoParts()
  local out = {}
  for _, phase in ipairs(PHASES) do
    local list = R.cfg.actions and R.cfg.actions[phase] or {}
    for i in ipairs(list) do
      local root = Parts.ActionRoot(phase, i)
      local specs = Parts.ActionSpecs(root, false, phase)
      specs[#specs + 1] = Parts.WhereSpec(root)
      specs[#specs + 1] = { label = "", kind = "button", text = "Delete", confirm = true, onClick = function()
        table.remove(R.cfg.actions[phase], i) R.optPart = nil F.changed()
      end }
      out[#out + 1] = { name = Parts.ActionLine(list[i], phase, true), icon = MOMENT_ICON[phase], id = "also:" .. phase .. ":" .. i, key = "also:" .. phase .. ":" .. i, specs = specs }
    end
  end
  out[#out + 1] = { sep = true }
  out[#out + 1] = { name = "+ Add", dim = true, onClick = function(anchor)
    local menu = {}
    for m, phase in ipairs(PHASES) do
      local sub = {}
      for n, it in ipairs(Parts.ActionTypes(phase)) do
        sub[n] = { text = it.label, onClick = function()
          R.optPart = "also:" .. phase .. ":" .. Parts.AddAction(phase, it.value)
          F.changed()
        end }
      end
      menu[m] = { text = Parts.PHASE_WORD[phase]:gsub("^w", "W"), icon = MOMENT_ICON[phase], sub = sub }
    end
    LP.Look.Menu(anchor, menu, 210)
  end }
  return out
end
