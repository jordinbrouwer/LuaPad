local LP = LuaPad

local Console = { logs = {} }
LP.Console = Console

function Console.Add(id, text)
  if not id then return end
  local log = Console.logs[id]
  if not log then
    log = {}
    Console.logs[id] = log
  end
  local line = "|cff6b7280" .. date("%H:%M:%S") .. "|r  " .. tostring(text)
  log[#log + 1] = line
  local max = LP.Setting("consoleLines")
  while #log > max do table.remove(log, 1) end
  if Console.OnAdd then Console.OnAdd(id, line) end
end

function Console.Get(id)
  return Console.logs[id] or {}
end

function Console.Clear(id)
  Console.logs[id] = nil
end
