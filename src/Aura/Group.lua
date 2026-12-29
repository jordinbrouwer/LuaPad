local LP = LuaPad
local Num = LP.Util.Num
local Secret = LP.Util.Secret
local A = LP.Aura or {}
LP.Aura = A
local Group = {}
A.Group = Group

Group.DEFAULTS = { grow = "DOWN", space = 2, columns = 4, radius = 60, sort = "none", sortBy = "remaining",
  limit = 0, stagger = 0, animate = true }
local DEFAULTS = Group.DEFAULTS
local SLIDE = 0.2
local RESORT = 0.5

local function Get(s, key)
  local v
  if type(s) == "table" then v = s[key] end
  if v == nil then return DEFAULTS[key] end
  return v
end

-- Midnight hides some values in combat; those can't be compared.

local function SortKey(st, by, now)
  st = type(st) == "table" and st or {}
  local v
  if by == "name" then
    v = st.name
    return (type(v) == "string" and not Secret(v)) and v:lower() or ""
  elseif by == "stacks" then
    v = st.stacks
    return (not Secret(v) and Num(v, 0)) or 0
  end
  v = st.expires
  if Secret(v) then return math.huge end
  v = Num(v, 0)
  return v > 0 and v - now or math.huge
end

local function Sort(list, settings)
  local order = Get(settings, "sort")
  if order ~= "asc" and order ~= "desc" then return end
  local by, now = Get(settings, "sortBy"), GetTime()
  for _, item in ipairs(list) do item.k = SortKey(item.e.state, by, now) end
  -- table.sort isn't stable: the list order breaks ties.
  table.sort(list, function(a, b)
    if a.k == b.k then return a.i < b.i end
    if order == "asc" then return a.k < b.k end
    return a.k > b.k
  end)
end

local function Size(r)
  local s = Num(r:GetScale(), 1)
  return Num(r:GetWidth(), 0) * s, Num(r:GetHeight(), 0) * s
end

local function Offsets(regions, settings)
  local grow, space, n = Get(settings, "grow"), Num(Get(settings, "space"), 2), #regions
  local out = {}
  if grow == "CIRCLE" then
    local radius = Num(Get(settings, "radius"), 60)
    for i = 1, n do
      local a = (i - 1) / n * 2 * math.pi
      out[i] = { radius * math.sin(a), radius * math.cos(a) }
    end
  elseif grow == "GRID" then
    local cols = math.max(1, math.floor(Num(Get(settings, "columns"), 4)))
    local cw, ch = 0, 0
    for _, r in ipairs(regions) do
      local w, h = Size(r)
      cw, ch = math.max(cw, w), math.max(ch, h)
    end
    for i = 1, n do
      local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
      out[i] = { col * (cw + space), -row * (ch + space) }
    end
  else
    local horizontal = grow == "LEFT" or grow == "RIGHT" or grow == "HCENTER"
    local dir = (grow == "LEFT" or grow == "DOWN" or grow == "VCENTER") and -1 or 1
    local stagger = Num(Get(settings, "stagger"), 0)
    local pos, prev = 0, 0
    for i, r in ipairs(regions) do
      local w, h = Size(r)
      local size = horizontal and w or h
      if i > 1 then pos = pos + prev / 2 + space + size / 2 end
      prev = size
      local along, across = pos * dir, (i - 1) * stagger
      out[i] = horizontal and { along, across } or { across, along }
    end
    if grow == "HCENTER" or grow == "VCENTER" then
      local shift = pos * dir / 2
      for _, o in ipairs(out) do
        if grow == "HCENTER" then o[1] = o[1] - shift else o[2] = o[2] - shift end
      end
    end
  end
  return out
end

local driver = CreateFrame("Frame")
local moving = {}
local Wake

local function SetAt(r, frame, point, x, y)
  local s = Num(r:GetScale(), 1)
  if s <= 0 then s = 1 end
  r:ClearAllPoints()
  r:SetPoint("CENTER", frame, point, x / s, y / s)
end

local function Move(r, frame, point, x, y, animate)
  local at, m = r.lpGroupAt, moving[r]
  r.lpGroupAt = { frame = frame, point = point, x = x, y = y }
  local same = at and at.frame == frame and at.point == point
  if same and at.x == x and at.y == y then
    if not m then SetAt(r, frame, point, x, y) end
    return
  end
  if animate and same then
    local fx, fy = at.x, at.y
    if m then fx, fy = m.x, m.y end
    moving[r] = { frame = frame, point = point, fromX = fx, fromY = fy, toX = x, toY = y, t = 0, x = fx, y = fy }
    Wake()
  else
    moving[r] = nil
    SetAt(r, frame, point, x, y)
  end
end

local function Slide(elapsed)
  for r, m in pairs(moving) do
    m.t = m.t + elapsed / SLIDE
    if m.t >= 1 then
      moving[r] = nil
      SetAt(r, m.frame, m.point, m.toX, m.toY)
    else
      local p = 1 - (1 - m.t) * (1 - m.t)
      m.x, m.y = m.fromX + (m.toX - m.fromX) * p, m.fromY + (m.toY - m.fromY) * p
      SetAt(r, m.frame, m.point, m.x, m.y)
    end
  end
end

function Group.Limit(entries, settings, hideOnly)
  local list = {}
  for i, e in ipairs(entries or {}) do
    if type(e) == "table" and e.region then list[#list + 1] = { e = e, i = i } end
  end
  Sort(list, settings)
  local limit, kept = math.floor(Num(Get(settings, "limit"), 0)), {}
  for i, item in ipairs(list) do
    local r = item.e.region
    if limit > 0 and i > limit then
      r.lpGroupHidden = true
      r:Hide()
    else
      if r.lpGroupHidden and not hideOnly then
        r.lpGroupHidden = nil
        r:Show()
      end
      kept[#kept + 1] = item.e
    end
  end
  return kept
end

function Group.Arrange(entries, settings, anchor)
  anchor = anchor or {}
  local frame, point = anchor.frame or UIParent, anchor.point or "CENTER"
  local ax, ay = Num(anchor.x, 0), Num(anchor.y, 0)
  local kept, placed = Group.Limit(entries, settings), {}
  for i, e in ipairs(kept) do placed[i] = e.region end
  local animate = Get(settings, "animate") and true or false
  for i, o in ipairs(Offsets(placed, settings)) do
    local e = kept[i]
    Move(placed[i], frame, point, ax + o[1] + Num(e.dx, 0), ay + o[2] + Num(e.dy, 0), animate)
  end
  return placed
end

local owned = {}
local pending, resort, since = false, false, 0

local function Release(r, stillShown)
  r.lpGroupAt, moving[r] = nil, nil
  if not stillShown[r] then
    r.lpGroupHidden = nil
    return
  end
  if r.lpGroupHidden then
    r.lpGroupHidden = nil
    r:Show()
  end
  if A.Place then
    A.Place(r)
  elseif A.Region and A.Region.Place and r.cfg then
    A.Region.Place(r, r.cfg, r.ov)
  end
end

local function Shown(id)
  local list = A.Shown and A.Shown(id)
  return type(list) == "table" and list or {}
end

local function Update()
  local now, again = {}, false
  local snippets = LuaPadDB and LuaPadDB.snippets
  if type(snippets) ~= "table" or not LP.Groups then return false end
  for _, g in ipairs(LP.Groups()) do
    local dyn = type(g.dynamic) == "table" and g.dynamic
    if dyn then
      local entries = {}
      for _, s in ipairs(snippets) do
        if s.folder == g.name and s.enabled then
          for _, e in ipairs(Shown(s.id)) do
            local r = type(e) == "table" and e.region
            if r and not now[r] then
              if not owned[r] then r.lpGroupAt = nil end
              now[r] = g
              entries[#entries + 1] = e
            end
          end
        end
      end
      Group.Arrange(entries, dyn, { frame = UIParent, point = dyn.point or "CENTER", x = Num(dyn.x, 0), y = Num(dyn.y, 0) })
      if #entries > 1 and Get(dyn, "sort") ~= "none" and Get(dyn, "sortBy") == "remaining" then again = true end
    end
  end
  local stillShown
  for r in pairs(owned) do
    if not now[r] then
      if not stillShown then
        stillShown = {}
        for _, s in ipairs(snippets) do
          for _, e in ipairs(Shown(s.id)) do
            if type(e) == "table" and e.region then stillShown[e.region] = true end
          end
        end
      end
      Release(r, stillShown)
    end
  end
  owned = now
  return again
end

local function Tick(_, elapsed)
  if pending then
    pending, since = false, 0
    resort = Update()
  elseif resort then
    since = since + elapsed
    if since >= RESORT then
      since = 0
      resort = Update()
    end
  end
  Slide(elapsed)
  if not pending and not resort and next(moving) == nil then driver:SetScript("OnUpdate", nil) end
end

function Wake()
  driver:SetScript("OnUpdate", Tick)
end

function Group.Changed(owner)
  pending = true
  Wake()
end

function Group.Owns(region)
  return region ~= nil and owned[region] ~= nil
end

function Group.Forget(region)
  moving[region], owned[region] = nil, nil
  region.lpGroupAt, region.lpGroupHidden = nil, nil
end
