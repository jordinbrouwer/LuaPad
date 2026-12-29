local LP = LuaPad
local CE = LP.CodeEditor
local Esc = LP.Util.EscapePipes
local Clamp = LP.Util.Clamp

local loadedFrom, loadedAs

function CE.Full(plain)
  if plain == loadedAs then return loadedFrom end
  return plain
end

function CE.GetCode()
  return CE.Full(LP.Strip(CE.edit:GetText()))
end

local function CloseSuggestions()
  if LP.CodeAssist then LP.CodeAssist.Hide() end
end

function CE.Load(plain, resetView)
  CloseSuggestions()
  CE.loading = true
  loadedFrom = plain or ""
  plain = loadedFrom:gsub("%s+$", "")
  plain = plain:gsub("\r", ""):gsub("\t", (" "):rep(LP.Setting("tabWidth")))
  loadedAs = plain
  CE.lastPlain = plain
  local s = LP.Current()
  if s and s.mode == "simple" then CE.ForgetHistory(s.id) end
  CE.ForgetMatch()
  -- Size the area first: a multi-line edit box smaller than its text scrolls inside itself, and that offset stays.
  CE.Relayout(true)
  CE.edit:SetText(LP.Colorize(plain))
  if resetView then CE.edit:SetCursorPosition(0) end
  CE.loading = false
  if resetView then
    CE.scroll:SetVerticalScroll(0)
    CE.scroll:SetHorizontalScroll(0)
  end
end

function CE.Locate(relX, relY)
  local plain = CE.lastPlain
  local line = Clamp(math.floor(relY / CE.lineH) + 1, 1, CE.lineCount)
  local start = 0
  for _ = 2, line do
    local nl = plain:find("\n", start + 1, true)
    if not nl then break end
    start = nl
  end
  local lineText = plain:sub(start + 1):match("^[^\n]*") or ""
  local col = #lineText
  for i = 1, #lineText do
    CE.measure:SetText(Esc(lineText:sub(1, i)))
    local w = CE.measure:GetStringWidth()
    CE.measure:SetText(Esc(lineText:sub(1, i - 1)))
    if relX < (CE.measure:GetStringWidth() + w) / 2 then
      col = i - 1
      break
    end
  end
  CE.measure:SetText(Esc(lineText))
  local onText = relX <= CE.measure:GetStringWidth()
  CE.measure:SetText("Ag")
  return lineText, start, col, onText
end

function CE.PlaceCursorAt(relX, relY)
  local _, start, col = CE.Locate(relX, relY)
  CE.edit:SetFocus()
  CE.edit:SetCursorPosition(LP.MapToColored(CE.edit:GetText(), start + col))
end

function CE.CursorPlain()
  local _, pos = LP.Strip(CE.edit:GetText(), CE.edit:GetCursorPosition())
  return pos
end

function CE.Width(text)
  CE.measure:SetText(Esc(text) .. ".") -- spaces at the end may not be counted, so something stands behind them
  local w = CE.measure:GetStringWidth()
  CE.measure:SetText(".")
  w = w - CE.measure:GetStringWidth()
  CE.measure:SetText("Ag")
  return w
end

function CE.SetPlain(plain, pos)
  CloseSuggestions()
  CE.ForgetMatch()
  CE.loading = true
  CE.lastPlain = plain
  local colored = LP.Colorize(plain)
  CE.edit:SetText(colored)
  CE.loading = false
  CE.edit:SetFocus()
  CE.edit:SetCursorPosition(LP.MapToColored(colored, Clamp(pos or 0, 0, #plain)))
  CE.Relayout()
  if CE.OnEdited then CE.OnEdited(CE.Full(plain), 0.1) end
end

function CE.ReplacePlain(text, pos)
  local s = LP.Current()
  if not s or CE.readOnly or text == CE.lastPlain then return end
  local h = CE.History(s.id)
  CE.Push(h.undo, CE.lastPlain)
  wipe(h.redo)
  h.small = false
  CE.SetPlain(text, pos)
end

function CE.Replace(text, pos)
  if not CE.edit or CE.readOnly then return false end
  CE.ReplacePlain(text, pos)
  return true
end

function CE.GotoLine(line)
  if not line then return end
  local text = LP.Strip(CE.edit:GetText())
  local pos = 0
  for _ = 2, line do
    local nl = text:find("\n", pos + 1, true)
    if not nl then break end
    pos = nl
  end
  CE.edit:SetFocus()
  CE.edit:SetCursorPosition(LP.MapToColored(CE.edit:GetText(), pos))
  CE.scroll:SetVerticalScroll(Clamp((line - 4) * CE.lineH, 0, CE.scroll:GetVerticalScrollRange()))
end

function CE.InsertAtCursor(text)
  local s = LP.Current()
  if not CE.edit or not s then return false end
  if s.mode == "simple" then return false end
  if not CE.area:IsVisible() then LP.LuaScreen.tab = "code" LP.SelectSnippet(s.id) end
  if not CE.area:IsVisible() or CE.readOnly then return false end
  CE.edit:SetFocus()
  CE.edit:Insert((text:gsub("|", "||")))
  return true
end

function CE.InsertBlock(text)
  if not CE.edit or CE.readOnly then return false end
  local plain, pos = CE.lastPlain, CE.CursorPlain()
  local ls = plain:sub(1, pos):match(".*\n()") or 1
  text = text:gsub("\n", "\n" .. (plain:match("^[ \t]*", ls) or ""))
  local at = text:find("\194\167", 1, true)
  local clean = text:gsub("\194\167", "")
  CE.ReplacePlain(plain:sub(1, pos) .. clean .. plain:sub(pos + 1), pos + (at and at - 1 or #clean))
  return true
end

function CE.SelectedText()
  if not CE.edit then return nil end
  local raw, cur = CE.edit:GetText(), CE.edit:GetCursorPosition()
  CE.applying = true
  CE.edit:Insert("\001")
  local after = CE.edit:GetText()
  CE.edit:SetText(raw)
  CE.edit:SetCursorPosition(cur)
  CE.applying = false
  local at, removed = after:find("\001", 1, true), #raw - (#after - 1)
  if not at or removed <= 0 then return nil end
  return (LP.Strip(raw:sub(at, at + removed - 1)))
end

function CE.Dedent()
  local plain, pos = CE.lastPlain, CE.CursorPlain()
  local ls = (plain:sub(1, pos):match(".*\n()") or 1)
  local lead = plain:sub(ls, ls + LP.Setting("tabWidth") - 1):match("^ *") or ""
  if lead == "" then return end
  CE.ReplacePlain(plain:sub(1, ls - 1) .. plain:sub(ls + #lead), math.max(ls - 1, pos - #lead))
end
