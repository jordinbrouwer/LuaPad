local LP = LuaPad
local A = LP.Aura
local Num = LP.Util.Num
local Secret = LP.Util.Secret
local Region = LP.Aura.Region
local Triggers = LP.Aura.Triggers
local Aura = LP.Aura.Instance

local running = {}
A.hushed = {}
local TEST_SECONDS = 6

local function Sample(cfg, seconds, loop)
  local t = cfg.triggers and cfg.triggers[math.floor(Num(cfg.infoFrom, 1))] or {}
  local name, icon
  if t.type == "aura" then
    local first = Triggers.List(t.names)[1]
    name, icon = Triggers.SpellInfo(first)
    name = name or (type(first) == "string" and first or nil)
  elseif t.type == "cooldown" or t.type == "cdm" then
    name, icon = Triggers.SpellInfo(tonumber(t.spell) or t.spell)
  elseif t.type == "item" then
    name, icon = Triggers.ItemInfo(t.item)
  elseif t.type == "cast" then
    name, icon = Triggers.SpellInfo(Triggers.List(t.spells)[1])
  end
  local def = LP.Builder.Find(LP.Builder.TRIGGER_TYPES, t.type)
  return { active = true, name = name or (def and def.label) or "Snippet", icon = icon, stacks = 3,
    expires = GetTime() + seconds, duration = math.max(seconds, 20), value = 65, max = 100, percent = 65, loop = loop }
end

local function SampleClones(cfg, s)
  local t = cfg.triggers and cfg.triggers[Aura.InfoIndex(cfg)]
  if not Triggers.CanClone(t) then return end
  local units = { "player", "party1", "party2" }
  s.clones = {}
  for i, unit in ipairs(units) do
    local c = {}
    for k, v in pairs(s) do c[k] = v end
    local ok, name = pcall(UnitName, unit)
    c.clones, c.stacks, c.unit = nil, i, unit
    c.unitName = ok and type(name) == "string" and not Secret(name) and name or unit
    if c.expires then c.expires = c.expires - (i - 1) * 2 end
    s.clones[i] = c
  end
end

function A.Start(owner, cfg, env)
  if type(cfg) ~= "table" then error("Aura(cfg): cfg must be a table", 3) end
  local a = Aura.New(owner, cfg, env, "live")
  running[owner] = running[owner] or {}
  table.insert(running[owner], a)
  a.timeConds = a:UsesTime()
  Aura.MakeRegion(a)
  a:Listen()
  a:RunActions(cfg.actions and cfg.actions.init, a:Info(), "init")
  a:Evaluate()
  return a
end

function A.Stop(owner)
  local list = running[owner]
  if not list then return end
  running[owner] = nil
  for _, a in ipairs(list) do
    if a.mode == "live" and not a.stopped then a:SetLoaded(false) end
    a:Destroy()
  end
end

function A.Reload()
  for _, list in pairs(running) do
    for _, a in ipairs(list) do
      if a.mode == "live" and not a.stopped then
        a:Reread()
        a:Evaluate()
      end
    end
  end
end

-- Plays a snippet once with made-up values. Gives the seconds it takes.
function A.Test(cfg, owner)
  A.Stop(owner)
  local a = Aura.New(owner, cfg, nil, "test")
  running[owner] = { a }
  a.timeConds = a:UsesTime()
  local seconds = cfg.kind == "none" and not (cfg.actions and #(cfg.actions.hide or {}) > 0) and 2 or TEST_SECONDS
  local s = Sample(cfg, seconds)
  s.duration = seconds
  SampleClones(cfg, s)
  for i in ipairs(cfg.triggers or {}) do a.states[i] = s end
  Aura.MakeRegion(a)
  a.forced = true
  a:Evaluate()
  a.endTimer = C_Timer.NewTimer(seconds, function()
    a.forced = false
    a:Evaluate()
  end)
  return seconds
end

function A.TestAction(cfg, a)
  if type(a) ~= "table" then return end
  cfg = type(cfg) == "table" and cfg or {}
  if a.type == "timer" then LP.Fx.HideTimers("test") end
  local t = Aura.New("test", cfg, nil, "test")
  local s = Sample(cfg, TEST_SECONDS)
  for i in ipairs(cfg.triggers or {}) do t.states[i] = s end
  t:RunActions({ a }, s, "show")
  C_Timer.After(3, function() t:Destroy() end)
end

-- The words of an action as they read with made-up values, for the preview.
function A.SampleText(cfg, text)
  text = tostring(text or "")
  if not text:find("%", 1, true) then return text end
  local t, s = Aura.New("test", cfg, nil, "test"), Sample(cfg, TEST_SECONDS)
  for i in ipairs(cfg.triggers or {}) do t.states[i] = s end
  text = t:Expand(text, s)
  t:Destroy()
  return text
end

local previews = setmetatable({}, { __mode = "k" })

function A.Preview(parent, cfg, phase, forceCond, pretend)
  local p = previews[parent]
  if not p then
    p = { note = LP.Look.Text(parent, nil, "body", LP.Look.C.dim) }
    p.note:SetPoint("LEFT", 4, 0) p.note:SetPoint("RIGHT", -4, 0)
    p.note:SetJustifyH("CENTER")
    p.note:SetWordWrap(true)
    p.note:SetText("This snippet shows nothing. It only does what is under \"Also do\".")
    previews[parent] = p
    parent:HookScript("OnHide", function()
      local a = p.aura
      if not a then return end
      local list = { a }
      for _, c in pairs(a.cloneMap or {}) do list[#list + 1] = c end
      p.hushed = {}
      for _, x in ipairs(list) do
        if x.tickTimer then
          x.tickTimer:Cancel()
          x.tickTimer, x.ticking = false, false
          p.hushed[#p.hushed + 1] = x
        end
      end
    end)
    parent:HookScript("OnShow", function()
      for _, x in ipairs(p.hushed or {}) do
        if not x.stopped then x:UpdateTicking(x:Info()) end
      end
      p.hushed = nil
    end)
  end
  p.hushed = nil
  if p.aura then p.aura:Destroy() end
  local a = Aura.New("preview", cfg, nil, "preview")
  p.aura = a
  a.forceCond = tonumber(forceCond)
  a.timeConds = a:UsesTime()
  local ending = phase == "ending"
  local s = Sample(cfg, ending and 3 or 14, ending and 3 or 14)
  if p.phase == phase and p.sample and p.sample.expires then s.expires = p.sample.expires end
  if phase == "off" then
    s.active, s.expires, s.loop = false, nil, nil
    a.ghost = true
    a.extraOv = { alpha = 0.3, desaturate = true, glow = false }
  end
  if type(pretend) == "table" and phase ~= "off" then
    for k, v in pairs(pretend) do
      if k == "remaining" then s.expires = GetTime() + v s.duration = math.max(s.duration or 0, v) else s[k] = v end
    end
  end
  p.phase, p.sample = phase, s
  SampleClones(cfg, s)
  for i in ipairs(cfg.triggers or {}) do a.states[i] = s end
  a.sample = s
  p.note:SetShown(cfg.kind == "none")
  Aura.MakeRegion(a, parent)
  a.forced = true
  a:Evaluate()
  return a.cloning and a.fitK or a:FitPreview()
end

local samples, units = {}, {}

local function Faded(cfg, alpha)
  return alpha < 1 and { alpha = alpha * Num(cfg.display and cfg.display.alpha, 1) } or nil
end

local function PlaceSample(cfg, alpha, change)
  local a = Aura.New("edit", cfg, nil, "edit")
  a.extraOv, a.forceCond = Faded(cfg, alpha), change
  a.timeConds = a:UsesTime()
  local s = Sample(cfg, 14, 14)
  SampleClones(cfg, s)
  local unit
  if a.unitAnchored then
    unit = a:Unit(s)
    if a.cloning or Triggers.MULTI[unit] then unit = "player" end
    s.unit = s.unit or unit
  end
  for i in ipairs(cfg.triggers or {}) do a.states[i] = s end
  a.sample = s
  Aura.MakeRegion(a)
  a.forced = true
  a:Evaluate()
  return a, unit
end

-- The real one leaves the screen while you see its sample.
function A.Hush(id, on)
  if (A.hushed[id] or false) == on then return end
  A.hushed[id] = on or nil
  for _, a in ipairs(running[id] or {}) do
    if a.region and a.shown then a.region:SetShown(a:OnScreen()) end
    for _, c in pairs(a.cloneMap) do
      if c.region and c.shown then c.region:SetShown(c:OnScreen()) end
    end
  end
end

-- Puts a snippet on its place on the screen with made-up values. change: the one of its changes to show.
function A.ShowSample(id, cfg, alpha, change)
  if samples[id] then samples[id]:Destroy() end
  samples[id], units[id] = nil, nil
  if cfg and cfg.kind ~= "none" then samples[id], units[id] = PlaceSample(cfg, alpha, change) end
end

function A.FadeSample(id, alpha)
  local a = samples[id]
  if not a then return end
  a.extraOv, a.ovKey = Faded(a.cfg, alpha), nil
  for _, c in pairs(a.cloneMap) do c.ovKey = nil c:Refresh() end
  a:Refresh()
end

function A.MoveSample(id) if samples[id] then samples[id]:Place() end end
function A.SampleUnit(id) return units[id] end

local function Entries(list)
  local out = {}
  for i, a in ipairs(list) do
    if a.shown and not a.stopped then
      if a.cloning then
        for _, e in ipairs(a:CloneEntries()) do out[#out + 1] = e end
      elseif a.region and not a.homeless then
        out[#out + 1] = { region = a.region, state = a:Info(), key = i }
      end
    end
  end
  return out
end

function A.IsPaused(owner)
  for _, a in ipairs(running[owner] or {}) do
    for _, st in pairs(a.loaded and not a.shown and a.states or {}) do
      if st.blind and not st.game then return true end
    end
  end
  return false
end

function A.ByGame(owner)
  for _, a in ipairs(running[owner] or {}) do
    if a.shown and a:Info().game then return true end
  end
  return false
end

function A.Shown(owner) return Entries(running[owner] or {}) end

function A.SampleRegions(id)
  local out = {}
  for _, e in ipairs(samples[id] and Entries({ samples[id] }) or {}) do out[#out + 1] = e.region end
  return out
end

function A.Place(r)
  local o = type(r) == "table" and r.lpOwner
  if not o then return end
  C_Timer.After(0, function()
    if r.lpOwner ~= o or o.stopped then return end
    if o.parent then o.parent:Place() else o:Place() end
  end)
end

local watch = CreateFrame("Frame")
for _, ev in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "ADDON_LOADED" }) do
  pcall(watch.RegisterEvent, watch, ev) -- old Classic has no nameplate events
end

local pending, roster = false, false
watch:SetScript("OnEvent", function(_, event)
  if event ~= "NAME_PLATE_UNIT_ADDED" and event ~= "NAME_PLATE_UNIT_REMOVED" then roster = true end
  if pending then return end
  pending = true
  C_Timer.After(0.2, function()
    pending = false
    if roster then Region.ForgetUnitFrames() end
    roster = false
    local function Again(a)
      if a.unitAnchored and a.shown and not a.stopped then a:Place() end
    end
    for _, list in pairs(running) do
      for _, a in ipairs(list) do Again(a) end
    end
    for _, a in pairs(samples) do Again(a) end
  end)
end)
