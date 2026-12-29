local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local F = LP.Fields
local App = LP.App
local L = LP.LuaScreen

function L.Layout()
  if not L.snippet or not L.root:IsShown() then return end
  L.RefreshHead()
  L.RefreshTabs()
  local top = -34
  if L.tabs:IsShown() then
    L.tabs:ClearAllPoints() L.tabs:SetPoint("TOPLEFT", 0, top) L.tabs:SetPoint("TOPRIGHT", 0, top)
    top = top - K.CTRL_H - 8
  end
  local bottom = 34 + (L.console:IsShown() and 150 or 0)
  for _, f in ipairs({ L.codeHost, L.page }) do
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", 0, top)
    f:SetPoint("BOTTOMRIGHT", 0, bottom)
  end
  L.findAll:ClearAllPoints()
  L.findAll:SetPoint("TOPLEFT", 0, top)
  L.findAll:SetPoint("BOTTOMRIGHT", 0, bottom)
  local showRef = L.RefOpen() and not L.IsRule() and L.tab == "code"
  L.ref:SetShown(showRef)
  L.refBeside = showRef and (L.root:GetWidth() or 0) >= L.REF_W + 300
  if L.refBeside then L.codeHost:SetPoint("BOTTOMRIGHT", -(L.REF_W + 8), bottom) end
  if showRef then
    L.ref:ClearAllPoints()
    L.ref:SetPoint("TOPRIGHT", L.refBeside and 0 or -14, L.refBeside and top or top - 4)
    L.ref:SetPoint("BOTTOMRIGHT", L.refBeside and 0 or -14, L.refBeside and bottom or bottom + 4)
    L.ref:SetFrameLevel(L.codeHost:GetFrameLevel() + 50)
    L.RefreshRef()
  end
  L.codeHost:SetShown(L.tab == "code" or L.IsRule())
  L.page:SetShown(L.tab ~= "code" and not L.IsRule())
  if L.codeHost:IsShown() then
    L.CE().AttachTo(L.codeHost)
    L.CE().SetShown(true)
    L.CE().SetReadOnly(L.IsRule())
  end
  L.LayoutPage()
  L.RefreshStatus()
  L.WatchNotes()
  if L.console:IsShown() then L.RefreshConsole() end
end

local function Load(s)
  if L.snippet ~= s then L.snippet = s local _, errs = L.ConsoleLines() L.seenErrs = #errs end
  local text = L.IsRule() and (s.code or "") or (s.draft or s.code or "")
  if L.CE().GetCode() ~= text or L.CE().loadedFor ~= s.id then
    L.CE().Load(text, true)
    L.CE().loadedFor = s.id
  end
  if L.IsRule() then L.tab = "code" end
end

local function HookEditor()
  local E = L.CE()
  E.Build(W.frame, L.codeHost)
  E.OnFindAll = function(text) if L.snippet and L.root:IsVisible() then L.OpenFindAll(text) end end
  E.OnTidied = function() if L.snippet then L.Say("Tidied") end end
  E.OnHelpKey = function() if L.snippet then L.ToggleRef() end end
  L.HookEventNames(E)
  E.OnSave = function() if L.snippet and not L.IsRule() then App.Save(L.snippet, E.GetCode()) end end
  E.OnEdited = function(plain)
    if not L.snippet or L.IsRule() then return end
    L.snippet.draft = plain ~= L.snippet.code and plain or nil
    L.RefreshHead()
    L.RefreshStatus()
    if W.RefreshList then W.RefreshList() end
  end
end

local function HookUpdate()
  local E = L.CE()
  local lastPos, lastLen, slow = nil, nil, 0
  W.frame:HookScript("OnUpdate", function(_, elapsed)
    if L.snippet and L.root:IsVisible() then
      slow = slow + (elapsed or 0)
      if slow >= 0.5 then
        slow = 0 L.RefreshCPU() L.WatchNotes()
        local _, errs = L.ConsoleLines()
        if L.console:IsShown() then L.seenErrs = #errs end
        L.consoleBtn:SetBadge(#errs > L.seenErrs and C.red or nil)
      end
    end
    if L.ref:IsShown() and not L.refBeside and IsMouseButtonDown and IsMouseButtonDown("LeftButton") and not L.ref:IsMouseOver() and not L.head.more:IsMouseOver() then
      LuaPadDB.luaRef = nil L.Layout()
    end
    if L.root:IsVisible() and L.codeHost:IsVisible() then
      E.Tick() E.ScrollToCursor()
      local pos, len = E.edit and E.edit:GetCursorPosition(), E.edit and E.edit.GetNumLetters and E.edit:GetNumLetters()
      if L.snippet and (pos ~= lastPos or len ~= lastLen) then lastPos, lastLen = pos, len L.RefreshStatus() L.EventCheck() end
    end
  end)
end
W.Register("lua", {
  Build = function(frame)
    L.root = frame
    L.BuildHead()
    L.BuildTabs(frame)
    L.codeHost = CreateFrame("Frame", nil, frame)
    L.BuildPage(frame)
    L.BuildFindAll(frame)
    L.BuildRef(frame)
    L.BuildStatus(frame)
    L.BuildConsole(frame)
    HookEditor()
    HookUpdate()
  end,
  Show = function(s)
    F.changed = function() L.Layout() end
    if L.snippet ~= s then L.head.rename:Hide() if not L.IsRule() then L.tab = "code" end end
    Load(s)
  end,
  Hide = function()
    if L.CE() and L.CE().SetShown then L.CE().ClearFocus() end
    if L.CE() and L.CE().SetLineNotes then L.CE().SetLineNotes(nil) end
    if L.findAll then L.findAll:Hide() end
    L.HideEv()
    if L.askBlock then L.askBlock:Hide() end
  end,
  Layout = L.Layout,
  Refresh = L.Layout,
  Rename = function() L.head.rename:Open() end,
})
