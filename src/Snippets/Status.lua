local LP = LuaPad
local State = LP.State

function LP.UsageText(snippet)
  local st = snippet and State[snippet.id]
  if not (LP.measureCPU and st and st.running and st.ms) then return nil end
  local ms = st.ms
  if ms < 0.01 then return "<0.01 ms/s" end
  if ms < 1 then return ("%.2f ms/s"):format(ms) end
  return ("%.1f ms/s"):format(ms)
end

function LP.Status(snippet)
  local st = State[snippet.id]
  if st and st.err then
    local label = st.kind == "syntax" and "Typing mistake" or "Error"
    return "error", st.line and (label .. " · line " .. st.line) or label
  end
  if st and st.testRun and st.running then return "ok", "Test run" end
  if not snippet.enabled then return "off", "Disabled" end
  if st and st.blocked then return "off", "Not needed now" end
  if not (st and st.running) then return "off", LP.safeMode and "Paused, because of the safe start" or "Not running" end
  if LP.Aura and LP.Aura.IsPaused(snippet.id) then return "paused", "The game hides this now. It comes back by itself." end
  local ms = st.ms or 0
  local usage = LP.UsageText(snippet)
  if ms >= LP.HEAVY_MS then return "heavy", "Active · " .. (usage or ("%.1f ms/s"):format(ms)) end
  return "ok", usage and ("Active · " .. usage) or "Active"
end
