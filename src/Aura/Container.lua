-- While the game hides buffs and debuffs it can still draw them itself. LuaPad says which one and how it looks; it never hears whether it is on.
local LP = LuaPad
local B = LP.Builder
local A = LP.Aura
local T = LP.Aura.Triggers
local Region = LP.Aura.Region
local Num = LP.Util.Num
local Secret = LP.Util.Secret

local Container = {}
A.Container = Container

local spare, refused = {}, {}
local has

function Container.Has()
  if has == nil then
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
    has = ok and type(c) == "table" and type(c.AddAuraSlot) == "function"
    if has then
      if c.SetEditModePreviewEnabled then pcall(c.SetEditModePreviewEnabled, c, false) end
      c:Hide()
    end
  end
  return has
end

local DRAWN = { icon = true, bar = true, text = true, texture = true, progress = true }
local UNITS = { player = true, target = true, focus = true, pet = true }
-- Enum.DurationTextBindingProperty: the time left and the whole time.
local TIME = { remaining = 0, time = 0, duration = 4 }

local function Blank(v) return strtrim(tostring(v or "")) == "" end

-- What each text needs from the game: { live = "time" | "stacks" | "name", text = the words around it }, or nil when it can't.
local function TextPlan(el, i, names, name, icon)
  if el.shown == false or Blank(el.text) then return {} end
  local text, live, n, times = tostring(el.text), nil, 0, {}
  if text:find("%", 1, true) and tonumber(el.trigger) and tonumber(el.trigger) ~= i then return nil end
  local out = text:gsub("%%(%a+)", function(key)
    if TIME[key] then
      if live ~= "time" then live, n = "time", n + 1 end
      times[#times + 1] = TIME[key]
      return "{}"
    end
    if key == "stacks" then live, n = "stacks", n + 1 return "\1" end
    if key == "name" or key == "icon" then
      if strtrim(text) == "%name" then live, n = "name", n + 1 return "" end
      if #names ~= 1 then n = 9 end
      return key == "name" and (name or tostring(names[1] or "")) or Region.Expand("%icon", { icon = icon })
    end
    if Region.Known(key) then return "" end
  end)
  if n > 1 or live == "time" and text:find("[{}]") then return nil end
  return { live = live, text = out, times = times }
end

local function Texts(cfg, i, names, name, icon)
  local plans, used = {}, {}
  for n, el in ipairs((cfg.display or {}).texts or {}) do
    local p = TextPlan(el, i, names, name, icon)
    if not p or p.live and used[p.live] then
      if Num(el.seconds, 0) <= 0 then return nil end
      p = { off = true }
    end
    if p.live then used[p.live] = true end
    plans[n] = p
  end
  return plans
end

local function Grouped(snippet)
  local g = snippet and LP.Group and LP.Group(snippet.folder)
  local dyn = g and type(g.dynamic) == "table" and g.dynamic
  return dyn and (Num(dyn.limit, 0) > 0 or (dyn.sort or "none") ~= "none") or false
end

local function Alike(a, b)
  for k, v in pairs(a) do if k ~= "names" and B.Literal(v) ~= B.Literal(b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

-- Any of several buffs that differ only in name is one buff with all those names, and that the game can draw.
local function Join(cfg, i)
  local first = cfg.triggers[1]
  if cfg.activation ~= "any" or #cfg.triggers < 2 or #(cfg.conditions or {}) > 0 then return cfg, i end
  if first.type ~= "aura" or first.when ~= "present" or first.invert then return cfg, i end
  for _, el in ipairs((cfg.display or {}).texts or {}) do if tonumber(el.trigger) then return cfg, i end end
  local names = {}
  for n, t in ipairs(cfg.triggers) do
    if type(t) ~= "table" or Blank(t.names) or not Alike(first, t) then return cfg, i end
    names[n] = t.names
  end
  local one, out = {}, {}
  for k, v in pairs(first) do one[k] = v end
  for k, v in pairs(cfg) do out[k] = v end
  one.names = table.concat(names, ", ")
  out.triggers, out.activation, out.infoFrom = { one }, "all", 1
  return out, 1
end

function Container.Why(cfg, i, snippet)
  cfg, i = Join(cfg, i)
  local t = cfg.triggers[i]
  local auras = 0
  for _, x in ipairs(cfg.triggers) do if type(x) == "table" and x.type == "aura" then auras = auras + 1 end end
  if t.when == "missing" then return "missing" end
  if t.auraType == "HARMFUL" and (t.unit or "player") == "player" then return "own debuff" end
  if not UNITS[t.unit or "player"] then return "pick Me, My target, My focus or My pet." end
  if t.auraType == "HARMFUL" and t.unit == "pet" then return "pick Me, My target or My focus." end
  if t.when == "always" and (cfg.kind ~= "icon" or Num((cfg.display or {}).alpha, 1) < 1) then return "set \"Show when\" to It is there, or show it as an icon that you can not see through." end
  if not DRAWN[cfg.kind] then return "show it as an icon, bar, text, picture or progress." end
  if t.clone then return "disable \"Show one for each\"." end
  if t.ifNoUnit then return "disable \"Also show when there is nobody to check\"." end
  if t.auraType == "HARMFUL" and type(t.debuffTypes) == "table" and next(t.debuffTypes) then return "take out the debuff type and type a name." end
  if not Blank(t.pattern) or Blank(t.names) then return "take out \"Or the name has this in it\" and type the whole name." end
  if t.source and t.source ~= "any" and t.source ~= "mine" then return "set \"Cast by\" to Anyone or Me." end
  if (t.stacksOp or ">=") ~= ">=" or Num(t.minStacks, 1) > 1 then return "set \"Stacks\" back to 1 or more." end
  if t.remOp and t.remOp ~= "any" then return "set \"Time left\" to Any." end
  if auras > 1 or #cfg.triggers > 1 and cfg.activation ~= "all" or cfg.activation == "custom" then
    return "use one buff or debuff, with a comma between the names, and let it show when all of them are true."
  end
  if A.Instance.InfoIndex(cfg) ~= i then return "let \"Take icon, name and time from\" point at this buff or debuff." end
  if not Texts(cfg, i, T.List(t.names)) then return "put the time, the stacks and the name each in a text of its own, and use them in one text only." end
  if Grouped(snippet) then return "take it out of the group, or turn off the limit and the sorting of the group." end
end

-- Spell numbers: the game wants them, players type names. English names; each number counts only when the game gives it that name.
local BUILTIN = {
  ["clearcasting"] = { 263725, 276743, 16870, 135700, 12536, 16246 },
  ["slice and dice"] = { 315496, 5171, 6774 },
  ["hunter's mark"] = { 257284, 1130, 14323, 14324, 14325 },
  ["shadow word: pain"] = { 589, 594, 970, 992, 2767, 10892, 10893, 10894 },
  ["frost fever"] = { 55095 },
  ["flame shock"] = { 188389, 8050, 8052, 8053, 10447, 10448, 29228 },
  ["corruption"] = { 146739, 445474, 172, 6222, 6223, 7648, 11671, 11672, 25311 },
  ["moonfire"] = { 164812, 8921, 8924, 8925, 8926, 8927, 8928, 8929, 9833, 9834, 9835 },
  ["battle shout"] = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 },
}

-- A buff without a time is kept as 0: the game would draw an empty bar for it.
function Container.Learn(name, id, duration)
  if Secret(name) or Secret(id) or type(name) ~= "string" or type(id) ~= "number" or type(LuaPadDB) ~= "table" then return end
  LuaPadDB.auraIds = type(LuaPadDB.auraIds) == "table" and LuaPadDB.auraIds or {}
  local low = name:lower()
  local ids = LuaPadDB.auraIds[low]
  if not ids then ids = {} LuaPadDB.auraIds[low] = ids end
  if Secret(duration) then duration = nil end
  if duration then ids[id] = duration > 0 or 0 elseif ids[id] == nil then ids[id] = true end
end

function Container.Ids(t)
  local out, sure, missing, timeless = {}, true, nil, false
  local seen = type(LuaPadDB) == "table" and type(LuaPadDB.auraIds) == "table" and LuaPadDB.auraIds or {}
  local function ByName(name)
    local low, known, any = name:lower(), false, false
    local function Add(id)
      local real = T.SpellInfo(id)
      if type(real) == "string" and real:lower() == low then out[id], any = true, true return true end
    end
    for id, time in pairs(seen[low] or {}) do
      if Add(id) then known = true timeless = timeless or time == 0 end
    end
    for _, id in ipairs(BUILTIN[low] or {}) do Add(id) end
    if A.CDM then for id in pairs(A.CDM.Linked(low)) do Add(id) end end
    local id = T.SpellId(name)
    if id then Add(id) end
    return known, any
  end
  for _, w in ipairs(T.List(t.names)) do
    if type(w) == "number" then
      out[w] = true
      local name = T.SpellInfo(w)
      local ids = type(name) == "string" and seen[name:lower()]
      timeless = timeless or ids and ids[w] == 0 or false
      if name and t.matchRanks then ByName(name) end
    else
      local known, any = ByName(w)
      if not known then sure = false end
      if not any and not missing then missing = w end
    end
  end
  return out, sure, missing, timeless
end

local PLACE = { point = true, x = true, y = true, anchorPoint = true, anchorTo = true, anchorFrame = true, strata = true, frameLevel = true, scale = true, alpha = true }

-- Only what the build reads, so moving a snippet or adding an action makes no new frames.
local function Key(cfg, i, timeless, total)
  local look = {}
  for k, v in pairs(cfg.display or {}) do if not PLACE[k] then look[k] = v end end
  local marks = false
  for _, tick in ipairs(look.ticks or {}) do marks = marks or tick.mode == "value" end
  return B.Literal({ total = marks and total or nil, anim = cfg.anim, kind = cfg.kind, display = look, trigger = cfg.triggers[i], at = i, timeless = timeless })
end

-- All styling happens here: afterwards the button and everything in it is closed to addons while auras are hidden.
local function Animate(button, r, cfg)
  local anim = cfg.anim or {}
  local start, main = anim.start or {}, anim.main or {}
  local function Add(g)
    for _, one in ipairs({ g, g and g.twin }) do
      -- Ours would touch what is closed to addons by then.
      for _, script in ipairs({ "OnUpdate", "OnFinished", "OnStop" }) do one:SetScript(script, nil) end
      pcall(button.AddAuraShownAnimation, button, one)
    end
  end
  Add(A.Anim.Play(r, "start", start.preset, math.max(0.01, Num(start.duration, 0.2)), start))
  if Num(main.onlyWhen, 0) <= 0 then Add(A.Anim.Play(r, "main", main.preset, 1 / math.max(0.05, Num(main.speed, 1)), main)) end
end

local function Leave(button, fs, seconds)
  local g = fs:CreateAnimationGroup()
  local stay, go = g:CreateAnimation("Alpha"), g:CreateAnimation("Alpha")
  for n, an in ipairs({ stay, go }) do
    an:SetOrder(n)
    an:SetFromAlpha(1)
    an:SetToAlpha(2 - n)
    an:SetDuration(n == 1 and seconds or 0.01)
  end
  g:SetToFinalAlpha(true)
  button:AddAuraShownAnimation(g)
end

local function TimeText(button, fs, plan, el)
  local format, parts = Region.TimeFormatter(el) or AuraContainerInbound.GetDefaultAuraDurationFormatter(), {}
  for n, property in ipairs(plan.times) do parts[n] = { property = property, formatter = format } end
  local ok, binding = pcall(function()
    local new = C_DurationUtil.CreateDurationTextBinding()
    local bare = plan.text:gsub("{}", "")
    new:SetZeroDurationText(bare)
    new:SetExpiredText(bare)
    new:SetUpdateInterval(0.05)
    return new
  end)
  local words = { formatString = plan.text, components = parts }
  if not pcall(button.SetDurationText, button, fs, { binding = ok and binding or nil, textFormat = words }) then button:SetDurationText(fs, {}) end
end

local function Build(p, button, cfg, i, name, icon, timeless, total)
  local d = cfg.display or {}
  button:SetAllPoints(p.holder)
  local r = Region.New(button)
  r:SetPoint("CENTER", button, "CENTER")
  local preview = Region.preview
  Region.Layout(r, cfg, { alpha = 1, glow = false })
  Region.preview = preview
  Region.SetState(r, { active = true, name = name, icon = icon, span = total }, {})
  r:Show()
  local ic = d.icon or {}
  if (cfg.kind == "icon" or cfg.kind == "bar" and (d.bar or {}).icon ~= false) and ic.source ~= "fixed" then button:SetIcon(r.icon) end
  if cfg.kind == "icon" and (ic.swipe ~= false or ic.numbers) then
    r.cd:Show()
    button:SetDurationCooldown(r.cd)
  end
  if cfg.kind == "bar" then
    r.bar.spark:Hide()
    if not timeless then
      Region.FollowSpark(r)
      button:SetDurationBar(r.bar, { direction = Region.BarDirection(d.bar) })
    end
  end
  if cfg.kind == "progress" and not timeless then
    if r.prog.round then button:SetDurationCooldown(r.prog.cd)
    else button:SetDurationBar(Region.ProgressBar(r), { direction = Region.BarDirection(r.prog) }) end
  end
  for n, plan in ipairs(Texts(cfg, i, T.List(cfg.triggers[i].names), name, icon)) do
    local fs = r.texts[n]
    local seconds = Num(d.texts[n].seconds, 0)
    if plan.off or seconds > 0 and not pcall(Leave, button, fs, seconds) then
      fs:Hide()
    elseif plan.live == "stacks" then
      local before, after = plan.text:match("^(.-)\1(.*)$")
      if not pcall(button.SetApplicationCount, button, fs, { formatter = Region.StacksFormatter(before, after) }) then button:SetApplicationCount(fs, {}) end
    elseif plan.live == "name" then button:SetSpellName(fs)
    elseif plan.live == "time" then TimeText(button, fs, plan, d.texts[n])
    end
  end
  local under = cfg.triggers[i].when == "always"
  if not under then Animate(button, r, cfg) end
  if (d.glow or {}).shown and not under then
    Region.SetGlow(r, true, d.glow, true)
    if button.AddAuraShownAnimation then pcall(button.AddAuraShownAnimation, button, r.glowFrame.anim) end
  end
  pcall(button.SetMouseMotionEnabled, button, false)
  pcall(button.SetMouseClickEnabled, button, false)
end

local function Make(cfg, i, ids, name, icon, timeless, total)
  local t = cfg.triggers[i]
  local p = { ids = ids, holder = CreateFrame("Frame", nil, UIParent) }
  p.holder:Hide()
  p.holder:SetIgnoreParentAlpha(true)
  local built, err
  local ok, why = pcall(function()
    p.c = CreateFrame("AuraContainer", nil, p.holder, "CustomAuraContainerTemplate")
    p.c:SetPoint("CENTER")
    -- Else opening Edit Mode fills it with made-up buffs.
    if p.c.SetEditModePreviewEnabled then p.c:SetEditModePreviewEnabled(false) end
    p.c:SetUnit(t.unit or "player")
    p.c:AddAuraSlot("a", (t.auraType == "HARMFUL" and "HARMFUL" or "HELPFUL") .. (t.source == "mine" and "|PLAYER" or ""), {
      initializeFrame = function(button) built, err = pcall(Build, p, button, cfg, i, name, icon, timeless, total) end,
      candidateFilters = { includeSpellIDs = ids },
      sortMethod = 5, sortDirection = 1, -- ExpirationOnly, Reverse: the longest time left first
    })
  end)
  if ok and built then return p end
  if p.c then pcall(p.c.SetEnabled, p.c, false) end
  return nil, tostring(not ok and why or err)
end

local function SameIds(a, b)
  for id in pairs(a) do if not b[id] then return false end end
  for id in pairs(b) do if not a[id] then return false end end
  return true
end

local function Take(a, i, mem, cfg, have)
  local name, icon, total = mem.name, mem.icon, mem.total
  local ids, _, _, timeless = Container.Ids(cfg.triggers[i])
  if not next(ids) then return nil end -- an empty filter would be no filter
  timeless = timeless and (cfg.kind == "bar" or cfg.kind == "progress")
  local key = Key(cfg, i, timeless, total)
  if refused[key] then return nil end
  if have and have.key == key then return have end
  local p = spare[key] and table.remove(spare[key])
  if not p then
    local err
    p, err = Make(cfg, i, ids, name, icon, timeless, total)
    if not p then
      refused[key] = true
      if LP.Console and type(a.owner) == "number" then LP.Console.Add(a.owner, "The game can't draw this in combat: " .. err) end
      return nil
    end
    p.key = key
  elseif not SameIds(p.ids, ids) and pcall(p.c.SetAuraSlotCandidateFilters, p.c, "a", { includeSpellIDs = ids }) then
    p.ids = ids
  end
  return p
end

function Container.State(a, i, mem)
  if a.mode ~= "live" or a.cloning or not a.region or A.Instance.InfoIndex(a.cfg) ~= i then return nil end
  local t = a.cfg.triggers[i]
  local always = t.when == "always"
  if always and (A.CDM.Fallback(t) or not UnitExists(t.unit or "player")) then return nil end
  if a.pair then
    -- The game does not notice a new target by itself.
    pcall(a.pair.c.UpdateAllAuras, a.pair.c)
  else
    local snippet = type(a.owner) == "number" and LP.Get and LP.Get(a.owner) or nil
    if Container.Why(a.cfg, i, snippet) or not Container.Has() then return nil end
    local cfg, at = Join(a.cfg, i)
    a.pair = Take(a, at, mem, cfg)
  end
  return a.pair and { active = true, blind = true, game = true, under = always, inactive = always, name = mem.name, icon = mem.icon } or nil
end

function Container.Show(a, on)
  local p = a.pair
  if not p or (p.on or false) == on then return end
  p.on = on
  if on then
    p.holder:SetParent(a.region)
    p.holder:ClearAllPoints()
    p.holder:SetAllPoints(a.region)
    p.holder:SetAlpha(a.region.alpha or 1)
    p.holder:Show()
  else
    p.holder:Hide()
  end
  pcall(p.c.SetEnabled, p.c, on)
end

local function Return(p)
  p.holder:SetParent(UIParent)
  spare[p.key] = spare[p.key] or {}
  table.insert(spare[p.key], p)
end

function Container.Release(a)
  local p = a.pair
  if not p then return end
  Container.Show(a, false)
  a.pair = nil
  Return(p)
end

-- "Change it when" gave it another look: what the game has can't change, so another one takes its place.
function Container.Fit(a)
  local old, i = a.pair, A.Instance.InfoIndex(a.cfg)
  if not old then return end
  local cfg, at = Join(a:Effective(), i)
  local new = Take(a, at, a.mems[i], cfg, old)
  if new and new ~= old then
    Container.Show(a, false)
    a.pair = new
    Return(old)
  end
  a.pair.holder:SetAlpha(a.region.alpha or 1)
end

function Container.Note(cfg, i, snippet)
  if not T.CanHide() then return nil end
  local t = cfg.triggers[i]
  if Blank(t.names) and Blank(t.pattern) and not t.debuffTypes or T.AlwaysReadable(t) then return nil end
  local why = Container.Why(cfg, i, snippet)
  if why == "missing" then
    return "The game hides buffs and debuffs in combat. LuaPad cannot know that it is missing then. This hides in combat."
  elseif why == "own debuff" then
    return "The game does not show your own debuffs to addons in combat. This hides in combat."
  elseif not Container.Has() then
    return "The game hides buffs and debuffs in combat. This hides in combat."
  elseif why then
    return "This hides in combat. To keep it in combat: " .. why
  end
  local _, sure, missing = Container.Ids(t)
  if missing then
    return ("LuaPad does not know the spell number of %s. Type its spell number. Until then this hides in combat."):format(missing)
  end
  local text = sure and "In combat the game draws this for you. \"Also do\" does not work in combat, and \"Change it when\" can not look at the buff itself."
    or "In combat the game draws this, if LuaPad has the right spell number. To be sure, type the spell number."
  if t.unit == "target" or t.unit == "focus" then text = text .. " On a target this works for buffs on friends and debuffs on enemies." end
  return text
end

Container.NOTE_HELP = "Combat also means a boss fight, a whole Mythic+ run and a PvP match. In combat the glow can look a little different, and there is no animation when it goes away."
