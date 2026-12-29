local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local L = LP.LuaScreen

local EVENTS = {
  "PLAYER_ENTERING_WORLD", "PLAYER_LOGIN", "PLAYER_LOGOUT", "ADDON_LOADED", "LOADING_SCREEN_DISABLED",
  "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
  "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_LEVEL_UP", "PLAYER_MONEY", "PLAYER_XP_UPDATE",
  "PLAYER_UPDATE_RESTING", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING",
  "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_TALENT_UPDATE",
  "UNIT_AURA", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_TARGET",
  "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED",
  "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
  "UNIT_COMBAT", "UNIT_INVENTORY_CHANGED", "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE",
  "SPELL_UPDATE_CHARGES", "ACTIONBAR_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_USABLE", "BAG_UPDATE",
  "BAG_UPDATE_DELAYED", "COMBAT_LOG_EVENT_UNFILTERED", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER",
  "CHAT_MSG_PARTY", "CHAT_MSG_RAID", "CHAT_MSG_GUILD", "CHAT_MSG_SYSTEM", "CHAT_MSG_LOOT", "CHAT_MSG_MONEY",
  "GROUP_ROSTER_UPDATE", "GROUP_JOINED", "GROUP_LEFT", "READY_CHECK", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA",
  "ZONE_CHANGED_INDOORS", "ENCOUNTER_START", "ENCOUNTER_END", "LOOT_OPENED", "LOOT_CLOSED", "MERCHANT_SHOW",
  "MERCHANT_CLOSED", "MAIL_SHOW", "AUCTION_HOUSE_SHOW", "BANKFRAME_OPENED", "QUEST_ACCEPTED", "QUEST_TURNED_IN",
  "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "CINEMATIC_START",
}

local function EventChoices(part)
  local up, have, starts, has = (part or ""):upper(), {}, {}, {}
  local function add(n)
    if have[n] or n == up then return end
    have[n] = true
    local at = n:find(up, 1, true)
    if at == 1 then starts[#starts + 1] = n elseif at then has[#has + 1] = n end
  end
  for n in pairs(LP.EventSpySeen or {}) do add(n) end
  for _, n in ipairs(EVENTS) do add(n) end
  table.sort(starts) table.sort(has)
  local out = {}
  for _, list in ipairs({ starts, has }) do
    for _, n in ipairs(list) do if #out < 8 then out[#out + 1] = n end end
  end
  return out
end
local evPop, evRows, evList, evSel, evAt = nil, {}, {}, 1, nil
local evRaw
local evHold, evDismiss

function L.HideEv() if evPop then evPop:Hide() end evAt = nil end

local function EvRow(i)
  if evRows[i] then return evRows[i] end
  local r = CreateFrame("Button", nil, evPop)
  r:SetHeight(K.ROW_S)
  r:SetPoint("TOPLEFT", 5, -5 - (i - 1) * K.ROW_S)
  r:SetPoint("RIGHT", -5, 0)
  K.RowFill(r)
  r.text = K.Text(r, "", "code", C.ink)
  K.Font(r.text, "code", C.ink, true)
  r.text:SetPoint("LEFT", 8, 0)
  evRows[i] = r
  return r
end

local function DrawEv()
  for i, r in ipairs(evRows) do
    local on = i == evSel
    r:Choose(on)
    local c = on and C.lime or C.ink
    r.text:SetTextColor(c[1], c[2], c[3])
  end
end

local function AcceptEv(i, plain, pos)
  local name = evList[i]
  if not (name and evAt) then return L.HideEv() end
  local q = plain:sub(evAt - 1, evAt - 1)
  local after = plain:sub(pos + 1)
  local close = after:sub(1, 1) == q and "" or q
  local at = evAt
  L.HideEv()
  L.CE().Replace(plain:sub(1, at - 1) .. name .. close .. after, at - 1 + #name + 1)
end

function L.EventCheck()
  if evHold then return end
  if not (L.snippet and not L.IsRule() and L.codeHost:IsShown() and L.CE().API.edit and L.CE().API.edit:HasFocus()) then return L.HideEv() end
  local plain, pos = L.CE().API.Plain(), L.CE().API.CursorPlain()
  if evAt and evPop:IsShown() and pos >= evAt and plain:sub(evAt, pos):match("^[%w_]*\n[ \t]*$") then
    return AcceptEv(evSel, plain, pos)
  end
  local ls = plain:sub(1, pos):match(".*\n()") or 1
  local part = plain:sub(ls, pos):match("On%(%s*[\"']([%w_]*)$")
  if not part then evDismiss = nil return L.HideEv() end
  local at = pos - #part + 1
  if evDismiss == at then return end
  evDismiss = nil
  local list = EventChoices(part)
  if #list == 0 then return L.HideEv() end
  if not evPop then
    evPop = CreateFrame("Frame", nil, L.root)
    evPop:SetFrameStrata("DIALOG")
    evPop:SetWidth(300)
    evPop:SetClampedToScreen(true)
    K.Plate(evPop, K.R_PANEL, C.field, C.line)
    evPop.hint = K.Text(evPop, "Tab or Enter takes it, Esc closes", "body", C.dim)
    evPop.hint:SetPoint("BOTTOMLEFT", 10, 8)
  end
  if evAt ~= at or (evList[evSel] ~= list[evSel]) then evSel = 1 end
  evList, evAt = list, at
  for i = 1, math.max(#list, #evRows) do
    local r = EvRow(i)
    r:SetShown(list[i] ~= nil)
    if list[i] then
      local idx = i
      r.text:SetText(list[i])
      r:SetScript("OnClick", function() AcceptEv(idx, L.CE().API.Plain(), L.CE().API.CursorPlain()) L.CE().Focus() end)
    end
  end
  DrawEv()
  evPop:SetHeight(#list * K.ROW_S + 32)
  local x, y = L.CE().API.CursorSpot()
  evPop:ClearAllPoints()
  evPop:SetPoint("TOPLEFT", L.CE().API.area, "TOPLEFT", x, -y)
  evPop:Show()
  evRaw = L.CE().API.edit:GetCursorPosition()
end

local function EvOpen() return evPop and evPop:IsShown() and evAt ~= nil end

function L.HookEventNames(E)
  E.OnTabHook = function()
    if not EvOpen() then return false end
    AcceptEv(evSel, E.API.Plain(), E.API.CursorPlain())
    return true
  end
  E.OnEscHook = function()
    if not EvOpen() then return false end
    evDismiss = evAt
    L.HideEv()
    return true
  end
  E.OnArrowHook = function(key)
    if not EvOpen() then return nil end
    local n = #evList
    evSel = key == "DOWN" and evSel % n + 1 or (evSel - 2) % n + 1
    DrawEv()
    evHold = true
    return evRaw
  end
  E.OnArrowDone = function() evHold = false end
end
