local LP = LuaPad
local K = LP.Look
local C = LP.Look.C
local W = LP.Screen
local L = LP.LuaScreen

local BLOCKS = {
  { "When an event fires", "On(\"PLAYER_ENTERING_WORLD\", function(event, ...)\n  " .. L.CURSOR .. "\nend)" },
  { "Every few seconds", "Every(1, function()\n  " .. L.CURSOR .. "\nend)" },
  { "A slash command", "SLASH_MYCOMMAND1 = \"/mycommand\"\nSlashCmdList.MYCOMMAND = function(msg)\n  " .. L.CURSOR .. "\nend" },
  { "An option to set", "local size = Option(\"Size\", 36, 10, 100)" .. L.CURSOR },
  { "Watch a value", "Watch(\"name\", " .. L.CURSOR .. "value)" },
}

local function Tidy()
  if L.CE().Tidy() then L.Say("Tidied") else L.Say("Already tidy") end
end

local function MyBlocks() LuaPadDB.blocks = LuaPadDB.blocks or {} return LuaPadDB.blocks end

local function AskBlockName(code)
  if not L.askBlock then
    L.askBlock = CreateFrame("Frame", nil, L.root)
    L.askBlock:SetSize(330, 70)
    L.askBlock:SetFrameLevel(L.root:GetFrameLevel() + 50)
    L.askBlock:EnableMouse(true)
    K.Focus.Modal(L.askBlock)
    K.Plate(L.askBlock, K.R_PANEL, C.field, C.line)
    local title = K.Text(L.askBlock, "Save this code to use again", "body", C.ink)
    title:SetPoint("TOPLEFT", 12, -10)
    L.askBlock.input = K.Input(L.askBlock, 190, function() return "" end, function() end, nil, "Give it a name")
    L.askBlock.input:SetPoint("BOTTOMLEFT", 12, 10)
    L.askBlock.input.edit:SetScript("OnEditFocusLost", nil)
    local function keep()
      local name = L.askBlock.input.edit:GetText():match("^%s*(.-)%s*$")
      if name == "" then return end
      table.insert(MyBlocks(), { name = name, code = L.askBlock.code })
      L.askBlock:Hide()
      L.Say("Saved: " .. name)
    end
    L.askBlock.input.edit:SetScript("OnEnterPressed", keep)
    L.askBlock.input.edit:SetScript("OnEscapePressed", function() L.askBlock:Hide() end)
    local save = K.Button(L.askBlock, "Save", keep, "on")
    save:SetPoint("BOTTOMRIGHT", -12, 10)
    local cancel = K.Button(L.askBlock, "Cancel", function() L.askBlock:Hide() end, "quiet")
    cancel:SetPoint("RIGHT", save, "LEFT", -8, 0)
  end
  L.askBlock.code = code
  L.askBlock:ClearAllPoints()
  L.askBlock:SetPoint("TOPRIGHT", L.head, "BOTTOMRIGHT", 0, -4)
  L.askBlock.input.edit:SetText("")
  L.askBlock:Show()
  L.askBlock.input.edit:SetFocus()
end

local function SaveSelection()
  local code = L.CE().SelectedText()
  if not code or not code:find("%S") then L.Say("Select some code first.") return end
  AskBlockName(code)
end

function L.InsertItems(anchor)
  local function put(code) return function()
    L.tab = "code"
    W.screens.lua.Refresh()
    L.CE().InsertBlock(code)
  end end
  local items = {}
  for i, b in ipairs(BLOCKS) do items[i] = { text = b[1], onClick = put(b[2]) } end
  local mine = K.Simple() and {} or MyBlocks()
  if #mine > 0 then
    items[#items + 1] = { text = "My saved code", dim = true }
    for _, b in ipairs(mine) do items[#items + 1] = { text = b.name, onClick = put(b.code) } end
  end
  items[#items + 1] = { separator = true }
  if not K.Simple() then items[#items + 1] = { text = "Save this code to use again", onClick = SaveSelection } end
  if #mine > 0 then
    items[#items + 1] = { text = "Delete saved code...", onClick = function()
      local del = {}
      for i, b in ipairs(mine) do del[i] = { text = "Delete " .. b.name, onClick = function() table.remove(mine, i) L.Say("Deleted: " .. b.name) end } end
      K.Menu(anchor, del, 220)
    end }
  end
  items[#items + 1] = { text = "Tidy up the code", sub = "Ctrl Shift I", onClick = Tidy }
  return items
end
