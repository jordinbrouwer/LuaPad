local LP = LuaPad
local W = LP.Screen
local host
W.Register("events", {
  alone = true,
  Build = function(frame)
    host = CreateFrame("Frame", nil, frame)
    host:SetAllPoints()
  end,
  Show = function()
    LP.Extensions.Use("LuaPad_EventSpy", function()
      if LP.EventSpy and not host.built then LP.EventSpy.Build(host) host.built = true end
    end)
  end,
})
