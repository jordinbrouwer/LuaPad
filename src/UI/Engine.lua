local LP = LuaPad
local K = LP.Look
local W = LP.Screen
local UI = {}
LP.UI = UI

-- A component is a table that says what is there. A function in it is asked again on every refresh, with (item, i) of its row in an Each.
-- Every component can have: show, tip, w, h, gap (room before it), x, grow (takes the room that is left) and ref(frame).
-- make(parent, p, el) gives the frame, draw(el, p, frame) fills it, fit(el, p, frame, w) gives how high it is when it is w wide.
local kinds = {}
function UI.Define(name, make, draw, fit)
  kinds[name] = { make = make, draw = draw, fit = fit }
  UI[name] = function(p) p.kind = name return p end
end

local El = {}
El.__index = El
function El:Get(v)
  if type(v) == "function" then return v(self.row.item, self.row.i, self.frame) end
  return v
end

local root, busy
local function Draw(el)
  if busy then return end
  root, busy = el, true
  local ok, err = pcall(el.Refresh, el)
  busy = false
  if not ok then error(err, 0) end
end
function UI.Refresh() if root and root.frame:IsVisible() then Draw(root) end end

-- What someone does changes something, so the page is drawn again after it.
function El:Does(fn)
  return fn and function(frame, ...)
    fn(self.row.item, self.row.i, frame, ...)
    UI.Refresh()
  end
end

function El:Shown()
  self.on = self.p.show == nil or self:Get(self.p.show) and true or false
  self.frame:SetShown(self.on)
  return self.on
end
function El:Draw() if self.on and self.draw then self:draw(self.p, self.frame) end end
function El:Refresh() self:Shown() self:Draw() end

function El:Fit(w)
  if not self.fit then return self.frame:GetHeight() end
  local h = self:Get(self.p.h) or self:fit(self.p, self.frame, w - (self.p.x or 0))
  self.frame:SetHeight(h)
  return h
end

function UI.Mount(parent, p, row)
  local kind = kinds[p.kind]
  local el = setmetatable({ p = p, row = row, draw = kind.draw, fit = kind.fit }, El)
  local frame = kind.make(parent, p, el)
  el.frame = frame
  if p.w then frame:SetWidth(p.w) end
  if p.h then frame:SetHeight(el:Get(p.h)) end
  if p.tip and p.kind ~= "Icon" then K.Tip(frame, function() return el:Get(p.tip) end) end
  if p.ref then p.ref(frame) end
  return el
end

function El:MountKids()
  self.kids = {}
  for i, p in ipairs(self.p) do self.kids[i] = UI.Mount(self.box or self.frame, p, self.row) end
end

local ROW = { from = { "LEFT" }, to = { "RIGHT" }, x = 1, y = 0 }
local TOP = { from = { "TOPLEFT" }, to = { "TOPRIGHT" }, x = 1, y = 0 }
local TALL = { from = { "TOPLEFT", "BOTTOMLEFT" }, to = { "TOPRIGHT", "BOTTOMRIGHT" }, x = 1, y = 0 }
local COL = { from = { "TOPLEFT", "TOPRIGHT" }, to = { "BOTTOMLEFT", "BOTTOMRIGHT" }, x = 0, y = -1 }

-- The room between a component and the one before it.
local function Gap(el, kid) return kid:Get(kid.p.gap) or el.p.space or 0 end

-- Puts one side of a component against the one before it, or against the edge of the box when there is none.
local function Against(axis, el, side, box, other, room, down)
  local mine, dir = axis[side], side == "from" and 1 or -1
  local theirs = other and axis[side == "from" and "to" or "from"] or mine
  local x = (el.p.x or 0) - (axis == COL and other and other.p.x or 0)
  for n = 1, el.natural and axis == COL and 1 or #mine do
    el.frame:SetPoint(mine[n], other and other.frame or box, theirs[n], (mine[n]:find("LEFT") and x or 0) + axis.x * room * dir, axis.y * room * dir - (other and 0 or down or 0))
  end
end

-- What comes before the one that grows starts at the front, what comes after it at the end.
-- The one that grows is drawn last: it has its size only when the rest has its place.
local function Place(el, axis)
  local box, p, on, grow = el.box or el.frame, el.p, {}, nil
  for _, kid in ipairs(el.kids) do
    if kid:Shown() then
      on[#on + 1] = kid
      if kid.p.grow then grow = #on else kid:Draw() end
      kid.frame:ClearAllPoints()
    end
  end
  el.shown = on
  for i = 1, grow or #on do
    Against(axis, on[i], "from", box, on[i - 1], i > 1 and Gap(el, on[i]) or p.pad or 0, p.top)
  end
  for i = #on, grow or #on + 1, -1 do
    Against(axis, on[i], "to", box, on[i + 1], on[i + 1] and Gap(el, on[i + 1]) or p.padEnd or 0, p.top)
  end
  if grow then on[grow]:Draw() end
end

function UI.PlaceRow(el, p) Place(el, p.tall and TALL or p.top and TOP or ROW) end
function UI.PlaceCol(el) Place(el, COL) end

function UI.FitCol(el, p, _, w)
  local h = (p.pad or 0) + (p.padEnd or 0)
  for i, kid in ipairs(el.shown) do h = h + (i > 1 and Gap(el, kid) or 0) + kid:Fit(w) end
  return h
end

-- A row that hangs from its top gets as high as what is in it.
function UI.FitRow(el, p, frame, w)
  if not p.top then return frame:GetHeight() end
  local room, tall, grow = w - (p.pad or 0) - (p.padEnd or 0), 0, nil
  for i, kid in ipairs(el.shown) do
    if i > 1 then room = room - Gap(el, kid) end
    if kid.p.grow then grow = kid else room = room - kid.frame:GetWidth() end
  end
  if grow then tall = grow:Fit(room) end
  return math.max(p.least or 0, math.ceil(tall) + 2 * p.top)
end

-- A page of the window. page: title, back(), backShow, headEnd (in the corner next to the title), headH, alone, mode, enter(arg), rename.
function UI.Page(name, page)
  local el, back, title, corner
  local function Layout() Draw(el) end
  W.Register(name, {
    alone = page.alone,
    mode = page.mode and function() return page.mode end,
    Build = function(frame)
      local body = CreateFrame("Frame", nil, frame)
      body:SetPoint("TOPLEFT", 0, page.title and -(page.headH or 40) or 0) body:SetPoint("BOTTOMRIGHT")
      if page.title then
        title = W.Title(frame, type(page.title) == "string" and page.title or "")
        back = W.BackButton(frame, page.back, title)
      else
        K.OnEscape(frame, page.back)
      end
      page.kind = "Col"
      el = UI.Mount(body, page, {})
      el.frame:SetAllPoints()
      el.Refresh = function(self)
        if type(page.title) == "function" then title:SetText(page.title()) end
        if page.backShow then back:Put(page.backShow()) end
        if corner then corner:Refresh() end
        El.Refresh(self)
      end
      if page.headEnd then
        table.insert(page.headEnd, 1, UI.Space { grow = true })
        page.headEnd.h = page.headEnd.h or 26
        corner = UI.Mount(frame, UI.Row(page.headEnd), el.row)
        corner.frame:SetPoint("TOPLEFT") corner.frame:SetPoint("TOPRIGHT", -K.HEAD_R, 0)
      end
    end,
    Show = page.enter,
    Hide = page.leave,
    Layout = Layout,
    Refresh = Layout,
    Rename = page.rename,
  })
end
