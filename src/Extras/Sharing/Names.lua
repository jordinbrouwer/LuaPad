LuaPad.Extensions.Add("LuaPad_Sharing", function()
  local LP = LuaPad
  local Transfer = LP.Transfer

  function Transfer.Me()
    local name, realm = UnitFullName("player")
    realm = (realm and realm ~= "") and realm or (GetNormalizedRealmName and GetNormalizedRealmName()) or ""
    return realm ~= "" and (name .. "-" .. realm) or name
  end

  -- "Kael'thas" from the chat is "Kaelthas" from Battle.net, "Argent Dawn" is also "ArgentDawn".
  local function RealmKey(r)
    return r and (r:gsub("[%s%-']", ""):lower()) or nil
  end

  function Transfer.SameName(a, b)
    if not a or not b then return false end
    -- Forever has names of two words: the game says "Tripi Tropi" in one place and "Tripi-Tropi" in another.
    if a == b or RealmKey(a) == RealmKey(b) then return true end
    local an, bn = a:match("^[^%-]+"), b:match("^[^%-]+")
    local ar, br = RealmKey(a:match("%-(.+)$")), RealmKey(b:match("%-(.+)$"))
    return an and bn and an:lower() == bn:lower() and (not ar or not br or ar == "" or br == "" or ar == br) or false
  end

  function Transfer.IsMe(sender)
    if not sender then return false end
    if Transfer.SameName(sender, Transfer.Me()) then return true end
    local short = Ambiguate and Ambiguate(sender, "none") or sender
    if UnitIsUnit and pcall(UnitIsUnit, short, "player") and UnitIsUnit(short, "player") then return true end
    return short == UnitName("player")
  end

  -- A whisper only reaches connected realms, so a request also goes through the group and Battle.net.
  function Transfer.Short(name)
    return (Ambiguate and Ambiguate(name, "none")) or (name and name:match("^[^%-]+")) or name
  end

  function Transfer.GroupChannel()
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not IsInGroup(LE_PARTY_CATEGORY_HOME) then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
  end

  function Transfer.InMyGroup(name)
    local short = Transfer.Short(name)
    return Transfer.GroupChannel() and short and (UnitInParty(short) or UnitInRaid(short)) and true or false
  end

  function Transfer.BNetAccount(name)
    if not (C_BattleNet and C_BattleNet.GetFriendNumGameAccounts and BNGetNumFriends and BNSendGameData) then return nil end
    local want, wantRealm = name:match("^([^%-]+)%-?(.*)$")
    wantRealm = (wantRealm or ""):gsub("[%s%-']", ""):lower()
    for i = 1, (BNGetNumFriends() or 0) do
      for j = 1, (C_BattleNet.GetFriendNumGameAccounts(i) or 0) do
        local g = C_BattleNet.GetFriendGameAccountInfo(i, j)
        if g and g.isOnline and g.characterName == want and g.gameAccountID
          and (g.clientProgram == (BNET_CLIENT_WOW or "WoW")) then
          local realm = (g.realmName or ""):gsub("[%s%-']", ""):lower()
          if wantRealm == "" or realm == "" or realm == wantRealm then return g.gameAccountID end
        end
      end
    end
  end

  function Transfer.BNetSender(id)
    if not (C_BattleNet and C_BattleNet.GetGameAccountInfoByID) then return nil end
    local g = C_BattleNet.GetGameAccountInfoByID(id)
    if not g or not g.characterName then return nil end
    local realm = (g.realmName or ""):gsub("[%s%-']", "")
    return realm ~= "" and (g.characterName .. "-" .. realm) or g.characterName
  end
end)
