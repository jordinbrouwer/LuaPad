local LP = LuaPad

local RULES = {
  { "attempt to call global '([%w_]+)' %(a nil value%)",
    "%s doesn't exist, so it can't be called. It may be misspelled, or not exist in this version of the game." },
  { "attempt to call field '([%w_]+)' %(a nil value%)",
    "There is no function called %s. Check how you wrote it. It can also be missing in this version of the game." },
  { "attempt to call method '([%w_]+)' %(a nil value%)",
    "You can't use %s on this. Check how you wrote it, and what you use it on." },
  { "attempt to call local '([%w_]+)' %(a nil value%)",
    "%s is empty (nil) at this point, so it can't be called. Was it set before this line runs?" },
  { "attempt to call a nil value",
    "This line uses a function that doesn't exist. Check how you wrote it. It can also be from another version of the game." },
  { "attempt to call a (%w+) value",
    "This line uses something as a function, but it is a %s." },
  { "attempt to index global '([%w_]+)' %(a nil value%)",
    "%s doesn't exist, so you can't look inside it (the part after the dot). Check the spelling." },
  { "attempt to index field '([%w_]+)' %(a nil value%)",
    "%s is empty (nil), so you can't look inside it. It may not exist in this version of the game." },
  { "attempt to index local '([%w_]+)' %(a nil value%)",
    "%s is empty (nil) here, so you can't look inside it. Was it set before this line runs?" },
  { "attempt to index a nil value",
    "Something on this line is empty (nil), so you can't look inside it with . or [ ]." },
  { "attempt to perform arithmetic on [%w ]*'([%w_]+)' %(a nil value%)",
    "%s is empty (nil), so you can't do maths with it." },
  { "attempt to perform arithmetic on a nil value",
    "Something on this line is empty (nil), so you can't do maths with it." },
  { "attempt to concatenate [%w ]*'([%w_]+)' %(a nil value%)",
    "%s is empty (nil), so it can't be joined to text with ..  Use tostring() or check it first." },
  { "attempt to concatenate a nil value",
    "Something on this line is empty (nil), so it can't be joined to text with .." },
  { "attempt to compare (%w+) with (%w+)",
    "You compare a %s with a %s here (with <, > or similar), and Lua can't do that." },
  { "Auras cannot be accessed",
    "The game does not let addons read buffs and debuffs in combat. Read them out of combat, or use a buff or debuff snippet." },
  { "secret",
    "The game keeps this secret right now, often because you are in combat. Check it with issecretvalue() first." },
  { "'end' expected %(to close '(%w+)' at line (%d+)%)",
    "The '%s' that starts on line %s is never closed. Add an 'end'." },
  { "'end' expected",
    "An 'end' is missing. Every function, if, for and while needs one." },
  { "'%)' expected",
    "A closing bracket ) is missing." },
  { "'=' expected",
    "There should be an = here. Check this line for a typing mistake." },
  { "unexpected symbol near '(.-)'",
    "%s should not be here. Look for a typing mistake, or a missing comma or bracket just before it." },
  { "unfinished string",
    "A text in quotes isn't closed. Add the missing \" or '." },
  { "'<eof>' expected",
    "There is an 'end' (or other word) too many, or one in the wrong place." },
  { "stack overflow",
    "A function keeps calling itself without stopping." },
  { "bad argument #(%d+) to '([%w_]+)'",
    "Value number %s that you give to %s is not right." },
  { "is not allowed for addons",
    "The game doesn't let addons do this." },
  { "is blocked",
    "The game blocks this right now, usually because you are in combat." },
}

function LP.Explain(msg)
  msg = tostring(msg or "")
  for _, rule in ipairs(RULES) do
    local caps = { msg:match(rule[1]) }
    if #caps > 0 then
      if not rule[1]:find("%(") then caps = {} end
      local ok, text = pcall(string.format, rule[2], unpack(caps))
      if ok then return text end
      return rule[2]
    end
  end
end
