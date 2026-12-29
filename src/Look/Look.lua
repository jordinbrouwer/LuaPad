local LP = LuaPad
local K = {}
LP.Look = K

local function hex(h, a)
  return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255, a or 1 }
end
K.C = {
  lime = hex("a6e22e"), ink = hex("eceeea"), dim = hex("8f948c"), line = hex("2d312b"), hair = hex("22251f"),
  red = hex("ff6a4d"), redEdge = hex("7a3226"), amber = hex("f0b040"), blue = hex("6aa9e0"), panel = hex("111310"),
  field = hex("151714"), onFill = hex("23301a"), onEdge = hex("5c8a22"), itemOn = hex("1f221d"), hotEdge = hex("50554c"),
  swOff = hex("343831"), knobOff = hex("858a81"), swOn = hex("456b1f"),
  dotOn = hex("5fae2a"), dotOff = hex("50554c"), track = hex("2a2e28"), stage = hex("1b1e1a"), black = hex("000000"),
}
local C = K.C
function K.Hex(name)
  local c = type(name) == "table" and name or C[name] or C.ink
  local function b(v) return math.floor(v * 255 + 0.5) end
  return ("|cff%02x%02x%02x"):format(b(c[1]), b(c[2]), b(c[3]))
end
K.SIZE = { body = 12, head = 12, title = 14, h = 16, code = 11 }
K.GAP = 3
K.R, K.R_PANEL = 11, 12
K.OFF, K.SHADE = 0.4, 0.55
K.HEAD_R = 0
K.LABEL_W, K.FIELD_H, K.LINE_H, K.ITEM_H, K.ROW_S, K.CTRL_H = 96, 34, 33, 28, 22, 24

local FONTS = "Interface\\AddOns\\LuaPad\\Media\\Fonts\\"
local BOLD, MEDIUM, REGULAR = FONTS .. "Geist-SemiBold.ttf", FONTS .. "Geist-Medium.ttf", FONTS .. "Geist-Regular.ttf"
K.CODE_FONT = FONTS .. "GeistMonoNL-Regular.ttf" -- NL: without the ligatures, which would shift "--" and "..."

-- The game can leave a text blank when it is made while its font still has to load, so load them all now.
local preload = CreateFrame("Frame", nil, UIParent)
preload:SetSize(1, 1)
preload:SetPoint("TOPLEFT")
preload:SetAlpha(0)
for _, file in ipairs({ BOLD, MEDIUM, REGULAR, K.CODE_FONT }) do
  local fs = preload:CreateFontString()
  fs:SetPoint("TOPLEFT")
  if fs:SetFont(file, K.SIZE.body, "") then fs:SetText("LuaPad") end
end

function K.Font(fs, size, color, code)
  local file = code and K.CODE_FONT or (size == "h" or size == "head" or size == "title") and BOLD or color == C.dim and REGULAR or MEDIUM
  size = K.SIZE[size or "body"] or size
  fs:SetFont(file, size, "")
  if not fs:GetFont() then fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "") end
  if color then fs:SetTextColor(color[1], color[2], color[3], color[4] or 1) end
  fs:SetShadowOffset(0, 0)
  return fs
end

function K.Text(parent, text, size, color, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  K.Font(fs, size, color or C.ink)
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  fs:SetSpacing(K.GAP)
  if text then fs:SetText(text) end
  return fs
end

function K.FadeIn(frame)
  local g = frame:CreateAnimationGroup()
  local a = g:CreateAnimation("Alpha")
  a:SetFromAlpha(0) a:SetToAlpha(1) a:SetDuration(0.1)
  frame:HookScript("OnShow", function() g:Stop() g:Play() end)
end

function K.Paint(tex, c, a) tex:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1) end
function K.LabelMode() local v = LP.Setting and LP.Setting("buttonLabels") or 1 return v == 3 and "words" or v == 2 and "both" or "icons" end
function K.Simple() return (LP.Setting and LP.Setting("simpleMode") or 1) == 1 end
