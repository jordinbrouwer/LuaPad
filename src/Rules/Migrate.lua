local LP = LuaPad
local B = LP.Builder
local Find = LP.Util.Find
local Copy = LP.DeepCopy

local function RGBA(name)
  local rgb = (LP.GroupRGB and LP.GroupRGB({ color = name })) or { 1, 1, 1 }
  return { rgb[1], rgb[2], rgb[3], 1 }
end

local EVENT_V1 = { cast = true, timer = true, city = true, resource_gain = true }

local LOAD_V1 = {
  combat = function(load) load.combat = "yes" end,
  nocombat = function(load) load.combat = "no" end,
  group = function(load) load.group = "group" end,
  solo = function(load) load.group = "solo" end,
  instance = function(load) load.instance = { party = true, raid = true, pvp = true, arena = true, scenario = true } end,
}

local LOAD_CODE = { combat = 'UnitAffectingCombat("player")', nocombat = 'not UnitAffectingCombat("player")', group = "IsInGroup()",
  solo = "not IsInGroup()", instance = "(IsInInstance())" }

local function CondTrigger(c)
  local function Aura(when)
    return { type = "aura", unit = c.unit or "player", auraType = c.auraType == "HARMFUL" and "HARMFUL" or "HELPFUL",
      names = tostring(c.aura or ""), source = c.source == "mine" and "mine" or "any", when = when,
      minStacks = tonumber(c.stacks) or 1 }
  end
  if c.type == "aura_on" then return Aura("present") end
  if c.type == "aura_off" then return Aura("missing") end
  if c.type == "item_on" then return { type = "item", item = tonumber(c.item) } end
  if c.type == "item_off" then return { type = "item", item = tonumber(c.item) }, true end
  if c.type == "combat" then return { type = "combat" } end
  if c.type == "nocombat" then return { type = "combat" }, true end
  if c.type == "group" or c.type == "solo" then
    return { type = "code", events = "GROUP_ROSTER_UPDATE", every = 0, code = "return IsInGroup()" }, c.type == "solo"
  end
  if c.type == "instance" then
    return { type = "code", events = "PLAYER_ENTERING_WORLD", every = 0, code = "return (IsInInstance())" }
  end
  if c.type == "code" then
    return { type = "code", events = "", every = 1, code = tostring(c.code or "") }
  end
end

local function MigrateV1(old)
  local cfg = B.DefaultCfg("none")
  cfg.display.texts = {}
  local t = type(old.trigger) == "table" and old.trigger or {}
  local ty = t.type
  local tr, onHide, holds, ownCode
  local function Aura(when)
    return { type = "aura", unit = t.unit or "player", auraType = t.auraType == "HARMFUL" and "HARMFUL" or "HELPFUL",
      names = tostring(t.aura or ""), source = t.source == "mine" and "mine" or "any", when = when,
      minStacks = tonumber(t.stacks) or 1 }
  end
  local function Cd(when) return { type = "cooldown", spell = tostring(t.spell or ""), when = when } end
  local function Item() return { type = "item", item = tonumber(t.item) } end
  if ty == "aura_while" then tr, holds = Aura("present"), true
  elseif ty == "aura_missing" then tr, holds = Aura("missing"), true
  elseif ty == "aura_gain" then tr = Aura("present")
  elseif ty == "aura_lose" then tr, onHide = Aura("present"), true
  elseif ty == "cd_ready_while" then tr, holds = Cd("ready"), true
  elseif ty == "cd_cooldown_while" then tr, holds = Cd("cooldown"), true
  elseif ty == "cd_ready" then tr = Cd("ready")
  elseif ty == "item_while" then tr, holds = Item(), true
  elseif ty == "equip" then tr = Item()
  elseif ty == "unequip" then tr, onHide = Item(), true
  elseif ty == "health_low" then tr = { type = "health", unit = "player", op = "<", percent = tonumber(t.value) or 35 }
  elseif ty == "target_cast" then tr = { type = "cast", unit = "target", spells = "" }
  elseif ty == "resource_reach" then
    local res = Find(B.RESOURCES, t.resource) or B.RESOURCES[1]
    tr = { type = "power", unit = "player", powerType = Enum and Enum.PowerType and Enum.PowerType[res.enum],
      op = ">=", value = tonumber(t.value) or 5, percent = false }
  elseif ty == "chat_word" then
    tr = { type = "chat", from = (t.from == "whisper" or t.from == "hidden") and t.from or "any", hide = t.hide, match = t.match == "exact" and "exact" or "contains",
      text = tostring(t.text or ""), duration = 1 }
  elseif ty == "always" then tr, holds = { type = "code", events = "", every = 0, code = "return true" }, true
  elseif ty == "code" then tr, ownCode = { type = "code", events = "", every = 0, code = "return true" }, true
  elseif EVENT_V1[ty] or (Find(B.TRIGGERS, ty) or {}).event then
    tr = { type = "event", event = ty, duration = 1, spell = t.spell, seconds = tonumber(t.seconds), city = t.city,
      resource = ty == "resource_gain" and (t.resource or B.RESOURCES[1].value) or nil }
  else
    tr = B.NewTrigger("aura")
  end
  cfg.triggers = { tr }

  local actions, texts = {}, {}
  for _, a in ipairs(type(old.actions) == "table" and old.actions or {}) do
    if type(a) == "table" then
      if holds and a.type == "text" then texts[#texts + 1] = a else actions[#actions + 1] = Copy(a) end
    end
  end
  if ownCode then
    local code = tostring(t.code or ""):gsub("\r", "")
    actions = { { type = "code", code = "local function Fire()\n" .. B.ActionCode(actions, "  ") .. "\nend\n\n" .. code } }
  end
  if onHide then cfg.actions.hide = actions else cfg.actions.show = actions end
  if #texts > 0 then
    local a = texts[1]
    local textOnly, bar = a.icon == "text", a.bar == "bar"
    cfg.kind = bar and "bar" or textOnly and "text" or "icon"
    local size = math.floor(tonumber(a.size) or 36)
    local d = cfg.display
    d.x, d.y = math.floor(tonumber(a.x) or 0), math.floor(tonumber(a.y) or B.TEXT_Y[a.pos or "top"] or 230)
    d.width, d.height = math.floor(size * 1.1), math.floor(size * 1.1)
    d.border.shown = bar or not textOnly
    if bar then d.width, d.background.shown, d.bar.icon = 220, true, not textOnly end
    local inBar = { "LEFT", "LEFT", textOnly and 6 or d.height + 4, 0 }
    local SIDE = { right = { "RIGHT", "LEFT", -6, 0 }, top = { "TOP", "BOTTOM", 0, -4 }, bottom = { "BOTTOM", "TOP", 0, 4 } }
    for i, ta in ipairs(texts) do
      local side = bar and i == 1 and inBar or textOnly and { "CENTER", "CENTER", 0, 0 } or SIDE[ta.icon] or { "LEFT", "RIGHT", 6, 0 }
      local el = B.NewText(tostring(ta.text or ""):gsub("%%time", "%%remaining"), side[1], side[3],
        side[4] - (i - 1) * (size + 4), size)
      el.relPoint, el.font, el.outline, el.color = side[2], ta.font or "Default", ta.outline or "outline", RGBA(ta.color)
      if i > 1 and tonumber(ta.x) and tonumber(ta.y) then
        el.point, el.relPoint = side[2], "CENTER"
        el.x, el.y = side[3] + math.floor(ta.x) - d.x, side[4] + math.floor(ta.y) - d.y
      end
      el.shown = ta.icon ~= "only"
      d.texts[#d.texts + 1] = el
    end
  end

  -- With "and", combat / group / instance are load rules; everything else is a trigger.
  local conds = type(old.conds) == "table" and old.conds or {}
  local useOr = old.condOp == "or" and #conds > 1
  local extra, checks = {}, {}
  for _, c in ipairs(conds) do
    if type(c) == "table" and c.type then
      if not useOr and LOAD_V1[c.type] and onHide and #actions > 0 then
        checks[#checks + 1] = LOAD_CODE[c.type]
      elseif not useOr and LOAD_V1[c.type] then
        LOAD_V1[c.type](cfg.load)
      else
        local ct, negate = CondTrigger(c)
        if ct then
          cfg.triggers[#cfg.triggers + 1] = ct
          extra[#extra + 1] = (negate and "not " or "") .. "t[" .. #cfg.triggers .. "]"
        end
      end
    end
  end
  -- As a load rule, leaving combat would count as the buff going away.
  if #checks > 0 then
    cfg.actions.hide = { { type = "code", code = "if " .. table.concat(checks, " and ") .. " then\n" .. B.ActionCode(actions, "  ") .. "\nend" } }
  end
  local parts = { "t[1]" }
  if useOr and #extra > 0 then
    parts[2] = "(" .. table.concat(extra, " or ") .. ")"
  else
    for _, e in ipairs(extra) do parts[#parts + 1] = e end
  end
  cfg.activationCode = "return " .. table.concat(parts, " and ")
  cfg.activation = (cfg.activationCode:find("not ") or useOr) and "custom" or "all"
  return cfg
end

function B.EnsureCfg(snippet)
  local cfg = snippet.cfg
  local migrated = false
  if type(cfg) ~= "table" then
    cfg = B.DefaultCfg()
    snippet.cfg = cfg
  elseif cfg.v ~= 2 then
    cfg = MigrateV1(cfg)
    snippet.cfg = cfg
    migrated = true
  end
  if not Find(B.KINDS, cfg.kind) then cfg.kind = "icon" end
  B.FillMissing(cfg, B.DefaultCfg(cfg.kind))
  cfg.load.bossMod = nil -- no longer a choice
  if #cfg.triggers == 0 then cfg.triggers[1] = B.NewTrigger("aura") end
  for i, t in ipairs(cfg.triggers) do
    local def = type(t) == "table" and Find(B.TRIGGER_TYPES, t.type)
    if def then B.FillMissing(t, def.defaults) else cfg.triggers[i] = B.NewTrigger("aura") end
  end
  if migrated then
    local clean = snippet.savedCode == nil or snippet.savedCode == snippet.code
    snippet.code = B.Generate(cfg)
    if clean and snippet.savedCode and not B.Validate(cfg) then snippet.savedCode = snippet.code end
  elseif not snippet.code or snippet.code == "" then
    snippet.code = B.Generate(cfg)
  end
  return cfg
end
