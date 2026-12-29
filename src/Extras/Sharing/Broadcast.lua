LuaPad.Extensions.Add("LuaPad_Sharing", function()
  local LP = LuaPad
  local Transfer = LP.Transfer

  local broadcasts = {}
  local lately = {}
  local mine = {}

  function Transfer.Broadcast(item, channel)
    if channel == "GUILD" and not IsInGuild() or channel ~= "GUILD" and not IsInGroup() then return end
    local place = channel == "GUILD" and "guild" or channel == "RAID" and "raid" or "group"
    if channel ~= "GUILD" and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not IsInGroup(LE_PARTY_CATEGORY_HOME) then
      channel = "INSTANCE_CHAT"
    end
    local payload = Transfer.Payload(item)
    if not payload then return end
    local total = math.ceil(#payload / Transfer.CHUNK)
    if #Transfer.queue + total + 1 > Transfer.MAX_QUEUE then
      local busy = #Transfer.queue > 0
      LP.Notice(busy and "Still sending something else" or "Too big to send", busy and "Try again in a moment." or "Use Export.", "warn", 8)
      return
    end
    local tid = tostring(math.random(100000, 999999))
    mine[tid] = true
    local label = Transfer.Label(item)
    local what, sent, failed = Transfer.Name(label), 0, false
    local opts = {
      key = tid,
      onSent = function()
        sent = sent + 1
        if sent <= total then return Transfer.Card(place, label, "Sending " .. what .. "\226\128\166", "", "busy", sent / (total + 1)) end
        Transfer.Card(place, label, what .. " sent", "To your " .. place, "done")
      end,
      onFail = function()
        if failed then return end
        failed = true
        Transfer.Card(place, label, what .. " not sent", "Try again outside.", "fail", nil, function() Transfer.Broadcast(item, channel) end)
      end,
    }
    Transfer.Card(place, label, "Sending " .. what .. "\226\128\166", "", "busy")
    Transfer.Enqueue(("G:%s:%d:%s"):format(tid, total, label), nil, channel, nil, opts)
    for i = 1, total do
      Transfer.Enqueue(("E:%s:%d:%s"):format(tid, i, payload:sub((i - 1) * Transfer.CHUNK + 1, i * Transfer.CHUNK)), nil, channel, nil, opts)
    end
  end

  function Transfer.OnBroadcast(cmd, tid, rest, sender)
    if mine[tid] or Transfer.IsMe(sender) then return end
    local key = sender .. tostring(tid)
    if cmd == "G" then
      if Transfer.Count(lately, sender) > 5 then return end
      local now = GetTime()
      for k, b in pairs(broadcasts) do if now - b.at > 120 then broadcasts[k] = nil end end
      local total, name = strsplit(":", rest or "", 2)
      total = tonumber(total)
      if not total or total < 1 or total > 2000 or not name or name == "" then return end
      broadcasts[key] = { from = sender, name = name:gsub("[%[%]|]", ""), total = total, parts = {}, got = 0, at = GetTime() }
    else
      local entry = broadcasts[key]
      if not entry then return end
      local i, data = strsplit(":", rest or "", 2)
      i = tonumber(i)
      if not i or i < 1 or i > entry.total or entry.parts[i] then return end
      entry.parts[i] = data or ""
      entry.got, entry.at = entry.got + 1, GetTime()
      if entry.got == entry.total then
        broadcasts[key] = nil
        Transfer.Offer(entry.from, entry.name, table.concat(entry.parts))
      end
    end
  end
end)
