local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local F = LP.Fields
local App = LP.App
local R = LP.RuleState
local ui = LP.RuleState.ui

local function WithKey(text, key) return text .. "  " .. LP.Look.Hex("dim") .. key .. "|r" end

function R.BuildHead(parent)
  ui.head = CreateFrame("Frame", nil, parent)
  ui.head:SetHeight(26)
  ui.head:SetPoint("TOPLEFT") ui.head:SetPoint("TOPRIGHT")
  ui.head:SetScript("OnSizeChanged", function() if R.s and ui.head.done then R.RefreshHead() end end)
  ui.head.name = K.Text(ui.head, "", "h")
  ui.head.icon = LP.IconPicker.Button(ui.head, function() return R.s end)
  ui.head.icon:SetPoint("LEFT")
  ui.head.name:SetPoint("LEFT", ui.head.icon, "RIGHT", 8, 0)
  ui.head.nameBtn = CreateFrame("Button", nil, ui.head)
  ui.head.nameBtn:SetAllPoints(ui.head.name)
  ui.head.nameBtn:SetScript("OnDoubleClick", function() R.Rename() end)
  K.Tip(ui.head.nameBtn, function() return ui.head.cut and R.s and R.s.name or "Double-click to rename" end, nil,
    function() return ui.head.cut and "Double-click to rename" or nil end)
  ui.head.rename = W.RenameBar(ui.head, function() return R.s and R.s.name end, function(v) if R.s then App.Rename(R.s, v) end end)
  ui.head.done = K.Button(ui.head, "Done", function() App.Done(R.s) end, "on")
  ui.head.done:SetPoint("RIGHT", -K.HEAD_R, 0)
  K.Tip(ui.head.done, function() return App.IsDirty(R.s) and "Save it and go back to the list" or "Back to the list" end)
  ui.head.more = K.IconButton(ui.head, "dots", "More", function(self) R.Menu(self) end, "More", nil)
  ui.head.more.forceIcon = true ui.head.more:Arrange()
  ui.head.more:SetPoint("RIGHT", ui.head.done, "LEFT", -6, 0)
  ui.head.switch = K.Switch(ui.head, function() return R.s and R.s.enabled end, function(v) App.SetEnabled(R.s, v) end, true)
  ui.head.switch:SetPoint("RIGHT", ui.head.more, "LEFT", -4, 0)
  ui.head.undo = K.Button(ui.head, "Undo", function() R.Undo() end)
  ui.head.undo:SetPoint("RIGHT", ui.head.switch, "LEFT", -8, 0)
  K.Tip(ui.head.undo, "Undo", "Ctrl Z", function() return R.UndoWords() end)
  ui.head.play = K.PlayButton(ui.head, function() LP.Canvas.Play(R.s) end)
  ui.head.play:SetPoint("RIGHT", ui.head.undo, "LEFT", -8, 0)
  K.Tip(ui.head.play, function() return not LP.Canvas.Playing() and "Try it with made-up values" or nil end)
  ui.now = K.Text(parent, "", "body", C.dim)
  ui.now:SetPoint("BOTTOMLEFT", 0, 5) ui.now:SetPoint("RIGHT")
  ui.head:SetScript("OnUpdate", function(self, elapsed)
    self.t = (self.t or 0) + elapsed
    if self.t > 0.5 then self.t = 0 R.UpdateNow() end
  end)
end

function R.Rename() ui.head.rename:Open() end

function R.RefreshHead()
  local s = R.s
  ui.head.icon:Refresh()
  ui.head.name:SetText(s.name or "")
  ui.head.switch:Refresh()
  local word = LP.Canvas.Playing() and "Stop" or LP.Canvas.PlayWord(s)
  ui.head.play:SetShown(word ~= nil)
  if word then ui.head.play:SetText(word) end
  ui.head.undo:Show()
  ui.head.undo:SetUsable(R.UndoWords() ~= nil)
  local first = word and ui.head.play or ui.head.undo
  local room = math.max(40, (first:GetLeft() or 0) - (ui.head:GetLeft() or 0) - 32 - 12)
  ui.head.name:SetWidth(0)
  local full = math.ceil(ui.head.name:GetStringWidth() or 0) + 1
  ui.head.cut = room < full
  ui.head.name:SetWidth(math.min(full, room))
end

function R.Bottom() return (ui.now:GetText() or "") ~= "" and 24 or 0 end

function R.UpdateNow()
  local s = R.s
  if not s then return end
  local text, c = LP.Canvas.Sees(s) and "" or "Nothing to see on your screen", C.dim
  if not s.enabled then text = "This snippet is off"
  elseif LP.Status(s) == "error" then text, c = "Stopped with an error", C.red
  elseif LP.Aura.ByGame(s.id) then text = "Drawn by the game"
  elseif LP.Aura.IsPaused(s.id) then text, c = "The game hides this now", C.blue end
  local room = R.Bottom()
  ui.now:SetText(text)
  if room ~= R.Bottom() then W.Relayout() end
  ui.now:SetTextColor(c[1], c[2], c[3], 1)
end

function R.LookMenu(anchor)
  local s, items = R.s, {}
  for _, x in ipairs(LuaPadDB.snippets) do
    if x ~= s and x.mode == "simple" and type(x.cfg) == "table" and x.cfg.kind == s.cfg.kind then
      items[#items + 1] = { text = x.name or "Untitled", onClick = function() if App.CopyLook(s, x) then F.changed() end end }
    end
  end
  if #items == 0 then items[1] = { text = "There is no other snippet like this one", dim = true } end
  K.Menu(anchor, items, 220)
end

function R.CopyForSpell(anchor)
  if not ui.copyPop then
    ui.copyPop = CreateFrame("Frame", nil, ui.root)
    ui.copyPop:SetSize(300, 96)
    ui.copyPop:SetFrameStrata("DIALOG")
    ui.copyPop:EnableMouse(true)
    K.OnEscape(ui.copyPop, ui.copyPop.Hide)
    K.Focus.Modal(ui.copyPop)
    K.Plate(ui.copyPop, K.R_PANEL, C.field, C.line)
    local t = K.Text(ui.copyPop, "Same snippet for another spell", "body", C.ink)
    t:SetPoint("TOPLEFT", 12, -10)
    local spell = ""
    local suggest = LP.Parts and LP.Parts.Suggester and LP.Parts.Suggester("names")
    local function iconFor(text)
      local T = LP.Aura and LP.Aura.Triggers
      local first = strtrim(tostring(text or ""))
      if first == "" or not (T and T.SpellInfo) then return nil end
      local ok, _, icon = pcall(T.SpellInfo, tonumber(first) or first)
      return ok and icon or nil
    end
    ui.copyPop.input = K.Input(ui.copyPop, 276, function() return spell end, function(v) spell = v or "" end, false, "Spell name or ID", iconFor, suggest)
    ui.copyPop.input:SetPoint("TOPLEFT", 12, -30)
    local function go()
      spell = ui.copyPop.input.edit:GetText() or spell
      if App.CopyForSpell(R.s, spell) then ui.copyPop:Hide() end
    end
    ui.copyPop.input.onEnter = go
    ui.copyPop.go = K.Button(ui.copyPop, "Make copy", go, "on")
    ui.copyPop.go:SetPoint("BOTTOMRIGHT", -12, 10)
    ui.copyPop.cancel = K.Button(ui.copyPop, "Cancel", function() ui.copyPop:Hide() end, "quiet")
    ui.copyPop.cancel:SetPoint("RIGHT", ui.copyPop.go, "LEFT", -10, 0)
  end
  ui.copyPop:ClearAllPoints()
  K.Place(ui.copyPop, anchor)
  ui.copyPop:Show()
  ui.copyPop.input.edit:SetText("")
  ui.copyPop.input.edit:SetFocus()
end

local function WatchesSpell(cfg)
  for _, t in ipairs(cfg and cfg.triggers or {}) do
    if t.type == "aura" or t.type == "cooldown" or t.type == "cast" or t.type == "cdm" then return true end
  end
end

function R.Duplicate() local c = LP.Duplicate(R.s) if c then LP.SelectSnippet(c.id) end end
function R.Export() if LP.Share then W.Show("import", { text = LP.Share.Export(R.s) }) end end

local function VersionItems(s)
  local items = {}
  for i, v in ipairs(type(s.history) == "table" and s.history or {}) do
    local newer = i == 1 and s.savedCfg or (s.history[i - 1] or {}).cfg
    local ok, what = pcall(R.ChangeWords, newer or s.cfg, v.cfg or s.cfg)
    items[#items + 1] = { text = WithKey("Saved " .. (date and date("%H:%M", v.time) or ""), App.Ago(v.time)),
      sub = ok and type(v.cfg) == "table" and what ~= "last change" and what or nil, onClick = function() App.UseVersion(s, i) end }
  end
  if #items == 0 then items[1] = { text = "No older versions yet", dim = true } end
  return items
end

function R.Menu(anchor)
  local s = R.s
  local shows = s.cfg and s.cfg.kind ~= "none"
  local items = {}
  local function add(t) items[#items + 1] = t end
  if App.IsDirty(s) then add({ text = WithKey("Save", "Ctrl S"), icon = "save", onClick = function() App.Save(s) end }) end
  add({ text = "Rename", icon = "text", onClick = function() R.Rename() end })
  local copies = { { text = "Duplicate", onClick = R.Duplicate } }
  if WatchesSpell(s.cfg) then copies[#copies + 1] = { text = "For another spell", onClick = function() R.CopyForSpell(anchor) end } end
  if shows then copies[#copies + 1] = { text = "Copy the look of\226\128\166", onClick = function() C_Timer.After(0, function() R.LookMenu(anchor) end) end } end
  if #copies > 1 then add({ text = "Copy", icon = "copy", sub = copies })
  else add({ text = "Duplicate", icon = "copy", onClick = R.Duplicate }) end
  for _, it in ipairs(W.ShareItems(s)) do add(it) end
  local groups = {}
  local function moveTo(name) s.folder = name LP.ReevaluateLoads() App.Refresh() end
  for _, g in ipairs(LP.Groups and LP.Groups() or {}) do
    if g.name ~= s.folder then groups[#groups + 1] = { text = g.name, onClick = function() moveTo(g.name) end } end
  end
  groups[#groups + 1] = { text = "New group", icon = "plus", onClick = function() W.NewGroup({ s }) end }
  if s.folder then groups[#groups + 1] = { text = "Take out of the group", onClick = function() moveTo(nil) end } end
  add({ text = "Put in a group", icon = "layers", sub = groups })
  add({ text = "Older versions", icon = "clock", sub = VersionItems(s) })
  add({ text = "Show the Lua code", icon = "code", onClick = function() W.Show("lua", s) end })
  if App.IsDirty(s) then
    local lines = App.RevertSummary(s)
    add({ text = "Undo all", icon = "undo", sub = (#lines > 0 and lines[1] or "Goes back to your last save"), onClick = function() App.Revert(s) end })
  end
  add({ separator = true })
  add({ text = "Delete", icon = "trash", onClick = function() App.Delete(s) end })
  K.Menu(anchor, items, 190)
end
