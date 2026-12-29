local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local F = LP.Fields
local B = LP.Builder
local R = LP.RuleState
local Parts = LP.Parts

local LOOKS = {
  icon = {
    minimal = { w = 40, h = 40, zoom = 0.3, border = false, sizes = { 13, 10 }, outline = "outline" },
    classic = { w = 56, h = 56, zoom = 0.3, border = 1, sizes = { 16, 12 }, outline = "outline" },
    bold = { w = 80, h = 80, zoom = 0.1, border = 2, sizes = { 26, 16 }, outline = "thick" },
  },
  bar = {
    minimal = { w = 200, h = 14, tex = "Flat", spark = false, barIcon = false, border = false, sizes = { 10 }, outline = "outline" },
    classic = { w = 220, h = 24, tex = "Blizzard", spark = true, barIcon = true, border = 1, sizes = { 12 }, outline = "outline" },
    bold = { w = 300, h = 36, tex = "Flat", spark = true, barIcon = true, border = 2, sizes = { 18 }, outline = "thick" },
  },
  text = {
    minimal = { w = 200, h = 32, sizes = { 14 }, outline = "shadow" },
    classic = { w = 200, h = 32, sizes = { 20 }, outline = "outline" },
    bold = { w = 300, h = 48, sizes = { 32 }, outline = "thick" },
  },
  progress = {
    minimal = { w = 48, h = 48, sizes = { 12 } },
    classic = { w = 64, h = 64, sizes = { 16 } },
    bold = { w = 96, h = 96, sizes = { 24 } },
  },
}

local function Inner(d)
  local inner, own = {}, {}
  for _, t in ipairs(d.texts or {}) do table.insert(t.own and own or inner, t) end
  return inner, own
end

local function LookChanges(d, p)
  local out = { { d, "width", p.w }, { d, "height", p.h } }
  if p.zoom and d.icon then out[#out + 1] = { d.icon, "zoom", p.zoom } end
  if p.border ~= nil and d.border then
    out[#out + 1] = { d.border, "shown", p.border ~= false }
    if p.border then out[#out + 1] = { d.border, "size", p.border } end
  end
  if p.tex and d.bar then
    out[#out + 1] = { d.bar, "texture", p.tex }
    out[#out + 1] = { d.bar, "spark", p.spark }
    out[#out + 1] = { d.bar, "icon", p.barIcon }
  end
  for i, t in ipairs(Inner(d)) do
    out[#out + 1] = { t, "size", p.sizes[math.min(i, #p.sizes)] }
    if p.outline then out[#out + 1] = { t, "outline", p.outline } end
  end
  return out
end

function Parts.CurrentLook()
  local d, looks = Parts.D(), LOOKS[R.cfg and R.cfg.kind]
  if not (d and looks) then return nil end
  for _, key in ipairs({ "minimal", "classic", "bold" }) do
    local same = true
    for _, c in ipairs(LookChanges(d, looks[key])) do if c[1][c[2]] ~= c[3] then same = false break end end
    if same then return key end
  end
end

function Parts.KeepBeside(cfg, change)
  local d = cfg.display
  local function IconAt(point)
    local bar = cfg.kind == "bar" and d.bar
    if not bar or bar.icon == false or bar.orientation == "VERTICAL" or (bar.iconSide == "RIGHT" and "RIGHT" or "LEFT") ~= point then return 0 end
    return math.min(d.width or 0, d.height or 0)
  end
  local beside = {}
  for _, t in ipairs(cfg.kind == "bar" and d.texts or {}) do
    local way = t.point == "LEFT" and 1 or t.point == "RIGHT" and -1
    if way and not t.loose and (t.relPoint or t.point) == t.point and (t.x or 0) * way >= IconAt(t.point) then
      beside[t] = { way = way, room = IconAt(t.point) }
    end
  end
  change()
  for t, was in pairs(beside) do t.x = (t.x or 0) + was.way * (IconAt(t.point) - was.room) end
end

function Parts.ApplyLook(key)
  local d, looks = Parts.D(), LOOKS[R.cfg and R.cfg.kind]
  local p = looks and looks[key]
  if not (d and p) then return end
  Parts.KeepBeside(R.cfg, function() for _, c in ipairs(LookChanges(d, p)) do c[1][c[2]] = c[3] end end)
  F.changed()
end

local LOOK_ITEMS = { { value = "minimal", label = "Minimal" }, { value = "classic", label = "Classic" }, { value = "bold", label = "Bold" } }

local asking, askedCfg
local function Ask(key)
  asking, askedCfg = key ~= Parts.CurrentLook() and key or nil, R.cfg
  W.current.Layout()
end

local function AskRow(parent)
  local f = CreateFrame("Frame", nil, parent)
  f.tall = true
  f.text = K.Text(f, "", "body", C.amber)
  f.text:SetPoint("TOPLEFT", 0, -5)
  f.text:SetWordWrap(true)
  f.yes = K.Button(f, "", function()
    local key = asking
    asking = nil
    Parts.ApplyLook(key)
  end, "on")
  f.yes:SetPoint("BOTTOMLEFT")
  f.no = K.Button(f, "Keep mine", function() Ask(nil) end, "quiet")
  f.no:SetPoint("LEFT", f.yes, "RIGHT", 14, 0)
  f:SetScript("OnHide", function() asking = nil end)
  function f:Refresh()
    local item = asking and B.Find(LOOK_ITEMS, asking)
    if not item then return end
    self.text:SetText(item.label .. " changes your size, border and text size.")
    self.yes:SetText("Use " .. item.label)
  end
  function f:Fit(room)
    self.text:SetWidth(room)
    self:SetSize(room, 5 + math.ceil(self.text:GetStringHeight()) + 8 + K.CTRL_H)
  end
  return f
end

function Parts.SetKind(v)
  local old, def = B.NewDefault(R.cfg.kind).display or {}, B.NewDefault(v)
  R.cfg.kind = v
  R.cfg.display = R.cfg.display or {}
  local d, new = R.cfg.display, def.display or {}
  if d.width == old.width and d.height == old.height then d.width, d.height = new.width, new.height end
  local inner, own = Inner(d)
  if d.texts and F.Same(inner, old.texts) then
    d.texts = LP.DeepCopy(new.texts) or {}
    for _, t in ipairs(own) do d.texts[#d.texts + 1] = t end
  end
  for key, val in pairs(new) do if d[key] == nil then d[key] = LP.DeepCopy(val) end end
  F.changed()
end

local function TimeOf()
  if R.cfg.kind == "none" then return nil end
  for _, t in ipairs(Inner(Parts.D())) do if t.shown ~= false and LP.Aura.Region.ShowsTime(t.text) then return t end end
end

function Parts.ShowCore()
  local kinds = {}
  for _, k in ipairs(B.KINDS) do kinds[#kinds + 1] = { value = k.value, label = k.value == "none" and "Nothing" or k.label } end
  local specs = {
    { label = "What", kind = "choice", select = true, items = kinds, get = function() return R.cfg.kind end, set = Parts.SetKind },
    { label = "Size", kind = "size", show = function() return R.cfg.kind ~= "none" end,
      getW = function() return Parts.D().width end, setW = function(v) Parts.D().width = math.max(1, math.min(2000, v)) F.changed() end,
      getH = function() return Parts.D().height end, setH = function(v)
        Parts.KeepBeside(R.cfg, function() Parts.D().height = math.max(1, math.min(2000, v)) end) F.changed() end },
    { label = "Preset", kind = "seg", items = LOOK_ITEMS, get = Parts.CurrentLook, set = Ask,
      show = function() return LOOKS[R.cfg.kind] ~= nil end },
    { label = "", kind = "custom", make = AskRow, always = true, show = function() return asking ~= nil and askedCfg == R.cfg and LOOKS[R.cfg.kind] ~= nil end },
  }
  for _, s in ipairs({ Parts.TimeSpecs(TimeOf) }) do specs[#specs + 1] = s end
  return specs, "show:core"
end
