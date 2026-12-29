local LP = LuaPad
local A = LP.Aura
local Aura = LP.Aura.Instance
local Pool = LP.Aura.Pool

function Aura:CloneEntries()
  local keys = {}
  for key, c in pairs(self.cloneMap) do
    if c.region and c.shown and not c.homeless then keys[#keys + 1] = key end
  end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local out = {}
  for i, key in ipairs(keys) do
    local c = self.cloneMap[key]
    out[i] = { region = c.region, state = c:Info(), key = key }
  end
  if self:Arranged() and A.Group.Limit then out = A.Group.Limit(out, (self.cfg.display or {}).clones, true) end
  return out
end

local function SameState(a, b)
  if a == b then return true end
  if type(a) ~= "table" or type(b) ~= "table" then return false end
  for k, v in pairs(a) do
    if b[k] ~= v then return false end
  end
  for k in pairs(b) do
    if a[k] == nil then return false end
  end
  return true
end

function Aura:SyncClones()
  local n = Aura.InfoIndex(self.cfg)
  local main = self.states[n] or {}
  local want = self.shown and type(main.clones) == "table" and main.clones or {}
  local changed = false
  for key, c in pairs(self.cloneMap) do
    if want[key] == nil then
      self.cloneMap[key] = nil
      self:DropClone(c)
      changed = true
    end
  end
  for key, st in pairs(want) do
    local c = self.cloneMap[key]
    local same = c ~= nil and SameState(c.sample, st)
    for i, x in pairs(self.states) do
      if not same then break end
      same = i == n or c.states[i] == x
    end
    if not same then
      local states = {}
      for i, x in pairs(self.states) do states[i] = x end
      states[n] = st
      if c then
        c.states, c.sample = states, st
        c:Refresh()
      else
        c = self:NewClone(key)
        c.states, c.sample = states, st
        self.cloneMap[key] = c
        c:Appear()
        changed = true
      end
    elseif self.timeConds or self.conds[1] then
      c:Refresh()
    end
  end
  self:LayoutClones()
  if changed then Aura.GroupChanged(self) end
end

function Aura:DropClone(c)
  self.dying[c] = true
  c:Vanish(function()
    self.dying[c] = nil
    if c.region then
      Pool.ReleaseRegion(c.region)
      c.region = nil
    end
  end)
end
