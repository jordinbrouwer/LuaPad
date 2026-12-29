local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local UI = LP.UI
local box
local mode, title, back, shared, shownText = "import", "Import", nil, nil, ""
-- What the page says about the text in the box: text, color, ok (you can import it) and cfg (a rule to show).
local says = {}
LP.SharePopup = LP.SharePopup or {}

local function Add(data)
  local s, n = LP.Share.Import(data)
  return s, s and n == 1 and not s.enabled
end

local STILL_OFF = "Switch it on when you want to use it."
function LP.SharePopup.Add(payload)
  local data, err = LP.Share.Parse(payload)
  if not data then return LP.Notice("That didn't work", err, "fail", 8) end
  local s, off = Add(data)
  if not s then return end
  W.RefreshList()
  LP.ShowNotice({ key = "added", title = "Added " .. LP.Util.EscapePipes(s.name), msg = off and "It is still off. " .. STILL_OFF or nil, kind = "done", seconds = 8,
    keep = true, word = "Open it", onClick = function() LP.OpenSnippet(s.id) end })
end

-- What is in it, in words you can read.
local function Readable(data)
  local out = {}
  for _, one in ipairs(data.list or { data }) do
    local text
    if one.mode == "simple" and type(one.cfg) == "table" then
      local ok, line = pcall(function() return LP.Builder.Sentence(LP.Builder.EnsureCfg({ mode = "simple", cfg = LP.DeepCopy(one.cfg) })) end)
      text = ok and line or nil
    end
    out[#out + 1] = (data.list and tostring(one.name or "?") .. "\n" or "") .. (text or tostring(one.code or ""))
  end
  return LP.Util.EscapePipes(table.concat(out, "\n\n"))
end

local NOT_OURS = "This text is not from LuaPad. Copy it again and make sure you have all of it."
local function Parse()
  local text = box.edit:GetText() or ""
  local data, err = (mode == "settings" and LP.Prefs or LP.Share).Parse(shared or text)
  return data, err or NOT_OURS
end

local function Check()
  if mode == "export" then return { text = "Copy this text (Ctrl C). Keep it, or give it to someone.", color = C.dim } end
  if not (box.edit:GetText() or ""):find("%S") then
    return { text = mode == "settings" and "Paste your settings text here (Ctrl V)." or "Paste the text you got here (Ctrl V).", color = C.dim }
  end
  local data, err = Parse()
  if not data then return { text = err, color = C.red } end
  if mode == "settings" then
    return { ok = true, color = C.lime,
      text = ("Looks good: %d settings%s."):format(#data.prefs, data.skipped > 0 and (", " .. data.skipped .. " this LuaPad doesn't know") or "") }
  end
  local list = data.list or { data }
  local first = "\226\128\156" .. tostring(list[1].name or "?") .. "\226\128\157"
  local what
  if #list == 1 then what = (list[1].mode == "simple" and "1 snippet, " or "1 snippet with code, ") .. first
  else what = #list .. " snippets, " .. first .. " and " .. (#list - 1) .. " more" end
  local out = { ok = true, color = C.lime,
    text = (shared and "This is in it: " or "Looks good: ") .. what .. (data.newer and ". It was made with a newer LuaPad, so a part can be missing." or "") }
  for _, one in ipairs(list) do
    if one.mode == "simple" and type(one.cfg) == "table" then out.cfg = one.cfg break end
  end
  return out
end

local function Import()
  local data = says.ok and Parse()
  if not data then return end
  if mode == "settings" then LP.Prefs.Import(data) return W.Show("settings") end
  local s, off = Add(data)
  if s then LP.SelectSnippet(s.id) else W.RefreshList() end
  if off then LP.Notice("Added, but it is still off", STILL_OFF, "info", 8) end
end

-- WoW can't put text on the clipboard: Copy selects it so Ctrl+C takes it.
local function SelectAll() box.edit:SetFocus() box.edit:HighlightText() end
local function Copy() SelectAll() says = { text = "Selected. Press Ctrl C to copy.", color = C.lime } end

local function Watch(f)
  box = f
  f.edit:SetScript("OnEnterPressed", Import)
  f.edit:HookScript("OnTextChanged", function(self, typed)
    if shared and typed then return self:SetText(shownText) end
    says = Check()
    UI.Refresh()
  end)
end

local function Enter(which)
  local t = type(which) == "table" and which or {}
  back, shared, title, shownText = t.settings ~= nil, t.shared, "Import", ""
  if t.settings == "export" then
    mode, title, shownText = "export", "Export settings", LP.Prefs.Export()
  elseif t.settings then
    mode, title = "settings", "Import settings"
  elseif shared then
    local data = LP.Share.Parse(shared)
    mode, title, shownText = "shared", "From " .. t.from, data and Readable(data) or ""
  elseif t.list then
    mode, title, shownText = "export", #t.list == 1 and "Export" or ("Export %d snippets"):format(#t.list), LP.Share.ExportList(t.list) or ""
  elseif t.text or which == "export" then
    mode, title, shownText = "export", t.text and "Export" or "Export everything", t.text or LP.Share.ExportAll() or ""
  else
    mode, shownText = "import", type(which) == "string" and which or ""
  end
  box.edit:SetText(shownText)
  says = Check()
  if shared then box.edit:SetCursorPosition(0) end
  if mode == "export" then SelectAll() elseif shownText == "" and not shared then box.edit:SetFocus() end
end

UI.Page("import", { alone = true, headH = 36, enter = Enter, title = function() return title end,
  back = function() if back then W.Show("settings") elseif mode == "import" then W.Show("new") else W.OpenSelected() end end,
  UI.Text { function() return says.text end, h = 24, dim = true, color = function() return says.color end },
  UI.Stage { function() return says.cfg end, h = 90, show = function() return says.cfg end },
  UI.Field { { kind = "code", height = 240, get = function() return "" end, set = function() end }, grow = true, ref = Watch,
    gap = function() return says.cfg and 10 or 0 end },
  UI.Row { h = K.CTRL_H, gap = 16,
    UI.Space { grow = true },
    UI.Button { function() return mode == "settings" and "Import settings" or shared and "Add" or "Import" end, style = "on",
      show = function() return mode ~= "export" end, able = function() return says.ok end, onClick = Import },
    UI.Icon { "copy", word = "Copy", auto = true, tip = "Selects all the text, so you can copy it", key = "Ctrl C", show = function() return mode == "export" end, onClick = Copy },
  },
})
function W.ExportList(list) W.Show("import", { list = list }) end
