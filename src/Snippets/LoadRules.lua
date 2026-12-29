local LP = LuaPad
local Runtime = LP.Runtime

function LP.CharKey()
  local name, realm
  if UnitFullName then name, realm = UnitFullName("player") else name = UnitName("player") end
  if not realm or realm == "" then realm = GetNormalizedRealmName and GetNormalizedRealmName() or "" end
  return (name or "?") .. (realm ~= "" and ("-" .. realm) or "")
end

LP.inCombat = InCombatLockdown and InCombatLockdown() or false

function LP.CurrentSpec()
  local getSpec = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or GetSpecialization
  local getInfo = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or GetSpecializationInfo
  if not getSpec or not getInfo then return nil end
  local ok, index = pcall(getSpec)
  if not ok or not index then return nil end
  local ok2, id, name = pcall(getInfo, index)
  if ok2 and id and id ~= 0 then return id, name end
end

function LP.RulesProblem(L, who)
  if type(L) ~= "table" then return nil end
  who = who or "it"
  if type(L.chars) == "table" and next(L.chars) and not L.chars[LP.CharKey()] then
    return who .. " only works on other characters"
  end
  if type(L.classes) == "table" and next(L.classes) then
    local _, class = UnitClass("player")
    if not L.classes[class] then return who .. " only works for another class" end
  end
  if type(L.specs) == "table" and next(L.specs) then
    local spec = LP.CurrentSpec()
    if not spec or not L.specs[spec] then return who .. " only works for another spec" end
  end
  local inside = IsInInstance()
  if L.where == "instance" and not inside then return who .. " only works in dungeons and raids" end
  if L.where == "world" and inside then return who .. " only works outside dungeons and raids" end
  if L.combat == "in" and not LP.inCombat then return who .. " only works in combat" end
  if L.combat == "out" and LP.inCombat then return who .. " only works out of combat" end
end

function LP.LoadProblem(snippet)
  local problem = LP.RulesProblem(snippet.load, "it")
  if problem then return problem end
  local group = LP.GroupOf and LP.GroupOf(snippet)
  return group and LP.RulesProblem(group.load, "its group") or nil
end

function LP.ReevaluateLoads()
  if LP.safeMode or not LuaPadDB then return end
  for _, snippet in ipairs(LuaPadDB.snippets) do
    local st = Runtime.GetState(snippet.id)
    if snippet.enabled and not st.testRun then
      local problem = LP.LoadProblem(snippet)
      if problem then
        if st.running then LP.Stop(snippet.id) end
        if st.blocked ~= problem then
          st.blocked = problem
          Runtime.Changed()
        end
      elseif st.blocked then
        LP.Run(snippet.id)
      end
    end
  end
  if LP.Aura and LP.Aura.Group then LP.Aura.Group.Changed() end
end

local loadWatch = CreateFrame("Frame")
loadWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
loadWatch:RegisterEvent("PLAYER_REGEN_DISABLED")
loadWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
pcall(loadWatch.RegisterEvent, loadWatch, "PLAYER_SPECIALIZATION_CHANGED")
pcall(loadWatch.RegisterEvent, loadWatch, "ACTIVE_TALENT_GROUP_CHANGED")
loadWatch:SetScript("OnEvent", function(_, event, unit)
  if event == "PLAYER_REGEN_DISABLED" then LP.inCombat = true
  elseif event == "PLAYER_REGEN_ENABLED" then LP.inCombat = false
  elseif event == "PLAYER_SPECIALIZATION_CHANGED" and unit and unit ~= "player" then return end
  if not LP.loaded then return end
  LP.ReevaluateLoads()
end)
