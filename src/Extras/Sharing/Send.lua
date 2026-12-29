LuaPad.Extensions.Add("LuaPad_Sharing", function()
  local LP = LuaPad
  local Transfer = LP.Transfer

  -- A sent message can vanish without a word: H goes out first, the parts only after a K, and Y ends it.
  local CONFIRM_WAIT = 5
  local ARRIVED_WAIT = 30
  local MAX_AT_ONCE = 10
  Transfer.transfers = {}

  function Transfer.Reply(via, sender, text)
    if via.bnet then return Transfer.SendNow(text, nil, nil, via.bnet) end
    if via.channel and via.channel ~= "WHISPER" then return Transfer.SendNow(text, nil, via.channel) end
    return Transfer.SendNow(text, sender)
  end

  local function RoutesTo(sender, via)
    local routes = {}
    local bnet = via.bnet or Transfer.BNetAccount(sender)
    if bnet then routes[#routes + 1] = { bnet = bnet, label = "Battle.net", size = Transfer.CHUNK_BNET } end
    if via.channel and via.channel ~= "WHISPER" then
      routes[#routes + 1] = { channel = via.channel, label = "group", size = Transfer.CHUNK }
    end
    routes[#routes + 1] = { target = sender, channel = "WHISPER", label = "whisper", size = Transfer.CHUNK }
    return routes
  end

  local function TryRoute(tid)
    local t = Transfer.transfers[tid]
    if not t or t.confirmed then return end
    t.step = t.step + 1
    local r = t.routes[t.step]
    if not r then
      Transfer.transfers[tid] = nil
      return Transfer.Card(t.who, t.name, Transfer.Name(t.name) .. " not sent", "Ask " .. t.who .. " to click again.", "fail")
    end
    t.total = math.ceil(#t.payload / r.size)
    Transfer.SendNow(("H:%s:%d"):format(tid, t.total), r.target, r.channel, r.bnet)
    local step = t.step
    C_Timer.After(CONFIRM_WAIT, function()
      local now = Transfer.transfers[tid]
      if now == t and not t.confirmed and t.step == step then TryRoute(tid) end
    end)
  end

  function Transfer.StartTransfer(tid, sender, via, name, payload)
    local busy = 0
    for _ in pairs(Transfer.transfers) do busy = busy + 1 end
    -- With more at once everyone waits too long for their next part and gives up.
    if busy >= MAX_AT_ONCE or #Transfer.queue + math.ceil(#payload / Transfer.CHUNK) + 1 > Transfer.MAX_QUEUE then
      Transfer.Reply(via, sender, "B:" .. tostring(tid))
      return
    end
    Transfer.transfers[tid] = { who = Transfer.Short(sender) or sender, sender = sender, name = name, payload = payload,
      routes = RoutesTo(sender, via), step = 0 }
    TryRoute(tid)
  end

  -- packed: the other side can open packed text. Z then gives the new number of parts.
  function Transfer.OnConfirmed(t, packed)
    if t.confirmed then return end
    t.confirmed = true
    local r = t.routes[t.step]
    local tid
    for id, x in pairs(Transfer.transfers) do if x == t then tid = id end end
    local function Failed()
      if not Transfer.transfers[tid] then return end
      Transfer.transfers[tid] = nil
      Transfer.Drop(tid)
      Transfer.Card(t.who, t.name, Transfer.Name(t.name) .. " not sent", "Ask " .. t.who .. " to click again.", "fail")
    end
    local left
    local function Sent()
      left = left - 1
      if left > 0 then return end
      -- They went offline: nothing more comes.
      C_Timer.After(ARRIVED_WAIT, function() if Transfer.transfers[tid] == t then Transfer.transfers[tid] = nil end end)
    end
    local opts = { key = tid, onFail = Failed, onSent = Sent }
    packed = packed and Transfer.Pack(t.payload)
    if packed then
      t.payload, t.total = packed, math.ceil(#packed / r.size)
      left = t.total + 1
      Transfer.Enqueue(("Z:%s:%d"):format(tid, t.total), r.target, r.channel, r.bnet, opts)
    end
    left = left or t.total
    for i = 1, t.total do
      Transfer.Enqueue(("D:%s:%d:%s"):format(tid, i, t.payload:sub((i - 1) * r.size + 1, i * r.size)),
        r.target, r.channel, r.bnet, opts)
    end
  end

  function Transfer.OnReceivedAll(t)
    for id, x in pairs(Transfer.transfers) do if x == t then Transfer.transfers[id] = nil Transfer.Drop(id) end end
    Transfer.Card(t.who, t.name, Transfer.Name(t.name) .. " sent", "To " .. t.who, "done")
  end
end)
