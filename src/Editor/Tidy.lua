local LP = LuaPad
local CE = LP.CodeEditor

local function StringEnd(s, i, quote)
  while i <= #s do
    local c = s:sub(i, i)
    if c == quote then return i + 1 end
    i = i + (c == "\\" and 2 or 1)
  end
  return nil, i > #s + 1
end

-- Gives the code without strings and comments, plus what is still open at the end: a long bracket or a quote.
local function CodeOf(s, i)
  local out, n = {}, #s
  i = i or 1
  while i <= n do
    local c = s:sub(i, i)
    if c == "-" and s:sub(i + 1, i + 1) == "-" then
      local eq = s:match("^%[(=*)%[", i + 2)
      if not eq then break end
      local close = s:find("]" .. eq .. "]", i + 4 + #eq, true)
      if not close then return table.concat(out), eq end
      i = close + #eq + 2
    elseif c == "[" and s:match("^%[=*%[", i) then
      local eq = s:match("^%[(=*)%[", i)
      local close = s:find("]" .. eq .. "]", i + 2 + #eq, true)
      out[#out + 1] = " "
      if not close then return table.concat(out), eq end
      i = close + #eq + 2
    elseif c == "\"" or c == "'" then
      local after, open = StringEnd(s, i + 1, c)
      out[#out + 1] = " "
      if open then return table.concat(out), nil, c end
      i = after or n + 1
    else
      out[#out + 1] = c
      i = i + 1
    end
  end
  return table.concat(out)
end

local function Tokens(code)
  return (code:gsub("[^%w_%(%)%{%}%[%]]", " "):gsub("[%(%)%{%}%[%]]", " %0 ")):gmatch("%S+")
end

local OPENS = { ["function"] = true, ["do"] = true, ["then"] = true, ["repeat"] = true, ["("] = true, ["{"] = true, ["["] = true }
local CLOSES = { ["end"] = true, ["until"] = true, ["elseif"] = true, [")"] = true, ["}"] = true, ["]"] = true }

function CE.TidyText(plain, width)
  local pad = (" "):rep(width or 2)
  local out, stack, long, quote = {}, {}, nil, nil
  local function Close(state)
    if state.pending > 0 then state.pending = state.pending - 1 return end
    local top = stack[#stack]
    if top then top.n = top.n - 1 if top.n <= 0 then stack[#stack] = nil end end
  end
  for line in (plain .. "\n"):gmatch("(.-)\n") do
    local code
    if long then
      out[#out + 1] = line
      local close = line:find("]" .. long .. "]", 1, true)
      if close then code, long, quote = CodeOf(line, close + #long + 2) else code = nil end
    elseif quote then
      out[#out + 1] = line
      local after, open = StringEnd(line, 1, quote)
      if after then code, long, quote = CodeOf(line, after) elseif not open then quote = nil end
    else
      local body = line:match("^%s*(.*)$")
      code, long, quote = CodeOf(body)
      if not (long or quote) then body = body:match("^(.-)%s*$") end
      local state, indent = { pending = 0 }, nil
      for tok in Tokens(code) do
        local handled = false
        if not indent then
          handled = CLOSES[tok] or tok == "else"
          if handled then Close(state) end
          if tok == "else" or tok == "elseif" or not handled then indent = #stack end
          if tok == "else" then state.pending = 1 end
        end
        if not handled then
          if OPENS[tok] then state.pending = state.pending + 1
          elseif CLOSES[tok] then Close(state)
          elseif tok == "else" then Close(state) state.pending = state.pending + 1 end
        end
      end
      indent = indent or #stack
      if state.pending > 0 then stack[#stack + 1] = { n = state.pending } end
      out[#out + 1] = body == "" and "" or (pad:rep(math.max(0, indent)) .. body)
      code = nil
    end
    if code then
      local state = { pending = 0 }
      for tok in Tokens(code) do
        if OPENS[tok] then state.pending = state.pending + 1 elseif CLOSES[tok] then Close(state) end
      end
      if state.pending > 0 then stack[#stack + 1] = { n = state.pending } end
    end
  end
  return table.concat(out, "\n")
end

function CE.Tidy()
  if not CE.edit or CE.readOnly then return false end
  local text = CE.TidyText(CE.lastPlain, 2)
  if text == CE.lastPlain then return false end
  local line = CE.CursorLine() or 1
  local pos = 0
  for _ = 2, line do pos = (text:find("\n", pos + 1, true) or #text) end
  CE.ReplacePlain(text, pos + #(text:match("^ *", pos + 1) or ""))
  return true
end
