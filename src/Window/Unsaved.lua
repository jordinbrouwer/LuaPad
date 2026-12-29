local LP = LuaPad
local W = LP.Screen

function W.CheckUnsaved(later)
  local n = 0
  for _, x in ipairs(LuaPadDB and LuaPadDB.snippets or {}) do if LP.App.IsDirty(x) then n = n + 1 end end
  if later then
    if n == 0 then LP.HideNotice("unsaved") end
    return
  end
  if W.unsavedSaid then return end
  W.unsavedSaid = true
  if n == 0 then return end
  LP.ShowNotice({ key = "unsaved", title = n == 1 and "1 snippet has unsaved changes" or (n .. " snippets have unsaved changes"), kind = "warn", seconds = 8, word = "Show", onClick = function()
    for _, x in ipairs(LuaPadDB.snippets) do
      if LP.App.IsDirty(x) then LP.HideNotice("unsaved") LP.SelectSnippet(x.id) return end
    end
  end })
end
