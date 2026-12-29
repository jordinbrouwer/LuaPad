-- In combat Midnight hides values from addons, but the Cooldown Manager gives them to widgets. Never compare a secret or touch its frames (taint).
LuaPad = LuaPad or {}
local LP = LuaPad
local Secret = LP.Util.Secret
local Plain = LP.Util.Plain
LP.Aura = LP.Aura or {}
local T = LP.Aura.Triggers
local CDM = {}
LP.Aura.CDM = CDM

local function Call(obj, method, ...)
  local f = obj and obj[method]
  if type(f) ~= "function" then return nil end
  local ok, a, b = pcall(f, obj, ...)
  if ok then return a, b end
end

CDM.VIEWERS = { EssentialCooldownViewer = false, UtilityCooldownViewer = false,
  BuffIconCooldownViewer = true, BuffBarCooldownViewer = true }

function CDM.Available()
  if not C_CooldownViewer then return false end
  local f = C_CooldownViewer.IsCooldownViewerAvailable
  if f then
    local ok, yes = pcall(f)
    return ok and Plain(yes) and true or false
  end
  return C_CooldownViewer.GetCooldownViewerCategorySet ~= nil
end

local function Ids(info, item)
  local out = {}
  local function Add(v) v = Plain(v) if type(v) == "number" then out[v] = true end end
  if type(info) == "table" then
    Add(info.spellID)
    Add(info.overrideSpellID)
    for _, id in ipairs(type(info.linkedSpellIDs) == "table" and info.linkedSpellIDs or {}) do Add(id) end
  end
  if item then
    Add(Call(item, "GetSpellID"))
    Add(Call(item, "GetBaseSpellID"))
  end
  return out
end

function CDM.Entries()
  local out, seen = {}, {}
  if not CDM.Available() then return out end
  local get, info = C_CooldownViewer.GetCooldownViewerCategorySet, C_CooldownViewer.GetCooldownViewerCooldownInfo
  if not (get and info) then return out end
  for cat = 0, 3 do
    local ok, ids = pcall(get, cat)
    for _, cid in ipairs(ok and type(ids) == "table" and ids or {}) do
      local ok2, ci = pcall(info, cid)
      local sid = ok2 and type(ci) == "table" and Plain(ci.overrideSpellID) or (ok2 and type(ci) == "table" and Plain(ci.spellID))
      if type(sid) == "number" and not seen[sid] then
        seen[sid] = true
        local name, icon = T.SpellInfo(sid)
        out[#out + 1] = { value = sid, label = name or ("Spell " .. sid), icon = icon, buff = cat >= 2 }
      end
    end
  end
  table.sort(out, function(a, b) return a.label < b.label end)
  return out
end

local function Items(viewer)
  local list = {}
  if viewer.itemFramePool and viewer.itemFramePool.EnumerateActive then
    local ok = pcall(function() for item in viewer.itemFramePool:EnumerateActive() do list[#list + 1] = item end end)
    if ok then return list end
    list = {}
  end
  local frames = Call(viewer, "GetItemFrames")
  return type(frames) == "table" and frames or list
end

function CDM.Item(spell, wantBuff)
  if not CDM.Available() then return nil end
  local id = tonumber(spell) or select(3, T.SpellInfo(strtrim(tostring(spell or ""))))
  if not id then return nil end
  for name, buff in pairs(CDM.VIEWERS) do
    local viewer = _G[name]
    if viewer and (wantBuff == nil or wantBuff == buff) then
      for _, item in ipairs(Items(viewer)) do
        local info = Call(item, "GetCooldownInfo") or item.cooldownInfo
        if Ids(info, item)[id] then return item, buff, id end
      end
    end
  end
end

local function CooldownDuration(id)
  local api = C_Spell
  if not api then return nil end
  local dur = api.GetSpellCooldownDuration and select(2, pcall(api.GetSpellCooldownDuration, id, true))
  if type(dur) ~= "table" and type(dur) ~= "userdata" then dur = nil end
  return dur
end

local function AuraDuration(item)
  local unit = Call(item, "GetAuraDataUnit") or "player"
  local inst = Call(item, "GetAuraSpellInstanceID")
  if not Secret(inst) and inst == nil then return nil, false end
  local f = C_UnitAuras and C_UnitAuras.GetAuraDuration
  local dur = f and select(2, pcall(f, unit, inst))
  if type(dur) ~= "table" and type(dur) ~= "userdata" then dur = nil end
  return dur, true
end

local function PlainTimes(st, dur)
  if not dur or Call(dur, "HasSecretValues") ~= false then return end
  local left, total = Plain(Call(dur, "GetRemainingDuration")), Plain(Call(dur, "GetTotalDuration"))
  if type(left) == "number" and left > 0 then
    st.expires = GetTime() + left
    st.duration = type(total) == "number" and total > 0 and total or left
  end
end

local function Stacks(st, item)
  local fs = Call(item, "GetApplicationsFontString") or item.Applications and item.Applications.Applications
  local text = fs and Call(fs, "GetText")
  if Secret(text) then
    st.secret = st.secret or {}
    st.secret.stacks = text
  elseif text ~= nil then
    st.stacks = tonumber(text)
  end
end

function CDM.State(spell, when, wantBuff, warn)
  local item, buff, id = CDM.Item(spell, wantBuff)
  if not item then return nil end
  local name, icon = T.SpellInfo(id)
  local st = { name = name, icon = Plain(Call(item, "GetSpellTexture")) or icon, spellId = id, cdm = true,
    warn = tonumber(warn) and tonumber(warn) > 0 and tonumber(warn) or nil }
  local on, dur
  if buff then
    dur, on = AuraDuration(item)
    Stacks(st, item)
  else
    dur = CooldownDuration(id)
    local zero = dur and Call(dur, "IsZero")
    if Secret(zero) then on = nil
    elseif zero == nil then on = false else on = not zero end
    if on == nil then st.gate = zero end
  end
  st.dur = dur
  PlainTimes(st, dur)
  if on == nil then
    st.gated, st.active = when ~= "always", true
    st.gateShow = when == "inactive"
    return st
  end
  st.inactive = not on
  if when == "inactive" then st.active = not on
  elseif when == "always" then st.active = true
  else st.active = on end
  return st
end

function CDM.Fallback(t)
  if t.clone or (t.unit or "player") ~= "player" or t.auraType == "HARMFUL" then return nil end
  local first = T.List(t.names)[1]
  if first == nil then return nil end
  local when = t.when == "missing" and "inactive" or t.when == "always" and "always" or "active"
  return CDM.State(first, when, true)
end

-- The spell numbers the Cooldown Manager knows with this name (in small letters).
local linked, linkedAt = nil, 0
function CDM.Linked(low)
  if linked and GetTime() - linkedAt < 60 then return linked[low] or {} end
  linked, linkedAt = {}, GetTime()
  local get, info = CDM.Available() and C_CooldownViewer.GetCooldownViewerCategorySet, C_CooldownViewer and C_CooldownViewer.GetCooldownViewerCooldownInfo
  if not (get and info) then return {} end
  for cat = 0, 3 do
    local ok, ids = pcall(get, cat)
    for _, cid in ipairs(ok and type(ids) == "table" and ids or {}) do
      local ok2, ci = pcall(info, cid)
      for id in pairs(Ids(ok2 and ci)) do
        local name = T.SpellInfo(id)
        if type(name) == "string" then
          name = name:lower()
          linked[name] = linked[name] or {}
          linked[name][id] = true
        end
      end
    end
  end
  return linked[low] or {}
end

T.types.cdm = {
  events = function()
    return { { "SPELL_UPDATE_COOLDOWN" }, { "SPELL_UPDATE_CHARGES" }, { "UNIT_AURA", "player" },
      { "COOLDOWN_VIEWER_DATA_LOADED" }, { "PLAYER_REGEN_DISABLED" }, { "PLAYER_REGEN_ENABLED" } }
  end,
  -- The manager updates its items on its own events, maybe after ours.
  every = function() return 0.25 end,
  read = function(t)
    local st = CDM.State(t.spell, t.when, nil, t.warn)
    if st then return st end
    local name, icon = T.SpellInfo(tonumber(t.spell) or t.spell)
    return { active = false, name = name, icon = icon }
  end,
}
