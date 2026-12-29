LuaPad.Extensions.Add("LuaPad_Sharing", function()
  local LP = LuaPad
  local Transfer = LP.Transfer

  local served, lately = {}, {}

  local function OnRequest(tid, name, sender, via)
    if Transfer.IsMe(sender) then return end
    local who = Transfer.Short(sender) or sender
    local key = who .. "|" .. tostring(tid)
    local now = GetTime()
    for k, at in pairs(served) do if now - at > 120 then served[k] = nil end end
    if served[key] then return end
    served[key] = now
    local times = Transfer.Count(lately, who)
    if times > 10 then return end
    if times > 5 then return Transfer.Reply(via, sender, "B:" .. tostring(tid)) end
    name = tostring(name)
    local payload = Transfer.Offered(name)
    if payload then return Transfer.StartTransfer(tid, sender, via, name, payload) end
    Transfer.Reply(via, sender, "N:" .. tostring(tid))
  end

  local function OnHeader(tid, entry, total, sender, via)
    if not total or total < 1 or total > 4000 then
      Transfer.incoming[tid] = nil
      local who = Transfer.Short(entry.from) or entry.from
      return Transfer.Card(who, entry.name, Transfer.Name(entry.name) .. " is broken", "Ask " .. who .. " to share it again.", "fail", nil, entry.again)
    end
    if entry.total ~= total or not entry.parts then entry.parts, entry.got = {}, 0 end
    entry.total = total
    Transfer.Reply(via, sender, "K:" .. tostring(tid) .. (Transfer.canUnpack and ":z" or ""))
  end

  local function OnPacked(entry, total)
    if not Transfer.canUnpack or not entry.parts or not total or total < 1 or total > 1000 then return end
    entry.parts, entry.got, entry.total, entry.packed = {}, 0, total, true
  end

  local function OnPart(tid, entry, rest, sender, via)
    local i, data = strsplit(":", rest or "", 2)
    i = tonumber(i)
    if not entry.parts or not i or i < 1 or i > entry.total or entry.parts[i] then return end
    entry.parts[i] = data or ""
    entry.got = entry.got + 1
    if entry.got == entry.total then
      Transfer.incoming[tid] = nil
      Transfer.Reply(via, sender, "Y:" .. tostring(tid))
      local payload = table.concat(entry.parts)
      return Transfer.Offer(entry.from, entry.name, entry.packed and Transfer.Unpack(payload) or payload)
    end
    local who = Transfer.Short(entry.from) or entry.from
    Transfer.Card(who, entry.name, "Getting " .. Transfer.Name(entry.name) .. "\226\128\166", ("%d%%"):format(math.floor(entry.got / entry.total * 100)),
      "busy", entry.got / entry.total)
  end

  -- The transfer id is not secret (the group sees it), so the answer must come from the one I asked.
  local function OnAnswer(cmd, tid, rest, sender, via)
    local entry = tid and Transfer.incoming[tid]
    if not entry or not Transfer.SameName(entry.from, sender) then return end
    entry.heard = true
    entry.lastHeard = GetTime()
    local who = Transfer.Short(entry.from) or entry.from
    if cmd == "N" then
      Transfer.incoming[tid] = nil
      Transfer.Card(who, entry.name, "Old link", "Ask " .. who .. " for a new one.", "fail")
    elseif cmd == "B" then
      Transfer.incoming[tid] = nil
      Transfer.Card(who, entry.name, who .. " is busy", "Try again in a minute.", "fail", nil, entry.again)
    elseif cmd == "H" then OnHeader(tid, entry, tonumber(rest), sender, via)
    elseif cmd == "Z" then OnPacked(entry, tonumber(rest))
    elseif cmd == "D" then OnPart(tid, entry, rest, sender, via) end
  end

  local function OnMessage(text, sender, via)
    local cmd, tid, rest = strsplit(":", text, 3)
    if cmd == "G" or cmd == "E" then return via.channel and via.channel ~= "WHISPER" and Transfer.OnBroadcast(cmd, tid, rest, sender) end
    if cmd == "Q" then
      local target, name = strsplit(":", rest or "", 2)
      if Transfer.IsMe(target) then OnRequest(tid, name, sender, via) end
    elseif cmd == "R" then OnRequest(tid, rest, sender, via)
    elseif cmd == "K" or cmd == "Y" then
      local t = Transfer.transfers[tid]
      -- The group sees the transfer id: only the one who asked may answer.
      if t and not Transfer.SameName(t.sender, sender) then return end
      if t and cmd == "K" then Transfer.OnConfirmed(t, rest == "z") elseif t then Transfer.OnReceivedAll(t) end
    else OnAnswer(cmd, tid, rest, sender, via) end
  end

  C_ChatInfo.RegisterAddonMessagePrefix(Transfer.PREFIX)

  local frame = CreateFrame("Frame")
  frame:RegisterEvent("CHAT_MSG_ADDON")
  pcall(frame.RegisterEvent, frame, "BN_CHAT_MSG_ADDON")
  frame:SetScript("OnEvent", function(_, event, prefix, text, channel, sender)
    if issecretvalue and (issecretvalue(prefix) or issecretvalue(text) or issecretvalue(sender)) then return end
    if prefix ~= Transfer.PREFIX or not text then return end
    if event == "BN_CHAT_MSG_ADDON" then
      local id = sender
      local name = id and Transfer.BNetSender(id)
      if name then OnMessage(text, name, { bnet = id }) end
    elseif sender then
      OnMessage(text, sender, { channel = channel })
    end
  end)
end)
