local LP = LuaPad

function LP.RememberVersion(snippet)
  local code, cfg
  if snippet.mode == "simple" then
    code, cfg = snippet.savedCode, snippet.savedCfg and LP.DeepCopy(snippet.savedCfg)
  else
    code = snippet.code
  end
  if not code or code == "" then return end
  local newCode = snippet.mode == "simple" and snippet.code or (snippet.draft or snippet.code)
  if code == newCode then return end
  snippet.history = type(snippet.history) == "table" and snippet.history or {}
  if snippet.history[1] and snippet.history[1].code == code then return end
  table.insert(snippet.history, 1, { time = time(), code = code, cfg = cfg })
  while #snippet.history > LP.Setting("versionsKept") do table.remove(snippet.history) end
end

function LP.UseVersion(snippet, index)
  local v = snippet.history and snippet.history[index]
  if not v then return end
  if snippet.mode ~= "simple" then
    snippet.draft = v.code ~= snippet.code and v.code or nil
    return true
  end
  local B = LP.Builder
  local cfg = v.cfg and LP.DeepCopy(v.cfg) or (B.ReadRule and B.ReadRule(v.code))
  if cfg then
    snippet.cfg, snippet.luaDraft = cfg, nil
    snippet.code = v.cfg and v.code or B.Generate(cfg)
  else
    snippet.luaDraft = v.code
  end
  return true
end
