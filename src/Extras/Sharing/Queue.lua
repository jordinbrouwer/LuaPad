LuaPad.Extensions.Add("LuaPad_Sharing", function()
  local LP = LuaPad
  local Transfer = LP.Transfer

  local SEND_INTERVAL = 0.25

  function Transfer.Send(text, target, channel, bnet)
    local ok, res
    if bnet then
      ok, res = pcall(BNSendGameData, bnet, Transfer.PREFIX, text)
    else
      ok, res = pcall(C_ChatInfo.SendAddonMessage, Transfer.PREFIX, text, channel or "WHISPER", target)
    end
    -- Older clients return true/nil, newer ones a result code: 0 is sent, 3 and 8 are "too fast".
    if ok and type(res) == "number" and (res == 3 or res == 8) then return false, true end
    if not ok or (type(res) == "number" and res ~= 0) or res == false then
      return false
    end
    return true
  end

  -- The game allows a short burst and then about one message per second; more are dropped without a word.
  Transfer.queue = {}
  local ticker
  local BURST, REFILL = 8, 1.05
  local tokens, lastRefill = BURST, GetTime()
  local turn, served = 0, {}

  -- Everyone gets a turn, so a big snippet doesn't hold up the small ones. Answers (no key) go first.
  local function NextUp()
    local best, bestTurn
    for i, item in ipairs(Transfer.queue) do
      if not item.key then return i end
      local last = served[item.key] or 0
      if not best or last < bestTurn then best, bestTurn = i, last end
    end
    return best
  end

  local function Pump()
    local now = GetTime()
    tokens = math.min(BURST, tokens + (now - lastRefill) / REFILL)
    lastRefill = now
    local at = NextUp()
    local item = Transfer.queue[at]
    if item and tokens >= 1 then
      local sent, retry = Transfer.Send(item.text, item.target, item.channel, item.bnet)
      if sent then
        table.remove(Transfer.queue, at)
        tokens = tokens - 1
        if item.key then turn = turn + 1 served[item.key] = turn end
        if item.onSent then pcall(item.onSent) end
      elseif retry then
        tokens = 0
      else
        table.remove(Transfer.queue, at)
        local failed = { item }
        for i = #Transfer.queue, 1, -1 do
          if Transfer.queue[i].target == item.target and Transfer.queue[i].channel == item.channel and Transfer.queue[i].bnet == item.bnet then
            failed[#failed + 1] = table.remove(Transfer.queue, i)
          end
        end
        for _, x in ipairs(failed) do if x.onFail then pcall(x.onFail) end end
      end
    end
    if #Transfer.queue == 0 and ticker then
      ticker:Cancel()
      ticker = nil
      wipe(served)
    end
  end

  function Transfer.Enqueue(text, target, channel, bnet, opts)
    local item = { text = text, target = target, channel = channel, bnet = bnet }
    if opts then item.key, item.onSent, item.onFail = opts.key, opts.onSent, opts.onFail end
    Transfer.queue[#Transfer.queue + 1] = item
    if not ticker then ticker = C_Timer.NewTicker(SEND_INTERVAL, Pump) end
  end

  -- Right away, or first in line when the game wants us to wait. False: it can't be sent.
  function Transfer.SendNow(text, target, channel, bnet)
    if #Transfer.queue == 0 then
      local sent, retry = Transfer.Send(text, target, channel, bnet)
      if sent then tokens = tokens - 1 end
      if not retry then return sent end
    end
    Transfer.Enqueue(text, target, channel, bnet)
    return true
  end

  function Transfer.Drop(key)
    for i = #Transfer.queue, 1, -1 do
      if Transfer.queue[i].key == key then table.remove(Transfer.queue, i) end
    end
  end
end)
