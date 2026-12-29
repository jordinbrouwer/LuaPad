local LP = LuaPad
local C = LP.Look.C
local F = LP.Fields
local R = LP.RuleState
local Parts = LP.Parts
local ui = LP.RuleState.ui

local INSIDE = 12

function R.OpenBox(key)
  local top, x = ui.y - 2, R.PAD + INSIDE
  local w = ui.width - 2 * x
  ui.y = top - INSIDE + 4
  local more, test, gone
  local function form_(specs, fkey, max) ui.y = ui.y - R.PlaceForm(fkey, specs, x, w, R.LABEL_W - INSIDE, max) end
  if key == "change" then
    local specs, fkey = Parts.ChangeCore(R.openItem)
    form_(specs, fkey, 3)
    more = function() R.Options("change", "Change " .. R.openItem) end
    gone = function() table.remove(R.cfg.conditions, R.openItem) R.open, R.openItem = nil, nil F.changed() end
  elseif key == "text" then
    local i = R.openItem
    local specs, fkey = Parts.OwnTextCore(i)
    form_(specs, fkey, 6)
    more = function() R.Options("text", "show:text:" .. i) end
    gone = function() Parts.RemoveText(i) end
  elseif key == "also" then
    local list, phase, i = R.cfg.actions[R.openPhase], R.openPhase, R.openItem
    local specs, fkey = Parts.AlsoCore(phase, i)
    form_(specs, fkey, 5)
    more = function() R.Options("also", "also:" .. phase .. ":" .. i) end
    test = function() R.TestAction(list[i]) end
    gone = function() table.remove(list, i) R.open, R.openItem = nil, nil F.changed() end
  else
    local specs, fkey = Parts[key == "when" and "WhenCore" or key == "show" and "ShowCore" or "OnlyCore"]()
    form_(specs, fkey, key == "show" and 5 or nil)
    if key == "when" then
      local any = R.cfg.activation == "any"
      local swap = R.cfg.activation ~= "custom" and function() R.cfg.activation = any and "all" or "any" F.changed() end or nil
      for i = 2, #(R.cfg.triggers or {}) do
        R.AddLine(any and "or" or "and", Parts.TriggerName(i), function() R.Options("when", "when:" .. i) end,
          { tight = true, inside = true, swap = swap, swapTip = any and "Click for \"and\": all of these must be true" or "Click for \"or\": one of these is enough", color = Parts.TriggerProblem(i) and C.amber or nil })
      end
    end
    if not (key == "show" and R.cfg.kind == "none") then
      more = function() R.Options(key, key == "show" and R.cfg.kind == "bar" and "Bar" or nil) end
    end
  end
  if more then R.Foot(x, ui.width - 2 * R.PAD - 2, more, test, gone) else ui.y = ui.y - INSIDE + 2 end
  ui.box:ClearAllPoints()
  ui.box:SetPoint("TOPLEFT", ui.content, "TOPLEFT", R.PAD, top)
  ui.box:SetSize(ui.width - 2 * R.PAD, top - ui.y)
  ui.box.top = -top
  ui.box:Show()
  ui.y = ui.y - 6
end
