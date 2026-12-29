LuaPad.Extensions.Add("LuaPad_Sharing", function()
  local LP = LuaPad

  local Transfer = {}
  LP.Transfer = Transfer

  Transfer.PREFIX = "LuaPad"
  Transfer.CHUNK = 200        -- the game allows 255 bytes per addon message
  Transfer.CHUNK_BNET = 3500  -- and about 4 KB per Battle.net message
  Transfer.MAX_QUEUE = 600
  Transfer.incoming = {}

  function Transfer.Name(name) return (tostring(name):gsub("[|\n]", ""):sub(1, 60)) end

  -- How often this person did this in the last 15 seconds, this time included.
  function Transfer.Count(list, who)
    local now, recent = GetTime(), {}
    for _, at in ipairs(list[who] or {}) do if now - at < 15 then recent[#recent + 1] = at end end
    if #recent <= 10 then recent[#recent + 1] = now end
    list[who] = recent
    return #recent
  end

  -- Packed text is about a third of the size. Only for someone whose LuaPad can open it.
  local PACKED_MAX = 64 * 1024
  Transfer.canUnpack = C_EncodingUtil and C_EncodingUtil.CompressString and C_EncodingUtil.DecompressString and true or false

  function Transfer.Pack(payload)
    if not Transfer.canUnpack then return nil end
    local Share = LP.Share
    local ok, packed = pcall(function() return C_EncodingUtil.CompressString(Share.Decode(payload:sub(#Share.PREFIX + 1))) end)
    if not ok or type(packed) ~= "string" or #packed > PACKED_MAX then return nil end
    packed = Share.Encode(packed)
    return #packed < #payload and packed or nil
  end

  function Transfer.Unpack(packed)
    local Share = LP.Share
    local ok, payload = pcall(function()
      local data = Share.Decode(packed)
      if #data > PACKED_MAX then error("too big") end
      local raw = C_EncodingUtil.DecompressString(data)
      if #raw > Share.MAX_SIZE then error("too big") end
      return Share.PREFIX .. Share.Encode(raw)
    end)
    return ok and payload or ""
  end

  -- One card for one snippet and one person: it goes from busy to done or failed. again: what the button to try again does.
  function Transfer.Card(who, name, title, msg, kind, progress, again)
    local busy = kind == "busy"
    LP.ShowNotice({ key = "share:" .. tostring(who) .. ":" .. tostring(name):lower(), title = title, msg = msg, kind = kind, icon = kind ~= "fail" and "share" or nil,
      quiet = busy, update = busy and progress ~= nil, progress = busy and (progress or 0) or nil, seconds = not busy and (kind == "done" and 5 or 12) or nil, keep = true,
      word = again and "Try again" or nil, onClick = again })
  end

  -- Somebody gives you something: you choose what happens, nothing opens by itself.
  function Transfer.Offer(from, name, payload)
    local who, B = Transfer.Short(from) or from, LP.Builder
    local data = LP.Share.Parse(payload)
    if not data then return Transfer.Card(who, name, Transfer.Name(name) .. " is broken", "Ask " .. who .. " to share it again.", "fail") end
    local list = data.list or { data }
    local msg
    if #list > 1 then msg = #list .. " snippets"
    elseif list[1] and list[1].mode == "simple" and type(list[1].cfg) == "table" then
      local ok, line = pcall(function() return B.Sentence(B.EnsureCfg({ mode = "simple", cfg = LP.DeepCopy(list[1].cfg) })) end)
      msg = ok and LP.Util.EscapePipes(line) or nil
    else msg = "It has Lua code in it" .. (LP.Setting("newOnAtSave") == 1 and ", and runs when you add it." or ".") end
    LP.ShowNotice({ key = "share:" .. tostring(who) .. ":" .. tostring(name):lower(), title = Transfer.Name(name), msg = "From " .. who .. (msg and "\n" .. msg or ""), icon = "share",
      seconds = 60, keep = true, word = "Add", onClick = function() LP.SharePopup.Add(payload) end,
      second = "Look first", onSecond = function() LP.OpenSnippet() LP.Screen.Show("import", { shared = payload, from = who }) end })
  end
end)
