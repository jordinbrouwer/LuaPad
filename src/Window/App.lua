local LP = LuaPad
local W = LP.Screen
local B = LP.Builder
local App = {}
LP.App = App

function App.Current() return LP.Get(LuaPadDB.selected) end

function App.Prepare(s)
  if s and s.mode == "simple" then
    s.cfg = B.EnsureCfg(s)
    if s.savedCode == nil then
      s.savedCode = s.code
      s.savedCfg = LP.DeepCopy(s.cfg)
      if s.fresh and s.enabled and not LP.Incomplete(s) then LP.Run(s.id) end
    end
    local clean, beside = not App.IsDirty(s), B.OwnBeside(s.cfg)
    local moved = clean and B.MoveTexts(s.cfg, LP.Group and LP.Group(s.folder))
    if beside or moved then s.code = B.Generate(s.cfg) end
    if clean and (beside or moved) then
      s.savedCode, s.savedCfg = s.code, LP.DeepCopy(s.cfg)
      if s.enabled and not LP.Incomplete(s) then LP.Run(s.id) end
    end
  end
end

-- A field saves when it loses focus: that has to happen while its own snippet is still the open one.
local function LeaveField()
  local box = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  if box and box.ClearFocus then box:ClearFocus() end
end

function LP.SelectSnippet(id)
  local s = LP.Get(id)
  if s ~= App.Current() then LeaveField() end
  LuaPadDB.selected = s and id or nil
  if not s then return W.Show("new") end
  App.Prepare(s)
  if s.mode == "simple" then s.draft = nil end
  W.Show(s.mode == "simple" and "rule" or "lua", s)
end

function W.OpenSelected()
  if App.Current() then LP.SelectSnippet(LuaPadDB.selected) else W.Home() end
end

-- Saves and goes back to the list. Stays open when it can't be saved yet.
function App.Done(s)
  if App.IsDirty(s) and not App.Save(s) then return end
  App.Close()
end

-- Goes back to the list and keeps what you changed, the same as opening another snippet.
function App.Close()
  LeaveField()
  LP.RuleState.open, LP.RuleState.opt, LuaPadDB.ruleView = nil, nil, nil
  W.Show("list")
end

function App.IsDirty(s) return s and LP.IsDirty and LP.IsDirty(s) or false end

function App.Save(s, code, auto)
  s = s or App.Current()
  if not s then return end
  if s.mode == "simple" and not auto then LeaveField() end
  local problem = s.enabled and LP.Incomplete(s)
  if problem then
    if LP.Notice then LP.Notice("Not saved", problem, "warn", 6) end
    return false
  end
  if code then s.draft = code end
  local last = s.history and s.history[1]
  if not (auto and last and time() - (last.time or 0) < 300) then LP.RememberVersion(s) end
  if not auto and LP.RuleState and LP.RuleState.ResetUndo then LP.RuleState.ResetUndo(s) end
  if s.mode == "simple" then
    s.luaDraft = nil
    s.savedCode = s.code
    s.savedCfg = LP.DeepCopy(s.cfg)
  else
    s.code = s.draft or s.code
  end
  s.draft = nil
  if not auto and s.fresh and not s.enabled and LP.Setting("newOnAtSave") == 1 and not LP.Incomplete(s)
    and not LP.CheckSyntax(s.code or "") and not (s.mode ~= "simple" and s.code == LP.TEMPLATE) then
    s.fresh = nil
    LP.SetEnabled(s.id, true)
    if LP.CheckReload then LP.CheckReload(s.code) end
  elseif s.enabled then
    LP.Run(s.id)
    if LP.CheckReload then LP.CheckReload(s.code) end
  else
    LP.ClearError(s.id)
  end
  App.Refresh()
  return true
end

local waiting = {}
function App.AutoSave()
  local every = LP.Setting("autoSave")
  if every == 0 or not LuaPadDB or InCombatLockdown() then return end
  local now = GetTime()
  for _, s in ipairs(LuaPadDB.snippets) do
    if not App.IsDirty(s) then waiting[s.id] = nil
    else
      local text, w = s.mode == "simple" and s.code or s.draft, waiting[s.id]
      if not w then w = { since = now, text = text, at = now } waiting[s.id] = w end
      if w.text ~= text then w.text, w.at = text, now end
      if now - w.since >= every and now - w.at >= 2 and not s.luaDraft and not LP.Incomplete(s) and not LP.CheckSyntax(text or "") then
        waiting[s.id] = nil
        App.Save(s, nil, true)
      end
    end
  end
end
C_Timer.NewTicker(1, App.AutoSave)

function App.Revert(s)
  s = s or App.Current()
  if not s then return end
  LeaveField()
  if s.mode == "simple" then
    s.luaDraft = nil
    if s.savedCfg then
      s.cfg = LP.DeepCopy(s.savedCfg)
      s.code = s.savedCode
    end
  else
    s.draft = nil
  end
  LP.SelectSnippet(s.id)
end

function App.SetEnabled(s, on)
  if on then
    local problem = LP.Incomplete(s)
    if problem then
      if LP.Notice then LP.Notice("You can't switch it on yet", problem, "warn", 6) end
      return false
    end
  end
  LP.SetEnabled(s.id, on)
  if on and LP.CheckReload then LP.CheckReload(s.code) end
  App.Refresh()
  return true
end

function App.Delete(s, quiet)
  local index, wasOn = 1, s.enabled
  for i, x in ipairs(LuaPadDB.snippets) do if x == s then index = i end end
  if LP.CodeEditor and LP.CodeEditor.ForgetHistory then LP.CodeEditor.ForgetHistory(s.id) end
  LP.Delete(s.id)
  if #LuaPadDB.snippets == 0 or LuaPadDB.selected == s.id then
    LuaPadDB.selected = nil
    W.Home()
  else App.Refresh() end
  if LP.Notice and not quiet then
    LP.Notice("Moved to Trash", s.name or "Untitled", "trash", 6, function() App.Undelete(s, index, wasOn) end, "Undo")
  end
  return index, wasOn
end

function App.Undelete(s, index, wasOn)
  for i, entry in ipairs(LP.Trash()) do
    if entry.snippet == s then
      local back = LP.Restore(i)
      if not back then return end
      local list = LuaPadDB.snippets
      table.remove(list)
      table.insert(list, math.min(index or #list + 1, #list + 1), back)
      if wasOn then LP.SetEnabled(back.id, true) end
      LP.SelectSnippet(back.id)
      return back
    end
  end
end

function App.Ago(t)
  local d = math.max(0, time() - (tonumber(t) or 0))
  if d < 60 then return "just now" end
  if d < 3600 then return math.floor(d / 60) .. " min ago" end
  if d < 86400 then return math.floor(d / 3600) .. " h ago" end
  local n = math.floor(d / 86400)
  return n == 1 and "yesterday" or n .. " days ago"
end

function App.UseVersion(s, i)
  if LP.UseVersion(s, i) then LP.SelectSnippet(s.id) App.Refresh() return true end
end

local STEP_WORDS = { { "when", "When" }, { "show", "Show" }, { "change", "Change" }, { "also", "Also do" }, { "only", "Only when" } }

function App.RevertSummary(s)
  local out = {}
  if not s then return out end
  if s.mode == "simple" and s.savedCfg then
    for _, st in ipairs(STEP_WORDS) do
      local okA, now = pcall(B.CardLine, s.cfg, s, st[1])
      local okB, was = pcall(B.CardLine, s.savedCfg, s, st[1])
      now, was = okA and now or "", okB and was or ""
      if now ~= was then out[#out + 1] = st[2] .. ": " .. (now ~= "" and now or "nothing") .. " \226\134\146 " .. (was ~= "" and was or "nothing") end
    end
    if #out == 0 and s.luaDraft then out[1] = "The Lua code you typed yourself" end
  elseif s.mode ~= "simple" and s.draft and s.draft ~= s.code then
    local function Count(text)
      local c = {}
      for line in ((text or "") .. "\n"):gmatch("([^\n]*)\n") do c[line] = (c[line] or 0) + 1 end
      return c
    end
    local new, old = Count(s.draft), Count(s.code)
    local plus, minus = 0, 0
    for line, n in pairs(new) do plus = plus + math.max(0, n - (old[line] or 0)) end
    for line, n in pairs(old) do minus = minus + math.max(0, n - (new[line] or 0)) end
    out[1] = ("+%d / \226\136\146%d lines"):format(plus, minus)
  end
  return out
end

local ONE_SPELL = { cooldown = true, cdm = true, charges = true, usable = true, overlay = true }
local PLACE = { "point", "x", "y", "anchorFrame", "anchorTo", "relPoint", "relativePoint" }
function App.CopyLook(s, from)
  if not (s and from and s.cfg and from.cfg and type(from.cfg.display) == "table") then return false end
  local d, keep = LP.DeepCopy(from.cfg.display), s.cfg.display or {}
  for _, k in ipairs(PLACE) do d[k] = keep[k] end
  s.cfg.display = d
  s.cfg.anim = LP.DeepCopy(from.cfg.anim)
  s.code = B.Generate(s.cfg)
  return true
end

function App.CopyForSpell(s, spell)
  spell = strtrim(tostring(spell or ""))
  if spell == "" or not (s and s.mode == "simple") then return nil end
  local copy = LP.Duplicate(s)
  if not copy then return nil end
  copy.cfg = LP.DeepCopy(s.cfg)
  for _, t in ipairs(copy.cfg.triggers or {}) do
    if t.type == "aura" then t.names = spell
    elseif ONE_SPELL[t.type] then t.spell = tonumber(spell) or spell
    elseif t.type == "cast" then t.spells = spell end
  end
  local icon = copy.cfg.display and copy.cfg.display.icon
  if type(icon) == "table" and icon.source == "fixed" then icon.source = "trigger" end
  local kind = B.Find and B.Find(B.KINDS, copy.cfg.kind)
  local word = copy.cfg.kind == "none" and "alert" or kind and kind.label and kind.label:lower() or tostring(copy.cfg.kind or "rule")
  copy.name = LP.UniqueName(spell .. " " .. word, copy.id)
  copy.code = B.Generate(copy.cfg)
  copy.savedCode, copy.savedCfg, copy.draft, copy.luaDraft = copy.code, LP.DeepCopy(copy.cfg), nil, nil
  LP.SelectSnippet(copy.id)
  return copy
end

function App.Rename(s, text)
  text = strtrim(text or "")
  if text ~= "" then s.name = LP.UniqueName(text, s.id) end
  App.Refresh()
end

function App.Adding(s)
  local f = LP.RuleState and LP.RuleState.fresh
  return f and f.cfg == s.cfg or false
end
function App.Dot(s)
  local C = LP.Look.C
  if not s.enabled then return C.dotOff end
  local kind, text = LP.Status(s)
  if kind == "error" then return C.red end
  if s.mode == "simple" and LP.Incomplete and LP.Incomplete(s) and not App.Adding(s) then return C.amber end
  if kind == "heavy" then return C.amber end
  if kind == "ok" then return C.dotOn end
  return text == "Off" and C.dotOff or C.blue
end

function App.Refresh()
  if not W.frame or not W.frame:IsShown() then return end
  if W.RefreshList then W.RefreshList() end
  if W.current and W.current.Refresh then W.current.Refresh() end
end

function LP.ToggleEditor() W.Toggle() end
function LP.IsEditorShown() return W.frame ~= nil and W.frame:IsShown() end
function LP.OpenSnippet(id)
  if W.Fighting(function() LP.OpenSnippet(id) end) then return end
  W.Build()
  W.frame:Show()
  if LP.Get(id) then LP.SelectSnippet(id) elseif not W.current then W.Home() end
end
function LP.IsShowingSnippet(id) return LP.IsEditorShown() and LuaPadDB.selected == id end
LP.OnStateChanged = function() App.Refresh() end
LP.OnAutoOff = function() App.Refresh() end

function LP.ShowView(key)
  if key == "explorer" then return LP.OpenSnippet() end
  if key == "extensions" then key = "settings" end
  W.Show(key)
end

local Window = LP.Window or {}
LP.Window = Window
function Window.ApplyEscape()
  if not UISpecialFrames then return end
  for i = #UISpecialFrames, 1, -1 do
    if UISpecialFrames[i] == "LuaPadWindow" then table.remove(UISpecialFrames, i) end
  end
  if LP.Setting("escapeCloses") == 1 then table.insert(UISpecialFrames, "LuaPadWindow") end
end
function Window.ApplyAppearance()
  local f = W.frame
  if not f then return end
  local scale = (LP.Setting("windowScale") or 100) / 100
  local old = f:GetScale()
  if math.abs(old - scale) > 0.001 then
    f:SetScale(scale)
    local at = LuaPadDB.win3
    for _, side in ipairs({ "left", "right", "bottom" }) do
      if at and at[side] then at[side] = at[side] * old / scale end
    end
    W.PlaceWindow()
  end
  f:SetAlpha((LP.Setting("windowAlpha") or 100) / 100)
end
function Window.StartPicker()
  LP.Extensions.Use("LuaPad_FramePicker", function() LP.Inspector.Start() end)
end
function Window.ExtensionsChanged() App.Refresh() end

