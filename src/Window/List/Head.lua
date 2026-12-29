local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local List = LP.List

local newBtn, foot

function W.ListHead()
  if not newBtn then return end
  local full, none = not K.Simple(), #LuaPadDB.snippets == 0
  List.searchBox:SetShown(not none)
  List.searchBox.clear:SetShown(List.rawFilter ~= "")
  newBtn:SetShown(not (none and W.currentName == "new"))
  foot.filter:SetShown(full) foot.sort:SetShown(full)
  local thrown = #(LP.Trash() or {})
  foot.trash:SetShown(thrown > 0)
  foot.trash.count:SetText(thrown)
  foot.trash:Arrange()
  foot.filter:SetBadge(next(List.Chosen()) and C.lime or nil)
  foot.sort:SetActive(LuaPadDB.sort2 ~= nil)
  W.RefreshNotices()
end

function List.HasFoot() return foot.trash:IsShown() or not K.Simple() end

function List.BuildListHead(parent)
  newBtn = K.Button(parent, "+ New", function() W.Show("new") end, "on")
  K.Tip(newBtn, "Make a new snippet")
  newBtn:SetPoint("TOPRIGHT")
  local box = K.Input(parent, 100, function() return List.rawFilter end, function() end, false, "Search snippets")
  List.searchBox = box
  box:SetPoint("TOPLEFT")
  box:SetPoint("RIGHT", newBtn, "LEFT", -8, 0)
  K.LineIcon(box, "search", 13):SetPoint("LEFT", 9, 0)
  box.hint:SetPoint("LEFT", 28, 0) box.hint:SetPoint("RIGHT", -6, 0)
  box.edit:SetPoint("TOPLEFT", 28, 0) box.edit:SetPoint("BOTTOMRIGHT", -26, 0)
  box.edit:HookScript("OnTextChanged", function(self)
    local text = strtrim(self:GetText() or "")
    if text == List.rawFilter then return end
    List.rawFilter, List.filter, List.kb = text, text:lower(), nil
    W.RefreshList()
  end)
  local function Clear() box.edit:SetText("") box.edit:ClearFocus() end
  box.clear = K.IconButton(box, "close", "", Clear, "Clear the search", "Esc")
  box.clear.forceIcon = true box.clear:Arrange()
  box.clear:SetPoint("RIGHT")
  box.edit:HookScript("OnEscapePressed", Clear)
  box.edit:HookScript("OnArrowPressed", function(_, key) if key == "UP" or key == "DOWN" then W.ListKey(key, true) end end)
  box.onEnter = function() box.edit:ClearFocus() if List.rawFilter ~= "" or List.kb then W.ListKey("ENTER", true) end end
end

function List.BuildFoot(parent)
  foot = {}
  foot.sort = K.IconButton(parent, "sort", "Sort", function(self) List.SortMenu(self) end, "Sort")
  foot.filter = K.IconButton(parent, "filter", "Filter", function(self) List.FilterMenu(self) end, "Show only some snippets")
  foot.trash = K.IconButton(parent, "trash", "Trash", function() W.Show("trash") end, function()
    local n = #LP.Trash()
    return n == 1 and "1 deleted snippet. You can put it back." or n .. " deleted snippets. You can put them back."
  end)
  local pill = CreateFrame("Frame", nil, foot.trash)
  K.Round(pill, 8, C.track)
  pill:SetPoint("RIGHT", -4, 0)
  foot.trash.count = K.Text(pill, "", "body", C.ink)
  foot.trash.count:SetPoint("CENTER")
  local arrange = foot.trash.Arrange
  function foot.trash:Arrange()
    arrange(self)
    pill:SetSize(math.max(16, math.ceil(self.count:GetStringWidth()) + 10), 16)
    self:SetWidth(self:GetWidth() + pill:GetWidth() + 4)
  end
  foot.trash.forceBoth = true
  foot.trash.tipAt = "BOTTOM"
  foot.trash:SetPoint("BOTTOMRIGHT")
  for _, b in ipairs({ foot.sort, foot.filter }) do b.tipAt = "BOTTOM" b.forceIcon = true b:Arrange() end
  foot.filter:SetPoint("BOTTOMLEFT")
  foot.sort:SetPoint("LEFT", foot.filter, "RIGHT", 4, 0)
end
