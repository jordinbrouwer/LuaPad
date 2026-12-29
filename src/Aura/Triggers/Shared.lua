-- Midnight hides values in combat. A read that needs a hidden one returns T.Hidden, or nil to keep the last state.
LuaPad = LuaPad or {}
local LP = LuaPad
local Plain = LP.Util.Plain
LP.Aura = LP.Aura or {}
local T = {}
LP.Aura.Triggers = T

local function Positive(v)
  v = Plain(v)
  if type(v) == "number" and v > 0 then return v end
end

local function List(s)
  local out = {}
  for part in tostring(s or ""):gmatch("[^,]+") do
    part = part:gsub("^%s+", ""):gsub("%s+$", "")
    if part ~= "" then out[#out + 1] = tonumber(part) or part end
  end
  return out
end
T.List = List

local function Compare(a, op, b)
  if type(a) ~= "number" or type(b) ~= "number" then return false end
  if op == "<" then return a < b elseif op == "<=" then return a <= b elseif op == "==" then return a == b
  elseif op == ">=" then return a >= b elseif op == ">" then return a > b elseif op == "~=" then return a ~= b end
  return false
end
T.Compare = Compare

function T.AurasHidden()
  local S = C_Secrets
  return S and S.ShouldAurasBeSecret and S.ShouldAurasBeSecret() and true or false
end

function T.Duration(d)
  local kind = not LP.Util.Secret(d) and type(d)
  return (kind == "table" or kind == "userdata") and d or nil
end

function T.Hidden(name, icon) return { active = false, blind = true, name = name, icon = icon } end

function T.CanHide() return C_Secrets ~= nil and C_Secrets.ShouldAurasBeSecret ~= nil end

local function Op(a, op, b)
  if op == nil or op == "any" then return true end
  return Compare(a, op, tonumber(b))
end

local function InList(list, id, name)
  local low = type(name) == "string" and name:lower()
  for _, w in ipairs(list) do
    if (type(w) == "number" and w == id) or (low and type(w) == "string" and w:lower() == low) then return true end
  end
  return false
end

function T.SpellInfo(spell)
  if spell == nil or spell == "" then return nil end
  if C_Spell and C_Spell.GetSpellInfo then
    local info = C_Spell.GetSpellInfo(spell)
    if info then return Plain(info.name), Plain(info.iconID), Plain(info.spellID) end
    return nil
  end
  if GetSpellInfo then
    local name, _, icon, _, _, _, id = GetSpellInfo(spell)
    return Plain(name), Plain(icon), Plain(id)
  end
end

-- The game only knows the names of your own spells, but every spell by its number.
function T.KnownInfo(spell)
  local name, icon = T.SpellInfo(spell)
  if icon or spell == nil then return name, icon end
  local id = next((LP.Aura.Container.Ids({ names = spell })))
  if id then return T.SpellInfo(id) end
  return name, icon
end

local function SpellId(spell)
  local id = tonumber(spell)
  if id then return id end
  return select(3, T.SpellInfo(strtrim(tostring(spell or ""))))
end

local function SpellArg(spell)
  return tonumber(spell) or strtrim(tostring(spell or ""))
end

function T.ItemInfo(id)
  id = tonumber(id)
  if not id then return nil end
  local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id) or (GetItemInfo and GetItemInfo(id))
  local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or (GetItemIcon and GetItemIcon(id))
  return Plain(name), Plain(icon)
end

local function Label(list, value)
  local def = LP.Builder.Find(list, value)
  return def and (def.label:gsub("%.%.%.$", "")) or tostring(value or "")
end

local function Ev(...)
  local out = {}
  for _, e in ipairs({ ... }) do out[#out + 1] = type(e) == "table" and e or { e } end
  return out
end

local function Range(prefix, n)
  local out = {}
  for i = 1, n do out[i] = prefix .. i end
  return out
end

local function Party()
  local out = { "player" }
  for i = 1, 4 do out[#out + 1] = "party" .. i end
  return out
end

local MULTI = {
  group = function() return (IsInRaid and IsInRaid()) and Range("raid", 40) or Party() end,
  party = Party,
  raid = function() return Range("raid", 40) end,
  boss = function() return Range("boss", 8) end,
  arena = function() return Range("arena", 5) end,
  nameplate = function() return Range("nameplate", 40) end,
}
T.MULTI = MULTI

local MULTI_PATTERN = { group = { "^player$", "^party%d$", "^raid%d+$" }, party = { "^player$", "^party%d$" },
  raid = { "^raid%d+$" }, boss = { "^boss%d$" }, arena = { "^arena%d$" }, nameplate = { "^nameplate%d+$" } }
local function UnitIn(which, unit)
  if type(unit) ~= "string" then return false end
  local pats = MULTI_PATTERN[which]
  if not pats then return unit == which end
  for _, p in ipairs(pats) do
    if unit:find(p) then return true end
  end
  return false
end

local GROUP_SWAP = { { "GROUP_ROSTER_UPDATE" } }
local SWAP = {
  target = { { "PLAYER_TARGET_CHANGED" } }, focus = { { "PLAYER_FOCUS_CHANGED" } }, pet = { { "UNIT_PET", "player" } },
  mouseover = { { "UPDATE_MOUSEOVER_UNIT" } },
  targettarget = { { "PLAYER_TARGET_CHANGED" }, { "UNIT_TARGET", "target" } },
  focustarget = { { "PLAYER_FOCUS_CHANGED" }, { "UNIT_TARGET", "focus" } },
  pettarget = { { "UNIT_PET", "player" }, { "UNIT_TARGET", "pet" } },
  group = GROUP_SWAP, party = GROUP_SWAP, raid = GROUP_SWAP,
  boss = { { "INSTANCE_ENCOUNTER_ENGAGE_UNIT" } }, arena = { { "ARENA_OPPONENT_UPDATE" } },
  nameplate = { { "NAME_PLATE_UNIT_ADDED" }, { "NAME_PLATE_UNIT_REMOVED" } },
}

local SWAPPED = { PLAYER_TARGET_CHANGED = true, PLAYER_FOCUS_CHANGED = true, UPDATE_MOUSEOVER_UNIT = true, UNIT_PET = true,
  UNIT_TARGET = true, INSTANCE_ENCOUNTER_ENGAGE_UNIT = true, ARENA_OPPONENT_UPDATE = true }

local function UnitEvents(unit, events)
  local out = {}
  local many = MULTI[unit] ~= nil
  for _, e in ipairs(events) do out[#out + 1] = { e, (not many) and unit or nil } end
  for _, e in ipairs(SWAP[unit] or SWAP[(unit:gsub("%d+$", ""))] or {}) do out[#out + 1] = e end
  return out
end

local function Moment(t, name, icon, extra)
  local dur = math.max(0.1, tonumber(t.duration) or 5)
  local st = { active = true, name = name, icon = icon, expires = GetTime() + dur, duration = dur }
  for k, v in pairs(extra or {}) do st[k] = v end
  return st
end

local function Remain(mem)
  local last = mem.state
  if last and last.expires and GetTime() < last.expires then return last end
  return { active = false }
end
T.types = {}
-- pre goes on the code's first line, so an error names the line the player sees.
function T.Compile(code, env, name, pre, post)
  pre = (tostring(pre or ""):gsub("\n$", " "))
  local fn, err = loadstring(pre .. tostring(code or "") .. (post or ""), name or "=LuaPad aura")
  if not fn then return nil, err end
  if env then setfenv(fn, env) end
  return fn
end

local function UnitList(t)
  local which = t.unit or "player"
  return MULTI[which] and MULTI[which]() or { which }
end

local function Call(fn, ...)
  if type(fn) == "function" then return fn(...) end
end

T.Positive, T.Op, T.InList, T.SpellId, T.SpellArg, T.Label = Positive, Op, InList, SpellId, SpellArg, Label
T.Ev, T.UnitIn, T.UnitEvents, T.UnitList, T.SWAP, T.SWAPPED = Ev, UnitIn, UnitEvents, UnitList, SWAP, SWAPPED
T.Moment, T.Remain, T.Call = Moment, Remain, Call
