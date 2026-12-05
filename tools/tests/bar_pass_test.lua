-- Offline test under Lua 5.4: the band laid again runs the action bar's own modules, never every module's pass.
-- After each login the bar's catch-up (0.5, 1.5 and 3 s after entering the world: the client hands its holders
-- their bars late) and a status bar risen each asked for every module's pass: three 55 ms frames in the first
-- 3.5 s, all 75 modules each time (the dev addon's passes log, 2026-12-05). The real Core/Core.lua queues and runs
-- the bars' pass (ns.QueueBars, ns.ApplyBars); the real ClassicBar.lua catch-up asks for that and nothing more.
-- Run from the addon root: lua tools/tests/bar_pass_test.lua (CI runs every tools/tests/*_test.lua).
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
local timers, frames = {}, {}

-- Anything else a file reads: callable, indexable, doing nothing.
local Loose = setmetatable({}, {})
getmetatable(Loose).__index = function() return Loose end
getmetatable(Loose).__call = function() return Loose end

local function NewFrame()
    local f = { events = {} }
    function f.RegisterEvent(self, event) self.events[event] = true end
    function f.SetScript(self, kind, fn) if kind == "OnEvent" then self.onEvent = fn end end
    frames[#frames + 1] = f
    return setmetatable(f, { __index = function() return function() return Loose end end })
end

local env = setmetatable({
    CreateFrame = function() return NewFrame() end,
    InCombatLockdown = function() return fight end,
    GetTime = function() return 0 end,
    GetBuildInfo = function() return "", "", "", 16001 end,
    geterrorhandler = function() return function(err) print("ERROR " .. tostring(err)) failed = failed + 1 end end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
    StaticPopupDialogs = {},
}, { __index = function(_, key) local v = _G[key] if v ~= nil then return v end return Loose end })

local core = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(loadfile(ROOT .. "/Core/Core.lua", "t", env))("ClassicUIForever", core)
function core.PackageRuns() return true end
function core.WriteHeldCVars() end
function core.GetCVar() return nil end
core.RELOAD_KEYS = {}
core.TOGGLES = { { "minimap" }, { "classicBar" }, { "buttons" }, { "unitFrames" }, { "chat" }, { "showBags" } }
core.db, core.ready = { minimap = true, classicBar = true, buttons = true, unitFrames = true, chat = true, showBags = true }, true
-- The bars' pieces first run at world entry.
core.worldEntered = true

-- In the order the game runs them: two of the bar's own, between and after others; one that also runs in a fight.
local ran = {}
local function Module(key, flags)
    local mod = { apply = function() ran[#ran + 1] = key end, restore = function() ran[#ran + 1] = key .. "-off" end }
    for k, v in pairs(flags or {}) do mod[k] = v end
    core.RegisterModule(key, mod)
end
Module("minimap")
Module("classicBar", { barPiece = true })
Module("unitFrames")
Module("buttons", { barPiece = true })
Module("chat", { inFight = true })
Module("showBags", { barPiece = true })

-- The next frame: every timer due, once.
local function Frame()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end
local function Ran()
    local list = table.concat(ran, ",")
    ran = {}
    return list
end
local ALL, BARS = "minimap,classicBar,unitFrames,buttons,chat,showBags", "classicBar,buttons,showBags"
-- The core's own event frame.
local coreFrame
for _, f in ipairs(frames) do
    if f.events.PLAYER_REGEN_ENABLED and f.events.PLAYER_LOGIN then coreFrame = f end
end
assert(coreFrame and coreFrame.onEvent, "the core's event frame")
local function FightEnds()
    fight = false
    coreFrame.onEvent(coreFrame, "PLAYER_REGEN_ENABLED")
end

------------------------------------------------------------------ the bars' pass

Check(type(core.QueueBars) == "function" and type(core.ApplyBars) == "function", "the core queues and runs the bars' own pass")
-- A core without it: the checks below say what it does in its place.
core.QueueBars = core.QueueBars or core.QueueApply
core.ApplyBars = core.ApplyBars or core.ApplyAll
core.ApplyBars()
Check(Ran() == BARS, "the bars' pass runs the bar's own modules, in order, and no other")
core.QueueBars()
Check(Ran() == "", "queued: nothing runs in the asking frame")
Frame()
Check(Ran() == BARS, "queued: the next frame runs the bar's own modules alone")
Frame()
Check(Ran() == "", "and once")
core.QueueBars()
core.QueueBars()
core.QueueBars()
Frame()
Check(Ran() == BARS, "asked three times in a frame: one pass")

-- With every module's pass asked for in the same frame: that one pass, each module once.
core.QueueBars()
core.QueueApply()
Frame()
Check(Ran() == ALL, "with a full pass asked too: the full pass alone, each module once")
core.QueueApply()
core.QueueBars()
Frame()
Check(Ran() == ALL, "in either order")
-- With the changed-only pass: the bars run, and nothing of the others whose settings stand.
core.QueueChanged()
core.QueueBars()
Frame()
Check(Ran() == BARS, "with a changed-only pass asked too: the bars, and no module whose settings stand")
core.QueueChanged()
Frame()
Check(Ran() == "", "a changed-only pass with nothing changed still runs nothing")
core.QueueApply()
Frame()
Check(Ran() == ALL, "every module's pass is as it was")

------------------------------------------------------------------ in a fight

-- The bar's modules move protected frames: none runs in the fight, nor does a fight-safe module of another kind; the
-- fight's end runs the bars' pass, not every module's.
fight = true
core.QueueBars()
Frame()
Check(Ran() == "", "in a fight: the bars' pass runs nothing")
FightEnds()
Check(Ran() == BARS, "the fight's end: the bar's own modules alone")
FightEnds()
Check(Ran() == "", "and once")
-- Every module's pass asked in a fight, as before: its fight-safe modules at once, all of them at the fight's end.
fight = true
core.QueueApply()
core.QueueBars()
Frame()
Check(Ran() == "chat", "in a fight, every module's pass: the fight-safe module at once")
FightEnds()
Check(Ran() == ALL, "its fight's end: every module, once")
FightEnds()
Check(Ran() == "", "nothing owed after it")
fight = true
core.ApplyBars()
core.ApplyAll()
Ran()
FightEnds()
Check(Ran() == ALL, "both owed at a fight's end: every module's pass, once")
FightEnds()
Check(Ran() == "", "and the bars' pass is not owed again")

------------------------------------------------------------------ the bar's catch-up after a login asks for it

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_ActionBars/ClassicBar.lua", "r"))
local source = handle:read("a")
handle:close()
local first = source:find("local function QueueIfActive", 1, true)
local last = first and source:find("local function Init", first, true)
assert(first and last, "the bar's catch-up is in ClassicBar.lua")
local asked = { bars = 0, all = 0 }
local B = { active = true }
local catchEnv = setmetatable({ B = B, ns = {
    QueueBars = function() asked.bars = asked.bars + 1 end,
    QueueApply = function() asked.all = asked.all + 1 end,
} }, { __index = _G })
local QueueIfActive = assert(load(source:sub(first, last - 1) .. "\nreturn QueueIfActive", "catchup", "t", catchEnv))()
QueueIfActive()
Check(asked.bars == 1 and asked.all == 0, "the catch-up asks for the bars' pass, never every module's (bars " .. asked.bars
    .. ", all " .. asked.all .. ")")
B.active = false
QueueIfActive()
Check(asked.bars == 1 and asked.all == 0, "with the band off it asks for nothing")
-- The three waits after entering the world run that catch-up.
Check(source:find("for _, wait in ipairs({ 0.5, 1.5, 3 }) do\n                C_Timer.After(wait, QueueIfActive)", 1, true) ~= nil,
    "the waits after entering the world run the catch-up")

if failed > 0 then
    print(string.format("bar pass: %d failed", failed))
    os.exit(1)
end
print("bar pass: ok")
