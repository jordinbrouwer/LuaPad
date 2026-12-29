local LP = LuaPad
local W = LP.Screen
local B = LP.Builder
local R = LP.RuleState
local A = LP.Aura

-- Your snippets on the real screen, with made-up values, while the LuaPad window is open.
local V = {}
LP.Canvas = V

local HALF = 0.5
local PHASES = { "show", "hide", "init", "load", "unload" }
local shown, floats, items = {}, {}, {}
local playing

-- The texts and timers a snippet puts on the screen besides its own icon, bar or text.
function V.Texts(cfg)
  local out = {}
  for _, phase in ipairs(PHASES) do
    for i, a in ipairs(cfg.actions and cfg.actions[phase] or {}) do
      if a.type == "text" or a.type == "timer" then out[#out + 1] = { a = a, phase = phase, i = i } end
    end
  end
  return out
end

-- Whether there is anything to see, and the text when it is only words.
function V.Sees(s)
  local cfg = s and s.mode == "simple" and s.cfg
  if type(cfg) ~= "table" then return false end
  if cfg.kind == "text" then
    local t = cfg.display and cfg.display.texts and cfg.display.texts[1]
    return true, { color = t and t.color }
  end
  if cfg.kind ~= "none" then return true end
  local texts = V.Texts(cfg)
  for _, v in ipairs(texts) do if v.a.type == "text" then return true, v.a end end
  return #texts > 0
end

local function Open() return W.currentName == "rule" and R.s or nil end

function V.Editing() return (W.currentName == "rule" or W.currentName == "lua") and LP.App.Current() or nil end

-- The snippets you put next to the one you work on. Every time you open one it starts with only that one.
local beside, besideOf = {}, nil
function V.IsOn(s)
  local now = V.Editing()
  if now ~= besideOf then beside, besideOf = {}, now end
  if now and LP.List.picked[s] then return true end
  if beside[s] == nil then return s == now end
  return beside[s]
end

function V.Toggle(s)
  beside[s] = not V.IsOn(s)
  if beside[s] then LP.App.Prepare(s) else LP.List.picked[s] = nil end
  W.RefreshList()
end

local function Clean(s)
  return B.ApplyOptions(B.EnsureCfg({ mode = "simple", cfg = s == Open() and s.cfg or LP.DeepCopy(s.cfg) }))
end

local function Draw(s, alpha)
  local e = shown[s.id]
  local open = s == Open()
  local change = open and R.open == "change" and R.openItem or nil
  if not e or e.src ~= s.cfg or e.code ~= s.code or e.change ~= change or open and e.copy and not B.Same(e.copy, s.cfg) then
    e = { s = s, cfg = Clean(s), src = s.cfg, code = s.code, change = change }
    shown[s.id] = e
    A.ShowSample(s.id, e.cfg, alpha, change)
  elseif e.alpha ~= alpha then A.FadeSample(s.id, alpha) end
  e.alpha, e.copy = alpha, open and LP.DeepCopy(s.cfg) or nil
  return e
end

local function Forget(id)
  A.ShowSample(id, nil)
  shown[id] = nil
end

local function DrawText(f, a, cfg)
  if not f.words then
    f.pic = f:CreateTexture(nil, "ARTWORK")
    f.pic:SetAllPoints()
    f.pic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.words = f:CreateFontString(nil, "OVERLAY")
    f.words:SetPoint("CENTER")
  end
  f.pic:SetShown(a.type == "timer")
  f.words:SetShown(a.type == "text")
  if a.type == "timer" then
    local size = math.max(16, math.min(128, tonumber(a.size) or 48))
    LP.Icons.Set(f.pic, LP.IconPath(a.image) or 134400)
    return size, size
  end
  local blank = strtrim(tostring(a.text or "")) == ""
  local rgb = LP.Fx.RGB(a.color)
  B.StyleText(f.words, tonumber(a.size) or LP.Setting("textSize"), a.font, a.outline)
  f.words:SetText(blank and "Your text" or A.SampleText(cfg, a.text))
  f.words:SetTextColor(rgb[1], rgb[2], rgb[3], blank and 0.5 or 1)
  return f.words:GetStringWidth(), f.words:GetStringHeight()
end

local function PlaceFloat(f)
  local a = f.v.a
  local w, h = DrawText(f, a, f.e.cfg)
  local x, y = LP.Fx.Spot(a)
  local d = f.spot
  d.x, d.y, d.width, d.height = x, y, math.max(8, w), math.max(8, h)
  f:SetSize(d.width, d.height)
  f:ClearAllPoints()
  f:SetPoint("CENTER", UIParent, "CENTER", x, y)
end

local function Float(n, e, v)
  local f = floats[n]
  if not f then
    f = CreateFrame("Frame", nil, UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetFrameLevel(20)
    f.spot = {}
    floats[n] = f
  end
  f.e, f.v = e, v
  PlaceFloat(f)
  f:SetAlpha(e.alpha)
  f:Show()
  return f
end

-- Which text or timer of the open snippet you work on. Nil is the snippet's own icon, bar or text.
local function Chosen(s)
  local phase, i = R.open == "also" and R.openPhase, R.openItem
  if R.opt then phase, i = tostring(R.optPart):match("^also:(%a+):(%d+)$") i = tonumber(i) end
  local texts = V.Texts(s.cfg)
  for _, v in ipairs(texts) do if v.phase == phase and v.i == i then return v end end
  return s.cfg.kind == "none" and texts[1] or nil
end

-- Which text with a line of its own you work on.
local function ChosenText()
  if R.opt then return R.opt == "text" and tonumber(tostring(R.optPart):match("^show:text:(%d+)$")) or nil end
  return R.open == "text" and R.openItem or nil
end

local function Pick(s, v, own)
  if s ~= Open() then
    R.open, R.opt = nil, nil
    LP.SelectSnippet(s.id)
    R.opt = nil
  end
  if own then
    if R.opt then return R.Options("text", "show:text:" .. own) end
    R.open, R.openPhase, R.openItem = "text", nil, own
    return W.current.Layout()
  end
  if R.opt then R.Options(v and "also" or "show", v and "also:" .. v.phase .. ":" .. v.i or nil) return end
  R.open, R.openPhase, R.openItem = v and "also" or "show", v and v.phase, v and v.i
  W.current.Layout()
end

local function Round(v, lo, hi) return math.max(lo, math.min(hi, math.floor(v + 0.5))) end

-- With options the sample works on a copy, so the new place and size go back to the snippet itself.
local function Keep(e)
  local from, to = e.cfg.display, e.s.cfg.display
  if from == to then return end
  for _, key in ipairs({ "x", "y", "width", "height" }) do to[key] = from[key] end
  for i, t in ipairs(from.texts or {}) do
    local mine = to.texts and to.texts[i]
    if mine then
      mine.size, mine.x = t.size, t.x
      if t.own then mine.y, mine.point, mine.relPoint, mine.loose = t.y, t.point, t.relPoint, t.loose end
    end
  end
end

local function Commit(e)
  Keep(e)
  e.s.code = B.Generate(e.s.cfg)
  e.code, e.copy = e.s.code, LP.DeepCopy(e.s.cfg)
  R.Commit()
end

local function MainTarget(e)
  if e.target then return e.target end
  local id, d = e.s.id, e.cfg.display
  local atX, atY = tonumber(d.x) or 0, tonumber(d.y) or 0
  e.target = {
    display = d, unit = A.SampleUnit(id),
    bounds = function() local r = A.SampleRegions(id)[1] if r then return A.Region.Bounds(r, true) end end,
    click = function() Pick(e.s, nil) end,
    move = function(final)
      B.ShiftLoose(d, d.x - atX, d.y - atY)
      atX, atY = d.x, d.y
      for _, r in ipairs(A.SampleRegions(id)) do
        for i, t in ipairs(d.texts or {}) do if t.own and t.loose and r.texts[i] then A.Region.MoveText(r, i, t) end end
      end
      A.MoveSample(id)
      if final then Commit(e) end
    end,
    start = function()
      local sizes = {}
      for i, t in ipairs(d.texts or {}) do sizes[i] = t.size end
      return { w = d.width, h = d.height, sizes = sizes }
    end,
    grow = function(was, kw, kh, final)
      if e.cfg.kind ~= "bar" then kw = math.max(kw, kh) kh = kw end
      LP.Parts.KeepBeside(e.cfg, function() d.width, d.height = Round(was.w * kw, 8, 1000), Round(was.h * kh, 8, 1000) end)
      if e.cfg.kind == "text" then for i, t in ipairs(d.texts or {}) do if not t.own then t.size = Round((was.sizes[i] or 12) * kw, 6, 120) end end end
      A.ShowSample(id, e.cfg, e.alpha, e.change)
      if final then Commit(e) else A.Handles.Show(e.target) end
    end,
  }
  return e.target
end

local function FloatTarget(f)
  local v, e = f.v, f.e
  local key = v.phase .. ":" .. v.i
  -- The same table for the same thing: the handle then stays as it is.
  local t = e.targets and e.targets[key]
  if not t then
    t = { display = {} }
    e.targets = e.targets or {}
    e.targets[key] = t
  end
  f.spot = t.display
  PlaceFloat(f)
  t.click = function() Pick(e.s, v) end
  t.move = function(final)
    v.a.x, v.a.y = t.display.x, t.display.y
    if v.a.type == "text" then v.a.pos = "custom" end
    PlaceFloat(f)
    if final then Commit(e) end
  end
  t.start = function() return tonumber(v.a.size) or v.a.type == "timer" and 48 or LP.Setting("textSize") end
  t.grow = function(was, kw, kh, final)
    v.a.size = v.a.type == "timer" and Round(was * math.max(kw, kh), 16, 128) or Round(was * math.max(kw, kh), 6, 120)
    PlaceFloat(f)
    if final then Commit(e) else A.Handles.Show(t) end
  end
  return t
end

local function TextTarget(e, i)
  e.own = e.own or {}
  local t = e.own[i]
  if t then t.place() return t end
  local id = e.s.id
  t = { display = {} }
  e.own[i] = t
  local function El() return e.cfg.display.texts[i] end
  -- The sample, how much bigger its units are, and its middle from the middle of the screen.
  local function Home()
    local r = A.SampleRegions(id)[1]
    local x, y
    if r then x, y = r:GetCenter() end
    if not x then return nil end
    local k = r:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return r, k, x * k - UIParent:GetWidth() / 2, y * k - UIParent:GetHeight() / 2
  end
  function t.place()
    local r, k, hx, hy = Home()
    if not r then return end
    local x, y, w, h = A.Region.TextBox(r, i)
    if not x then return end
    local d = t.display
    d.x, d.y, d.width, d.height = math.floor(hx + x * k + 0.5), math.floor(hy + y * k + 0.5), w * k, h * k
    t.x, t.y = d.x, d.y
  end
  function t.spots()
    local r, k, hx, hy = Home()
    if not r then return nil end
    local out, d = {}, t.display
    for n, s in ipairs(B.TEXT_SPOTS) do
      local x, y, dotX, dotY = A.Region.SpotAt(r, s, d.width / k, d.height / k)
      out[n] = { value = s.value, x = hx + x * k, y = hy + y * k, dotX = hx + dotX * k, dotY = hy + dotY * k,
        word = (s.word .. " " .. B.Thing(e.cfg)):gsub("^%l", string.upper) }
    end
    return out
  end
  function t.click() Pick(e.s, nil, i) end
  function t.move(final, spot)
    local r, k, hx, hy = Home()
    if not r then return end
    local el, d = El(), t.display
    if spot == "nudge" then
      el.x, el.y = (tonumber(el.x) or 0) + math.floor((d.x - t.x) / k + 0.5), (tonumber(el.y) or 0) + math.floor((d.y - t.y) / k + 0.5)
    elseif spot then B.StickText(el, spot.value)
    else B.LooseText(el, (d.x - hx) / k, (d.y - hy) / k) end
    A.Region.MoveText(r, i, el)
    t.place()
    if final then Commit(e) end
  end
  function t.start() return tonumber(El().size) or 14 end
  function t.grow(was, kw, kh, final)
    El().size = Round(was * math.max(kw, kh), 6, 120)
    A.ShowSample(id, e.cfg, e.alpha, e.change)
    t.place()
    if final then Commit(e) else A.Handles.Show(t) end
  end
  t.place()
  return t
end

-- Lets go of the icon without moving on the screen.
function V.LooseText(i)
  local e = R.s and shown[R.s.id]
  local r = e and A.SampleRegions(e.s.id)[1]
  local x, y
  if r then x, y = A.Region.TextBox(r, i) end
  B.LooseText(R.cfg.display.texts[i], x or 0, y or 0)
end

-- A frame around a text that is part of a sample, so you can point at it.
local marks = {}
local function Mark(n, fs)
  local f = marks[n] or CreateFrame("Frame", nil, UIParent)
  marks[n] = f
  f:ClearAllPoints()
  f:SetAllPoints(fs)
  f:Show()
  return f
end

-- What moves together: by its key, the snippet it is of. The one with the handle is in it too.
-- Two or more snippets in here are picked in the list as well, and the other way around.
local group = {}
local function Key(s, v, own) return s.id .. ":" .. (own and "text" .. own or v and v.phase .. v.i or "main") end

local function Target(it)
  local e = shown[it.s.id]
  if it.own then return TextTarget(e, it.own) end
  return it.v and FloatTarget(it.f) or MainTarget(e)
end

local function CommitAll(list)
  local others, open = {}, nil
  for _, e in ipairs(list) do
    local s = e.s
    if s == Open() then open = e else
      others[#others + 1] = { s = s, cfg = LP.DeepCopy(s.cfg) }
      for _, v in ipairs(V.Texts(e.cfg)) do
        local a = s.cfg.actions[v.phase][v.i]
        a.x, a.y, a.pos = v.a.x, v.a.y, v.a.pos
      end
    end
    Keep(e)
    s.code = B.Generate(s.cfg)
    e.code, e.copy = s.code, s == Open() and LP.DeepCopy(s.cfg) or nil
  end
  for _, o in ipairs(others) do if not (o.s.enabled and LP.Incomplete(o.s)) then LP.App.Save(o.s, nil, true) end end
  if open then R.Commit(false, others) end
end

-- Where something is on the screen: its middle and how far it reaches.
local function Box(it, t)
  local k = 1
  if it.own then
    local d = t.display
    return UIParent:GetWidth() / 2 + d.x, UIParent:GetHeight() / 2 + d.y, -d.width / 2, d.width / 2, d.height / 2, -d.height / 2
  end
  local r = it.f or A.SampleRegions(it.s.id)[1]
  local x, y
  if r then x, y = r:GetCenter() k = r:GetEffectiveScale() / UIParent:GetEffectiveScale() end
  if not x then return nil end
  if it.f then return x * k, y * k, -r:GetWidth() * k / 2, r:GetWidth() * k / 2, r:GetHeight() * k / 2, -r:GetHeight() * k / 2 end
  local left, right, top, bottom = A.Region.Bounds(r, true)
  return x * k, y * k, left * k, right * k, top * k, bottom * k
end

local mainItem
-- Nil when only one thing is picked. Else what moves them all, and the area they take together; x and y are the new place of the one you drag.
local function Together()
  if not (mainItem and group[Key(mainItem.s, mainItem.v, mainItem.own)]) then return nil end
  local mains, rest, es, seen, hosts, area = {}, {}, {}, {}, {}, nil
  local function Add(it)
    local t = Target(it)
    local m = { t = t, it = it, x = tonumber(t.display.x) or 0, y = tonumber(t.display.y) or 0 }
    table.insert((it.own or it.v) and rest or mains, m)
    if not (it.own or it.v) then hosts[it.s.id] = true end
    local e = shown[it.s.id]
    if not seen[e] then seen[e] = true es[#es + 1] = e end
    local cx, cy, left, right, top, bottom = Box(it, t)
    if cx then
      area = area or { left = cx + left, right = cx + right, top = cy + top, bottom = cy + bottom }
      area.left, area.right = math.min(area.left, cx + left), math.max(area.right, cx + right)
      area.top, area.bottom = math.max(area.top, cy + top), math.min(area.bottom, cy + bottom)
    end
    return m
  end
  local lead = Add(mainItem)
  for _, it in ipairs(items) do if group[Key(it.s, it.v, it.own)] then Add(it) end end
  return function(x, y, final, nudge)
    local dx, dy = x - lead.x, y - lead.y
    for _, list in ipairs({ mains, rest }) do
      for _, m in ipairs(list) do
        local it, d = m.it, m.t.display
        local sticks = it.own and hosts[it.s.id] and not shown[it.s.id].cfg.display.texts[it.own].loose
        d.x, d.y = m.x + dx, m.y + dy
        if sticks then m.t.place() else m.t.move(false, nudge and "nudge" or nil) end
      end
    end
    if final then CommitAll(es) end
  end, area, #es > 1 and #es .. " snippets" or #mains + #rest .. " things"
end

local function Clear()
  group = {}
  if next(LP.List.picked) == nil then return end
  wipe(LP.List.picked)
  W.RefreshList()
end

-- The list shows what you picked on the screen.
local function ToList()
  local picked = LP.List.picked
  wipe(picked)
  for _, s in pairs(group) do picked[s] = true end
  if next(picked, next(picked)) == nil then wipe(picked) end
  W.RefreshList()
end

-- What you picked in the list moves together on the screen. here: the snippet of everything you can see now, by key.
local function FromList(here)
  local picked, has, first = LP.List.picked, {}, nil
  local any, several = next(picked) ~= nil, false
  for key, s in pairs(group) do
    if not here[key] or any and not picked[s] then group[key] = nil else
      has[s] = true
      several = several or first ~= nil and s ~= first
      first = first or s
    end
  end
  if several and not any then group = {} end
  for key, s in pairs(here) do if picked[s] and not has[s] then group[key] = s end end
  local main = mainItem and Key(mainItem.s, mainItem.v, mainItem.own)
  if main and picked[mainItem.s] then group[main] = mainItem.s end
  if next(group) == nil or next(group, next(group)) == nil and group[main] or not any and not group[main] then group = {} end
end

local function Toggle(it)
  local key = Key(it.s, it.v, it.own)
  if group[key] then
    group[key] = nil
    if next(group, next(group)) == nil then group = {} end
  else
    group[key], group[Key(mainItem.s, mainItem.v, mainItem.own)] = it.s, mainItem.s
  end
  ToList()
end

local function Name(s, v, own)
  if own then return LP.Parts.TextLine(s.cfg, own) end
  if not v then return s.name or "Untitled" end
  return LP.Parts.ActionLine(v.a, v.phase, true)
end

local function Several(s, v, own)
  if not (mainItem and group[Key(s, v, own)]) then return nil end
  local list = {}
  -- A text goes with its snippet when that is picked too.
  local function add(it) if group[Key(it.s, it.v, it.own)] and not ((it.v or it.own) and group[Key(it.s)]) then list[#list + 1] = it end end
  add(mainItem)
  for _, it in ipairs(items) do add(it) end
  return list
end

local function PutBack(s, cfg)
  s.cfg = cfg
  if s == Open() then R.cfg = cfg return R.Commit() end
  s.code = B.Generate(cfg)
  if not (s.enabled and LP.Incomplete(s)) then LP.App.Save(s, nil, true) end
end

-- The icon, bar or text of a snippet itself takes the whole snippet along. The rest only takes itself away.
local function Delete(list, name)
  local whole, trash, parts, changed = {}, {}, {}, {}
  for _, it in ipairs(list) do
    if it.own or it.v then parts[#parts + 1] = it
    else whole[it.s] = true trash[#trash + 1] = it.s end
  end
  Clear()
  if #parts == 0 and #trash == 1 then return LP.App.Delete(trash[1]) end
  -- the last one first, so the numbers of the others stay right
  table.sort(parts, function(a, b) return (a.own or a.v.i) > (b.own or b.v.i) end)
  local seen, others, open = {}, {}, false
  for _, it in ipairs(parts) do
    local s = it.s
    if not whole[s] then
      if not seen[s] then
        seen[s] = { s = s, was = LP.DeepCopy(s.cfg) }
        changed[#changed + 1] = seen[s]
        if s == Open() then open = true else others[#others + 1] = { s = s, cfg = LP.DeepCopy(s.cfg) } end
      end
      if it.own then B.RemovePart(s.cfg, "texts", it.own) else table.remove(s.cfg.actions[it.v.phase], it.v.i) end
    end
  end
  for _, c in ipairs(changed) do c.now = LP.DeepCopy(c.s.cfg) end
  for _, o in ipairs(others) do PutBack(o.s, o.s.cfg) end
  if open then
    if R.open == "text" or R.open == "also" then R.open, R.openPhase, R.openItem = nil, nil, nil end
    R.optPart = nil
    R.Commit(false, others)
  end
  local gone = {}
  for _, s in ipairs(trash) do
    local index, wasOn = LP.App.Delete(s, true)
    gone[#gone + 1] = { s, index, wasOn }
  end
  V.Refresh()
  LP.Notice(#list > 1 and #list .. " deleted" or "Deleted", name, "trash", 6, function()
    for i = #gone, 1, -1 do LP.App.Undelete(gone[i][1], gone[i][2], gone[i][3]) end
    for _, c in ipairs(changed) do
      if LP.Get(c.s.id) == c.s and B.Same(c.s.cfg, c.now) then PutBack(c.s, LP.DeepCopy(c.was))
      elseif not B.Same(c.s.cfg, c.was) then LP.Notice("Can't undo", (c.s.name or "Untitled") .. " was changed after that", "warn", 6) end
    end
    V.Refresh()
  end, "Undo")
end

local function Copy(s, v, own)
  if not (v or own) then
    local c = LP.Duplicate(s)
    return c and LP.SelectSnippet(c.id)
  end
  if s ~= Open() then Pick(s) end
  if own then return LP.Parts.CopyText(own) end
  local list = s.cfg.actions[v.phase]
  local a = LP.DeepCopy(list[v.i])
  local x, y = LP.Fx.Spot(a)
  a.x, a.y = x, y - (tonumber(a.size) or a.type == "timer" and 48 or LP.Setting("textSize")) - 4
  if a.type == "text" then a.pos = "custom" end
  table.insert(list, v.i + 1, a)
  R.opt, R.open, R.openPhase, R.openItem = nil, "also", v.phase, v.i + 1
  R.Commit()
end

-- What you can do with something on the screen: v is one of the texts and timers under "Also do", own a text next to the icon, picked is for all you picked.
function V.Menu(anchor, s, v, own, picked)
  local list = picked and Several(s, v, own)
  local title = list and #list .. " selected" or Name(s, v, own)
  if #title > 44 then title = title:sub(1, 41):gsub("[\192-\255]?[\128-\191]*$", "") .. "\226\128\166" end
  local menu = { { text = title, dim = true, icon = "blank", keep = true }, { separator = true } }
  local function add(text, icon, onClick, red) menu[#menu + 1] = { text = text, icon = icon, onClick = onClick, red = red } end
  if list then
    add("Let go of them", "close", function() Clear() V.Refresh() end)
  else
    add("Edit", "text", function() Clear() Pick(s, v, own) end)
    add("Make a copy", "copy", function() Clear() Copy(s, v, own) end)
  end
  if own and not list then
    local loose, thing = s.cfg.display.texts[own].loose, B.Thing(s.cfg)
    add((loose and "Stick to " or "Let go of ") .. thing, "pin", function()
      Clear()
      Pick(s, nil, own)
      if loose then B.StickText(R.cfg.display.texts[own], "RIGHT") else V.LooseText(own) end
      R.Commit()
    end)
  elseif not v and not list then
    if shown[s.id] then add("Put in the middle", "box", function() Clear() Pick(s) A.Handles.Middle() end) end
    if s ~= V.Editing() then add("Hide while I edit", "eye", function() V.Toggle(s) end) end
  end
  menu[#menu + 1] = { separator = true }
  add(list and "Delete these " .. #list or own and "Delete this text" or v and "Delete this " .. v.a.type or "Delete snippet", "trash",
    function() Delete(list or { { s = s, v = v, own = own } }, not list and title or nil) end, true)
  local whole = 0
  for _, it in ipairs(list or {}) do if not (it.v or it.own) then whole = whole + 1 end end
  if whole > 0 then menu[#menu].sub = whole == 1 and "One is a whole snippet. It goes to the trash." or whole .. " are whole snippets. They go to the trash." end
  LP.Look.Menu(anchor, menu, 180)
end

local function Others()
  local out = {}
  for _, it in ipairs(items) do
    for _, region in ipairs(it.f and { it.f } or A.SampleRegions(it.s.id)) do
      out[#out + 1] = { region = region, name = Name(it.s, it.v, it.own), pick = function() if not group[Key(it.s, it.v, it.own)] then Clear() end Pick(it.s, it.v, it.own) end,
        picked = group[Key(it.s, it.v, it.own)] ~= nil, along = mainItem ~= nil and group[Key(mainItem.s, mainItem.v, mainItem.own)] ~= nil, toggle = function() if mainItem then Toggle(it) else Pick(it.s, it.v, it.own) end end,
        menu = function(anchor) V.Menu(anchor, it.s, it.v, it.own, true) end }
    end
  end
  return out
end

local prepared = setmetatable({}, { __mode = "k" })
function V.Refresh()
  if not LuaPadDB or W.sizing then return end
  local on = W.frame ~= nil and W.frame:IsShown()
  for s in pairs(on and V.Editing() and LP.List.picked or {}) do
    if not prepared[s] then prepared[s] = true LP.App.Prepare(s) end
  end
  if not on and next(shown) == nil and next(A.hushed) == nil then return end
  local open, want, has = Open(), {}, {}
  for _, s in ipairs(on and LuaPadDB.snippets or {}) do
    if V.Sees(s) and V.IsOn(s) and not (playing and playing[s.id]) then want[#want + 1] = s has[s.id] = true end
  end
  for id in pairs(shown) do if not has[id] then Forget(id) end end
  local quiet = {}
  for _, s in ipairs(on and LuaPadDB.snippets or {}) do if V.Sees(s) then quiet[s.id] = true A.Hush(s.id, true) end end
  for id in pairs(A.hushed) do if not quiet[id] then A.Hush(id, false) end end
  items, mainItem = {}, nil
  local n, m, target = 0, 0, nil
  for _, s in ipairs(want) do
    local e = Draw(s, s == V.Editing() and 1 or HALF)
    local now = s == open and Chosen(s)
    for _, v in ipairs(V.Texts(s == open and s.cfg or e.cfg)) do
      n = n + 1
      local f = Float(n, e, v)
      if s == open and now and now.a == v.a then target, mainItem = FloatTarget(f), { s = s, v = v, f = f } else items[#items + 1] = { s = s, v = v, f = f } end
    end
    local own = s == open and ChosenText()
    local r = A.SampleRegions(s.id)[1]
    for i, t in ipairs(e.cfg.kind ~= "none" and r and e.cfg.display.texts or {}) do
      if t.own and A.Region.TextBox(r, i) then
        if own == i then target, mainItem = TextTarget(e, i), { s = s, own = i }
        else m = m + 1 items[#items + 1] = { s = s, own = i, f = Mark(m, r.texts[i]) } end
      end
    end
    if e.cfg.kind ~= "none" then
      if s == open and not now and not own then target, mainItem = MainTarget(e), { s = s } else items[#items + 1] = { s = s } end
    end
  end
  for i = n + 1, #floats do floats[i]:Hide() end
  for i = m + 1, #marks do marks[i]:Hide() end
  local here = {}
  for _, it in ipairs(items) do here[Key(it.s, it.v, it.own)] = it.s end
  if mainItem then here[Key(mainItem.s, mainItem.v, mainItem.own)] = mainItem.s end
  FromList(here)
  if target then
    target.together = Together
    target.menu = function(anchor) V.Menu(anchor, mainItem.s, mainItem.v, mainItem.own, true) end
  end
  A.Handles.Show(target)
  A.Handles.SetOthers(#items > 0 and Others or nil)
end

function V.Playing() return playing ~= nil end

local function Redraw()
  V.Refresh()
  if W.currentName == "rule" and R.s then R.RefreshHead() end
end

function V.Stop()
  if not playing then return end
  local list = playing
  playing = nil
  for id in pairs(list) do A.Stop("test:" .. id) end
  LP.Fx.HideTimers("test")
  Redraw()
end

local function Play(list)
  if playing then return V.Stop() end
  local mine, seconds = {}, 0
  for _, s in ipairs(list) do mine[s.id] = true end
  playing = mine
  Redraw()
  for _, s in ipairs(list) do seconds = math.max(seconds, A.Test(Clean(s), "test:" .. s.id)) end
  C_Timer.After(seconds + 1.2, function() if playing == mine then V.Stop() end end)
end

function V.Play(s) Play({ s }) end

-- What the button to try a snippet says. Nil when there is nothing to try.
function V.PlayWord(s)
  if V.Sees(s) then return "Play" end
  local word
  for _, phase in ipairs({ "show", "hide" }) do
    for _, a in ipairs(s.cfg.actions and s.cfg.actions[phase] or {}) do
      if a.type == "sound" or a.type == "speak" then return "Hear it" end
      word = "Try it"
    end
  end
  return word
end

function V.Watch(frame)
  frame:HookScript("OnShow", V.Refresh)
  frame:HookScript("OnHide", function() besideOf = nil V.Stop() V.Refresh() end)
end
