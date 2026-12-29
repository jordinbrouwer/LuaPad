local LP = LuaPad
local B = LP.Builder
local TEXT_Y = B.TEXT_Y

local Fx = {}
LP.Fx = Fx

local function Nothing() end

function Fx.RGB(color)
  local c = B.Find(B.COLORS, color)
  return c and c.rgb or (type(color) == "table" and color) or { 1, 1, 1 }
end

-- Where the text or timer of an action sits, from the middle of the screen.
function Fx.Spot(a)
  if a.type == "timer" then return math.floor(tonumber(a.x) or 0), math.floor(tonumber(a.y) or B.TIMER_Y[a.pos] or B.TIMER_Y.center) end
  if a.pos == "custom" then return math.floor(tonumber(a.x) or 0), math.floor(tonumber(a.y) or TEXT_Y.top) end
  return 0, TEXT_Y[a.pos] or TEXT_Y.top
end

Fx.Sound, Fx.Text, Fx.Status, Fx.Flash, Fx.Glow, Fx.Preview, Fx.HideOwner = Nothing, Nothing, Nothing, Nothing, Nothing, Nothing, Nothing
function Fx.Speak() return false end
function Fx.TtsVoices() return {} end
-- Newer clients moved DoEmote to C_ChatInfo.PerformEmote.
function Fx.Emote(token)
  local emote = (C_ChatInfo and C_ChatInfo.PerformEmote) or DoEmote
  if emote and B.Find(B.EMOTES, token) then emote(token) end
end

function Fx.SampleInfo()
  return { name = "Aura", stacks = 3, expires = GetTime() + 30, duration = 30 }
end

B.SPEECH_RATES = {
  { value = -4, label = "Slow" }, { value = 0, label = "Normal" }, { value = 3, label = "Fast" },
}

Fx.SIGNAL_PREFIX = "LuaPadSig"
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, Fx.SIGNAL_PREFIX) end
function Fx.Signal(text, to)
  text = tostring(text or ""):sub(1, 250)
  if text == "" or not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false end
  to = strtrim(tostring(to or ""))
  local channel
  if to ~= "" then channel = "WHISPER"
  elseif IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then channel = "INSTANCE_CHAT"
  elseif IsInRaid and IsInRaid() then channel = "RAID"
  elseif IsInGroup and IsInGroup() then channel = "PARTY"
  else channel, to = "WHISPER", UnitName("player") end
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, Fx.SIGNAL_PREFIX, text, channel, channel == "WHISPER" and to or nil)
  -- Newer clients give a result code (0 = sent); older ones true or nothing.
  if not ok or res == false or (type(res) == "number" and res ~= 0) then
    UIErrorsFrame:AddMessage("LuaPad: the game doesn't let you send that hidden message here.", 1, 0.42, 0.42)
    return false
  end
  return true
end

function Fx.Chat(text, channel, target)
  text = tostring(text or ""):sub(1, 255)
  if text == "" then return false end
  channel = channel or "SAY"
  if channel == "HIDDEN" then return Fx.Signal(text, target) end
  if channel == "GROUP" then
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
      channel = "INSTANCE_CHAT"
    elseif IsInRaid and IsInRaid() then
      channel = "RAID"
    elseif IsInGroup and IsInGroup() then
      channel = "PARTY"
    else
      return false
    end
  end
  if channel == "CHANNEL" then
    target = tonumber(target)
    if not target then return false end
  else
    target = nil
  end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  local ok = send and pcall(send, text, channel, nil, target)
  if not ok then
    UIErrorsFrame:AddMessage("LuaPad: the game doesn't let you type in that chat channel.", 1, 0.42, 0.42)
  end
  return ok and true or false
end

local timers, spare = {}, {}

local function AuraText(parent, isName)
  local L = LP.Look
  local fs = L.Text(parent, nil, 16, isName and L.C.lime or L.C.ink)
  local file = fs:GetFont()
  if file then fs:SetFont(file, 16, "OUTLINE") end
  return fs
end

local function TimerFrame()
  local f = table.remove(spare)
  if f then return f end
  f = CreateFrame("Frame", nil, UIParent)
  f:SetFrameStrata("HIGH")
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetAllPoints(f)
  f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
  f.cd:SetAllPoints(f)
  f.cd:SetHideCountdownNumbers(true)
  f.label = AuraText(f, true)
  f.label:SetPoint("BOTTOM", f, "TOP", 0, 4)
  f.time = AuraText(f)
  f.time:SetPoint("TOP", f, "BOTTOM", 0, -2)
  return f
end

local function Arrange()
  local rows = {}
  for _, f in pairs(timers) do
    local spot = f.x .. ":" .. f.y
    rows[spot] = rows[spot] or {}
    table.insert(rows[spot], f)
  end
  for _, list in pairs(rows) do
    local y = list[1].y
    table.sort(list, function(a, b) return a.started < b.started end)
    local gap = 16
    local width = -gap
    for _, f in ipairs(list) do width = width + f.size + gap end
    local x = list[1].x - width / 2
    for _, f in ipairs(list) do
      f:ClearAllPoints()
      f:SetPoint("CENTER", UIParent, "CENTER", x + f.size / 2, y)
      x = x + f.size + gap
    end
  end
end

local function Release(id)
  local f = timers[id]
  if not f then return end
  timers[id] = nil
  f:SetScript("OnUpdate", nil)
  f.cd:Clear()
  f:Hide()
  spare[#spare + 1] = f
  Arrange()
end

local function Clock(left)
  left = math.max(0, math.ceil(left))
  if left >= 3600 then return ("%d:%02d:%02d"):format(left / 3600, (left % 3600) / 60, left % 60) end
  return ("%d:%02d"):format(left / 60, left % 60)
end

-- Older rules pass a position name ("top", "center", "bottom") instead of x and y.
function Fx.Timer(owner, key, icon, label, seconds, size, x, y, doneText, doneSound, ...)
  if type(x) == "string" then
    x, y, doneText, doneSound = 0, B.TIMER_Y[x] or B.TIMER_Y.center, y, doneText
  end
  seconds = tonumber(seconds) or 0
  if seconds <= 0 then return end
  local id = tostring(owner) .. ":" .. tostring(key)
  local f = timers[id] or TimerFrame()
  timers[id] = f
  f.owner = owner
  f.size = math.floor(math.max(16, math.min(128, tonumber(size) or 48)))
  f.x, f.y = math.floor(tonumber(x) or 0), math.floor(tonumber(y) or B.TIMER_Y.center)
  f.started = GetTime()
  f.ends = f.started + seconds
  f:SetSize(f.size, f.size)
  LP.Icons.Set(f.icon, LP.IconPath(icon) or 134400)
  f.label:SetText(label or "")
  f.cd:SetCooldown(f.started, seconds)
  f.time:SetText(Clock(seconds))
  f:SetScript("OnUpdate", function(self)
    local left = self.ends - GetTime()
    if left > 0 then
      self.time:SetText(Clock(left))
      return
    end
    Release(id)
    if doneText and doneText ~= "" and RaidNotice_AddMessage and RaidWarningFrame then
      RaidNotice_AddMessage(RaidWarningFrame, doneText, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.3, b = 0.1 })
    end
    local sound = tonumber(doneSound)
    if sound and sound > 0 then pcall(PlaySound, sound, "Master") end
  end)
  f:Show()
  Arrange()
end

function Fx.HideTimers(owner)
  for id, f in pairs(timers) do
    if f.owner == owner then Release(id) end
  end
end

function B.RunAction(a, icon, persist)
  if a.type == "text" and persist then
    Fx.Status("test", 1, true, a.text, a.color, a.size, a.x, a.y or TEXT_Y[a.pos or "top"], a.icon ~= "text" and icon or nil,
      Fx.SampleInfo(), a.bar == "bar", a.font, a.outline, a.icon)
    C_Timer.After(3, function() Fx.Status("test", 1, false) end)
  elseif a.type == "sound" then
    Fx.Sound(a.sound == "custom" and a.custom or a.sound)
  elseif a.type == "text" then
    Fx.Text(a.text, a.color, a.size, a.duration, a.pos, a.font, a.outline, a.x, a.y)
  elseif a.type == "timer" then
    local x, y = Fx.Spot(a)
    Fx.Timer("test", tostring(a), a.image, a.text, math.min(10, tonumber(a.duration) or 10), a.size, x, y, a.doneText, a.doneSound)
  elseif a.type == "flash" then
    Fx.Flash(a.color, a.duration)
  elseif a.type == "chat" then
    print(a.text or "")
  elseif a.type == "say" then
    local def = B.Find(B.CHANNELS, a.channel)
    local where = def and def.label or "Say"
    if a.channel == "CHANNEL" then where = "channel " .. tostring(a.channelNum or "?") end
    print(("|cffe6333fLuaPad test|r would type in %s: %s"):format(where, tostring(a.text or "")))
  elseif a.type == "emote" then
    Fx.Emote(a.token)
  elseif a.type == "speak" then
    if not Fx.Speak(a.text, a.rate) then
      UIErrorsFrame:AddMessage("LuaPad: this version of the game can't read text out loud.", 1, 0.42, 0.42)
    end
  elseif a.type == "glow" then
    Fx.Glow(a.spell, a.duration)
  end
end
