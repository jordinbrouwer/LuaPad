LuaPad.Extensions.Add("LuaPad_Sharing", function()
  local LP = LuaPad
  local Transfer = LP.Transfer

  local LINK = "garrmission:luapad"

  local SHARE_PATTERN = "%[LuaPad: ([^%]|]-) %- ([^%]|]+)%]"

  local function Linkify(_, _, msg, ...)
    if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return false end
    if not msg:find("[LuaPad: ", 1, true) or msg:find("|Hgarrmission:luapad", 1, true) then return false end
    local changed = msg:gsub(SHARE_PATTERN, function(sender, name)
      return ("%s|H%s|h[LuaPad: %s - %s]|h|r"):format(LP.Look.Hex("lime"), LINK, sender, name)
    end)
    if changed == msg then return false end
    return false, changed, ...
  end

  local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
  if addFilter then
    for _, event in ipairs({
      "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
      "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
      "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_CHANNEL",
      "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM", "CHAT_MSG_COMMUNITIES_CHANNEL",
    }) do
      pcall(addFilter, event, Linkify)
    end
  end

  local TIMEOUT = 20

  local function Ask(sender, name)
    for _, entry in pairs(Transfer.incoming) do
      if Transfer.SameName(entry.from, sender) and entry.name == name then return end
    end
    local tid = tostring(math.random(100000, 999999))
    local who, what = Transfer.Short(sender) or sender, Transfer.Name(name)
    local entry = { from = sender, name = name, started = GetTime(), again = function() Ask(sender, name) end }
    Transfer.incoming[tid] = entry
    -- every way that may work: a whisper does not reach every realm
    local asked = Transfer.SendNow("R:" .. tid .. ":" .. name, sender)
    local bnet = Transfer.BNetAccount(sender)
    asked = bnet and Transfer.SendNow("R:" .. tid .. ":" .. name, nil, nil, bnet) or asked
    asked = Transfer.InMyGroup(sender) and Transfer.SendNow(("Q:%s:%s:%s"):format(tid, sender, name), nil, Transfer.GroupChannel()) or asked
    if not asked then
      Transfer.incoming[tid] = nil
      return Transfer.Card(who, name, "Can't share here", "Try again outside.", "fail", nil, entry.again)
    end
    Transfer.Card(who, name, "Getting " .. what .. "\226\128\166", "", "busy")
    local function Watch()
      if Transfer.incoming[tid] ~= entry then return end
      if GetTime() - (entry.lastHeard or entry.started) < TIMEOUT then return C_Timer.After(2, Watch) end
      Transfer.incoming[tid] = nil
      if entry.parts then Transfer.Card(who, name, "Stopped halfway", nil, "fail", nil, entry.again)
      else Transfer.Card(who, name, "No answer", "Is " .. who .. " online?", "fail", nil, entry.again) end
    end
    C_Timer.After(2, Watch)
  end

  local function OnLinkClicked(text)
    local sender, name = tostring(text or ""):match("%[LuaPad: ([^%]|]-) %- (.-)%]")
    if not sender then return end
    if Transfer.IsMe(sender) then return Transfer.OpenOwn(name) end
    Ask(sender, name)
  end

  -- A hook, not a replacement: replacing the method tainted Blizzard's chat and link code.
  if ItemRefTooltip then
    local method = ItemRefTooltip.ItemRefSetHyperlink and "ItemRefSetHyperlink" or "SetHyperlink"
    hooksecurefunc(ItemRefTooltip, method, function(self, link)
      if type(link) == "string" and not (issecretvalue and issecretvalue(link)) and link:sub(1, #LINK) == LINK then
        self:Hide()
      end
    end)
  end

  hooksecurefunc("SetItemRef", function(link, text)
    if issecretvalue and issecretvalue(link) then return end
    if link == LINK and not (IsModifiedClick and IsModifiedClick("CHATLINK")) then OnLinkClicked(text) end
  end)
end)
