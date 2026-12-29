local LP = LuaPad
local B = LP.Builder

-- The code is never compiled or run here: whatever is not plain data is refused, so an import can't run anything.
local MAX_SIZE, MAX_DEPTH = 200000, 12
local ESCAPES = { n = "\n", t = "\t", r = "\r", a = "\a", b = "\b", f = "\f", v = "\v",
  ["\\"] = "\\", ['"'] = '"', ["'"] = "'", ["\n"] = "\n" }
local WORDS = { ["true"] = true, ["false"] = false }

local function Parse(src)
  local pos = 1

  local lines, lastNl, nextNl = 1, 0, src:find("\n", 1, true) or math.huge
  local function Line(at)
    if at < lastNl then lines, lastNl, nextNl = 1, 0, src:find("\n", 1, true) or math.huge end
    while nextNl <= at do
      lines, lastNl = lines + 1, nextNl
      nextNl = src:find("\n", nextNl + 1, true) or math.huge
    end
    return lines
  end
  local function Fail(why)
    error(("Line %d: %s"):format(Line(pos), why), 0)
  end

  local function Skip()
    while true do
      local _, e = src:find("^%s+", pos)
      if e then pos = e + 1 end
      if src:sub(pos, pos + 1) ~= "--" then return end
      local level = src:match("^%-%-%[(=*)%[", pos)
      if level then
        local _, close = src:find("]" .. level .. "]", pos + 4 + #level, true)
        if not close then Fail("a comment is not closed.") end
        pos = close + 1
      else
        local nl = src:find("\n", pos, true)
        pos = nl and nl + 1 or #src + 1
      end
    end
  end

  local function Expect(char, why)
    Skip()
    if src:sub(pos, pos) ~= char then Fail(why) end
    pos = pos + 1
  end

  local function Quoted(quote)
    local out, i = {}, pos + 1
    local stop = "[\\\n\r" .. quote .. "]"
    while true do
      local e = src:find(stop, i)
      if not e then Fail("a text is not closed.") end
      if e > i then out[#out + 1] = src:sub(i, e - 1) end
      local c = src:sub(e, e)
      if c == quote then
        pos = e + 1
        return table.concat(out)
      elseif c ~= "\\" then
        Fail("a text is not closed.")
      end
      local digits = src:match("^%d%d?%d?", e + 1)
      local plain = ESCAPES[src:sub(e + 1, e + 1)]
      if digits then
        if tonumber(digits) > 255 then pos = e Fail("\\" .. digits .. " is not a character.") end
        out[#out + 1] = string.char(tonumber(digits))
        i = e + 1 + #digits
      elseif plain then
        out[#out + 1] = plain
        i = e + 2
      else
        pos = e
        Fail("a \\ code that is not plain text.")
      end
    end
  end

  local function Long()
    local level = src:match("^%[(=*)%[", pos)
    local from = pos + 2 + #level
    if src:sub(from, from) == "\r" then from = from + 1 end
    if src:sub(from, from) == "\n" then from = from + 1 end
    local a, b = src:find("]" .. level .. "]", from, true)
    if not a then Fail("a text is not closed.") end
    pos = b + 1
    return src:sub(from, a - 1)
  end

  local function Number()
    local text = src:match("^0[xX]%x+", pos)
    local value
    if text then
      value = #text <= 10 and tonumber(text:sub(3), 16) or nil
    else
      text = src:match("^%d+%.?%d*", pos) or src:match("^%.%d+", pos)
      if not text then Fail("only simple values can be in here.") end
      text = text .. (src:match("^[eE][+-]?%d+", pos + #text) or "")
      value = tonumber(text)
    end
    if src:find("^[%w_%.]", pos + #text) or not value or value ~= value or value == math.huge then
      Fail("that is not a number.")
    end
    pos = pos + #text
    return value
  end

  local Table

  local function Value(depth)
    Skip()
    local c = src:sub(pos, pos)
    if c == '"' or c == "'" then return Quoted(c) end
    if c == "{" then return Table(depth + 1) end
    if c == "[" then
      if not src:find("^%[=*%[", pos) then Fail("only simple values can be in here.") end
      return Long()
    end
    if c == "-" then
      pos = src:find("[^ \t]", pos + 1) or #src + 1
      if not src:find("^[%d%.]", pos) then Fail("only simple values can be in here.") end
      return -Number()
    end
    if c:find("^[%d%.]") then return Number() end
    local word = src:match("^[%a_][%w_]*", pos)
    if word == "nil" or WORDS[word] ~= nil then
      pos = pos + #word
      return WORDS[word]
    end
    Fail("only simple values can be in here" .. (word and (", not '" .. word .. "'.") or "."))
  end

  Table = function(depth, spans)
    if depth > MAX_DEPTH then Fail("tables are nested too deep.") end
    pos = pos + 1
    local t, n, seen = {}, 0, {}
    while true do
      Skip()
      local c = src:sub(pos, pos)
      if c == "}" then
        pos = pos + 1
        return t
      elseif c == "" then
        Fail("a { is not closed.")
      end
      local start = pos
      local key = src:match("^([%a_][%w_]*)%s*=[^=]", pos)
      if key then
        if B.RESERVED[key] then Fail("'" .. key .. "' can't be a name.") end
        pos = src:find("=", pos, true) + 1
      elseif c == "[" and not src:find("^%[=*%[", pos) then
        pos = pos + 1
        key = Value(depth)
        if type(key) ~= "string" and type(key) ~= "number" then Fail("a key must be a text or a number.") end
        Expect("]", "a ] is missing.")
        Expect("=", "an = is missing.")
        if src:sub(pos, pos) == "=" then Fail("only simple values can be in here.") end
      else
        n = n + 1
        key = n
      end
      -- Lua does not say which of two equal keys wins, so neither does this reader.
      if seen[key] then Fail("'" .. tostring(key) .. "' is there twice.") end
      seen[key] = true
      local value = Value(depth)
      if value ~= nil then t[key] = value end
      if spans then spans[key] = { first = Line(start), last = Line(pos - 1) } end
      Skip()
      c = src:sub(pos, pos)
      if c == "," or c == ";" then
        pos = pos + 1
      elseif c ~= "}" then
        Fail(c == "" and "a { is not closed." or "only simple values can be in here.")
      end
    end
  end

  Skip()
  if not src:find("^Aura[^%w_]", pos) then Fail("there can only be one Aura({ ... }) and nothing else.") end
  pos = pos + 4
  Expect("(", "there can only be one Aura({ ... }) and nothing else.")
  Skip()
  if src:sub(pos, pos) ~= "{" then Fail("Aura( ) needs a { table } with everything in it.") end
  local spans = {}
  local cfg = Table(1, spans)
  Expect(")", "Aura( ) takes one { table } and nothing more.")
  Skip()
  if src:sub(pos, pos) == ";" then pos = pos + 1 end
  Skip()
  if pos <= #src then Fail("there is more code after Aura({ ... }).") end
  return cfg, spans
end

local function Rows(list)
  for _, row in ipairs(type(list) == "table" and list or {}) do
    if type(row) ~= "table" then return false end
  end
  return true
end

function B.Shaped(value, default)
  for k, d in pairs(type(default) == "table" and default or {}) do
    local v = value[k]
    if type(v) == "table" and (type(d) ~= "table" or (k ~= "triggers" and not B.Shaped(v, d))) then return false end
  end
  return true
end

local function Misfit(cfg)
  if cfg.v ~= nil and cfg.v ~= 2 then return "this is from another version of LuaPad." end
  if cfg.kind ~= nil and not B.Find(B.KINDS, cfg.kind) then return "'kind' is not something LuaPad can show." end
  if not B.Shaped(cfg, B.DefaultCfg(cfg.kind)) then return "a part of it is not written the right way." end
  local wrong = "a part of it is not written the right way."
  local d = type(cfg.display) == "table" and cfg.display or {}
  for _, key in ipairs({ "ticks", "extras" }) do
    if d[key] ~= nil and type(d[key]) ~= "table" then return wrong end
  end
  if not (Rows(cfg.triggers) and Rows(cfg.conditions) and Rows(cfg.options)
    and Rows(d.texts) and Rows(d.ticks) and Rows(d.extras)) then return wrong end
  -- The game refuses a point name it does not know, and drawing would fail on every layout.
  local function BadPoint(t)
    for _, key in ipairs({ "point", "anchorPoint", "relPoint" }) do
      if t[key] ~= nil and not B.Find(B.POINTS, t[key]) then return true end
    end
  end
  if BadPoint(d) then return "a place on the screen has a name the game does not know." end
  for _, list in ipairs({ d.texts, d.extras }) do
    for _, row in ipairs(type(list) == "table" and list or {}) do
      if BadPoint(row) then return "a place on the screen has a name the game does not know." end
    end
  end
  for _, list in pairs(type(cfg.actions) == "table" and cfg.actions or {}) do
    if not Rows(list) then return wrong end
  end
  for _, c in ipairs(type(cfg.conditions) == "table" and cfg.conditions or {}) do
    for _, key in ipairs({ "checks", "changes", "actions" }) do
      if c[key] ~= nil and (type(c[key]) ~= "table" or not Rows(c[key])) then return wrong end
    end
    for _, ch in ipairs(type(c.changes) == "table" and c.changes or {}) do
      if type(ch.path) == "string" and type(ch.value) ~= "table" and B.ChangeWholePart and B.ChangeWholePart(ch.path) then
        return wrong
      end
    end
  end
  for _, t in ipairs(type(cfg.triggers) == "table" and cfg.triggers or {}) do
    local def = B.Find(B.TRIGGER_TYPES, t.type)
    if not def then return "it watches something LuaPad doesn't know." end
    if not B.Shaped(t, def.defaults) then return "a part of it is not written the right way." end
    for _, f in ipairs(def.fields or {}) do
      if f.kind == "multi" and t[f.key] ~= nil and type(t[f.key]) ~= "table" then return wrong end
    end
  end
end

function B.ReadRule(code)
  if type(code) ~= "string" then return nil, "Not a text." end
  if #code > MAX_SIZE then return nil, "This is too long." end
  if code:find("\0", 1, true) then return nil, "Not plain text." end
  local ok, cfg, spans = pcall(Parse, code)
  if not ok then return nil, tostring(cfg) end
  local misfit = Misfit(cfg)
  if misfit then return nil, "LuaPad can't read this: " .. misfit end
  local fine = pcall(function()
    B.Fill(cfg)
    B.Validate(cfg)
    B.Sentence(cfg)
  end)
  if not fine then return nil, "LuaPad can't read this: a part of it is not written the right way." end
  return cfg, nil, spans
end
