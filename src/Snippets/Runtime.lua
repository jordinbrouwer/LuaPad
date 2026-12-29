local LP = LuaPad

local Runtime = {}
LP.Runtime = Runtime

LP.State = {}
local State = LP.State
local events = {}
Runtime.events = events
local dispatcher = CreateFrame("Frame")

function Runtime.Changed()
  if LP.OnStateChanged then LP.OnStateChanged() end
end

function Runtime.GetState(id)
  local st = State[id]
  if not st then
    st = { tickers = {}, frames = {}, cleanup = {}, gen = 0 }
    State[id] = st
  end
  return st
end

local current

local clock = debugprofilestop
local inner = 0

function Runtime.Call(snippet, fn, ...)
  local n, args = select("#", ...), { ... }
  local prev = current
  current = snippet
  local t0 = LP.measureCPU and clock and clock()
  local before = inner
  inner = 0
  local r = { xpcall(function() return fn(unpack(args, 1, n)) end, Runtime.Handler) }
  if t0 then
    local st, took = State[snippet.id], clock() - t0
    if st then st.cpu = (st.cpu or 0) + took - inner end
    before = before + took
  end
  inner = before
  current = prev
  if not r[1] then
    local res = r[2]
    if type(res) ~= "table" then res = { err = res } end
    Runtime.Fail(snippet, res.err, res.trace, "runtime")
    return false
  end
  return unpack(r, 1, table.maxn(r))
end

function Runtime.Results(ok, ...)
  if ok then return ... end
end

LP.Protected = Runtime.Call
function LP.Failed(snippet, err) Runtime.Fail(snippet, err, nil, "runtime") end

function LP.IsColor(c)
  if type(c) ~= "table" or #c < 3 or #c > 4 then return false end
  for i = 1, #c do
    local n = c[i]
    if type(n) ~= "number" or n ~= n or n < 0 or n > 1 then return false end
  end
  return true
end

LP.HEAVY_MS = 10

-- Blocked protected calls arrive as events while the offending call is still running.
local guard = CreateFrame("Frame")
guard:RegisterEvent("ADDON_ACTION_FORBIDDEN")
guard:RegisterEvent("ADDON_ACTION_BLOCKED")
guard:SetScript("OnEvent", function(_, event, _, func)
  if not current then return end
  local what = event == "ADDON_ACTION_FORBIDDEN" and "is not allowed for addons" or "is blocked (in combat?)"
  Runtime.Fail(current, ("'%s' %s"):format(tostring(func or "?"), what), debugstack and debugstack(2, 12, 0) or nil, "runtime")
end)

dispatcher:SetScript("OnEvent", function(_, event, ...)
  local list = events[event]
  if not list then return end
  local first = ...
  for i = 1, #list do
    local entry = list[i]
    if entry and not entry.dead and (not entry.unit or entry.unit == first) then
      local snippet = LP.Get(entry.id)
      if snippet then Runtime.Call(snippet, entry.fn, event, ...) end
    end
  end
end)

function Runtime.Register(snippet, event, fn, unit)
  if type(event) ~= "string" then error("On(event, fn): event must be a string", 3) end
  if type(fn) ~= "function" then error("On(event, fn): fn must be a function", 3) end
  local list = events[event]
  if not list then
    if not pcall(dispatcher.RegisterEvent, dispatcher, event) then
      error("On(): unknown event '" .. event .. "'", 3)
    end
    list = {}
    events[event] = list
  end
  list[#list + 1] = { id = snippet.id, fn = fn, unit = unit }
end

local FRAME_SCRIPTS = {
  "OnEvent", "OnUpdate", "OnShow", "OnHide", "OnClick", "OnEnter", "OnLeave",
  "OnMouseDown", "OnMouseUp", "OnMouseWheel", "OnValueChanged", "OnTextChanged",
}

function LP.Stop(id)
  local st = Runtime.GetState(id)
  for event, list in pairs(events) do
    local keep = {}
    for _, entry in ipairs(list) do
      if entry.id == id then entry.dead = true else keep[#keep + 1] = entry end
    end
    if #keep == 0 then
      events[event] = nil
      dispatcher:UnregisterEvent(event)
    else
      events[event] = keep
    end
  end
  for _, ticker in ipairs(st.tickers) do ticker:Cancel() end
  st.tickers = {}
  for _, f in ipairs(st.frames) do
    pcall(f.UnregisterAllEvents, f)
    local function Silence()
      for _, script in ipairs(FRAME_SCRIPTS) do
        if f.HasScript and f:HasScript(script) then pcall(f.SetScript, f, script, nil) end
      end
      pcall(f.Hide, f)
    end
    -- A protected frame can't be changed in combat; its scripts are dead already (Wrap).
    local okP, protected = pcall(function() return f.IsProtected and f:IsProtected() end)
    if okP and protected then Runtime.WhenOutOfCombat(Silence) else Silence() end
    Runtime.WhenOutOfCombat(function() ClearOverrideBindings(f) end)
  end
  st.frames = {}
  for _, undo in ipairs(st.cleanup) do pcall(undo) end
  st.cleanup = {}
  if LP.Fx and LP.Fx.HideOwner then LP.Fx.HideOwner(id) end
  if LP.Fx and LP.Fx.HideTimers then LP.Fx.HideTimers(id) end
  if LP.Aura and LP.Aura.Stop then LP.Aura.Stop(id) end
  st.gen = st.gen + 1
  st.running = false
end

function LP.RunnableCode(snippet)
  if snippet.mode == "simple" and snippet.savedCode then return snippet.savedCode end
  return snippet.code or ""
end

function LP.Run(id, force, code)
  local snippet = LP.Get(id)
  if not snippet then return false end
  LP.Stop(id)
  local st = Runtime.GetState(id)
  LP.ClearError(id)
  st.blocked, st.testRun = nil, nil
  if not force then
    local problem = LP.LoadProblem(snippet)
    if problem then
      st.blocked = problem
      Runtime.Changed()
      return false
    end
  end
  st.testRun = force and true or nil
  local fn, cerr = loadstring(code or LP.RunnableCode(snippet), "=LuaPad#" .. id)
  if not fn then
    st.testRun = nil
    Runtime.Fail(snippet, cerr, nil, "syntax")
    return false
  end
  st.options, st.watch, st.watchOrder, st.modules = {}, {}, {}, {}
  setfenv(fn, Runtime.MakeEnv(snippet, st))
  st.running = true
  -- Hooked versions keep running until a reload, so "running since" keeps the first time.
  if not (st.ran and LP.NeedsReload and LP.NeedsReload(snippet.code)) then
    st.ran = date("%H:%M:%S")
  end
  local ok = Runtime.Call(snippet, fn)
  if not ok then
    local err = { st.err, st.kind, st.line, st.trace, st.count, st.time }
    LP.Stop(id)
    st.testRun = nil
    st.err, st.kind, st.line, st.trace, st.count, st.time = unpack(err, 1, 6)
    Runtime.Changed()
    return false
  end
  if ok and LP.loginPhase and events.PLAYER_LOGIN then
    for _, entry in ipairs(events.PLAYER_LOGIN) do
      if entry.id == id and not entry.dead then Runtime.Call(snippet, entry.fn, "PLAYER_LOGIN") end
    end
  end
  Runtime.Changed()
  return ok
end

function LP.SetEnabled(id, enabled)
  local snippet = LP.Get(id)
  if not snippet then return end
  snippet.enabled = enabled and true or false
  if snippet.enabled then
    LP.Run(id)
  else
    LP.Stop(id)
    local st = State[id]
    if st then st.ran = nil end
    Runtime.Changed()
  end
end
