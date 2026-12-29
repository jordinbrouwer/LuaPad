local LP = LuaPad

function LP.OptionDef(name, default, min, max)
  if type(name) ~= "string" or name == "" then return nil, "Option(name, default): name must be text" end
  local kind = type(default)
  local choices
  if kind == "table" then
    if not LP.IsColor(default) then return nil, "Option(name, default): a colour is { r, g, b } with numbers from 0 to 1" end
    kind, default = "color", { default[1], default[2], default[3], default[4] or 1 }
  elseif min == "icon" then
    if kind ~= "number" and kind ~= "string" then return nil, 'Option(name, default, "icon"): the default must be a file ID or a texture path' end
    kind, min, max = "icon", nil, nil
  elseif min == "key" then
    if kind ~= "string" then return nil, 'Option(name, default, "key"): the default must be a key like "SPACE" or "CTRL-F1"' end
    kind, default, min, max = "key", default:upper(), nil, nil
  elseif type(min) == "table" then
    choices = {}
    for _, c in ipairs(min) do
      if type(c) == "string" or type(c) == "number" then choices[#choices + 1] = tostring(c) end
    end
    if #choices == 0 then return nil, "Option(name, default, choices): choices must be a list of texts" end
    if kind ~= "string" then return nil, "Option(name, default, choices): the default must be one of the choices" end
    min, max = nil, nil
  elseif kind ~= "number" and kind ~= "string" and kind ~= "boolean" then
    return nil, "Option(name, default): default must be a number, text, true/false or a colour"
  end
  return { name = name, default = default, kind = kind, min = tonumber(min), max = tonumber(max), choices = choices }
end

local function LongEnd(code, i)
  local eq = code:match("^%[(=*)%[", i)
  if not eq then return nil end
  local _, close = code:find("]" .. eq .. "]", i + #eq + 2, true)
  return close or #code
end

local function Token(code, i)
  local c = code:sub(i, i)
  if c == "-" and code:sub(i + 1, i + 1) == "-" then
    local long = LongEnd(code, i + 2)
    if long then return "comment", long end
    local nl = code:find("\n", i, true)
    return "comment", nl and nl - 1 or #code
  elseif c == '"' or c == "'" then
    local j = i + 1
    while j <= #code do
      local ch = code:sub(j, j)
      if ch == "\\" then j = j + 2
      elseif ch == c or ch == "\n" then return "string", j
      else j = j + 1 end
    end
    return "string", #code
  elseif c == "[" and LongEnd(code, i) then
    return "string", LongEnd(code, i)
  elseif c:find("[%a_]") then
    return "word", i + #code:match("^[%a_][%w_]*", i) - 1
  elseif c:find("%d") or (c == "." and code:sub(i + 1, i + 1):find("%d")) then
    local num = code:match("^0[xX]%x+", i) or code:match("^%d*%.?%d*[eE][%+%-]?%d+", i) or code:match("^%d*%.?%d*", i)
    return "number", i + #num - 1
  end
  return "char", i
end

local LITERAL = { ["true"] = true, ["false"] = true, ["nil"] = true, ["and"] = true, ["or"] = true, ["not"] = true }

local function Literal(code, open)
  local depth, i = 0, open
  while i <= #code do
    local kind, last = Token(code, i)
    local c = code:sub(i, i)
    if kind == "word" and not LITERAL[code:sub(i, last)] then return nil end
    if kind == "char" then
      if c == ":" or c == "[" then return nil end
      if c == "(" or c == "{" then depth = depth + 1
      elseif c == ")" or c == "}" then
        depth = depth - 1
        if depth == 0 then
          if c ~= ")" then return nil end
          local fn = loadstring("return " .. code:sub(open + 1, i - 1))
          if not fn then return nil end
          setfenv(fn, {})
          local ok, name, default, min, max = pcall(fn)
          if not ok then return nil end
          return LP.OptionDef(name, default, min, max)
        end
      end
    end
    i = last + 1
  end
end

local scannedCode, scanned
function LP.ScanOptions(code)
  code = type(code) == "string" and code or ""
  if code == scannedCode then return scanned end
  local list, seen, i = {}, {}, 1
  while i <= #code do
    local kind, last = Token(code, i)
    if kind == "word" and code:sub(i, last) == "Option" and not code:sub(i - 1, i - 1):find("[%.:]") then
      local open = code:find("^%s*%(", last + 1)
      if open then
        open = code:find("(", last + 1, true)
        local def = Literal(code, open)
        if def and not seen[def.name] then
          seen[def.name] = true
          list[#list + 1] = def
        end
      end
    end
    i = last + 1
  end
  scannedCode, scanned = code, list
  return list
end
