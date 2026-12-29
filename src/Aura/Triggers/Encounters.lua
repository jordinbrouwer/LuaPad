local LP = LuaPad
local T = LP.Aura.Triggers
local Ev = LP.Aura.Triggers.Ev
local Moment = LP.Aura.Triggers.Moment
local Remain = LP.Aura.Triggers.Remain
T.types.encounter = {
  events = function() return Ev("ENCOUNTER_START", "ENCOUNTER_END") end,
  recheck = true,
  read = function(t, mem, event, id, name, difficulty, _, success)
    local want = tonumber(t.encounter) or 0
    if event == "ENCOUNTER_START" or event == "ENCOUNTER_END" then
      if want > 0 and id ~= want then return nil end
      local info = { value = id, difficulty = difficulty, success = event == "ENCOUNTER_END" and success == 1 or nil }
      if t.when == "fight" then
        info.active, info.name = event == "ENCOUNTER_START", name
        return info
      end
      local fits
      if event == "ENCOUNTER_START" then fits = t.when == "start"
      else fits = t.when == "end" or (t.when == "win" and success == 1) or (t.when == "wipe" and success ~= 1) end
      if not fits then return nil end
      return Moment(t, name, nil, info)
    end
    if t.when == "fight" then
      return { active = want == 0 and IsEncounterInProgress and IsEncounterInProgress() and true or false }
    end
    return Remain(mem)
  end,
}
