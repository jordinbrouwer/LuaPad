local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local App = LP.App
local List = LP.List

local block

function W.ListDropTarget()
  if not List.scroll:IsMouseOver() then return nil end
  for _, r in ipairs(List.rows) do
    if r:IsShown() and r.IsMouseOver and r:IsMouseOver() then return r end
  end
end

local function GroupOfRow(r) return r.group or (r.snippet and LP.Group(r.snippet.folder or "") and r.snippet.folder) or nil end

-- Everything that goes along when you drag s, in the order you see it.
local function Block(s)
  if not List.picked[s] then return { s }, { [s] = true } end
  local out, has = {}, {}
  local function add(x) if x and List.picked[x] and not has[x] then has[x] = true out[#out + 1] = x end end
  for _, r in ipairs(List.rows) do if r:IsShown() then add(r.snippet) end end
  for _, x in ipairs(LuaPadDB.snippets) do add(x) end
  return out, has
end

local function UpperHalf(r)
  local _, y = GetCursorPosition()
  local _, middle = r:GetCenter()
  return y / r:GetEffectiveScale() > middle
end

local function Update()
  local target = W.ListDropTarget()
  local group = target and GroupOfRow(target)
  for _, r in ipairs(List.rows) do
    local isHead = r.group ~= nil and r.group == group
    local here = r == target and r.snippet ~= nil and r.snippet ~= List.dragging
    r.line:SetShown(here)
    if here then
      local side, y = UpperHalf(r) and "TOP" or "BOTTOM", UpperHalf(r) and 1 or -1
      r.line:ClearAllPoints()
      r.line:SetPoint(side .. "LEFT", r, side .. "LEFT", 8, y)
      r.line:SetPoint(side .. "RIGHT", r, side .. "RIGHT", -8, y)
    end
    r:SetAlpha(r.snippet and block[r.snippet] and K.OFF or 1)
    if r.group then
      r:Choose(isHead)
      K.Font(r.text, "body", isHead and C.lime or C.dim)
      r.count:SetText(isHead and "drop here" or r.countText)
    end
  end
  if block.n > 1 then K.DragChip(block.n .. " snippets") end
end

function W.ListDragStart(s)
  local list, has = Block(s)
  has.n = #list
  List.dragging, block = s, has
  List.frame:SetScript("OnUpdate", Update)
end

function W.ListDragStop()
  local s, target = List.dragging, W.ListDropTarget()
  List.frame:SetScript("OnUpdate", nil)
  List.dragging, block = nil, nil
  K.DragChip(nil)
  for _, r in ipairs(List.rows) do r:SetAlpha(1) end
  if s and target and target.snippet ~= s then W.ListDrop(s, target, target.snippet and UpperHalf(target)) else W.RefreshList() end
end

-- above: before the row you drop it on. The name of a group is the top of that group.
function W.ListDrop(s, target, above)
  local list, has = Block(s)
  local folder, at, new = GroupOfRow(target), target.snippet, {}
  if not at then
    above = true
    for _, x in ipairs(LuaPadDB.snippets) do
      if not has[x] and (LP.Group(x.folder or "") and x.folder or nil) == folder then at = x break end
    end
  end
  local function put() for _, x in ipairs(list) do x.folder = folder new[#new + 1] = x end end
  for _, x in ipairs(LuaPadDB.snippets) do
    if x == at and above then put() end
    if not has[x] then new[#new + 1] = x end
    if x == at and not above then put() end
  end
  if not at then put() end
  LuaPadDB.snippets = new
  LP.ReevaluateLoads()
  App.Refresh()
end
