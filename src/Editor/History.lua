local LP = LuaPad
local CE = LP.CodeEditor

local hist = {}

function CE.History(id)
  local h = hist[id]
  if not h then
    h = { undo = {}, redo = {}, t = 0 }
    hist[id] = h
  end
  return h
end

function CE.ForgetHistory(id)
  hist[id] = nil
end

local function DiffAt(a, b)
  local n, i = math.min(#a, #b), 1
  while i <= n and a:byte(i) == b:byte(i) do i = i + 1 end
  return i - 1
end

local function ChangeEnd(a, b)
  local p = DiffAt(a, b)
  local i, j = #a, #b
  while i > p and j > p and a:byte(i) == b:byte(j) do i, j = i - 1, j - 1 end
  return j
end

function CE.Push(stack, text)
  stack[#stack + 1] = text
  while #stack > LP.Setting("undoSteps") do table.remove(stack, 1) end
end

function CE.Record(id, before, after)
  local h = CE.History(id)
  local now = GetTime()
  local at, delta = DiffAt(before, after), #after - #before
  local ch = delta > 0 and after:sub(at + 1, at + 1) or before:sub(at + 1, at + 1)
  local small = (delta == 1 or delta == -1) and not ch:find("%s")
  local dir = delta > 0 and 1 or -1
  if not (small and h.small and h.dir == dir and now - h.t < 1.2) then
    CE.Push(h.undo, before)
  end
  h.small, h.dir, h.t = small, dir, now
  wipe(h.redo)
end

local function Step(from, to)
  local s = LP.Current()
  if not s or CE.readOnly then return end
  local h = CE.History(s.id)
  local text = table.remove(h[from])
  if not text then return end
  CE.Push(h[to], CE.lastPlain)
  h.small = false
  CE.SetPlain(text, ChangeEnd(CE.lastPlain, text))
end

function CE.Undo() Step("undo", "redo") end
function CE.Redo() Step("redo", "undo") end

function CE.Revert(id, saved)
  local h = CE.History(id)
  CE.Push(h.undo, CE.lastPlain)
  wipe(h.redo)
  h.small = false
  CE.SetPlain(saved, ChangeEnd(CE.lastPlain, saved))
end
