local LP = LuaPad
local B = LP.Builder
local A = LP.Aura
local Secret = LP.Util.Secret
local Copy = LP.DeepCopy
local Percent = LP.Util.Percent
local Region = LP.Aura.Region
local Aura = LP.Aura.Instance
local Triggers = LP.Aura.Triggers
local Pool = LP.Aura.Pool

function Aura:WatchConditions()
  local needs = B.ConditionNeeds(self.conds)
  local function Again() if self.shown and not self.stopped then self:Refresh() end end
  if #needs.events > 0 then
    local f = Pool.TakeFrame()
    for _, ev in ipairs(needs.events) do
      local name, unit = ev:match("^([^:]+):?(.*)$")
      if unit ~= "" then pcall(f.RegisterUnitEvent, f, name, unit) else pcall(f.RegisterEvent, f, name) end
    end
    -- A moment later the game's own state is up to date too.
    local pending = false
    f:SetScript("OnEvent", function()
      if pending then return end
      pending = true
      C_Timer.After(0, function()
        pending = false
        Again()
      end)
    end)
    self.frames[#self.frames + 1] = f
  end
  if needs.code then self.tickers[#self.tickers + 1] = C_Timer.NewTicker(0.25, Again) end
end

local function Want(ch)
  local want = ch.value == nil or Aura.Truthy(ch.value)
  if ch.op == "~=" then want = not want end
  return want
end

local function CompareText(actual, op, value)
  if actual == nil then actual = "" end
  local a, v = tostring(actual), tostring(value or "")
  if op == "~=" then return a ~= v end
  if op == "find" then return a:lower():find(v:lower(), 1, true) ~= nil end
  if op == "match" then
    local ok, at = pcall(string.find, a, v)
    return ok and at ~= nil
  end
  return a == v
end

function Aura:CheckCode(ch)
  if self.mode ~= "live" or not self.env then return false end
  local fn = self.codeFns[ch]
  if fn == nil then
    local err
    fn, err = Triggers.Compile(ch.code, self.env, "=Your own check for a change", "local t, info = ...\n")
    if not fn then self.report(err) end
    self.codeFns[ch] = fn or false
  end
  if not fn then return false end
  local ok, res = self:Run(fn, self.states, self:Info())
  return ok and res and true or false
end

function Aura:Check(ch)
  if type(ch) ~= "table" then return false end
  local source = B.CheckSource(ch)
  if source == "group" then return self:Match(ch.checks, ch.match == "any") end
  if source == "code" then return self:CheckCode(ch) end
  if source == "global" then
    local g = B.Find(B.COND_GLOBALS, B.CheckGlobal(ch))
    return g ~= nil and (g.test() and true or false) == Want(ch)
  end
  local n = tonumber(ch.trigger) or 1
  local st = self.states[n] or {}
  if st.blind then return false end
  local key = ch.prop
  local actual
  if key == "remaining" then actual = Region.Remaining(st)
  elseif key == "percent" then actual = Percent(st)
  else actual = st[key] end
  if Secret(actual) then return false end
  local t = self.cfg.triggers and self.cfg.triggers[n]
  local prop = B.CondProp(type(t) == "table" and t.type, key)
  local ty = prop and prop.type or (type(actual) == "number" and "number") or (type(actual) == "boolean" and "bool") or "string"
  if ty == "number" then return Triggers.Compare(tonumber(actual), ch.op, tonumber(ch.value)) end
  if ty == "bool" then return (actual and true or false) == Want(ch) end
  if ty == "choice" then
    local v = ch.value
    if v == "none" then return (actual == nil) == (ch.op ~= "~=") end
    if v == "any" then return ch.op ~= "~=" end
  end
  return CompareText(actual, ch.op, ch.value)
end

function Aura:Match(checks, any)
  checks = type(checks) == "table" and checks or {}
  if #checks == 0 then return false end
  for _, ch in ipairs(checks) do
    local ok = self:Check(ch)
    if any and ok then return true end
    if not any and not ok then return false end
  end
  return not any
end

function Aura:CondTrue(c)
  return type(c) == "table" and self:Match(c.checks, c.match == "any") or false
end

function Aura:Conditions()
  local changes, bits, matched = {}, {}, false
  local game = self:Info().game
  local info
  local force = self.forceCond
  for ci, c in ipairs(self.conds) do
    local on = false
    if force then on = ci == force
    elseif c.always or not matched then on = self:CondTrue(c) end
    if on and not c.always then matched = true end
    bits[ci] = on and "1" or "0"
    if on then
      for _, ch in ipairs(type(c.changes) == "table" and c.changes or {}) do changes[#changes + 1] = ch end
    end
    -- The game draws: LuaPad can't know whether it is really there, so it only changes how it looks.
    if not game and on ~= (self.condOn[ci] or false) then
      self.condOn[ci] = on
      if on then
        info = info or self:Info()
        self:RunActions(c.actions, info, "c" .. ci, self.parent and self.muted or self.condBefore ~= nil and self.condBefore[ci])
      else
        if self.condBefore then self.condBefore[ci] = nil end
        self:EndScope("c" .. ci)
      end
    end
  end
  return changes, (game and "game" or "") .. table.concat(bits)
end

local function SetPath(t, parts, i, value)
  local k = parts[i]
  if k == "*" then
    if i == #parts then return end
    for _, sub in ipairs(t) do
      if type(sub) == "table" then SetPath(sub, parts, i + 1, value) end
    end
    return
  end
  if i == #parts then
    t[k] = Copy(value)
    return
  end
  if type(t[k]) ~= "table" then
    if type(k) == "number" then return end
    t[k] = {}
  end
  SetPath(t[k], parts, i + 1, value)
end

function A.Effective(cfg, changes)
  if not changes or #changes == 0 then return cfg end
  local eff = {}
  for k, v in pairs(cfg) do eff[k] = v end
  eff.display = Copy(type(cfg.display) == "table" and cfg.display or {})
  for _, ch in ipairs(changes) do
    if type(ch) == "table" and type(ch.path) == "string" and ch.value ~= nil then
      local parts = {}
      for p in ch.path:gmatch("[^%.]+") do parts[#parts + 1] = tonumber(p) or p end
      if #parts > 0 then SetPath(eff.display, parts, 1, ch.value) end
    end
  end
  return eff
end

function Aura:Effective()
  if not self.eff then self.eff = A.Effective(self.cfg, self.changes) end
  return self.eff
end
