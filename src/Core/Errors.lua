local LP = LuaPad

-- Errors in the code of a snippet that come up later, like in a timer. Every other error is left to the game and to addons like BugSack.
local MAX = 50
local queue, scheduled = {}, false

local function Flush()
  local list = queue
  queue, scheduled = {}, false
  for _, q in ipairs(list) do
    local snippet = LP.Get(q.id)
    if snippet then pcall(LP.Failed, snippet, q.raw) end -- an error in here would come straight back
  end
end

-- The rest waits for the next frame, so the code that failed is not held up.
local function Catch(raw)
  if raw == nil or issecretvalue and issecretvalue(raw) or #queue >= MAX then return end
  raw = tostring(raw)
  local id = tonumber(raw:match("^LuaPad#(%d+):") or raw:match('^%[string "LuaPad#(%d+)'))
  if not id then return end
  queue[#queue + 1] = { id = id, raw = raw }
  if not scheduled then
    scheduled = true
    C_Timer.After(0, Flush)
  end
end

if seterrorhandler and geterrorhandler then
  local before = geterrorhandler()
  seterrorhandler(function(err, ...)
    pcall(Catch, err)
    if before then return before(err, ...) end
  end)
end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function()
  local grabber = BugGrabber
  if type(grabber) ~= "table" then return end
  if not grabber.RegisterCallback and grabber.setupCallbacks then pcall(grabber.setupCallbacks) end
  if grabber.RegisterCallback then
    pcall(grabber.RegisterCallback, {}, "BugGrabber_BugGrabbed", function(_, e)
      if type(e) == "table" then Catch(e.message) end
    end)
  end
end)
