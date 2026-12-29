local LP = LuaPad
local K = LP.Look
local F = LP.Fields
local B = LP.Builder
local R = LP.RuleState
local Parts = LP.Parts

local YES_NO = { { value = true, label = "Yes" }, { value = false, label = "No" } }

local function Dyn(parent, spec, width)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(width or 120, K.CTRL_H)
  local made, shown = {}, nil
  function f:Refresh()
    local s = spec()
    if not s then if shown then shown:Hide() end shown = nil return end
    local key = s.kind .. ":" .. tostring(s.min) .. ":" .. tostring(s.max)
    local c = made[key]
    if not c then
      c = F.Control(f, { kind = s.kind, seg = s.kind == "choice" and s.seg, select = true, width = s.width or 110,
        min = s.min, max = s.max, step = s.step, preview = s.preview,
        items = function() local now = spec() return now and (type(now.items) == "function" and now.items() or now.items) or {} end,
        get = function() local now = spec() return now and now.get() end,
        set = function(v) local now = spec() if now then now.set(v) end end })
      c:SetPoint("LEFT")
      made[key] = c
    end
    if shown and shown ~= c then shown:Hide() end
    shown = c
    c:Show()
    if c.Refresh then c:Refresh() end
    if f.room and c.Fit then c:Fit(f.room) end
    f:SetWidth(c:GetWidth())
  end
  function f:Fit(room) self.room = room self:Refresh() end
  return f
end

local function WhatItems()
  local out = {}
  local triggers = R.cfg.triggers or {}
  for i, t in ipairs(triggers) do
    for _, p in ipairs(B.CondProps(t.type)) do
      out[#out + 1] = { value = "t" .. i .. ":" .. p.value, label = (#triggers > 1 and (i .. ". ") or "") .. p.label }
    end
  end
  for _, g in ipairs(B.COND_GLOBALS) do
    if g.test then out[#out + 1] = { value = "g:" .. g.value, label = g.label } end
  end
  return out
end

local function WhatOf(ch)
  local src = B.CheckSource(ch)
  if src == "global" then return "g:" .. tostring(B.CheckGlobal(ch)) end
  if src == "trigger" then return "t" .. (tonumber(ch.trigger) or 1) .. ":" .. tostring(ch.prop) end
end

local function PropOf(ch)
  local t = R.cfg.triggers and R.cfg.triggers[tonumber(ch.trigger) or 1]
  return B.CondProp(t and t.type, ch.prop)
end

function Parts.CheckControl(root)
  return function(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(330, K.CTRL_H)
    f.tall = true
    local what = K.Select(f, WhatItems, function() local ch = root() return ch and WhatOf(ch) end, function(v)
      local ch = root()
      if not ch then return end
      for k in pairs(ch) do ch[k] = nil end
      local g = v:match("^g:(.+)$")
      if g then
        ch.source, ch.global, ch.value = "global", g, true
      else
        local i, prop = v:match("^t(%d+):(.+)$")
        ch.trigger, ch.prop = tonumber(i), prop
        local p = PropOf(ch)
        if p and p.type == "number" then ch.op, ch.value = "<", 5
        elseif p and p.type == "bool" then ch.value = true
        else ch.op, ch.value = "==", p and p.items and (type(p.items) == "function" and p.items() or p.items)[1] and (type(p.items) == "function" and p.items() or p.items)[1].value or "" end
      end
      F.changed()
    end, 130)
    what:SetPoint("TOPLEFT")
    local op = Dyn(f, function()
      local ch = root()
      if not ch or B.CheckSource(ch) ~= "trigger" then return nil end
      local p = PropOf(ch)
      if not p or p.type == "bool" then return nil end
      return { kind = "choice", items = B.OpsFor(p.type), get = function() return ch.op or "==" end,
        set = function(v) ch.op = v F.changed() end, width = 90 }
    end)
    local value = Dyn(f, function()
      local ch = root()
      if not ch then return nil end
      local src = B.CheckSource(ch)
      if src == "global" then
        return { kind = "choice", seg = true, items = YES_NO, get = function() return ch.value ~= false end, set = function(v) ch.value = v F.changed() end }
      end
      if src ~= "trigger" then return nil end
      local p = PropOf(ch)
      if not p or p.type == "bool" then
        return { kind = "choice", seg = true, items = YES_NO, get = function() return ch.value ~= false end, set = function(v) ch.value = v F.changed() end }
      end
      if p.type == "number" then
        return { kind = "number", width = 56, get = function() return ch.value end, set = function(v) ch.value = v F.changed() end }
      end
      if p.items then
        return { kind = "choice", items = p.items, width = 110, get = function() return ch.value end, set = function(v) ch.value = v F.changed() end }
      end
      return { kind = "text", width = 110, get = function() return ch.value end, set = function(v) ch.value = v F.changed() end }
    end)
    function f:Refresh()
      local ch = root()
      local src = ch and B.CheckSource(ch)
      what:SetShown(src == "trigger" or src == "global")
      what:Refresh()
      op:Refresh()
      value:Refresh()
      local opShown = op:GetWidth() > 1 and src == "trigger" and PropOf(ch) and PropOf(ch).type ~= "bool"
      op:SetShown(opShown and true or false)
      local room = self.room or 330
      local rest = (opShown and op:GetWidth() + 6 or 0) + value:GetWidth()
      local two = what:GetWidth() + 6 + rest > room
      op:ClearAllPoints()
      value:ClearAllPoints()
      local y = two and -(K.CTRL_H + 5) or 0
      local x = two and 0 or what:GetWidth() + 6
      if opShown then op:SetPoint("TOPLEFT", x, y) x = x + op:GetWidth() + 6 end
      value:SetPoint("TOPLEFT", x, y)
      self:SetSize(room, two and 2 * K.CTRL_H + 5 or K.CTRL_H)
    end
    function f:Fit(room) self.room = room what:Fit(room) self:Refresh() end
    f:Refresh()
    return f
  end
end

function Parts.ChangeControl(root, onlyValue)
  return function(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(330, K.CTRL_H)
    local what = K.Select(f, function() return B.ConditionChanges(R.cfg) end, function() local ch = root() return ch and ch.path end, function(v)
      local ch = root()
      if not ch then return end
      local new = B.NewChange(v)
      ch.path, ch.value = new.path, new.value
      F.changed()
    end, 150)
    what:SetPoint("LEFT")
    local value = Dyn(f, function()
      local ch = root()
      local def = ch and B.ChangeDef(ch.path)
      if not def then return nil end
      local kind = def.type == "slider" and "slider" or def.type == "color" and "color" or def.type == "number" and "number"
        or def.type == "choice" and "choice" or def.type == "bool" and "choice" or "text"
      local items = def.type == "bool" and YES_NO or (def.items and function() local v = B[def.items] return type(v) == "function" and v() or v end)
      local sounds = def.items == "SOUNDS" or def.items == "DONE_SOUNDS"
      return { kind = kind, seg = def.type == "bool", items = items, min = def.min, max = def.max, step = def.step, width = 90,
        preview = sounds and LP.Look.PreviewSound or nil,
        get = function() return ch.value end, set = function(v) ch.value = v F.changed() end }
    end)
    if onlyValue then what:Hide() value:SetPoint("LEFT") else value:SetPoint("LEFT", what, "RIGHT", 8, 0) end
    function f:Refresh() if not onlyValue then what:Refresh() end value:Refresh() end
    function f:Fit(room)
      if onlyValue then value:Fit(room) else
        what:Fit(math.max(90, math.min(170, room - 98)))
        value:Fit(room - what:GetWidth() - 8)
      end
      self:SetWidth(room)
    end
    f:Refresh()
    return f
  end
end
