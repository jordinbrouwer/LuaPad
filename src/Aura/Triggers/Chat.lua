local LP = LuaPad
local Secret = LP.Util.Secret
local Plain = LP.Util.Plain
local Moment = LP.Aura.Triggers.Moment
local Remain = LP.Aura.Triggers.Remain
local T = LP.Aura.Triggers
local function ChatHit(t, msg)
  if type(msg) ~= "string" or Secret(msg) then return false end
  local word = tostring(t.text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if word == "" then return false end
  local text = msg:lower()
  if t.match == "exact" then return text:gsub("^%s+", ""):gsub("%s+$", "") == word end
  return text:find(word, 1, true) ~= nil
end

T.types.chat = {
  events = function(t)
    if t.from == "hidden" then return { { "CHAT_MSG_ADDON" } } end
    local out = {}
    for _, e in ipairs(t.from == "whisper" and LP.Builder.WHISPER_EVENTS or LP.Builder.CHAT_EVENTS) do out[#out + 1] = { e } end
    return out
  end,
  recheck = true,
  read = function(t, mem, event, msg, sender, a3, a4)
    if event == nil or event == "EXPIRE" then return Remain(mem) end
    if event == "CHAT_MSG_ADDON" then
      if t.from ~= "hidden" or msg ~= (LP.Fx and LP.Fx.SIGNAL_PREFIX) then return nil end
      msg, sender = sender, a4
    elseif t.from == "hidden" then return nil end
    if not ChatHit(t, msg) then return nil end
    sender = Plain(sender)
    sender = type(sender) == "string" and sender:gsub("%-.*$", "") or nil
    return Moment(t, sender, nil, { message = msg })
  end,
}

local quiet = {}
function T.QuietOutgoing(text) quiet[text] = GetTime() + 3 end
local WHISPERS = { CHAT_MSG_WHISPER = true, CHAT_MSG_BN_WHISPER = true }
local function Hides(msg, event)
  for _, s in ipairs(LuaPadDB and LuaPadDB.snippets or {}) do
    local cfg, st = s.savedCfg or s.cfg, LP.State[s.id]
    if s.enabled and s.mode == "simple" and st and st.running and type(cfg) == "table" then
      for _, t in ipairs(cfg.triggers or {}) do
        if t.type == "chat" and t.hide and t.from ~= "hidden" and (t.from ~= "whisper" or WHISPERS[event]) and ChatHit(t, msg) then
          return LP.Aura.Load.Check(cfg.load) and true or false
        end
      end
    end
  end
  return false
end
local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
if addFilter then
  local function In(_, event, msg) return Hides(msg, event) end
  local function Out(_, _, msg)
    if type(msg) ~= "string" or Secret(msg) then return false end
    local til = quiet[msg]
    if til and til >= GetTime() then return true end
    return false
  end
  for _, e in ipairs(LP.Builder and LP.Builder.CHAT_EVENTS or {}) do pcall(addFilter, e, In) end
  pcall(addFilter, "CHAT_MSG_BN_WHISPER", In)
  for _, e in ipairs({ "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER_INFORM" }) do pcall(addFilter, e, Out) end
end
