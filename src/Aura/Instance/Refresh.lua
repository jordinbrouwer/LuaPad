local LP = LuaPad
local B = LP.Builder
local Num = LP.Util.Num
local Region = LP.Aura.Region
local Aura = LP.Aura.Instance
local Play = LP.Aura.Anim.Play

function Aura:UsesTime()
  if B.ConditionNeeds(self.conds).time then return true end
  local main = self.cfg.anim and self.cfg.anim.main
  return main and main.preset ~= "none" and Num(main.onlyWhen, 0) > 0 or false
end

function Aura:UpdateMain(info)
  local r = self.region
  if not r then return end
  local main = self.cfg.anim and self.cfg.anim.main or {}
  local preset = main.preset or "none"
  local want = self.shown and preset ~= "none" and not self.ghost and (not info.game or info.under)
  local only = Num(main.onlyWhen, 0)
  if want and only > 0 then
    local left = Region.Remaining(info)
    want = left ~= nil and left <= only
  end
  local key = want and (preset .. ":" .. Num(main.speed, 1)) or nil
  if key == self.mainKey then return end
  if self.mainGroup then self.mainGroup:Stop() end
  self.mainKey, self.mainGroup = key, nil
  if want then
    local base = 1 / math.max(0.05, Num(main.speed, 1))
    self.mainGroup = Play(r, "main", preset, base, main)
  end
end

function Aura:Tick()
  local now = GetTime()
  local s = self.sample
  if s and s.loop and s.expires and s.expires <= now then s.expires = now + s.loop end
  if self.timeConds then
    self:Refresh()
  else
    Region.Tick(self.region)
    self:UpdateMain(self:Info())
  end
end

local function Counting(self, info)
  if info.dur or Region.Remaining(info) ~= nil then return true end
  for _, st in pairs(self.states) do
    if st.dur or Region.Remaining(st) ~= nil then return true end
  end
  return false
end

function Aura:UpdateTicking(info)
  local r = self.region
  local uses = self.timeConds or (r and Region.Ticks(self:Effective()))
  local want = self.shown and uses and Counting(self, info) and (self.timeConds and "timer" or "frame") or false
  if want == (self.ticking or false) then return end
  self.ticking = want
  if self.tickTimer then self.tickTimer:Cancel() end
  self.tickTimer = false
  if r then r:SetScript("OnUpdate", nil) end
  if not want then return end
  local every = Region.Fast(self.cfg) and 0.03 or 0.1
  if want == "timer" then
    self.tickTimer = C_Timer.NewTicker(every, function() self:Tick() end)
    return
  end
  local acc = 0
  r:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < every then return end
    acc = 0
    self:Tick()
  end)
end

function Aura:Refresh()
  if self.cloning and not self.parent then return self:SyncClones() end
  local info = self:Info()
  local changes, key = self:Conditions()
  local r = self.region
  local relaid = key ~= self.ovKey
  if relaid then
    self.ovKey = key
    self.changes, self.eff = changes, nil
    if r then
      self:PlaceRegion()
      Region.Layout(r, self:Effective(), self.extraOv or {})
      if self.parent and self:Arranged() then self.parent:LayoutClones() end
    end
  elseif r and self.unitAnchored then
    self:PlaceRegion()
  end
  if r then Region.SetState(r, info, self.states) end
  if relaid and info.game then LP.Aura.Container.Fit(self) end
  if not self.parent then LP.Aura.Container.Show(self, r ~= nil and info.game ~= nil) end
  if r and relaid then self:FitPreview() end
  self:UpdateTicking(info)
  self:UpdateMain(info)
end
