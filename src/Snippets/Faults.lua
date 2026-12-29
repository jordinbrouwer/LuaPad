local LP = LuaPad
local State = LP.State
local Runtime = LP.Runtime

local function Clean(msg, snippet)
  msg = tostring(msg == nil and "unknown error" or msg)
  local id, line = msg:match("LuaPad#(%d+):(%d+):")
  id, line = tonumber(id), tonumber(line)
  local text = msg:gsub("^LuaPad#%d+:%d+:%s*", "")
  if snippet and id and id ~= snippet.id and id ~= 0 then
    local mod = LP.Get(id)
    return ("in module '%s', line %d: %s"):format(mod and mod.name or ("#" .. id), line, text), nil
  end
  return text, line
end

local function AutoOffErrors()
  return LP.Setting("autoOffErrors")
end

local function CleanTrace(trace)
  if not trace then return nil end
  local out = {}
  for l in trace:gmatch("[^\n]+") do
    if not l:find("LuaPad[/\\]Snippets[/\\]") and not l:find("[C]", 1, true) then
      l = l:gsub("LuaPad#%d+:(%d+)", "line %1")
      l = l:gsub("Interface\\AddOns\\", "")
      out[#out + 1] = l
      if #out >= 4 then break end
    end
  end
  return #out > 0 and table.concat(out, "\n") or nil
end

function Runtime.Fail(snippet, err, trace, kind)
  local st = Runtime.GetState(snippet.id)
  local text, line = Clean(err, snippet)
  if not line and trace then
    local tid, tline = trace:match("LuaPad#(%d+):(%d+)")
    if tonumber(tid) == snippet.id then line = tonumber(tline) end
  end

  local now = GetTime()
  if not st.burstAt or now - st.burstAt > 1 then st.burstAt, st.burstN = now, 0 end
  st.burstN = st.burstN + 1
  local limit = AutoOffErrors()
  if limit > 0 and st.burstN == limit and (snippet.enabled or st.testRun) then
    C_Timer.After(0, function()
      local test = st.testRun and st.running
      if test then
        LP.StopTest(snippet.id)
      elseif snippet.enabled and not st.testRun then
        LP.SetEnabled(snippet.id, false)
      else
        return
      end
      st.err = ("%s: more than %d errors per second. Last error: %s"):format(test and "Test stopped" or "Switched off", limit, text)
      st.line, st.kind = line, "runtime"
      if LP.Notice then
        LP.Notice(("'%s' %s"):format(snippet.name or "?", test and "test stopped" or "switched off"),
          ("It failed %d times in one second. Fix it, then %s."):format(limit, test and "run it again" or "switch it on again"), "fail", 10,
          function() if LP.OpenSnippet then LP.OpenSnippet(snippet.id) end end)
      end
      if LP.OnAutoOff then LP.OnAutoOff(snippet) end
      Runtime.Changed()
    end)
  end
  local isNew = st.err ~= text
  st.count = (isNew and 0 or (st.count or 0)) + 1
  st.total = (st.total or 0) + 1
  st.err, st.kind, st.line, st.trace = text, kind, line, CleanTrace(trace)
  st.time = date("%H:%M:%S")
  if isNew then
    LP.Console.Add(snippet.id, ("|cffff6b6b%s%s|r"):format(line and ("Line " .. line .. ": ") or "", text))
    if LP.ShowErrorToast then LP.ShowErrorToast(snippet, line, text) end
    local sound = LP.Setting("errorSound")
    if sound ~= 0 and PlaySound then pcall(PlaySound, sound, "Master") end
  end
  if isNew or not st.notifiedAt or now - st.notifiedAt >= 0.5 then
    st.notifiedAt = now
    Runtime.Changed()
  end
end

function Runtime.Handler(err)
  return { err = err, trace = debugstack and debugstack(2, 12, 0) or nil }
end

function LP.CheckSyntax(code)
  local fn, err = loadstring(code or "", "=LuaPad#0")
  if fn then return nil end
  return Clean(err)
end

function LP.ClearError(id)
  local st = State[id]
  if st then st.err, st.line, st.trace, st.kind, st.count = nil, nil, nil, nil, nil end
end
