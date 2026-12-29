local LP = LuaPad
local B = LP.Builder

local R = {}
LP.RuleState = R
R.ui = { lines = {}, forms = {}, subItems = {}, crumbs = {} }
local Parts = {}
LP.Parts = Parts
function Parts.Cfg() return R.cfg end
function Parts.D() return R.cfg and R.cfg.display end
function Parts.Sub(key) return function() local d = Parts.D() return d and d[key] end end
function Parts.L(name) return function() local v = B[name] if type(v) == "function" then v = v() end return v or {} end end

R.STEPS = { { "when", "When" }, { "show", "Show" }, { "change", "Change" }, { "also", "Also do" }, { "only", "Only when" } }
R.STEP_NAME = {}
for _, s in ipairs(R.STEPS) do R.STEP_NAME[s[1]] = s[2] end
R.STEP_NAME.text = "Text"
