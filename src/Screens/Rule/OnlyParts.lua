local LP = LuaPad
local F = LP.Fields
local B = LP.Builder
local R = LP.RuleState
local Parts = LP.Parts
local Find = LP.Util.Find
local Items = LP.Util.Items
local P = LP.Fields.P

local ANY_YES_NO = Items({ { "any", "Doesn't matter" }, { "yes", "Yes" }, { "no", "No" } })
local function Has(key) return function() local Ld = LP.Aura and LP.Aura.Load return not (Ld and Ld.Has) or Ld.Has(key) end end
local function Ld() return R.cfg.load end

local function Specs()
  local list = {}
  local Load = LP.Aura and LP.Aura.Load
  local count = GetNumSpecializations and GetNumSpecializations() or 0
  for i = 1, count do
    local id, name
    if Load and Load.SpecInfo then id, name = Load.SpecInfo(i) end
    if id then list[#list + 1] = { value = id, label = name } end
  end
  return list
end

local THESE = { { value = false, label = "Only these" }, { value = true, label = "Not these" } }

-- A list of names, with in front of it whether it must be one of them or none of them.
local function List(root, label, key, kind, extra)
  local val = P(root, label, key, kind, extra)
  local no = P(root, label, key .. "Not", "choice", { default = false })
  local s = { label = label, kind = "custom", keys = val.keys, root = root, get = val.get, set = val.set, also = no }
  s.make = function(parent)
    local K = LP.Look
    local c = CreateFrame("Frame", nil, parent)
    c:SetHeight(K.CTRL_H)
    c.op = K.Select(c, THESE, no.get, function(v) no.set(v or nil) end, 100)
    c.op:SetPoint("LEFT")
    c.value = F.Control(c, val)
    c.value:SetPoint("LEFT", c.op, "RIGHT", 6, 0)
    local wide = c.value:GetWidth()
    function c:Refresh()
      self.op:Refresh() self.value:Refresh()
      self.value:SetWidth(math.max(80, math.min(wide, (self.room or math.huge) - self.op:GetWidth() - 6)))
      self:SetWidth(self.op:GetWidth() + 6 + self.value:GetWidth())
    end
    function c:Fit(room) self.room = room self:Refresh() end
    c:Refresh()
    return c
  end
  return s
end

function Parts.OnlyParts()
  local roles = Items({ { "TANK", "Tank" }, { "HEALER", "Healer" }, { "DAMAGER", "Damage" } })
  local places = Items({ { "none", "Outside" }, { "party", "Dungeon" }, { "raid", "Raid" }, { "pvp", "Battleground" }, { "arena", "Arena" }, { "scenario", "Scenario" } })
  local function H(s, key) s.show = Has(key) return s end
  local function Ids(spell) return { placeholder = "Names, with commas", width = 220, suggest = spell and Parts.Suggester("spells") or nil } end
  local who = {
    P(Ld, "Role", "role", "multi", { items = roles }),
    H(P(Ld, "Spec", "spec", "multi", { items = Specs }), "spec"),
    P(Ld, "From level", "minLevel", "number"), P(Ld, "Up to level", "maxLevel", "number"),
    P(Ld, "Race", "race", "multi", { items = Parts.L("LOAD_RACES") }),
    P(Ld, "Faction", "faction", "choice", { items = Parts.L("LOAD_FACTIONS"), seg = true, default = "any" }),
    List(Ld, "Character", "names", "text", { placeholder = "Names, with commas" }), List(Ld, "Realm", "realm", "text"),
    H(List(Ld, "Guild", "guild", "text"), "guild"),
  }
  local where = {
    P(Ld, "What kind of place", "instance", "multi", { items = places }),
    H(P(Ld, "Difficulty", "difficulty", "multi", { items = Parts.L("LOAD_DIFFICULTIES"), list = true }), "difficulty"),
    P(Ld, "In a boss fight", "encounter", "choice", { items = ANY_YES_NO, default = "any" }),
    List(Ld, "Zone names", "zones", "text", { placeholder = "Names, with commas" }),
    H(List(Ld, "Dungeon or raid numbers (ID)", "instanceIds", "text"), "instanceIds"),
    List(Ld, "Boss fight numbers (ID)", "encounterIds", "text"),
    H(List(Ld, "Map numbers (ID)", "mapIds", "text"), "mapIds"),
    H(List(Ld, "Name above the minimap", "minimap", "text"), "minimap"),
    H(List(Ld, "Zone group numbers (ID)", "zoneGroups", "text"), "zoneGroups"),
  }
  local when = {
    P(Ld, "In combat", "combat", "choice", { items = ANY_YES_NO, default = "any" }),
    P(Ld, "In a group", "group", "choice", { items = Items({ { "any", "Doesn't matter" }, { "solo", "Solo" }, { "group", "Party or raid" }, { "party", "Party" }, { "raid", "Raid" } }), seg = true, default = "any" }),
    P(Ld, "At least this many players", "groupMin", "number", { min = 1, max = 40 }),
    P(Ld, "At most this many players", "groupMax", "number", { min = 1, max = 40 }),
    H(P(Ld, "Group leader", "leader", "choice", { items = Parts.L("LOAD_LEADER"), default = "any" }), "leader"),
    P(Ld, "On a mount", "mounted", "choice", { items = ANY_YES_NO, default = "any" }),
    H(P(Ld, "On a skyriding mount", "skyriding", "choice", { items = ANY_YES_NO, default = "any" }), "skyriding"),
    H(P(Ld, "In a vehicle", "vehicle", "choice", { items = Items({ { "any", "Allowed" }, { "no", "Never" } }), default = "any" }), "vehicle"),
    H(P(Ld, "Pet battle", "petBattle", "choice", { items = Items({ { "no", "Never" }, { "any", "Allowed" } }), default = "no" }), "petBattle"),
    P(Ld, "Alive or dead", "alive", "choice", { items = Parts.L("LOAD_ALIVE"), seg = true, default = "any" }),
    P(Ld, "PvP is on", "pvp", "choice", { items = ANY_YES_NO, default = "any" }),
    H(P(Ld, "War mode", "warMode", "choice", { items = ANY_YES_NO, default = "any" }), "warMode"),
  }
  local gear = {
    List(Ld, "I have this talent", "talents", "text", Ids()),
    P(Ld, "I know this spell", "spellKnown", "text", Ids(true)), P(Ld, "I don't know this spell", "spellUnknown", "text", Ids(true)),
    P(Ld, "I wear this item", "itemEquipped", "text", Ids()), P(Ld, "I don't wear this item", "itemUnequipped", "text", Ids()),
    H(List(Ld, "I wear this kind of item", "itemTypes", "text", { placeholder = "Shields, Staves" }), "itemTypes"),
  }
  local adv = {
    P(Ld, "Never show it", "never", "bool"),
  }
  return {
    { name = "Who", key = "only:who", specs = who }, { name = "Where", key = "only:where", specs = where },
    { name = "When", key = "only:when", specs = when }, { name = "Gear and talents", key = "only:gear", specs = gear },
    { name = "More", key = "only:adv", specs = adv },
  }
end

function Parts.OnlyCore()
  local chips = {}
  for _, c in ipairs(B.ONLY_CHIPS) do chips[#chips + 1] = c end
  local specs, key = { { label = "Where", kind = "custom", make = function(parent)
    local K = LP.Look
    local list = {}
    for i, c in ipairs(chips) do
      list[i] = K.Chip(parent, c.label, function() return c.get(R.cfg, R.s) and true or false end,
        function() c.set(R.cfg, R.s, not c.get(R.cfg, R.s)) F.changed() end)
    end
    local f = K.Chips(parent, list, 330)
    f.tall = true
    return f
  end } }, "only:core"
  local instance = Ld().instance
  for _, part in ipairs(Parts.OnlyParts()) do
    for _, s in ipairs(part.specs) do
      local k = s.keys[#s.keys]
      local chip = k == "combat" or k == "role" or k == "instance" and instance and instance.party and instance.raid
      if not chip and (not s.show or s.show()) and F.IsChanged(s) then specs[#specs + 1] = s key = key .. ":" .. k end
    end
  end
  return specs, key
end

local function LowFirst(s) return (tostring(s):gsub("^(%u)(%l)", function(x, y) return x:lower() .. y end)) end

function B.LoadWord(key, v, no)
  local n = 0
  for _, part in ipairs(Parts.OnlyParts()) do
    for _, s in ipairs(part.specs) do
      n = n + 1
      if s.keys[#s.keys] == key then
        local label = (no and "not " or "") .. LowFirst(s.label)
        if s.kind == "bool" then return n, label end
        local items = type(s.items) == "function" and s.items() or s.items
        if s.kind == "multi" then
          local names = {}
          for _, it in ipairs(items or {}) do if type(v) == "table" and v[it.value] then names[#names + 1] = it.label end end
          return n, #names > 0 and #names < 3 and table.concat(names, " or ") or label
        elseif s.kind == "choice" then
          if v == "yes" and key ~= "alive" then return n, label end
          if v == "no" and key ~= "alive" then return n, "not " .. label end
          local it = Find(items, v)
          return n, it and LowFirst(it.label) or label
        end
        return n, #tostring(v) <= 24 and label .. " " .. tostring(v) or label
      end
    end
  end
end
