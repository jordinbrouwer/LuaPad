local LP = LuaPad
local W = LP.Screen
local F = LP.Fields
local B = LP.Builder
local R = LP.RuleState
local Parts = LP.Parts

local UNDO_MAX = 50
local undo = { s = nil, last = nil, back = {}, fwd = {} }

function R.ResetUndo(s)
  if s and undo.s and s ~= undo.s then return end
  undo.s = R.s
  undo.last = R.cfg and LP.DeepCopy(R.cfg)
  undo.back, undo.fwd = {}, {}
end

function R.ChangeWords(from, to)
  for _, st in ipairs(R.STEPS) do
    local okA, a = pcall(B.CardLine, from, R.s, st[1])
    local okB, b = pcall(B.CardLine, to, R.s, st[1])
    a, b = okA and a or "", okB and b or ""
    if a ~= b then
      if a == "" then return "what you added to " .. st[2] end
      if #a > 60 then a = a:sub(1, 57):gsub("[\192-\255]?[\128-\191]*$", "") .. "\226\128\166" end
      return st[2] .. " goes back to \226\128\156" .. a .. "\226\128\157"
    end
  end
  return "last change"
end

local function Remember(others)
  if undo.s ~= R.s or not undo.last then R.ResetUndo() return end
  if F.Same(undo.last, R.cfg) then return end
  local was = undo.last
  undo.last = LP.DeepCopy(R.cfg)
  undo.back[#undo.back + 1] = { cfg = was, words = R.ChangeWords(was, R.cfg), others = others }
  if #undo.back > UNDO_MAX then table.remove(undo.back, 1) end
  undo.fwd = {}
end

local function Step(from, to)
  local e = table.remove(from)
  if not e then return end
  local others = {}
  for i, o in ipairs(e.others or {}) do
    others[i] = { s = o.s, cfg = LP.DeepCopy(o.s.cfg) }
    if LP.Get(o.s.id) == o.s then
      o.s.cfg = o.cfg
      o.s.code = B.Generate(o.s.cfg)
      if not (o.s.enabled and LP.Incomplete(o.s)) then LP.App.Save(o.s, nil, true) end
    end
  end
  to[#to + 1] = { cfg = LP.DeepCopy(R.cfg), words = e.words, others = others }
  R.s.cfg = e.cfg
  R.cfg = e.cfg
  undo.last = LP.DeepCopy(e.cfg)
  R.Commit(true)
end
function R.Fresh(step, list, item) R.fresh = { cfg = R.cfg, step = step, list = list, item = item, copy = LP.DeepCopy(item) } end

function R.DropBlank(leaving)
  local f = R.fresh
  if not f then return end
  if f.cfg ~= R.cfg then R.fresh = nil return end
  local there = R.opt == f.step or R.open == f.step and (f.step == "when" or R.openItem ~= nil)
  if there and not leaving then return end
  R.fresh = nil
  if not F.Same(f.item, f.copy) then return end
  for i, x in ipairs(f.list) do
    if x == f.item then
      local blank
      if f.step == "when" then blank = Parts.TriggerProblem(i) else blank = B.ActionProblem(x, "") end
      if not blank then return end
      table.remove(f.list, i)
      R.s.code = B.Generate(R.cfg)
      undo.last = LP.DeepCopy(R.cfg)
      if undo.back[#undo.back] and undo.s == R.s then table.remove(undo.back) end
      if LP.Notice then LP.Notice("Taken away again", "You added something but did not fill it in.", "trash", 4) end
      if W.RefreshList then W.RefreshList() end
      return
    end
  end
end

function R.Undo() Step(undo.back, undo.fwd) end
function R.Redo() Step(undo.fwd, undo.back) end
function R.UndoWords() return undo.s == R.s and undo.back[#undo.back] and undo.back[#undo.back].words or nil end

-- others: the other snippets that moved along, to put back with the same undo.
function R.Commit(fromUndo, others)
  local s = R.s
  if not s or not R.cfg then return end
  if not fromUndo then Remember(others) end
  s.code = B.Generate(R.cfg)
  if W.current and W.current.Layout then W.current.Layout() end
  if W.RefreshList then W.RefreshList() end
end
