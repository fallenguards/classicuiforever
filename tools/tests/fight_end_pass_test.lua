-- Offline test under Lua 5.4: a fight's end runs only the unit frames' own module, never every module's pass. The whole
-- pass (ns.QueueApply) there cost a 60 to 90 ms frame at nearly every fight's end in a battleground (the dev addon's
-- spikes log and the game's addon profiler, 2026-12-02). The real Core/Core.lua runs one module (ns.ApplyModule), and the real Modules/ClassicUIForever_UnitFrames/UnitFrames.lua
-- driver, fed PLAYER_REGEN_ENABLED after a skin a fight refused (UF.Busy), asks for that and nothing more.
-- Run from the addon root: lua tools/tests/fight_end_pass_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

local fight = false
local scripts = {}

-- Anything else a file reads: callable, indexable, doing nothing.
local Loose = setmetatable({}, {})
getmetatable(Loose).__index = function() return Loose end
getmetatable(Loose).__call = function() return Loose end

local function NewFrame()
    local f = {}
    function f.SetScript(_, kind, fn) if kind == "OnEvent" then scripts[#scripts + 1] = fn end end
    return setmetatable(f, { __index = function() return function() return Loose end end })
end

local env = setmetatable({
    CreateFrame = function() return NewFrame() end,
    InCombatLockdown = function() return fight end,
    GetTime = function() return 0 end,
    GetBuildInfo = function() return "", "", "", 16001 end,
    geterrorhandler = function() return function(err) print("ERROR " .. tostring(err)) failed = failed + 1 end end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    C_Timer = { After = function() end },
    StaticPopupDialogs = {},
}, { __index = function(_, key) local v = _G[key] if v ~= nil then return v end return Loose end })

------------------------------------------------------------------ the core: one module alone

local core = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(loadfile(ROOT .. "/Core/Core.lua", "t", env))("ClassicUIForever", core)
function core.PackageRuns() return true end
function core.WriteHeldCVars() end
function core.GetCVar() return nil end
core.RELOAD_KEYS = {}
core.TOGGLES = { { "unitFrames" }, { "minimap" }, { "classicBar" } }
core.db, core.ready = { unitFrames = true, minimap = true, classicBar = true }, true
local ran = {}
for _, key in ipairs({ "minimap", "unitFrames", "classicBar" }) do
    core.RegisterModule(key, { apply = function() ran[#ran + 1] = key end, restore = function() ran[#ran + 1] = key .. "-off" end })
end
Check(type(core.ApplyModule) == "function", "the core runs one module alone (ns.ApplyModule)")
if type(core.ApplyModule) == "function" then
    Check(core.ApplyModule("unitFrames") == true, "ApplyModule finds the unit frames module")
    Check(table.concat(ran, ",") == "unitFrames", "one module ran alone, got " .. table.concat(ran, ","))
    ran = {}
    fight = true
    Check(core.ApplyModule("unitFrames") == false and #ran == 0, "nothing runs in a fight")
    fight = false
    Check(core.ApplyModule("noSuchModule") == false and #ran == 0, "an unknown key runs nothing")
end

------------------------------------------------------------------ the unit frames' driver at a fight's end

local asked = { queueApply = 0, own = {} }
local nextFrame = {}
local ns = setmetatable({}, { __index = function() return Loose end })
ns.db = {}
ns.Sched = setmetatable({
    NextFrame = function(key, fn) nextFrame[#nextFrame + 1] = { key = key, fn = fn } end,
}, { __index = function() return function() return Loose end end })
ns.QueueApply = function() asked.queueApply = asked.queueApply + 1 end
ns.ApplyModule = function(key) asked.own[#asked.own + 1] = key return true end
ns.IsSecret = function() return false end
local modules = {}
ns.RegisterModule = function(key, mod) modules[key] = mod end
ns.SafeCall = function(fn, ...) return pcall(fn, ...) end

assert(loadfile(ROOT .. "/Modules/ClassicUIForever_UnitFrames/UnitFrameCore.lua", "t", env))("ClassicUIForever", ns)
local UF = ns.UF
-- The skins and keepers of the other unit files: present, doing nothing.
setmetatable(UF, { __index = function() return function() return Loose end end })
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_UnitFrames/UnitFrames.lua", "t", env))("ClassicUIForever", ns)
Check(modules.unitFrames ~= nil, "the unit frames module registers")
-- The driver: the first frame the module's apply makes.
local before = #scripts
modules.unitFrames.apply()
local driver = scripts[before + 1]
Check(type(driver) == "function", "the driver's event script is set")

local function FightEnds()
    nextFrame = {}
    driver(nil, "PLAYER_REGEN_ENABLED")
    for _, job in ipairs(nextFrame) do
        if job.key == "unitFrames.fightOver" then job.fn() end
    end
end

-- A skin the fight refused (a target with another power type: its bars wait for the fight's end).
fight = true
Check(UF.Busy() == true, "a fight refuses the skin")
fight = false
FightEnds()
Check(asked.queueApply == 0, "the fight's end never asks for every module's pass (asked " .. asked.queueApply .. ")")
Check(#asked.own == 1 and asked.own[1] == "unitFrames", "the unit frames' own module runs once, got "
    .. table.concat(asked.own, ","))

-- A fight that refused nothing: no pass at all.
asked.own = {}
FightEnds()
Check(asked.queueApply == 0 and #asked.own == 0, "a fight that refused nothing runs no pass")

if failed > 0 then
    print(string.format("fight end pass: %d failed", failed))
    os.exit(1)
end
print("fight end pass: ok")
