local Icons = {}
LuaPad.Icons = Icons

local ICON_DIR = "Interface\\AddOns\\LuaPad\\Media\\Icons\\"
function Icons.Path(name) return ICON_DIR .. name end

function Icons.Set(tex, path, color)
  tex:SetTexture(path)
  if type(path) == "string" and path:find(ICON_DIR, 1, true) == 1 then
    local c = color or LuaPad.Look.C.dim
    tex:SetTexCoord(0, 1, 0, 1)
    tex:SetVertexColor(c[1], c[2], c[3], 1)
  else
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    tex:SetVertexColor(1, 1, 1, 1)
  end
end
