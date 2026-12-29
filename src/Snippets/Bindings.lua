local LP = LuaPad
local Runtime = LP.Runtime

-- Override bindings and protected frames can't change in combat, so changes wait until it ends.
local bindQueue = {}
local bindFrame = CreateFrame("Frame")

local function Flush()
  bindFrame:UnregisterEvent("PLAYER_REGEN_ENABLED")
  local list = bindQueue
  bindQueue = {}
  for _, job in ipairs(list) do pcall(job) end
end
bindFrame:SetScript("OnEvent", Flush)

function Runtime.WhenOutOfCombat(job)
  if InCombatLockdown() then
    bindQueue[#bindQueue + 1] = job
    bindFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
  else
    -- Another PLAYER_REGEN_ENABLED handler can get here before ours: older jobs go first.
    Flush()
    pcall(job)
  end
end
local bindCount = 0

function LP.AddBinding(snippet, st, key, fn)
  bindCount = bindCount + 1
  local name = "LuaPadBindButton" .. bindCount
  local button = CreateFrame("Button", name, UIParent)
  button:Hide()
  button:SetScript("OnClick", function() fn() end)
  Runtime.WhenOutOfCombat(function() SetOverrideBindingClick(button, true, key, name) end)
  st.cleanup[#st.cleanup + 1] = function()
    button:SetScript("OnClick", nil)
    Runtime.WhenOutOfCombat(function() ClearOverrideBindings(button) end)
  end
end
