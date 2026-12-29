local LP = LuaPad
local R = LP.RuleState

local WORDS = { text = true, chat = true, say = true, speak = true }

function R.TestAction(a)
  if not (a and LP.Aura and LP.Aura.TestAction) then return end
  local why
  if WORDS[a.type] and strtrim(tostring(a.text or "")) == "" then why = "Type some text first."
  elseif a.type == "sound" and not a.sound then why = "Pick a sound first."
  elseif a.type == "code" then why = "Your own code only runs when the snippet is on." end
  if why then if LP.Notice then LP.Notice("There is nothing to test yet", why, "warn", 4) end return end
  LP.Aura.TestAction(R.cfg, a)
end
