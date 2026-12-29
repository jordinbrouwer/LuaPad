local LP = LuaPad
local State = LP.State
local Runtime = LP.Runtime

function LP.RunOnce(id, code)
  local ok = LP.Run(id, true, code)
  if LP.Console then LP.Console.Add(id, ok and "|cff7aa2f7Test run started.|r" or "|cff6b7280Test run failed.|r") end
  local snippet = LP.Get(id)
  if not ok and snippet and snippet.enabled and not LP.safeMode then
    local st = Runtime.GetState(id)
    local err = { st.err, st.kind, st.line, st.trace, st.count, st.time }
    if LP.Run(id) or st.blocked then
      st.err, st.kind, st.line, st.trace, st.count, st.time = unpack(err, 1, 6)
      Runtime.Changed()
    end
  end
  if ok and LP.Setting("testFiresEvents") == 1 then LP.FireHandlers(id) end
  return ok
end

function LP.FireHandlers(id)
  local snippet = LP.Get(id)
  if not snippet then return 0 end
  local todo, names = {}, {}
  for event, list in pairs(Runtime.events) do
    for _, entry in ipairs(list) do
      if entry.id == id and not entry.dead then
        todo[#todo + 1] = { event = event, entry = entry }
        names[#names + 1] = event
      end
    end
  end
  table.sort(names)
  for _, item in ipairs(todo) do
    local entry = item.entry
    if not entry.dead then Runtime.Call(snippet, entry.fn, item.event, entry.unit) end
  end
  if LP.Console and #todo > 0 then
    LP.Console.Add(id, ("|cff7aa2f7Fired %d event handler%s once: %s|r"):format(#todo, #todo == 1 and "" or "s",
      table.concat(names, ", ")))
  end
  return #todo
end

function LP.StopTest(id)
  local st = State[id]
  if not st or not st.testRun then return end
  LP.Stop(id)
  st.testRun = nil
  local snippet = LP.Get(id)
  if snippet and snippet.enabled then LP.Run(id) end
  Runtime.Changed()
end
