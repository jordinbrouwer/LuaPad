local LP = LuaPad
local B = LP.Builder
local A = LP.Aura
local Num = LP.Util.Num
local Secret = LP.Util.Secret
local Pool = LP.Aura.Pool

local Triggers = LP.Aura.Triggers

local Aura = {}
Aura.__index = Aura
LP.Aura.Instance = Aura

function Aura.Truthy(v)
  return v == true or v == 1 or v == "true" or v == "yes"
end

function Aura:Blind()
  for _, st in pairs(self.states) do if st.blind then return true end end
  return false
end

local function Snippet(owner)
  return type(owner) == "number" and LP.Protected ~= nil and LP.Get ~= nil and LP.Get(owner) or nil
end

local function Reporter(owner)
  local seen = {}
  return function(err)
    err = tostring(err)
    local snippet = Snippet(owner)
    if snippet and LP.Failed then return LP.Failed(snippet, err) end
    if seen[err] then return end
    seen[err] = true
    if LP.Console and type(owner) == "number" then LP.Console.Add(owner, "|cffff6b6b" .. err .. "|r") end
    if tostring(owner):find("^test") then print("|cffe6333fLuaPad test|r " .. err) end
  end
end

function Aura.InfoIndex(cfg)
  local n = math.floor(Num(cfg.infoFrom, 1))
  if type(cfg.triggers) == "table" and cfg.triggers[n] == nil then n = 1 end
  return n
end

function Aura.Owned(r)
  local G = A.Group
  return r ~= nil and G ~= nil and G.Owns ~= nil and G.Owns(r) or false
end

function Aura.GroupChanged(self)
  local G = A.Group
  if self.mode == "live" and G and G.Changed then G.Changed(self.owner) end
end

function Aura.New(owner, cfg, env, mode)
  local conds = {}
  for i, c in ipairs(type(cfg.conditions) == "table" and cfg.conditions or {}) do conds[i] = B.ReadCondition(c) end
  local d = type(cfg.display) == "table" and cfg.display or {}
  local info = type(cfg.triggers) == "table" and cfg.triggers[Aura.InfoIndex(cfg)]
  return setmetatable({ owner = owner, cfg = cfg, env = env, mode = mode, states = {}, mems = {}, frames = {},
    tickers = {}, timers = {}, condOn = {}, codeFns = {}, scopes = {}, conds = conds, shown = false,
    report = Reporter(owner), cloning = Triggers.CanClone(info), cloneMap = {}, dying = {}, homeless = false,
    unitAnchored = d.anchorTo == "unitframe" or d.anchorTo == "nameplate" }, Aura)
end

function Aura:NewClone(key)
  local c = setmetatable({ parent = self, key = key, shown = false, eff = false, changes = false, ovKey = false,
    mainKey = false, mainGroup = false, finishGroup = false, ticking = false, tickTimer = false, homeless = false,
    condOn = {}, scopes = {} }, { __index = self })
  c.region = self:NewRegion(c)
  return c
end

function Aura:Read(i, event, ...)
  if self.stopped then return end
  local t = self.cfg.triggers[i]
  local def = Triggers.types[t.type]
  local mem, old = self.mems[i], self.states[i]
  if t.type == "aura" and old and old.blind and event and not Triggers.SWAPPED[event] and Triggers.AurasHidden() then return end
  local st = def.read(t, mem, event, ...)
  if st == nil and mem.hidden then
    st = A.Container.State(self, i, mem) or A.CDM.Fallback(t) or { active = false, blind = true, name = mem.name, icon = mem.icon }
  end
  if st == nil then return end
  mem.state = st
  -- What the game hides is not known, so its opposite isn't either.
  if t.invert and not st.blind and not st.game then
    local turned = {}
    for k, v in pairs(st) do turned[k] = v end
    turned.active = not st.active
    st = turned
  end
  self.states[i] = st
  if old and old.game and not st.game then A.Container.Release(self) end
  self:Edge(old, st)
  if def.recheck then
    if self.timers[i] then self.timers[i]:Cancel() end
    self.timers[i] = nil
    local left = st.expires and st.expires - GetTime()
    if left and left > 0 then
      self.timers[i] = C_Timer.NewTimer(left + 0.05, function() self:Read(i, "EXPIRE") end)
    end
  end
  if st.poll or st.cdm and t.type ~= "cdm" then
    if self.timers[i] then self.timers[i]:Cancel() end
    self.timers[i] = C_Timer.NewTimer(0.25, function() self:Read(i, "CDM") end)
  end
  if event == nil then return end
  if not self.cloning then return self:Evaluate() end
  if self.evalPending then return end
  self.evalPending = true
  C_Timer.After(0, function()
    self.evalPending = false
    self:Evaluate()
  end)
end

-- Hiding is not a change of the buff itself: remember what was true, so nothing plays by mistake at either end.
function Aura:Edge(old, st)
  local was, is = old and old.blind or false, st.blind or false
  if was == is then return end
  if is and self.before == nil then
    self.before, self.condBefore = self.shown, self.condOn
    self.condOn = {}
    for ci in pairs(self.condBefore) do self:EndScope("c" .. ci) end
  end
  self.quiet = true
  self.settle = not is and not self:Blind()
end

function Aura:Reread()
  local hidden = Triggers.AurasHidden()
  for i, t in ipairs(self.cfg.triggers or {}) do
    local st = self.states[i]
    local def = type(t) == "table" and Triggers.types[t.type]
    if def and st and (t.type == "aura" and (st.blind or false) ~= hidden or def.hides) then self:Read(i, nil) end
  end
end

local function Ran(self, ok, ...)
  if not ok then self.report(...) end
  return ok, ...
end

function Aura:Run(fn, ...)
  local snippet = self.mode == "live" and Snippet(self.owner)
  if snippet then return LP.Protected(snippet, fn, ...) end
  return Ran(self, pcall(fn, ...))
end

function Aura:Listen()
  local cfg = self.cfg
  if cfg.activation == "custom" then
    local fn, err = Triggers.Compile(cfg.activationCode, self.env, "=Your own check of when it shows", "local t = ...\n")
    if not fn then self.report(err) end
    self.check = fn
  end
  for i, t in ipairs(cfg.triggers or {}) do
    local def = type(t) == "table" and Triggers.types[t.type]
    local mem = {}
    self.mems[i] = mem
    if def then
      if t.type == "code" then
        local fn, err = Triggers.Compile(t.code, self.env, "=Your own check " .. i,
          "return function(event, ...) ", "\nend")
        if fn then fn = fn() else self.report(err) end
        mem.fn, mem.run = fn, function(...) return self:Run(...) end
      end
      local f = Pool.TakeFrame()
      for _, ev in ipairs(def.events(t)) do
        if ev[2] then pcall(f.RegisterUnitEvent, f, ev[1], ev[2]) else pcall(f.RegisterEvent, f, ev[1]) end
      end
      f:SetScript("OnEvent", function(_, event, ...) self:Read(i, event, ...) end)
      self.frames[#self.frames + 1] = f
      local every = def.every and def.every(t)
      if every then self.tickers[#self.tickers + 1] = C_Timer.NewTicker(every, function() self:Read(i, "TIMER") end) end
      self:Read(i, nil)
      if LP.loginPhase then
        for _, ev in ipairs(def.events(t)) do
          if ev[1] == "PLAYER_LOGIN" then self:Read(i, "PLAYER_LOGIN") break end
        end
      end
    end
    self.states[i] = self.states[i] or { active = false }
  end
  self:WatchConditions()
end

function Aura:Active()
  local cfg, t = self.cfg, {}
  for i in ipairs(cfg.triggers or {}) do t[i] = self.states[i] and self.states[i].active or false end
  if cfg.activation == "custom" then
    if not self.check then return false end
    local ok, res = self:Run(self.check, t)
    return ok and res and true or false
  end
  local any, all = false, #t > 0
  for _, on in ipairs(t) do
    if on then any = true else all = false end
  end
  if cfg.activation == "any" then return any end
  return all
end

-- With "any", the chosen trigger can be off while another one shows it: then that one gives the name, icon and time.
function Aura:InfoFrom()
  local n = Aura.InfoIndex(self.cfg)
  local st = self.states[n]
  if self.cfg.activation ~= "any" or st and st.active then return n end
  for i in ipairs(self.cfg.triggers or {}) do
    local x = self.states[i]
    if x and x.active and not x.gated and (x.icon or x.secret and Secret(x.secret.icon)) then return i end
  end
  return n
end

function Aura:Info()
  return self.states[self:InfoFrom()] or {}
end
