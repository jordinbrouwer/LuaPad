LuaPad.Extensions.Add("LuaPad_Speech", function()
  local LP = LuaPad
  local B = LP.Builder


  local Fx = LP.Fx


  function Fx.TtsVoices()
    local list = {}
    if C_VoiceChat and C_VoiceChat.GetTtsVoices then
      local ok, voices = pcall(C_VoiceChat.GetTtsVoices)
      if ok and type(voices) == "table" then
        for _, v in ipairs(voices) do
          list[#list + 1] = { id = v.voiceID, name = v.name or ("Voice " .. tostring(v.voiceID)) }
        end
      end
    end
    return list
  end

  local function TtsVoice()
    if not (C_VoiceChat and C_VoiceChat.GetTtsVoices) then return nil end
    local voices = C_VoiceChat.GetTtsVoices()
    if type(voices) ~= "table" or #voices == 0 then return nil end

    local chosen = LuaPadDB and LuaPadDB.ttsVoice
    if chosen ~= nil then
      for _, v in ipairs(voices) do
        if v.voiceID == chosen then return chosen end
      end
    end
    if C_TTSSettings and C_TTSSettings.GetVoiceOptionID and Enum and Enum.TtsVoiceType then
      local ok, id = pcall(C_TTSSettings.GetVoiceOptionID, Enum.TtsVoiceType.Standard)
      if ok and id then
        for _, v in ipairs(voices) do
          if v.voiceID == id then return id end
        end
      end
    end
    return voices[1].voiceID
  end

  function Fx.Speak(text, rate, volume)
    text = tostring(text or "")
    if text == "" or not (C_VoiceChat and C_VoiceChat.SpeakText) then return false end
    local voice = TtsVoice()
    if not voice then return false end
    rate = math.max(-10, math.min(10, tonumber(rate) or 0))
    volume = math.max(0, math.min(100, tonumber(volume) or tonumber(LuaPadDB and LuaPadDB.ttsVolume) or 100))
    -- Older game versions take a destination before the rate.
    local ok
    if Enum and Enum.VoiceTtsDestination then
      ok = pcall(C_VoiceChat.SpeakText, voice, text, Enum.VoiceTtsDestination.LocalPlayback, rate, volume)
    else
      ok = pcall(C_VoiceChat.SpeakText, voice, text, rate, volume, true)
    end
    return ok
  end

  local TITLE = "Speech"
  B.SetExtensionActions(TITLE, LP.Extensions.IsEnabled("LuaPad_Speech"))
  LP.Extensions.OnToggle("LuaPad_Speech", function(on) B.SetExtensionActions(TITLE, on) end)
end)
