local LP = LuaPad
local Runtime = LP.Runtime

-- The game looks these up by name, so they must reach the real _G.
local function IsGameGlobal(key)
  return type(key) == "string" and (key:find("^SLASH_") or key:find("^BINDING_HEADER_") or key:find("^BINDING_NAME_")) and true or false
end

local function AddHooks(env, st, Wrap)
  local function OnStop(undo) st.cleanup[#st.cleanup + 1] = undo end
  local function Filter(add, remove)
    return function(event, fn)
      local wrapped = Wrap(fn)
      add(event, wrapped)
      OnStop(function() remove(event, wrapped) end)
    end
  end

  env.HookScript = function(frame, script, fn)
    if type(fn) ~= "function" then error("HookScript(frame, script, fn): fn must be a function", 2) end
    frame:HookScript(script, Wrap(fn))
  end
  env.hooksecurefunc = function(a, b, c)
    if type(a) == "table" then hooksecurefunc(a, b, Wrap(c)) else hooksecurefunc(a, Wrap(b)) end
  end

  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
    env.TooltipDataProcessor = setmetatable({
      AddTooltipPostCall = function(kind, fn, ...)
        return TooltipDataProcessor.AddTooltipPostCall(kind, Wrap(fn), ...)
      end,
    }, { __index = TooltipDataProcessor })
  end

  if EventRegistry and EventRegistry.RegisterCallback then
    local proxy
    local function WithOwner(add, remove)
      return EventRegistry[add] and function(_, event, fn, owner, ...)
        owner = owner or {}
        local handle = EventRegistry[add](EventRegistry, event, Wrap(fn), owner, ...)
        OnStop(function() EventRegistry[remove](EventRegistry, event, owner) end)
        return handle or owner
      end
    end
    local function WithHandle(add)
      return EventRegistry[add] and function(_, event, fn, ...)
        local handle = EventRegistry[add](EventRegistry, event, Wrap(fn), ...)
        if handle then OnStop(function() handle:Unregister() end) end
        return handle
      end
    end
    proxy = setmetatable({
      RegisterCallback = WithOwner("RegisterCallback", "UnregisterCallback"),
      RegisterFrameEventAndCallback = WithOwner("RegisterFrameEventAndCallback", "UnregisterFrameEventAndCallback"),
      RegisterCallbackWithHandle = WithHandle("RegisterCallbackWithHandle"),
      RegisterFrameEventAndCallbackWithHandle = WithHandle("RegisterFrameEventAndCallbackWithHandle"),
    }, {
      __index = function(_, key)
        local v = EventRegistry[key]
        if type(v) ~= "function" then return v end
        return function(self, ...)
          if self == proxy then self = EventRegistry end
          return v(self, ...)
        end
      end,
    })
    env.EventRegistry = proxy
  end

  if ChatFrame_AddMessageEventFilter and ChatFrame_RemoveMessageEventFilter then
    env.ChatFrame_AddMessageEventFilter = Filter(ChatFrame_AddMessageEventFilter, ChatFrame_RemoveMessageEventFilter)
  end
  if ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter and ChatFrameUtil.RemoveMessageEventFilter then
    env.ChatFrameUtil = setmetatable({
      AddMessageEventFilter = Filter(ChatFrameUtil.AddMessageEventFilter, ChatFrameUtil.RemoveMessageEventFilter),
    }, { __index = ChatFrameUtil })
  end
end

local function AddValues(env, snippet, st)
  env.Store = LP.Store(snippet.id)

  env.Option = function(name, default, min, max)
    local def, err = LP.OptionDef(name, default, min, max)
    if not def then error(err, 2) end
    local kind, choices
    kind, default, choices, min, max = def.kind, def.default, def.choices, def.min, def.max
    local known
    for _, o in ipairs(st.options) do if o.name == name then known = o end end
    if not known then st.options[#st.options + 1] = def end
    local saved = type(snippet.options) == "table" and snippet.options[name]
    if kind == "color" then
      local c = LP.IsColor(saved) and saved or default
      return { c[1], c[2], c[3], c[4] or 1 }
    end
    if kind == "icon" then
      return (type(saved) == "number" or (type(saved) == "string" and saved ~= "")) and saved or default
    end
    if kind == "key" then return type(saved) == "string" and saved or default end
    if choices then
      for _, c in ipairs(choices) do
        if c == saved then return saved end
      end
      return default
    end
    if type(saved) == kind then
      if kind == "number" then
        local lo, hi = tonumber(min), tonumber(max)
        if lo and saved < lo then saved = lo end
        if hi and saved > hi then saved = hi end
      end
      return saved
    end
    return default
  end

  env.Watch = function(label, value)
    label = tostring(label)
    if not st.watch[label] then
      if #st.watchOrder >= LP.Setting("watchMax") then return end
      st.watchOrder[#st.watchOrder + 1] = label
    end
    local text
    if issecretvalue and issecretvalue(value) then
      text = "|cff9ca3af(secret)|r"
    else
      local ok, s = pcall(tostring, value)
      text = ok and s or "?"
      if type(value) == "string" then text = '"' .. text .. '"' end
    end
    st.watch[label] = text:sub(1, 200)
  end
end

local function AddModules(env, snippet, st)
  env.Require = function(name)
    if type(name) ~= "string" then error("Require(name): name must be the snippet's name", 2) end
    local key = name:lower()
    st.modules = st.modules or {}
    local cached = st.modules[key]
    if cached == "loading" then error("Require('" .. name .. "'): modules require each other in a loop", 2) end
    if cached then return unpack(cached, 1, cached.n) end
    local mod
    for _, s in ipairs(LuaPadDB.snippets) do
      if (s.name or ""):lower() == key and s.id ~= snippet.id then mod = s end
    end
    if not mod then error("Require('" .. name .. "'): there is no snippet with that name", 2) end
    local chunk, err = loadstring(LP.RunnableCode(mod), "=LuaPad#" .. mod.id)
    if not chunk then error(err, 0) end
    setfenv(chunk, env)
    st.modules[key] = "loading"
    local res = { n = 0 }
    local function Keep(...) res = { n = select("#", ...), ... } end
    local ok, e = pcall(function() Keep(chunk()) end)
    if not ok then
      st.modules[key] = nil
      error(e, 0)
    end
    st.modules[key] = res
    return unpack(res, 1, res.n)
  end
end

local function AddTiming(env, snippet, st, Wrap)
  env.On = function(event, fn, unit) Runtime.Register(snippet, event, fn, unit) end
  env.Bind = function(key, fn)
    if type(key) ~= "string" or type(fn) ~= "function" then error('Bind(key, fn): for example Bind("CTRL-F1", function() end)', 2) end
    LP.AddBinding(snippet, st, key:upper(), Wrap(fn))
  end
  env.After = function(seconds, fn)
    if type(seconds) ~= "number" or type(fn) ~= "function" then error("After(seconds, fn): bad arguments", 2) end
    local gen = st.gen
    C_Timer.After(seconds, function()
      if st.gen == gen then Runtime.Call(snippet, fn) end
    end)
  end
  env.Every = function(seconds, fn)
    if type(seconds) ~= "number" or type(fn) ~= "function" then error("Every(seconds, fn): bad arguments", 2) end
    local ticker = C_Timer.NewTicker(seconds, function() Runtime.Call(snippet, fn) end)
    st.tickers[#st.tickers + 1] = ticker
    return ticker
  end
  env.C_Timer = setmetatable({
    After = function(seconds, fn) return C_Timer.After(seconds, Wrap(fn)) end,
    NewTimer = function(seconds, fn, ...)
      local t = C_Timer.NewTimer(seconds, Wrap(fn), ...)
      st.tickers[#st.tickers + 1] = t
      return t
    end,
    NewTicker = function(seconds, fn, ...)
      local t = C_Timer.NewTicker(seconds, Wrap(fn), ...)
      st.tickers[#st.tickers + 1] = t
      return t
    end,
  }, { __index = C_Timer })
  env.CreateFrame = function(...)
    local f = CreateFrame(...)
    st.frames[#st.frames + 1] = f
    local set, hook = f.SetScript, f.HookScript
    f.SetScript = function(self, script, fn) return set(self, script, Wrap(fn)) end
    f.HookScript = function(self, script, fn, ...) return hook(self, script, Wrap(fn), ...) end
    return f
  end
end

local function AddOutput(env, snippet)
  env.Print = function(...)
    print("|cffe6333f" .. (snippet.name or "LuaPad") .. "|r", ...)
    local parts = {}
    for i = 1, select("#", ...) do
      local v = select(i, ...)
      if issecretvalue and issecretvalue(v) then
        parts[i] = "(secret)"
      else
        local ok, s = pcall(tostring, v)
        parts[i] = ok and s or "?"
      end
    end
    LP.Console.Add(snippet.id, table.concat(parts, " "))
  end
  env.Glow = function(...) LP.Fx.Glow(...) end
  env.Chat = function(...) return LP.Fx.Chat(...) end
  env.Speak = function(...) return LP.Fx.Speak(...) end
  env.Emote = function(...) return LP.Fx.Emote(...) end
  env.Sound = function(...) LP.Fx.Sound(...) end
  env.Text = function(...) LP.Fx.Text(...) end
  env.Flash = function(...) LP.Fx.Flash(...) end
  env.Status = function(...) LP.Fx.Status(snippet.id, ...) end
  env.Timer = function(...) LP.Fx.Timer(snippet.id, ...) end
end

local function AddAura(env, snippet)
  env.config = {}
  env.Aura = function(cfg)
    if LP.Builder and LP.Builder.Fill then cfg = LP.Builder.Fill(cfg) end
    if LP.Builder and LP.Builder.ApplyOptions then cfg, env.config = LP.Builder.ApplyOptions(cfg) end
    LP.Aura.Start(snippet.id, cfg, env)
  end
end

function Runtime.MakeEnv(snippet, st)
  local env = setmetatable({}, {
    __index = _G,
    __newindex = function(t, key, value)
      if IsGameGlobal(key) then _G[key] = value else rawset(t, key, value) end
    end,
  })
  local function Wrap(fn)
    if type(fn) ~= "function" then return fn end
    local gen = st.gen
    return function(...)
      if st.gen == gen then return Runtime.Results(Runtime.Call(snippet, fn, ...)) end
    end
  end
  env.Global = function(name, value)
    if type(name) ~= "string" then error("Global(name, value): name must be a string", 2) end
    _G[name] = value
  end
  env.SlashCmdList = setmetatable({}, {
    __index = SlashCmdList,
    __newindex = function(_, key, fn) SlashCmdList[key] = Wrap(fn) end,
  })
  AddHooks(env, st, Wrap)
  AddValues(env, snippet, st)
  AddModules(env, snippet, st)
  AddTiming(env, snippet, st, Wrap)
  AddOutput(env, snippet)
  AddAura(env, snippet)
  return env
end
