local LP = LuaPad

function LP.TrashDays()
  return LP.Setting("trashDays")
end

function LP.Delete(id)
  LP.Stop(id)
  LP.State[id] = nil
  local db = LuaPadDB
  for i, snippet in ipairs(db.snippets) do
    if snippet.id == id then
      table.remove(db.snippets, i)
      snippet.enabled = false
      db.trash = type(db.trash) == "table" and db.trash or {}
      table.insert(db.trash, 1, { snippet = snippet, store = db.store and db.store[id], deletedAt = time() })
      break
    end
  end
  if db.store then db.store[id] = nil end
end

function LP.Trash()
  return type(LuaPadDB.trash) == "table" and LuaPadDB.trash or {}
end

function LP.Restore(index)
  local db = LuaPadDB
  local entry = LP.Trash()[index]
  if not entry then return nil end
  table.remove(db.trash, index)
  local snippet = entry.snippet
  if LP.Get(snippet.id) then
    db.nextId = db.nextId + 1
    snippet.id = db.nextId
  end
  snippet.name = LP.UniqueName(snippet.name, snippet.id)
  db.snippets[#db.snippets + 1] = snippet
  if entry.store then LP.Store(snippet.id) db.store[snippet.id] = entry.store end
  return snippet
end

function LP.PurgeTrash(db)
  if type(db.trash) ~= "table" then return end
  local limit = time() - LP.TrashDays() * 86400
  for i = #db.trash, 1, -1 do
    if (db.trash[i].deletedAt or 0) < limit then table.remove(db.trash, i) end
  end
end
