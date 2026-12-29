local LP = LuaPad

local CE = {}
LP.CodeEditor = CE

function CE.Tint(tex, name, a)
  local c = LP.Look.C[name]
  tex:SetColorTexture(c[1], c[2], c[3], a or 1)
end

CE.Font = CreateFont("LuaPadCodeFont")
local CODE_FILE = "Interface\\AddOns\\LuaPad\\Media\\Fonts\\GeistMonoNL-Regular.ttf"

function CE.SetCodeFont(size)
  CE.Font:SetFont(CODE_FILE, size, "")
  if not CE.Font:GetFont() then CE.Font:SetFont(STANDARD_TEXT_FONT, size, "") end
end
CE.SetCodeFont(12)

CE.GUTTER_W = 24
CE.MARK_W = 10
CE.readOnly = false
CE.TOP = 1
CE.lineH = 14
CE.lineCount = 1
CE.loading = false
CE.applying = false
CE.syncing = false
CE.lastPlain = ""
