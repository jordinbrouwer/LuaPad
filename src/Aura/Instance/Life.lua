local LP = LuaPad
local Num = LP.Util.Num
local Region = LP.Aura.Region
local Load = LP.Aura.Load
local Aura = LP.Aura.Instance
local Pool = LP.Aura.Pool

local Play = LP.Aura.Anim.Play
local Container = LP.Aura.Container

-- While you edit, a sample takes the place of the real one.
function Aura:OnScreen() return not self.homeless and not LP.Aura.hushed[self.owner] end

-- A text that goes away before the icon does. After a reload it was already there, so then it stays away.
function Aura:TimeTexts(r)
  r.since = nil
  if self.mode ~= "live" and self.mode ~= "test" then return end
  local since = self.muted and 0 or GetTime()
  r.since = since
  for _, el in ipairs(self.cfg.display and self.cfg.display.texts or {}) do
    local seconds = Num(el.seconds, 0)
    if seconds > 0 and since > 0 then
      C_Timer.After(seconds, function() if r.since == since and r.lpOwner == self then Region.EndTexts(r) end end)
    end
  end
end

function Aura:Appear()
  self.shown = true
  local r = self.region
  if r then
    if self.finishGroup then self.finishGroup:Stop() end
    self.ovKey = nil
    self:TimeTexts(r)
  end
  self:Refresh()
  if r then
    r:SetShown(self:OnScreen())
    if (self.mode == "live" or self.mode == "test") and not self.muted and not self:Info().game then
      local start = self.cfg.anim and self.cfg.anim.start or {}
      Play(r, "start", start.preset, math.max(0.01, Num(start.duration, 0.2)), start)
    end
  end
end

function Aura:EndConditions()
  for ci in pairs(self.condOn) do self:EndScope("c" .. ci) end
  self.condOn = {}
end

function Aura:Vanish(done)
  self.shown = false
  local info = self:Info()
  self:EndConditions()
  local r = self.region
  self:UpdateTicking(info)
  if r then self:UpdateMain(info) end
  if not self.parent then Container.Show(self, false) end
  local g
  if r and (self.mode == "live" or self.mode == "test") and r:IsVisible() and not self.muted and not info.game then
    local finish = self.cfg.anim and self.cfg.anim.finish or {}
    g = Play(r, "finish", finish.preset, math.max(0.01, Num(finish.duration, 0.2)), finish)
  end
  if not g then
    if r then r:Hide() end
    if done then done() end
    return
  end
  self.finishGroup = g
  g:SetScript("OnFinished", function()
    if self.finishGroup == g and not self.shown then
      r:Hide()
      if done then done() end
    end
  end)
end

-- Gated or drawn by the game: LuaPad can't know whether it is really on, so it does nothing else.
function Aura:Act(which)
  local info = self:Info()
  if which == "show" then self.gated = info.gated end
  if self.gated or info.game or self.muted then return end
  if self.before ~= nil then self.before = which == "show" end
  self:RunActions(self.cfg.actions and self.cfg.actions[which], info, which)
end

function Aura:Show()
  self:EndScope("hide")
  if self.cloning then
    self.shown = true
    self:SyncClones()
  else
    self:Appear()
    Aura.GroupChanged(self)
  end
  self:Act("show")
end

function Aura:Hide()
  self:EndScope("show")
  if self.cloning then
    self.shown = false
    self:SyncClones()
  else
    self:Vanish()
    Aura.GroupChanged(self)
  end
  self:Act("hide")
end

function Aura:WatchesAura()
  for _, t in ipairs(self.cfg.triggers or {}) do if type(t) == "table" and t.type == "aura" then return true end end
  return false
end

function Aura:SetLoaded(loaded)
  if loaded == (self.loaded or false) then return end
  self.loaded = loaded
  local actions = self.cfg.actions or {}
  if loaded then
    self:EndScope("unload")
    self:RunActions(actions.load, self:Info(), "load")
  else
    self:EndScope("load")
    self:RunActions(actions.unload, self:Info(), "unload")
  end
end

function Aura:Evaluate()
  if self.stopped then return end
  local want
  if self.forced ~= nil then
    want = self.forced
  else
    local loaded = Load.Check(self.cfg.load) and true or false
    if loaded and not self.loaded and Load.Pulling() and self:WatchesAura() then loaded = false end
    self:SetLoaded(loaded)
    want = loaded and self:Active()
  end
  local quiet, settle, before = self.quiet, self.settle, self.before
  self.quiet, self.settle, self.muted = nil, nil, quiet
  if settle then self.before = nil end
  if want and not self.shown then
    self:Show()
  elseif want then
    if quiet and self:Info().game then self:EndScope("show") end
    self:Refresh()
  elseif self.shown then
    self:Hide()
  end
  self.muted = nil
  if not settle then return end
  self.condBefore = nil
  if want ~= before then
    self:EndScope(want and "hide" or "show")
    self:Act(want and "show" or "hide")
  elseif want and not self.scopes.show then
    self:RunActions(self.cfg.actions and self.cfg.actions.show, self:Info(), "show", true)
  end
end

function Aura:Destroy()
  self.stopped = true
  for _, f in ipairs(self.frames) do Pool.ReleaseFrame(f) end
  for _, t in ipairs(self.tickers) do t:Cancel() end
  for _, t in pairs(self.timers) do t:Cancel() end
  if self.endTimer then self.endTimer:Cancel() end
  if self.tickTimer then self.tickTimer:Cancel() end
  self.tickTimer = false
  local scopes = {}
  for key in pairs(self.scopes) do scopes[#scopes + 1] = key end
  for _, key in ipairs(scopes) do self:EndScope(key) end
  self:Unglow()
  if not self.parent then Container.Release(self) end
  self.frames, self.tickers, self.timers = {}, {}, {}
  if self.region and not self.keepRegion then Pool.ReleaseRegion(self.region) end
  self.region = nil
  for c in pairs(self.dying) do self.cloneMap[c] = c end
  for _, c in pairs(self.cloneMap) do
    c.shown = false
    c:EndConditions()
    if c.tickTimer then c.tickTimer:Cancel() end
    if c.region then Pool.ReleaseRegion(c.region) end
    c.region = nil
  end
  self.cloneMap, self.dying = {}, {}
  Aura.GroupChanged(self)
end

function Aura:NewRegion(owner)
  if self.cfg.kind == "none" then return end
  local parent = self.parentFrame
  local r = Pool.TakeRegion(parent or UIParent)
  r:SetFrameStrata(parent and parent:GetFrameStrata() or "MEDIUM")
  r.lpOwner = owner
  return r
end

function Aura.MakeRegion(self, parent)
  self.parentFrame = parent
  if self.cloning then return end
  self.region = self:NewRegion(self)
  if not self.region then return end
  self:PlaceRegion()
  Region.Layout(self.region, self:Effective(), {})
end
