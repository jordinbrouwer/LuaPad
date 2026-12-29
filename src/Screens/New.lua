local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local B = LP.Builder
local Find = LP.Util.Find
local Picker = LP.AuraPicker
local UI = LP.UI
local which
local state = { goal = "aura", answers = {} }

-- [1] = the picture, [2] = the word, [3] = what it does, [4] = more about it.
UI.Define("Tile", function(parent, p, el)
  local b = CreateFrame("Button", nil, parent)
  b.plate = K.Plate(b, K.R_PANEL, C.panel, C.line)
  b.icon = K.LineIcon(b, p[1], 20, C.lime)
  b.icon:SetPoint("TOP", 0, -12)
  b.title = K.Text(b, p[2], "body")
  b.title:SetPoint("TOP", b.icon, "BOTTOM", 0, -7)
  b.sub = K.Text(b, p[4], "body", C.dim)
  b.sub:SetPoint("TOPLEFT", 10, -56)
  b.sub:SetJustifyH("CENTER") b.sub:SetWordWrap(true)
  b:SetScript("OnClick", el:Does(p[3]))
  K.Hover(b, function() b.plate:SetColors(C.itemOn, C.hotEdge) end, function() b.plate:SetColors(C.panel, C.line) end)
  return b
end, nil, function(_, _, b, w)
  b.sub:SetWidth(w - 20)
  return math.max(94, 66 + math.ceil(b.sub:GetStringHeight() or 0))
end)

local function Create()
  local goal = Find(B.GOALS, state.goal) or B.GOALS[1]
  local answers = { pick = state.pick, unit = state.pick and state.pick.unit }
  for k, v in pairs(state.answers) do answers[k] = v end
  local cfg = B.DefaultCfg("icon")
  cfg.triggers = { goal.make(answers, goal) }
  local s = LP.New("simple", state.group)
  s.cfg = cfg
  s.code = B.Generate(cfg)
  local name = state.pick and (state.pick.label or state.pick.name) or ""
  if strtrim(tostring(name)) == "" then name = B.CardLine(cfg, nil, "when") end
  if name == "" then name = goal.label end
  s.name = LP.UniqueName(name, s.id)
  if state.pick and state.pick.icon then s.icon = state.pick.icon end
  state.pick = nil
  LP.SelectSnippet(s.id)
end

local function NewLua()
  local s = LP.New("code", state.group)
  LP.SelectSnippet(s.id)
  if W.current.Rename then W.current.Rename() end
end

local function Goal() return Find(B.GOALS, state.goal) or B.GOALS[1] end
local function Named(goal) return goal.search ~= nil or goal.key == "boss" end

local TITLE = { aura = "Follow a buff", cooldown = "Cooldown" }
local ASK = { aura = "Type a buff, debuff or number", cooldown = "Type a spell or number", cast = "Any spell, or type one", boss = "Any timer, or type one" }

local function SpellIcon(text)
  local T = LP.Aura and LP.Aura.Triggers
  text = strtrim(tostring(text or ""))
  if text == "" or state.goal == "boss" or not (T and T.SpellInfo) then return nil end
  local ok, _, icon = pcall(T.SpellInfo, tonumber(text) or text)
  return ok and icon or nil
end

local function Suggest(text)
  local kind, out = Goal().search, {}
  text = strtrim(text)
  if not kind or #text < 2 or tonumber(text) then return out end
  for _, r in ipairs(LP.Aura.Search(kind, text, 8)) do
    if r.where ~= "typed" then out[#out + 1] = { label = r.name, value = r.name, icon = r.icon, tag = r.where } end
  end
  return out
end

-- What the typed name stands for: something you clicked, something the game knows, or only the name.
local function Resolve(text)
  if state.pick and state.pick.name == text then return state.pick end
  local kind = Goal().search
  for _, r in ipairs(kind and LP.Aura.Search(kind, text, 40) or {}) do
    if r.where ~= "typed" and r.name:lower() == text:lower() then return r end
  end
  return { name = text }
end

local function Ready()
  local goal = Goal()
  return not Named(goal) or goal.optional or strtrim(which.edit:GetText() or "") ~= ""
end

local function Make()
  if not Ready() then which.edit:SetFocus() return end
  local goal, text = Goal(), strtrim(which.edit:GetText() or "")
  state.pick = Named(goal) and text ~= "" and Resolve(text) or nil
  if state.pick and goal.search and not state.pick.icon and not SpellIcon(text) and LP.Notice then
    LP.Notice("Check the name", "The game can't find \226\128\156" .. text .. "\226\128\157. If your snippet never shows, type the spell ID.", "warn", 8)
  end
  Create()
end

local function Choose(goal)
  state.chosen, state.goal, state.pick, state.answers = true, goal, nil, {}
  K.Suggest.Hide()
  which.edit:SetText("")
  which.hint:SetText(ASK[goal] or "")
  UI.Refresh()
end

local MOST = 6
local function BuildRecent(parent)
  local made = {}
  local f = K.Chips(parent, {}, 300)
  f.tall = true
  function f:Refresh()
    for _, c in pairs(made) do c:Hide() end
    wipe(self.chips)
    for i, r in ipairs(LP.Aura.Recent()) do
      if i > MOST then break end
      local c = made[r.name]
      if not c then
        c = K.Chip(self, r.name, function() return state.pick ~= nil and state.pick.name == r.name end, function()
          state.pick, state.answers.unit = r, r.unit
          LP.Aura.Container.Learn(r.name, r.id)
          which.edit:SetText(r.name)
          UI.Refresh()
        end)
        made[r.name] = c
      end
      c:Show() c:Refresh()
      self.chips[i] = c
    end
  end
  return f
end

local function Specs()
  local specs = {
    { label = "Name", kind = "custom", show = function() return Named(Goal()) end, make = function(row)
      which = K.Input(row, 240, function() return which and which.edit:GetText() or "" end, function() end, false, ASK.aura, SpellIcon, Suggest)
      which.edit:HookScript("OnTextChanged", function(self)
        if state.pick and state.pick.name ~= strtrim(self:GetText() or "") then state.pick = nil end
        UI.Refresh()
      end)
      which.onEnter = Make
      return which
    end },
    { label = "Seen just now", kind = "custom", show = function() return state.goal == "aura" and #LP.Aura.Recent() > 0 end, make = BuildRecent },
    { label = "Watch", kind = "choice", select = true, items = B.TRIGGER_TYPES, show = function() return state.goal == "other" end,
      get = function() return state.answers.type or "aura" end, set = function(v) state.answers.type = v end },
  }
  for _, goal in ipairs(B.GOALS) do
    for _, q in ipairs(goal.questions) do
      if not (goal.key == "aura" and q.key == "when") then
        specs[#specs + 1] = { label = q.label, kind = "choice", seg = true, items = q.items, show = function() return state.goal == goal.key end,
          get = function() local v = state.answers[q.key] if v == nil then v = q.items[1].value end return v end,
          set = function(v) state.answers[q.key] = v end }
      end
    end
  end
  return specs
end

local function OtherItems()
  local items = {}
  for _, g in ipairs(B.GOALS) do
    if g.key ~= state.goal then items[#items + 1] = { text = g.label, sub = g.desc, onClick = function() Choose(g.key) end } end
  end
  return items
end

local function Start(goal) return function() Choose(goal) which.edit:SetFocus() end end
local STARTS = {
  { "eye", "Follow a buff", Start("aura"), "While a buff or debuff is on" },
  { "clock", "Cooldown", Start("cooldown"), "When a spell is ready again" },
  { "move", "Click a buff", function()
    Picker.Start(function(got)
      state.goal, state.pick, state.answers = "aura", got, {}
      Create()
    end)
  end, "Click one on your screen" },
  { "code", "Own code", NewLua, "Write it yourself in Lua" },
  { "share", "Import", function() W.Show("import") end, "From someone else" },
}

-- The same choices as a menu, for a right click on the empty part of the list.
function W.NewItems()
  local items = {}
  for i, s in ipairs(STARTS) do
    items[i] = { text = s[2], sub = s[4], icon = s[1], onClick = function() W.Show("new") s[3]() end }
  end
  items[#items + 1] = { separator = true }
  items[#items + 1] = { text = "New group", icon = "plus", onClick = function() W.NewGroup() end }
  return items
end

local function Chosen() return state.chosen end
local function None() return #LuaPadDB.snippets == 0 end
local tiles = { cols = 3, space = 8, show = function() return not state.chosen end }
for i, s in ipairs(STARTS) do tiles[i] = UI.Tile(s) end

UI.Page("new", { mode = "low",
  title = function() return state.chosen and (TITLE[state.goal] or Goal().label) or None() and "Make your first snippet" or "What do you want to make?" end,
  back = function() if state.chosen then state.chosen = nil UI.Refresh() else W.OpenSelected() end end,
  backShow = function() return state.chosen or not None() end,
  enter = function(group)
    state.group = type(group) == "string" and group or nil
    state.chosen, state.pick, state.answers = nil, nil, {}
    which.edit:SetText("")
  end,
  UI.Scroll { grow = true, key = function() return state.chosen and state.goal or "" end,
    UI.Grid(tiles),
    UI.Icon { "plus", word = "New group", tip = "Keeps snippets together in the list", show = function() return not state.chosen and not None() end, onClick = function() W.NewGroup() end },
    UI.Form { specs = Specs(), show = Chosen },
  },
  UI.Row { h = K.CTRL_H, gap = 8, pad = -2, show = Chosen,
    UI.Button { "Watch something else \226\128\186", style = "lime", menu = OtherItems, menuW = 220, menuAt = "above" },
    UI.Space { grow = true },
    UI.Button { "Make it", style = "on", able = Ready, onClick = Make },
  },
})
