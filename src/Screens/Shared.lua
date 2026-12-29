local LP = LuaPad
local W = LP.Screen
local K = LP.Look
local C = LP.Look.C
local B = LP.Builder

function W.Title(parent, text)
  local t = K.Text(parent, text, "h")
  t:SetPoint("LEFT", parent, "TOPLEFT", 0, -13)
  return t
end

function W.Stage(parent, h)
  local stage = CreateFrame("Frame", nil, parent)
  K.Round(stage, K.R_PANEL, C.stage, 0, "BACKGROUND", 0)
  stage:SetHeight(h)
  stage.host = CreateFrame("Frame", nil, stage)
  stage.host:SetAllPoints()
  if stage.host.SetClipsChildren then stage.host:SetClipsChildren(true) end
  return stage
end
function W.DrawRule(host, cfg)
  if not (LP.Aura and LP.Aura.Preview) or W.sizing or type(cfg) ~= "table" then return end
  cfg = B.EnsureCfg({ mode = "simple", cfg = LP.DeepCopy(cfg) }) or cfg
  pcall(LP.Aura.Preview, host, B.ApplyOptions and B.ApplyOptions(cfg) or cfg, "active")
end

-- The title makes room for the arrow, and takes that room back when there is no arrow.
function W.BackButton(parent, go, title)
  go = go or function() W.OpenSelected() end
  local b = K.IconButton(parent, "chevl", "", go, "Back", "Esc", "ink")
  b.icon:SetSize(20, 20)
  K.OnEscape(b, function() go() end)
  b.forceIcon = true b:Arrange()
  -- The arrow itself is thinner than its button: this puts it right above what is under the title.
  b:SetPoint("LEFT", parent, "TOPLEFT", -9, -12)
  function b:Put(on)
    self:SetShown(on)
    title:SetPoint("LEFT", parent, "TOPLEFT", on and 16 or 0, -13)
  end
  if title then b:Put(true) end
  return b
end

-- Covers the head while you type a new name.
-- Open({ made, cancel }) asks for the name of something new.
function W.RenameBar(head, get, set)
  local bar = CreateFrame("Frame", nil, head)
  bar:SetPoint("TOPLEFT", -8, 0) bar:SetPoint("BOTTOMRIGHT")
  bar:SetFrameLevel(head:GetFrameLevel() + 10)
  bar:EnableMouse(true)
  K.Hair(bar, C.panel, "BACKGROUND"):SetAllPoints()
  bar:Hide()
  local input, new
  local function Stop() local n = new new = nil if n then n.cancel() end end
  local keep = K.Button(bar, "Keep", function() input.edit:ClearFocus() bar:Hide() end, "on")
  keep:SetPoint("RIGHT")
  K.Tip(keep, "Keep this name", "Enter")
  local cancel = K.Button(bar, "Cancel", function()
    bar.escaped = true
    input.edit:ClearFocus()
    bar.escaped = nil
    bar:Hide()
    Stop()
  end, "quiet")
  cancel:SetPoint("RIGHT", keep, "LEFT", -12, 0)
  K.Tip(cancel, "Keep the old name", "Esc")
  input = K.Input(bar, 200, get, function(v)
    if not bar:IsShown() or IsMouseButtonDown("LeftButton") and cancel:IsMouseOver() then return end
    bar:Hide()
    if bar.escaped then return end
    set(v)
    local n = new
    new = nil
    if n then n.made() end
  end)
  local escape = input.edit:GetScript("OnEscapePressed")
  input.edit:SetScript("OnEscapePressed", function(self)
    bar.escaped = true
    escape(self)
    bar.escaped = nil
    Stop()
  end)
  input:SetPoint("LEFT", 8, 0)
  input:SetPoint("RIGHT", cancel, "LEFT", -12, 0)
  function bar:Open(asNew)
    new = asNew
    keep:SetText(asNew and "Make it" or "Keep")
    self:Show()
    input:Refresh()
    input.edit:SetFocus()
    input.edit:HighlightText()
  end
  return bar
end
