local LP = LuaPad
local Plain = LP.Util.Plain
local T = LP.Aura.Triggers
local Positive = LP.Aura.Triggers.Positive
local Op = LP.Aura.Triggers.Op
local Ev = LP.Aura.Triggers.Ev
local Call = LP.Aura.Triggers.Call
T.types.item = {
  events = function() return Ev("PLAYER_EQUIPMENT_CHANGED", "GET_ITEM_INFO_RECEIVED") end,
  read = function(t)
    local id = tonumber(t.item)
    if not id then return { active = false } end
    local isEquipped = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem
    local name, icon = T.ItemInfo(id)
    return { active = isEquipped and isEquipped(id) and true or false, name = name, icon = icon }
  end,
}

local function EquippedType(text)
  local fn = (C_Item and C_Item.IsEquippedItemType) or IsEquippedItemType
  return fn and fn(text) and true or false
end

local function EquipSet(name)
  local E = C_EquipmentSet
  if not (E and E.GetEquipmentSetIDs and E.GetEquipmentSetInfo) then return nil end
  local low = strtrim(tostring(name or "")):lower()
  for _, id in ipairs(E.GetEquipmentSetIDs() or {}) do
    local setName, icon, _, isEquipped = E.GetEquipmentSetInfo(id)
    if isEquipped and (low == "" or tostring(setName):lower() == low) then return setName, icon end
  end
end

local function SetPieces(setId)
  local n = 0
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  for slot = 1, 19 do
    local id = GetInventoryItemID and GetInventoryItemID("player", slot)
    if id and info and select(16, info(id)) == setId then n = n + 1 end
  end
  return n
end

T.types.equipped = {
  events = function() return Ev("PLAYER_EQUIPMENT_CHANGED", "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED", "PLAYER_ENTERING_WORLD") end,
  read = function(t)
    if t.what == "set" then
      local name, icon = EquipSet(t.text)
      return { active = name ~= nil, name = name, icon = icon }
    end
    if t.what == "itemset" then
      local n = SetPieces(tonumber(t.setId))
      return { active = n >= (tonumber(t.pieces) or 1), value = n, name = Plain(GetItemSetInfo and GetItemSetInfo(tonumber(t.setId) or 0)) }
    end
    return { active = EquippedType(strtrim(tostring(t.text or ""))), name = t.text }
  end,
}

T.types.itemcount = {
  events = function() return Ev("BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "GET_ITEM_INFO_RECEIVED", "PLAYER_ENTERING_WORLD") end,
  read = function(t)
    local id = tonumber(t.item)
    if not id then return { active = false } end
    local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
    local n = fn and fn(id, t.bank and true or false, t.charges and true or false) or 0
    local name, icon = T.ItemInfo(id)
    return { active = Op(n, t.op, t.value), value = n, stacks = n, name = name, icon = icon }
  end,
}

T.types.enchant = {
  events = function() return Ev({ "UNIT_INVENTORY_CHANGED", "player" }, "WEAPON_ENCHANT_CHANGED", "PLAYER_EQUIPMENT_CHANGED") end,
  recheck = true,
  read = function(t, mem)
    if not GetWeaponEnchantInfo then return { active = false } end
    local hasMain, mainMs, mainCharges, mainId, hasOff, offMs, offCharges, offId = GetWeaponEnchantInfo()
    local off = t.hand == "off"
    local has, ms, charges, id = hasMain, mainMs, mainCharges, mainId
    if off then has, ms, charges, id = hasOff, offMs, offCharges, offId end
    local want = tonumber(t.enchant) or 0
    if want > 0 and id ~= want then has = false end
    local icon = GetInventoryItemTexture and GetInventoryItemTexture("player", off and 17 or 16)
    if t.when == "missing" then return { active = not has, icon = icon } end
    if not has then return { active = false, icon = icon } end
    local left = (ms or 0) / 1000
    mem.longest = math.max(mem.longest or 0, left)
    return { active = true, icon = icon, expires = left > 0 and GetTime() + left or nil, duration = mem.longest,
      stacks = Positive(charges), value = id }
  end,
}

T.types.durability = {
  events = function() return Ev("UPDATE_INVENTORY_DURABILITY", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD") end,
  read = function(t)
    if not GetInventoryItemDurability then return { active = false } end
    local low, sum, n = 100, 0, 0
    for slot = 1, 19 do
      local cur, max = GetInventoryItemDurability(slot)
      if cur and max and max > 0 then
        local p = cur / max * 100
        low, sum, n = math.min(low, p), sum + p, n + 1
      end
    end
    local p = t.what == "average" and (n > 0 and sum / n or 100) or low
    return { active = Op(p, t.op, t.percent), value = p, percent = p }
  end,
}

local function BagSlots(bag)
  local C = C_Container
  local free, kind = Call(C and C.GetContainerNumFreeSlots or GetContainerNumFreeSlots, bag)
  local total = Call(C and C.GetContainerNumSlots or GetContainerNumSlots, bag)
  if kind and kind ~= 0 then return 0, 0 end
  return free or 0, total or 0
end

T.types.bags = {
  events = function() return Ev("BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD") end,
  read = function(t)
    local free, total = 0, 0
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
      local f, n = BagSlots(bag)
      free, total = free + f, total + n
    end
    return { active = Op(free, t.op, t.value), value = free, max = total, percent = total > 0 and free / total * 100 or 0 }
  end,
}
