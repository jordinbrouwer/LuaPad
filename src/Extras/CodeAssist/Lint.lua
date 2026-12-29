LuaPad.Extensions.Add("LuaPad_CodeAssist", function()
  local LP = LuaPad

  local KEYWORDS = {}
  for w in ([[and break do else elseif end false for function goto if in local nil not or
    repeat return then true until while]]):gmatch("%a+") do KEYWORDS[w] = true end

  local HELPERS = {
    On = true, Every = true, After = true, Print = true, Sound = true, Text = true,
    Flash = true, Status = true, Global = true, HookScript = true, Store = true, Option = true,
    Watch = true, Bind = true, Require = true, Glow = true, Speak = true, self = true, _G = true,
    Chat = true, Timer = true, Aura = true, config = true,
  }

  local BLOCKED_EVENTS = {
    COMBAT_LOG_EVENT_UNFILTERED = "Blizzard blocks the combat log for addons in this version.",
    COMBAT_LOG_EVENT = "Blizzard blocks the combat log for addons in this version.",
  }

  local function Blank(s)
    return (s:gsub("[^\n]", " "))
  end

  local function StripCode(code)
    local out, i, n = {}, 1, #code
    while i <= n do
      local c = code:sub(i, i)
      if c == "-" and code:sub(i + 1, i + 1) == "-" then
        local eq = code:match("^%[(=*)%[", i + 2)
        local stop
        if eq then
          local _, e = code:find("]" .. eq .. "]", i + 4 + #eq, true)
          stop = e or n
        else
          stop = (code:find("\n", i, true) or (n + 1)) - 1
        end
        out[#out + 1] = Blank(code:sub(i, stop))
        i = stop + 1
      elseif c == '"' or c == "'" then
        local j = i + 1
        while j <= n do
          local d = code:sub(j, j)
          if d == "\\" then j = j + 2
          elseif d == c or d == "\n" then break
          else j = j + 1 end
        end
        out[#out + 1] = c .. Blank(code:sub(i + 1, j - 1)) .. (j <= n and code:sub(j, j) or "")
        i = j + 1
      elseif c == "[" and code:match("^%[=*%[", i) then
        local eq = code:match("^%[(=*)%[", i)
        local _, e = code:find("]" .. eq .. "]", i + 2 + #eq, true)
        e = e or n
        out[#out + 1] = Blank(code:sub(i, e))
        i = e + 1
      else
        local j = code:find("[%-\"'%[]", i) or (n + 1)
        if j == i then j = i + 1 end
        out[#out + 1] = code:sub(i, j - 1)
        i = j
      end
    end
    return table.concat(out)
  end

  local function LineAt(text, pos)
    local _, count = text:sub(1, pos):gsub("\n", "")
    return count + 1
  end

  local function Lookup(tbl, key)
    local ok, value = pcall(function() return tbl[key] end)
    if ok then return value end
  end

  local function EventProblem(event)
    -- Retail (Midnight) and Forever take the combat log away; Classic still has it.
    local build = GetBuildInfo and select(4, GetBuildInfo()) or 0
    if BLOCKED_EVENTS[event] and (build >= 120000 or build >= 16000 and build < 20000) then return BLOCKED_EVENTS[event] end
    if C_EventUtils and C_EventUtils.IsEventValid then
      local ok, valid = pcall(C_EventUtils.IsEventValid, event)
      if ok and valid == false then return ("'%s' is not an event in this version of the game."):format(event) end
    end
  end

  local function Exists(chain)
    local v = _G
    for part in chain:gmatch("[%a_][%w_]*") do
      if type(v) ~= "table" then return false end
      v = Lookup(v, part)
      if v == nil or v == false then return false end
    end
    return true
  end

  local function CondValue(cond, known)
    cond = cond:gsub("^%s+", ""):gsub("%s+$", "")
    local function Chain(text)
      if not text:find("^[%a_][%w_%.]*$") then return nil end
      local root = text:match("^[%a_][%w_]*")
      if KEYWORDS[root] or HELPERS[root] or known[root] then return nil end
      return text
    end
    local negated = cond:match("^not%s+(%S+)$")
    if negated then
      local chain = Chain(negated)
      if not chain then return nil end
      return not Exists(chain)
    end
    local value, expectChain = true, true
    for token in cond:gmatch("%S+") do
      if expectChain then
        local chain = Chain(token)
        if not chain then return nil end
        if not Exists(chain) then value = false end
      elseif token ~= "and" then
        return nil
      end
      expectChain = not expectChain
    end
    if expectChain then return nil end
    return value
  end

  -- Code for other versions of the game can never run here, so it isn't checked.
  local function DeadRanges(clean, known)
    local dead, stack = {}, {}
    for pos, word in clean:gmatch("()([%a_][%w_]*)") do
      local prev = clean:sub(pos - 1, pos - 1)
      if prev ~= "." and prev ~= ":" and not prev:find("[%w_]") then
        local top = stack[#stack]
        if word == "if" then
          stack[#stack + 1] = { kind = "if", branches = {}, condStart = pos + 2 }
        elseif word == "then" then
          if top and top.kind == "if" and top.condStart then
            top.branches[#top.branches + 1] = { cond = clean:sub(top.condStart, pos - 1), from = pos + 4 }
            top.condStart = nil
          end
        elseif word == "elseif" or word == "else" then
          if top and top.kind == "if" then
            local last = top.branches[#top.branches]
            if last then last.to = pos - 1 end
            if word == "elseif" then
              top.condStart = pos + 6
            else
              top.branches[#top.branches + 1] = { from = pos + 4, isElse = true }
            end
          end
        elseif word == "function" or word == "do" or word == "repeat" then
          stack[#stack + 1] = { kind = word }
        elseif word == "end" or word == "until" then
          table.remove(stack)
          if top and top.kind == "if" then
            local last = top.branches[#top.branches]
            if last then last.to = pos - 1 end
            local taken = false
            for _, b in ipairs(top.branches) do
              if taken then
                dead[#dead + 1] = { b.from, b.to or pos }
              elseif not b.isElse then
                local value = CondValue(b.cond, known)
                if value == nil then break end
                if value then taken = true else dead[#dead + 1] = { b.from, b.to or pos } end
              end
            end
          end
        end
      end
    end
    return dead
  end

  local function LineText(code, n)
    local i = 0
    for l in (code .. "\n"):gmatch("([^\n]*)\n") do
      i = i + 1
      if i == n then return l end
    end
    return ""
  end

  function LP.Lint(code, max, ignored)
    code = code or ""
    max = max or 6
    local found, seen = {}, {}
    local dead = {}
    local skipped = 0
    local function Warn(pos, key, msg)
      if seen[key] then return end
      for _, range in ipairs(dead) do
        if pos >= range[1] and pos <= range[2] then return end
      end
      seen[key] = true
      local line = LineAt(code, pos)
      if (type(ignored) == "table" and ignored[key]) or LineText(code, line):lower():find("%-%-.*luapad:%s*ignore") then
        skipped = skipped + 1
        return
      end
      found[#found + 1] = { line = line, msg = msg, key = key }
    end

    local clean = StripCode(code)

    local known = {}
    local function Names(list)
      for name in list:gmatch("[%a_][%w_]*") do known[name] = true end
    end
    for list in clean:gmatch("local%s+([^=\n;]+)") do Names(list) end
    for name in clean:gmatch("function%s+([%a_][%w_]*)") do known[name] = true end
    for list in clean:gmatch("function[^%(\n]*%(([^%)]*)%)") do Names(list) end
    for list in clean:gmatch("for%s+([^\n=]-)%s+in[%s%(]") do Names(list) end
    for name in clean:gmatch("for%s+([%a_][%w_]*)%s*=") do known[name] = true end
    local fieldSet = {}
    for pos, name in clean:gmatch("()([%a_][%w_]*)%s*=[^=]") do
      local prev = clean:sub(pos - 1, pos - 1)
      if prev == "." or prev == ":" then
        local owner = clean:sub(1, pos - 2):match("([%a_][%w_]*)%s*$")
        if owner then fieldSet[owner .. "." .. name] = true end
      else
        known[name] = true
      end
    end

    local okDead, ranges = pcall(DeadRanges, clean, known)
    if okDead then dead = ranges end

    for _, pattern in ipairs({
      "()%f[%w_]On%s*%(%s*[\"']([%w_]+)[\"']",
      "()RegisterEvent%s*%(%s*[\"']([%w_]+)[\"']",
      "()RegisterUnitEvent%s*%(%s*[\"']([%w_]+)[\"']",
    }) do
      for pos, event in code:gmatch(pattern) do
        local problem = clean:sub(pos, pos) ~= " " and EventProblem(event)
        if problem then Warn(pos, "event:" .. event, problem) end
      end
    end

    -- Names checked before use ("if X then") may be missing on purpose.
    local guarded = {}
    for _, pattern in ipairs({
      "%f[%w_]if%s+([%a_][%w_%.]*)%s+then", "%f[%w_]if%s+not%s+([%a_][%w_%.]*)",
      "%f[%w_]not%s+([%a_][%w_%.]*)", "([%a_][%w_%.]*)%s+and%f[^%w_]", "([%a_][%w_%.]*)%s+or%f[^%w_]",
    }) do
      for chain in clean:gmatch(pattern) do guarded[chain] = true end
    end

    for pos, name in clean:gmatch("()([%a_][%w_]*)") do
      local prev, prev2 = clean:sub(pos - 1, pos - 1), clean:sub(pos - 2, pos - 2)
      local isField = (prev == "." and prev2 ~= ".") or prev == ":"
      local partOfNumber = prev:match("[%w_]") ~= nil
      if not isField and not partOfNumber and not KEYWORDS[name] and not HELPERS[name] and not known[name]
        and not guarded[name] then
        local value = Lookup(_G, name)
        local after = clean:sub(pos + #name)
        if value == nil then
          if after:match("^%s*[%(\"'{]") then
            Warn(pos, "name:" .. name, ("'%s' doesn't exist. Calling it will fail (typo?)."):format(name))
          else
            Warn(pos, "name:" .. name, ("'%s' doesn't exist, so it is nil here (typo?)."):format(name))
          end
        elseif type(value) == "table" then
          local sep, field = after:match("^%s*([%.:])%s*([%a_][%w_]*)%s*[%(\"'{]")
          if field and not fieldSet[name .. "." .. field] and not guarded[name .. "." .. field]
            and Lookup(value, field) == nil then
            Warn(pos, "field:" .. name .. sep .. field,
              ("'%s%s%s' doesn't exist in this version. Calling it will fail."):format(name, sep, field))
          end
        end
      end
    end

    table.sort(found, function(a, b) return a.line < b.line end)
    while #found > max do table.remove(found) end
    return found, skipped
  end
end)
