local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
function K.Slider(parent, min, max, step, get, set, fmt, onRelease)
  local f = CreateFrame("Frame", nil, parent)
  local trackW = 150
  f:SetSize(212, 16)
  local track = CreateFrame("Button", nil, f)
  track:SetPoint("LEFT") track:SetSize(150, 14)
  local rest, fill = K.Hair(track, C.track), K.Hair(track, C.lime)
  rest:SetHeight(4) fill:SetHeight(4)
  local knob = CreateFrame("Frame", nil, track)
  knob:SetSize(14, 14)
  knob:SetFrameLevel(track:GetFrameLevel() + 3)
  K.Round(knob, 7, C.lime, 0, "ARTWORK", 0)
  fill:SetPoint("LEFT") fill:SetPoint("RIGHT", knob, "LEFT")
  rest:SetPoint("LEFT", knob, "RIGHT") rest:SetPoint("RIGHT")
  f.value = K.Text(f, "", "body", C.ink)
  f.value:SetPoint("LEFT", track, "RIGHT", 14, 0)
  local function show(v)
    local p = (max > min) and (v - min) / (max - min) or 0
    p = math.max(0, math.min(1, p))
    fill:SetShown(trackW * p > 7)
    rest:SetShown(trackW * (1 - p) > 7)
    knob:ClearAllPoints()
    knob:SetPoint("CENTER", track, "LEFT", trackW * p, 0)
    f.value:SetText(fmt and fmt(v) or tostring(v))
  end
  local function at()
    local x = GetCursorPosition() / track:GetEffectiveScale()
    local p = math.max(0, math.min(1, (x - (track:GetLeft() or 0)) / trackW))
    local v = min + p * (max - min)
    v = math.floor(v / step + 0.5) * step
    if v == track.last then return end
    track.last = v
    if not onRelease then set(v) end
    show(v)
  end
  local function drop()
    if not track.drag then return end
    track.drag = false
    if onRelease and track.last ~= get() then set(track.last) end
  end
  track:SetScript("OnMouseDown", function(self) self.drag, self.last = true, get() at() end)
  track:SetScript("OnMouseUp", drop)
  -- A page laid out again mid-drag can miss OnMouseUp, so the button itself says when the drag ends.
  track:SetScript("OnUpdate", function(self)
    if not self.drag then return end
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return drop() end
    at()
  end)
  function track.Nudge(by)
    local v = math.max(min, math.min(max, (get() or min) + by * step))
    if v ~= get() then set(v) end
    show(v)
  end
  function f:Refresh() show(track.drag and track.last or get() or min) end
  function f:Fit(room)
    trackW = math.max(60, math.min(150, room - 62))
    track:SetWidth(trackW)
    self:SetWidth(trackW + 62)
    self:Refresh()
  end
  f:Refresh()
  return f
end
