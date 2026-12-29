local LP = LuaPad
local B = LP.Builder
local Num = LP.Util.Num
local Secret = LP.Util.Secret
local Region = LP.Aura.Region
local Aura = LP.Aura.Instance
local Triggers = LP.Aura.Triggers
local Play = LP.Aura.Anim.Play

function Aura:Scope(key)
  local s = self.scopes[key]
  if not s then
    s = { glows = {}, sounds = {}, tickers = {}, anims = {} }
    self.scopes[key] = s
  end
  return s
end

function Aura:EndScope(key)
  local s = self.scopes[key]
  if not s then return end
  self.scopes[key] = nil
  for _, t in ipairs(s.tickers) do t:Cancel() end
  for _, h in ipairs(s.sounds) do
    if StopSound then pcall(StopSound, h) end
  end
  for f in pairs(s.glows) do
    if Aura.GlowOwner(f) == s then
      Aura.GlowOff(f)
      for _, other in pairs(self.scopes) do
        local a = other.glows[f]
        if a then Aura.GlowOn(f, a.style or "pixel", a.color, other) break end
      end
    end
  end
  for _, g in ipairs(s.anims) do g:Stop() end
end

local function UnitText(unit)
  if not UnitName then return "" end
  local ok, name = pcall(UnitName, unit)
  if not ok or Secret(name) or type(name) ~= "string" then return "" end
  return name
end

function Aura:Expand(text, info)
  text = tostring(text or "")
  if text:find("%", 1, true) then
    text = text:gsub("%%(%a+)", function(key)
      if key == "unit" then return UnitText(self:Unit(info))
      elseif key == "player" then return UnitText("player")
      elseif key == "target" then return UnitText("target") end
    end)
  end
  return Region.Expand(text, info)
end

local function PlayOne(a)
  local channel = a.soundChannel or (LP.Setting and LP.Setting("soundChannel")) or "Master"
  local ok, _, handle
  if a.sound == "file" then
    local file = tonumber(a.file) or strtrim(tostring(a.file or ""))
    if file == "" then return end
    ok, _, handle = pcall(PlaySoundFile, file, channel)
  else
    local id = tonumber(a.sound == "custom" and a.custom or a.sound)
    if not id or id <= 0 then return end
    ok, _, handle = pcall(PlaySound, id, channel)
  end
  return ok and handle or nil
end

local function Sound(self, a, scope)
  local s = self:Scope(scope)
  local function Once()
    local h = PlayOne(a)
    if h and a.stop then s.sounds[#s.sounds + 1] = h end
  end
  Once()
  local every = Num(a.every, 0)
  if every > 0 then s.tickers[#s.tickers + 1] = C_Timer.NewTicker(math.max(0.5, every), Once) end
end

local function Say(self, a, text, info)
  if a.channel == "HIDDEN" then return LP.Fx.Signal(text, strtrim(self:Expand(a.to or "", info))) end
  if a.channel ~= "WHISPER" then return LP.Fx.Chat(text, a.channel, a.channelNum) end
  local to = strtrim(self:Expand(a.to or "", info))
  if to == "" then
    local unit = self:Unit(info)
    local ok, name, realm = pcall(UnitName, unit)
    if not ok or Secret(name) or type(name) ~= "string" then return end
    to = (type(realm) == "string" and realm ~= "" and not Secret(realm)) and (name .. "-" .. realm) or name
  end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if send and text ~= "" then
    if a.hide and LP.Aura.Triggers.QuietOutgoing then LP.Aura.Triggers.QuietOutgoing(text:sub(1, 255)) end
    pcall(send, text:sub(1, 255), "WHISPER", nil, to)
  end
end

local function Do(self, a, info, scope)
  local Fx = LP.Fx
  local text = a.text and self:Expand(a.text, info)
  if Secret(text) and (a.type == "say" or a.type == "speak") then return end
  if a.type == "sound" then
    Sound(self, a, scope)
  elseif a.type == "text" then
    Fx.Text(text, a.color, a.size, a.duration, a.pos, a.font, a.outline, a.x, a.y)
  elseif a.type == "timer" then
    Fx.Timer(self.owner, tostring(a), a.image, text, a.duration, a.size, Num(a.x, 0),
      Num(a.y, B.TIMER_Y[a.pos] or B.TIMER_Y.center), a.doneText, a.doneSound)
  elseif a.type == "flash" then
    Fx.Flash(a.color, a.duration)
  elseif a.type == "chat" then
    if self.env and self.env.Print then self.env.Print(text) else print(text) end
  elseif a.type == "say" then
    Say(self, a, text or "", info)
  elseif a.type == "speak" then
    Fx.Speak(text, a.rate)
  elseif a.type == "emote" then
    LP.Fx.Emote(a.token)
  elseif a.type == "glow" then
    Fx.Glow(a.spell, a.duration)
  elseif a.type == "glowext" then
    local s = self:Scope(scope)
    for _, f in ipairs(self:GlowTargets(a, info)) do
      Aura.GlowOn(f, a.style or "pixel", a.color, s)
      s.glows[f] = a
    end
  elseif a.type == "unglow" then
    self:Unglow()
  elseif a.type == "anim" then
    if B.Find(B.ANIM_MAIN, a.preset) and a.preset ~= "none" then
      local regions = { self.region }
      if not self.region and self.cloning then
        for i, e in ipairs(self:CloneEntries()) do regions[i] = e.region end
      end
      for _, r in ipairs(regions) do
        local g = Play(r, "main", a.preset, 1 / math.max(0.05, Num(a.speed, 1)), a, "do:" .. tostring(scope))
        if g then table.insert(self:Scope(scope).anims, g) end
      end
    end
  elseif a.type == "code" then
    local fn = self.codeFns[a]
    if fn == nil then
      local err
      fn, err = Triggers.Compile(a.code, self.env, "=Your own code", "local info = ...\n")
      if not fn then self.report(err) end
      self.codeFns[a] = fn or false
    end
    if fn then fn(info) end
  end
end

local OWN_TEST = { sound = true, glowext = true, unglow = true, anim = true }

local function Lasts(a) return a.type == "glowext" or a.type == "anim" or a.type == "sound" and Num(a.every, 0) > 0 end

-- lasting: only what goes on while it shows, as a glow; the rest was already done.
function Aura:RunActions(list, info, scope, lasting)
  if self.mode ~= "live" and self.mode ~= "test" then return end
  for _, a in ipairs(type(list) == "table" and list or {}) do
    if type(a) == "table" and (not lasting or Lasts(a)) then
      if self.mode == "test" and not OWN_TEST[a.type] then
        if a.type ~= "code" then
          local copy = {}
          for k, v in pairs(a) do copy[k] = v end
          copy.text = a.text and self:Expand(a.text, info)
          B.RunAction(copy)
        end
      else
        self:Run(Do, self, a, info, scope or "show")
      end
    end
  end
end
