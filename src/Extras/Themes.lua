LuaPad.Extensions.Add("LuaPad_Themes", function()
  local LP = LuaPad

  local Themes = {}
  LP.Themes = Themes

  local function hex(h) return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 } end

  Themes.LIST = {
    luapad = nil,
    arcane = { accent = "b48cff", base = "0e0b14", ink = "ece6f5",
      syntax = { keyword = "ff79c6", string = "f1fa8c", number = "bd93f9", comment = "6d7caa", api = "8be9fd" } },
    fel = { accent = "5fe03a", base = "070d07", ink = "e2f2dc",
      syntax = { keyword = "f92672", string = "e6db74", number = "ae81ff", comment = "807c6b", api = "66d9ef" } },
    frost = { accent = "5fc2ff", base = "0a0f15", ink = "e3edf5",
      syntax = { keyword = "c678dd", string = "98c379", number = "d19a66", comment = "797f8a", api = "61afef" } },
    alliance = { accent = "ffc640", amber = "ff8a3c", base = "0a0e1a", ink = "eceae2",
      syntax = { keyword = "82aaff", string = "c3e88d", number = "f78c6c", comment = "767da0", api = "ffcb6b" } },
    horde = { accent = "ec5a32", red = "ff5fa8", base = "140d0a", ink = "f2e6df",
      syntax = { keyword = "fb4934", string = "b8bb26", number = "d3869b", comment = "928374", api = "83a598" } },
    nord = { accent = "88c0d0", base = "2b303b", ink = "eceff4",
      syntax = { keyword = "81a1c1", string = "a3be8c", number = "b48ead", comment = "909bb0", api = "88c0d0" } },
  }

  function Themes.Swatches(key)
    if key == "luapad" then return { hex("111310"), hex("2d312b"), hex("a6e22e"), hex("eceeea") } end
    local theme = Themes.LIST[key]
    if not theme then return nil end
    local p = Themes.Palette(theme)
    return { p.panel, p.line, p.lime, p.ink }
  end

  local function Mix(a, b, t) return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t } end

  function Themes.Palette(theme)
    local A, B, I = hex(theme.accent), hex(theme.base), hex(theme.ink)
    local function Tint(ink, accent) return Mix(Mix(B, I, ink), A, accent) end
    return {
      lime = A, ink = I, dim = Mix(I, B, 0.45), line = Tint(0.11, 0.16), hair = Tint(0.07, 0.09),
      panel = B, field = Tint(0.02, 0.03), stage = Tint(0.03, 0.09),
      onFill = Mix(B, A, 0.16), onEdge = Mix(B, A, 0.5), itemOn = Tint(0.05, 0.1), hotEdge = Tint(0.24, 0.25), track = Mix(B, I, 0.12),
      swOn = Mix(B, A, 0.36),
      swOff = Mix(B, I, 0.14), knobOff = Mix(B, I, 0.48), dotOff = Mix(B, I, 0.28),
      amber = theme.amber and hex(theme.amber) or nil, red = theme.red and hex(theme.red) or nil,
    }
  end

  local active = "luapad"
  function Themes.Active() return active end

  function Themes.Use(key)
    local theme = Themes.LIST[key]
    if not theme and key ~= "luapad" then return end
    local W = LP.Screen
    if key == active then
      return
    end
    if active ~= "luapad" or (W and W.frame) then
      if LP.Notice then
        LP.Notice("Reload to see the theme", (LP.Prefs and LP.Prefs.Format("theme", key) or key) .. " is ready.", "done", 20, LP.Reload, "Reload")
      end
      return
    end
    active = key
    local C = LP.Look.C
    for name, c in pairs(Themes.Palette(theme)) do
      if C[name] then C[name][1], C[name][2], C[name][3] = c[1], c[2], c[3] end
    end
    LP.SYNTAX = theme.syntax
  end

  Themes.Use(LP.Setting and LP.Setting("theme") or "luapad")
end)
