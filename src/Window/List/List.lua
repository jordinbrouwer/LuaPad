local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local App = LP.App
local List = LP.List

local function Contents()
  local out, used = {}, {}
  local pinned, whys = {}, {}
  for _, s in ipairs(LuaPadDB.snippets) do
    if s.pinned then
      used[s] = true
      local ok, why = List.Match(s)
      if ok then pinned[#pinned + 1] = s whys[s] = why end
    end
  end
  for _, s in ipairs(List.Sorted(pinned)) do out[#out + 1] = { snippet = s, why = whys[s] } end
  local groups = LP.Groups()
  for _, g in ipairs(groups) do
    local members = {}
    for _, s in ipairs(List.Sorted(LP.GroupSnippets(g.name))) do
      if not used[s] then
        used[s] = true
        local ok, why = List.Match(s)
        if ok then members[#members + 1] = { snippet = s, why = why } end
      end
    end
    local narrowed = List.filter ~= "" or (not K.Simple() and next(List.Chosen()) ~= nil)
    if not narrowed or #members > 0 then
      out[#out + 1] = { group = g.name }
      if not g.collapsed or narrowed then for _, m in ipairs(members) do out[#out + 1] = m end end
    end
  end
  local loose = #out + 1
  for _, s in ipairs(List.Sorted(LuaPadDB.snippets)) do
    if not used[s] and not LP.Group(s.folder or "") then
      local ok, why = List.Match(s)
      if ok then out[#out + 1] = { snippet = s, why = why } end
    end
  end
  if #groups > 0 and out[loose] and loose > 1 then table.insert(out, loose, { head = "Without a group" }) end
  return out
end

local empty, everything

local function RefreshEmpty(count, y)
  local none = List.filter ~= "" and count == 0
  empty:SetShown(none)
  if none then
    empty.text:SetText("Nothing called " .. List.rawFilter .. ".")
    empty.make:SetText("+ Make a snippet for " .. List.rawFilter)
    y = -58
  end
  List.nothing:SetShown(#LuaPadDB.snippets == 0 and #LP.Groups() == 0)
  everything:SetShown(List.filter ~= "")
  if everything:IsShown() then
    everything:SetPoint("TOPLEFT", 5, y - 6)
    y = y - 6 - K.CTRL_H
  end
  return y
end

local seen, seenKb

local function ScrollToNew(sel)
  local now = sel ~= seen and sel or List.kb ~= seenKb and List.kb and List.kb.id
  seen, seenKb = sel, List.kb
  if not now then return end
  for _, r in ipairs(List.rows) do
    if r:IsShown() and r.snippet and r.snippet.id == now then
      local bottom = r.top + r:GetHeight() - List.scroll:GetHeight()
      return List.scroll:SetVerticalScroll(math.max(0, bottom, math.min(r.top, List.scroll:GetVerticalScroll() or 0)))
    end
  end
end

function W.RefreshList()
  if not List.frame then return end
  List.scroll.content:SetWidth(math.max(100, List.scroll:GetWidth() or 0))
  W.ListHead()
  for s in pairs(List.picked) do if not LP.Get(s.id) then List.picked[s] = nil end end
  local many = next(List.picked) ~= nil
  local sel = (W.currentName == "rule" or W.currentName == "lua") and LuaPadDB.selected or nil
  local shown, y = Contents(), 0
  for i, it in ipairs(shown) do
    local s = it.snippet
    local on = s ~= nil and s.id == sel
    if many then on = s ~= nil and List.picked[s] == true end
    y = y - List.DrawRow(i, it, y, on)
  end
  for i = #shown + 1, #List.rows do List.rows[i]:Hide() end
  W.RefreshNotices()
  y = RefreshEmpty(#shown, y)
  W.RefreshBar()
  List.scroll.content:SetHeight(math.max(1, -y))
  ScrollToNew(sel)
  List.scroll:Update()
  LP.Canvas.Refresh()
  if W.CheckUnsaved then W.CheckUnsaved(true) end
end

function W.ListKey(key, searching)
  if not (List.frame and List.frame:IsVisible() and (searching or List.frame:IsMouseOver())) then return false end
  if key ~= "UP" and key ~= "DOWN" and key ~= "ENTER" and key ~= "SPACE" then return false end
  local order, at = {}, nil
  for _, r in ipairs(List.rows) do
    if r:IsShown() and r.snippet then
      order[#order + 1] = r.snippet
      if r.snippet == List.kb then at = #order end
    end
  end
  if #order == 0 then return false end
  if searching and not at then at = key == "ENTER" and 1 or 0
  elseif not at then
    for i, x in ipairs(order) do if x.id == LuaPadDB.selected then at = i end end
  end
  if key == "UP" or key == "DOWN" then
    at = at and math.max(1, math.min(#order, at + (key == "UP" and -1 or 1))) or 1
    List.kb = order[at]
    W.RefreshList()
  elseif List.kb or at then
    local s = List.kb or order[at]
    if key == "ENTER" then List.kb = nil LP.SelectSnippet(s.id)
    else App.SetEnabled(s, not s.enabled) W.RefreshList() end
  end
  return true
end

function W.MakeRuleFor(name)
  local B = LP.Builder
  local goal = B.GOALS[1]
  local cfg = B.DefaultCfg("icon")
  cfg.triggers = { goal.make({ pick = { name = name } }, goal) }
  local s = LP.New("simple")
  s.cfg = cfg
  s.code = B.Generate(cfg)
  s.name = LP.UniqueName(name, s.id)
  List.filter, List.rawFilter = "", ""
  if List.searchBox then List.searchBox.edit:SetText("") List.searchBox.edit:ClearFocus() end
  LP.SelectSnippet(s.id)
  return s
end

local function BuildEmpty()
  empty = CreateFrame("Frame", nil, List.scroll.content)
  empty:SetPoint("TOPLEFT", 0, 0)
  empty:SetPoint("TOPRIGHT", 0, 0)
  empty:SetHeight(58)
  empty.text = K.Text(empty, "", "body", C.dim)
  empty.text:SetPoint("TOPLEFT", 12, -6)
  empty.text:SetPoint("RIGHT", -8, 0)
  empty.make = K.Button(empty, "", function() W.MakeRuleFor(List.rawFilter) end, "lime")
  empty.make:SetPoint("TOPLEFT", 12, -26)
  empty:Hide()
  List.nothing = K.Text(List.scroll, "Nothing here yet.\nWhat you make comes in this list.", "body", C.dim)
  List.nothing:SetJustifyH("CENTER")
  List.nothing:SetWordWrap(true)
  List.nothing:SetPoint("LEFT", 6, 0) List.nothing:SetPoint("RIGHT", -6, 0)
  everything = K.IconButton(List.scroll.content, "search", "Search everything", function() W.Palette(List.rawFilter) end, "Also settings and actions", "Ctrl K")
  everything.forceBoth = true everything:Arrange()
end

function W.BuildList(parent)
  List.frame = parent
  List.BuildListHead(parent)
  List.BuildFoot(parent)
  List.BuildBar(parent)
  List.scroll = K.Scroll(parent)
  List.scroll:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -List.TOP)
  List.scroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, List.ScrollBottom())
  BuildEmpty()
  local spot = CreateFrame("Frame", nil, UIParent)
  spot:SetSize(1, 1)
  W.frame:HookScript("OnMouseUp", function(_, button)
    if button ~= "RightButton" or not (List.scroll:IsVisible() and List.scroll:IsMouseOver()) then return end
    local x, y = GetCursorPosition()
    local k = UIParent:GetEffectiveScale()
    spot:ClearAllPoints()
    spot:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / k, y / k)
    K.Menu(spot, W.NewItems(), 200)
  end)
  W.RefreshList()
end
