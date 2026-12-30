-- Offline test under Lua 5.4: the band laid again runs the action bar's own modules, never every
-- module's pass. After each login the bar's catch-up (0.5, 1.5 and 3 s after entering the world:
-- the client hands its holders their bars late) and a status bar risen each asked for every
-- module's pass: three 55 ms frames in the first 3.5 s, all 75 modules each time (the dev addon's
-- passes log, 2026-12-05). The real Core/Core.lua queues and runs the bars' pass (ns.QueueBars,
-- ns.ApplyBars); the real ClassicBar.lua catch-up asks for that and nothing more. The quest watch
-- stands left of the band's side columns: the bars' pass lays it again too (a module marked
-- afterBars), as every module's pass did, or it kept its place from before a late bar until a
-- quest changed.
-- Run from the addon root: lua tools/tests/bar_pass_test.lua (CI runs every *_test.lua).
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
core.TOGGLES = { { "minimap" }, { "classicBar" }, { "buttons" }, { "unitFrames" }, { "chat" }, { "showBags" },
    { "questWatch" } }
core.db, core.ready = { minimap = true, classicBar = true, buttons = true, unitFrames = true, chat = true, showBags = true,
    questWatch = true }, true
-- The bars' pieces first run at world entry.
core.worldEntered = true

-- In the order the game runs them: two of the bar's own, between and after others; one that also
-- runs in a fight.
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

-- The quest watch: its real place (Under and Lay) and its real registration, cut from QuestWatch.lua.
local watchHandle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Windows/QuestWatch.lua", "r"))
local watchSource = watchHandle:read("a")
watchHandle:close()
local consts = watchSource:match("\n(local SIDE_GAP, TOP_Y, STACK_GAP = [^\n]+)\n")
local flags = watchSource:match("\n(local FLAGS = [^\n]+)\n")
local layFirst = watchSource:find("local function Under(", 1, true)
local layLast = layFirst and watchSource:find("local function Color", layFirst, true)
local register = watchSource:match("\n(ns%.RegisterModule%(KEY, [^\n]+)\n")
assert(consts and flags and layFirst and layLast and register, "the quest watch's place and registration are in QuestWatch.lua")
local side, watchAnchor = 0, nil
local watchNs = {
    band = { SideColumnsWidth = function() return side end },
    WindowPlaced = function() return false end,
    IsSecret = function() return false end,
    SetPointOnce = function(_, ...) watchAnchor = { ... } end,
}
local watchEnv = setmetatable({ ns = watchNs, UIParent = {} }, { __index = _G })
local Lay = assert(load("local KEY = 'questWatch'\nlocal home = ...\n" .. consts .. "\n" .. flags .. "\n" .. watchSource:sub(layFirst, layLast - 1)
    .. "\nreturn Lay", "questWatchLay", "t", watchEnv))({ GetScale = function() return 1 end })
local watchFlags
assert(load("local KEY, Apply, Restore = 'questWatch', true, true\n" .. register, "questWatchRegister", "t",
    { ns = { RegisterModule = function(_, mod) watchFlags = mod end } }))()
core.RegisterModule("questWatch", { apply = function() ran[#ran + 1] = "questWatch" Lay() end,
    restore = function() ran[#ran + 1] = "questWatch-off" end, afterBars = watchFlags.afterBars })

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
local ALL, BARS = "minimap,classicBar,unitFrames,buttons,chat,showBags,questWatch", "classicBar,buttons,showBags,questWatch"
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

------------------------------------------------------------------ what the band's shape places follows it

-- The side columns come 90 wide with a late bar: the bars' pass lays the quest watch again, left
-- of them.
side = 0
core.ApplyAll()
Ran()
Check(watchAnchor and watchAnchor[1] == "TOPRIGHT" and watchAnchor[4] == -5, "the quest watch stands 5 in from the screen's edge with no side column")
side = 90
core.QueueBars()
Frame()
Ran()
Check(watchAnchor and watchAnchor[4] == -95, "a late bar's side columns: the bars' pass moves the quest watch left of them (at "
    .. tostring(watchAnchor and watchAnchor[4]) .. ")")

------------------------------------------------------------------ in a fight

-- The bar's modules move protected frames: none runs in the fight, nor does a fight-safe module of
-- another kind; the fight's end runs the bars' pass, not every module's.
fight = true
core.QueueBars()
Frame()
Check(Ran() == "", "in a fight: the bars' pass runs nothing")
FightEnds()
Check(Ran() == BARS, "the fight's end: the bar's own modules alone")
FightEnds()
Check(Ran() == "", "and once")
-- Every module's pass asked in a fight, as before: its fight-safe modules at once, all of them at
-- the fight's end.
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
