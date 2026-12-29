local LP = LuaPad
local Plain = LP.Util.Plain
local A = LP.Aura or {}
LP.Aura = A
local T = A.Triggers

local function Auras(add)
  for _, unit in ipairs({ "player", "target" }) do
    for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
      for i = 1, 40 do
        local a
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
          a = C_UnitAuras.GetAuraDataByIndex(unit, i, filter)
        elseif UnitAura then
          local name, icon, _, _, _, _, _, _, _, id = UnitAura(unit, i, filter)
          a = name ~= nil and { name = name, icon = icon, spellId = id } or nil
        end
        if not a then break end
        add(a.name, a.icon, a.spellId, unit == "player" and "on you now" or "on your target", filter)
      end
    end
  end
end

local function Spellbook(add)
  local C = C_SpellBook
  if C and C.GetSpellBookItemInfo and C.GetNumSpellBookSkillLines and C.GetSpellBookSkillLineInfo then
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local future = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell
    for line = 1, C.GetNumSpellBookSkillLines() do
      local info = C.GetSpellBookSkillLineInfo(line)
      for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
        local item = C.GetSpellBookItemInfo(i, bank)
        if item and (future == nil or item.itemType ~= future) then
          add(item.name, item.iconID, item.spellID or item.actionID, "spellbook")
        end
      end
    end
  elseif GetSpellBookItemName then
    for i = 1, 1000 do
      local name, _, id = GetSpellBookItemName(i, "spell")
      if name == nil then break end
      add(name, GetSpellBookItemTexture and GetSpellBookItemTexture(i, "spell"), id, "spellbook")
    end
  end
end

local function Bags(add)
  local C = C_Container
  local slots = (C and C.GetContainerNumSlots) or GetContainerNumSlots
  local item = (C and C.GetContainerItemInfo) or GetContainerItemInfo
  if not slots or not item then return end
  for bag = 0, NUM_BAG_SLOTS or 4 do
    for slot = 1, slots(bag) or 0 do
      local info, _, _, _, _, _, link, _, _, id = item(bag, slot)
      if info ~= nil then
        local icon, name = info, nil
        if type(info) == "table" then icon, name, link, id = info.iconFileID, info.itemName, info.hyperlink, info.itemID end
        link = Plain(link)
        name = Plain(name) or (type(link) == "string" and link:match("%[(.-)%]")) or (id and T.ItemInfo(id))
        add(name, icon, id, "bags")
      end
    end
  end
end

local SOURCES = { aura = { Auras, Spellbook }, spell = { Spellbook }, item = { Bags } }

local recent = {}
local function Remember(name, icon, id, unit, auraType, again)
  name = Plain(name)
  if type(name) ~= "string" or name == "" then return end
  for i, r in ipairs(recent) do
    if r.name == name then
      if again then table.insert(recent, 1, table.remove(recent, i)) end
      return
    end
  end
  table.insert(recent, 1, { name = name, icon = Plain(icon), id = Plain(id), unit = unit, auraType = auraType })
  recent[13] = nil
end

local function RememberAll()
  pcall(Auras, function(name, icon, id, where, auraType) Remember(name, icon, id, where == "on you now" and "player" or "target", auraType) end)
end

-- The buffs and debuffs you and your target got last, also the ones that are gone again.
function A.Recent()
  RememberAll()
  return recent
end

local watcher = CreateFrame("Frame")
if watcher.RegisterUnitEvent then pcall(watcher.RegisterUnitEvent, watcher, "UNIT_AURA", "player", "target") end
watcher:SetScript("OnEvent", function(_, _, unit, info)
  pcall(function()
    if info.isFullUpdate then return RememberAll() end
    for _, a in ipairs(info.addedAuras or {}) do Remember(a.name, a.icon, a.spellId, unit, Plain(a.isHarmful) and "HARMFUL" or "HELPFUL", true) end
  end)
end)

function A.Search(kind, text, limit)
  text = strtrim(tostring(text or ""))
  limit = tonumber(limit) or 8
  local low, out, seen = text:lower(), {}, {}
  local function Add(name, icon, id, where, auraType)
    name = Plain(name)
    if type(name) ~= "string" or name == "" or #out >= limit then return end
    local key = name:lower()
    if seen[key] or not key:find(low, 1, true) then return end
    seen[key] = true
    if auraType then A.Container.Learn(name, id) end
    out[#out + 1] = { name = name, icon = Plain(icon), id = Plain(id), where = where, auraType = auraType }
  end
  for _, source in ipairs(SOURCES[kind] or {}) do
    -- An API that errors on this client is the same as one that is not there.
    if low ~= "" or source ~= Spellbook then pcall(source, Add) end
  end
  if text ~= "" then
    local id = tonumber(text)
    local entry = { name = text, id = id, where = "typed" }
    local ok, name, icon
    if kind == "item" then
      ok, name, icon = pcall(T.ItemInfo, id)
    elseif SOURCES[kind] then
      ok, name, icon = pcall(T.SpellInfo, id or text)
    end
    if ok then
      entry.icon = icon
      if id then entry.label = name end
    end
    out[#out + 1] = entry
  end
  return out
end
