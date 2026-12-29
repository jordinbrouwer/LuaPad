LuaPad.Extensions.Add("LuaPad_EditorExtras", function()
  local LP = LuaPad

  local Extras = {}
  LP.EditorExtras = Extras

  local find, sub = string.find, string.sub
  local OPENERS = { ["("] = ")", ["["] = "]", ["{"] = "}" }
  local CLOSERS = { [")"] = "(", ["]"] = "[", ["}"] = "{" }

  function Extras.AutoClose(prev, plain, pos)
    if pos < 0 or LuaPad.Setting("autoClose") ~= 1 then return plain, pos end
    if pos >= 1 and #plain == #prev + 1 and sub(plain, 1, pos - 1) .. sub(plain, pos + 1) == prev then
      local c = sub(plain, pos, pos)
      local after = sub(plain, pos + 1, pos + 1)
      local before = sub(plain, pos - 1, pos - 1)
      local blankAfter = after == "" or find(after, "^[%s%)%]}%,;]") ~= nil
      if OPENERS[c] then
        if blankAfter then
          return sub(plain, 1, pos) .. OPENERS[c] .. sub(plain, pos + 1), pos
        end
      elseif c == '"' or c == "'" then
        if after == c then
          return sub(plain, 1, pos - 1) .. sub(plain, pos + 1), pos
        end
        if blankAfter and not find(before, "[%w_\"'\\]") then
          return sub(plain, 1, pos) .. c .. sub(plain, pos + 1), pos
        end
      elseif CLOSERS[c] and after == c then
        return sub(plain, 1, pos - 1) .. sub(plain, pos + 1), pos
      end
    elseif #plain == #prev - 1 and sub(prev, 1, pos) .. sub(prev, pos + 2) == plain then
      local gone = sub(prev, pos + 1, pos + 1)
      local following = sub(plain, pos + 1, pos + 1)
      if (OPENERS[gone] and following == OPENERS[gone]) or ((gone == '"' or gone == "'") and following == gone) then
        return sub(plain, 1, pos) .. sub(plain, pos + 2), pos
      end
    end
    return plain, pos
  end

  function Extras.BracketPairs(s)
    local out, stack, i, n = {}, {}, 1, #s
    while i <= n do
      local c = sub(s, i, i)
      if c == "-" and sub(s, i + 1, i + 1) == "-" then
        local eq = s:match("^%-%-%[(=*)%[", i)
        if eq then
          local _, e = find(s, "]" .. eq .. "]", i, true)
          i = (e or n) + 1
        else
          local e = find(s, "\n", i, true)
          i = (e or n) + 1
        end
      elseif c == "[" and find(s, "^%[=*%[", i) then
        local eq = s:match("^%[(=*)%[", i)
        local _, e = find(s, "]" .. eq .. "]", i, true)
        i = (e or n) + 1
      elseif c == '"' or c == "'" then
        local j = i + 1
        while j <= n do
          local d = sub(s, j, j)
          if d == "\\" then j = j + 2
          elseif d == c or d == "\n" then break
          else j = j + 1 end
        end
        i = j + 1
      elseif OPENERS[c] then
        stack[#stack + 1] = { c, i }
        i = i + 1
      elseif CLOSERS[c] then
        local top = stack[#stack]
        if top and top[1] == CLOSERS[c] then
          stack[#stack] = nil
          out[top[2]], out[i] = i, top[2]
        end
        i = i + 1
      else
        i = i + 1
      end
    end
    return out
  end
end)
