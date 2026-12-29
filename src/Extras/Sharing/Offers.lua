LuaPad.Extensions.Add("LuaPad_Sharing", function()
  local LP = LuaPad
  local Transfer = LP.Transfer

  local OFFER_LIFETIME = 24 * 60 * 60

  -- Saved, so a link in chat still works after /reload.
  local function Offers()
    LuaPadDB.offers = LuaPadDB.offers or {}
    for key, offer in pairs(LuaPadDB.offers) do if time() > offer.expires then LuaPadDB.offers[key] = nil end end
    return LuaPadDB.offers
  end

  -- A long name would not fit in one message. The cut never ends halfway a letter.
  local function Short(text, max)
    if #text <= max then return text end
    return (text:sub(1, max):gsub("[\192-\255]?[\128-\191]*$", ""))
  end

  function Transfer.Label(item)
    if item.group then
      return Short(item.group:gsub("[%[%]|]", ""), 50) .. " (group)"
    end
    local label = (item.name or ""):gsub("[%[%]|]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    return label ~= "" and Short(label, 60) or ("Snippet " .. item.id)
  end

  function Transfer.Payload(item)
    if item.group then
      if not LP.Group(item.group) then return nil end
      return (LP.Share.ExportGroup(item.group))
    end
    local snippet = LP.Get(item.id)
    return snippet and LP.Share.Export(snippet) or nil
  end

  -- Your own link: shows the snippet or group it is about.
  function Transfer.OpenOwn(name)
    local offer = Offers()[(name or ""):lower()]
    if offer and offer.group and LP.Group(offer.group) then
      LP.OpenSnippet()
      return LP.Screen.Show("group", offer.group)
    end
    local s = offer and offer.id and LP.Get(offer.id)
    for _, one in ipairs(LuaPadDB.snippets) do if not s and not offer and Transfer.Label(one) == name then s = one end end
    if s then return LP.OpenSnippet(s.id) end
    LP.Notice("Can't open this link", "You don't have " .. Transfer.Name(name) .. " any more.", "warn", 8)
  end

  function Transfer.Offered(name)
    local offer = Offers()[(name or ""):lower()]
    return offer and Transfer.Payload(offer)
  end

  -- The game drops a chat message with a link it doesn't know, so plain text goes out and Links.lua makes it a link.
  function Transfer.MakeLink(item)
    local label = Transfer.Label(item)
    Offers()[label:lower()] = { id = item.id, group = item.group, expires = time() + OFFER_LIFETIME }
    return ("[LuaPad: %s - %s]"):format(Transfer.Me(), label)
  end

  -- The box you type in chat with, when you are typing there.
  function Transfer.ChatBox()
    local getActive = (ChatFrameUtil and ChatFrameUtil.GetActiveWindow) or ChatEdit_GetActiveWindow
    return getActive and getActive() or nil
  end

  function Transfer.InsertLink(item)
    local link = Transfer.MakeLink(item)
    local openChat = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
    local box = Transfer.ChatBox()
    if box then box:Insert(link) else openChat(link) end
  end
end)
