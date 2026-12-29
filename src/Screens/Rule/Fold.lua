local LP = LuaPad
local Parts = LP.Parts

local FOLD_AFTER = 5

function Parts.Fold(parts)
  for _, p in ipairs(parts or {}) do
    for _, sp in ipairs(p.specs or {}) do
      if sp.label and sp.kind ~= "note" and sp.kind ~= "button" and not sp.keep then sp.more = FOLD_AFTER end
    end
  end
  local seen = {}
  for _, p in ipairs(parts or {}) do
    if p.name and p.specs then
      seen[p.name] = (seen[p.name] or 0) + 1
      if seen[p.name] > 1 then p.name = p.name .. " " .. seen[p.name] end
    end
  end
  return parts
end

function Parts.For(step)
  if step == "when" then return Parts.Fold(Parts.WhenParts()) end
  if step == "show" then return Parts.Fold(Parts.ShowParts()) end
  if step == "text" then return Parts.Fold(Parts.OwnTextParts()) end
  if step == "only" then return Parts.Fold(Parts.OnlyParts()) end
  if step == "change" and Parts.ChangeParts then return Parts.Fold(Parts.ChangeParts()) end
  if step == "also" and Parts.AlsoParts then return Parts.Fold(Parts.AlsoParts()) end
  return {}
end
