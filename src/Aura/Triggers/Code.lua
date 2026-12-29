local LP = LuaPad
local Plain = LP.Util.Plain
local T = LP.Aura.Triggers
T.types.code = {
  events = function(t)
    local out = {}
    for word in tostring(t.events or ""):gmatch("[%w_:]+") do
      local ev, unit = word:match("^([%w_]+):?([%w]*)$")
      if ev then out[#out + 1] = { ev:upper(), unit ~= "" and unit or nil } end
    end
    return out
  end,
  every = function(t)
    local s = tonumber(t.every)
    return s and s > 0 and math.max(0.1, s) or nil
  end,
  read = function(_, mem, event, ...)
    if not mem.fn then return nil end
    local ok, active, info
    if mem.run then
      ok, active, info = mem.run(mem.fn, event, ...)
    else
      ok, active, info = pcall(mem.fn, event, ...)
      if not ok and mem.onError then mem.onError(active) end
    end
    if not ok then return nil end
    local st = {}
    if type(info) == "table" then
      for k, v in pairs(info) do
        if type(k) == "string" and k ~= "active" then
          local tv = type(v)
          if tv == "string" or tv == "number" or tv == "boolean" then st[k] = Plain(v) end
        end
      end
    end
    st.active = active and true or false
    return st
  end,
}

