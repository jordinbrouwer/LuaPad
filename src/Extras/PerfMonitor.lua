LuaPad.Extensions.Add("LuaPad_PerfMonitor", function()
  local LP = LuaPad

  local function Allowed() return LP.Extensions.Available("LuaPad_PerfMonitor") end
  LP.measureCPU = Allowed()

  local lastTick = GetTime()
  C_Timer.NewTicker(1, function()
    if not Allowed() then
      if LP.measureCPU then
        LP.measureCPU = false
        for _, st in pairs(LP.State) do st.cpu, st.ms = 0, nil end
        if LP.OnStateChanged then LP.OnStateChanged() end
      end
      return
    end
    LP.measureCPU = true
    local now = GetTime()
    local span = math.max(0.5, now - lastTick)
    lastTick = now
    local changed = false
    for _, st in pairs(LP.State) do
      local ms = (st.cpu or 0) / span
      st.cpu = 0
      if math.abs(ms - (st.ms or 0)) > 0.05 then changed = true end
      st.ms = ms
    end
    if changed and LP.IsEditorShown and LP.IsEditorShown() and LP.OnStateChanged then LP.OnStateChanged() end
  end)
end)
