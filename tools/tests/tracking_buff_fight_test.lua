-- Offline test under Lua 5.4 for the tracking buff kept off the buff bar through a fight (#324,
-- Modules/ClassicUIForever_Minimap/TrackingBuff.lua): a refill in a fight hides each aura's id, icon and duration, only
-- its place in the game's list reads, and the game refuses addons its aura slots (the author's shaman, /fcuidev
-- shamfight v3 and v5). A permanent buff's button still has no countdown (timeLeft nil); a timed one's reads hidden. The
-- tracking button is kept off by its rank among the permanent buffs while as many stand; it shows rather than hide a
-- guess, and is hidden again as the fight ends although the bar keeps the fight's unreadable info.
-- Run from the addon root: lua tools/tests/tracking_buff_fight_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

local HIDDEN = {}            -- a value the game hides in a fight
local function IsHidden(v) return v == HIDDEN end
local combat = false
local TRACK_SPELL, TRACK_ID = 2383, 23

local function Frame()
    local f = { shown = true, points = {}, scripts = {} }
    function f.Show(self) self.shown = true end
    function f.Hide(self) self.shown = false end
    function f.IsShown(self) return self.shown end
    function f.IsProtected() return false end
    function f.GetPoint(self) local p = self.points[1] if p then return p[1], p[2], p[3], p[4], p[5] end end
    function f.SetAllPoints() end
    function f.SetScript(self, k, fn) self.scripts[k] = fn end
    function f.GetScript(self, k) return self.scripts[k] end
    return f
end

local container = Frame()
container.currentGridLayoutInfo = {}
local frames = {}
for i = 1, 6 do
    local b = Frame()
    b.points[1] = { "TOPRIGHT", container, "TOPRIGHT", -(i - 1) * 32, 0 }
    frames[i] = b
end
local buffFrame = Frame()
buffFrame.auraFrames, buffFrame.AuraContainer = frames, container

-- The game's live list, and a client refill: every button with an aura shown, its info read or hidden.
local live = {}
local function Refill(list, hide)
    live = list
    buffFrame.auraInfo = {}
    for i, b in ipairs(frames) do
        local aura = list[i]
        b.hasValidInfo, b.auraType, b.isExample = aura ~= nil, aura and "Buff" or nil, false
        b.buttonInfo = aura and { auraInstanceID = hide and HIDDEN or aura.id, index = i,
            texture = hide and HIDDEN or aura.icon, duration = hide and HIDDEN or aura.dur } or nil
        b.shown = aura ~= nil
        -- The game's countdown: none on a permanent buff, a value (hidden in a fight) on a timed one.
        b.timeLeft = aura and aura.dur > 0 and (hide and HIDDEN or aura.dur) or nil
    end
end

local job
local ns = {
    MM = {}, EditMode = { state = false },
    IsSecret = IsHidden,
    AnySecret = function(...) for i = 1, select("#", ...) do if IsHidden(select(i, ...)) then return true end end return false end,
    Safe = function(v) if IsHidden(v) then return nil end return v end,
    SetPointOnce = function(region, p, rel, rp, x, y) region.points[1] = { p, rel, rp, x, y } end,
    WhenCalm = function(_, fn) fn() end,
    RegisterEvents = function() end,
    OnEditMode = function() end,
    Sched = { OnFrame = function(_, opts)
        job = { opts = opts, awake = opts.awake }
        function job.Wake(self) self.awake = true end
        function job.Sleep(self) self.awake = false end
        return job
    end },
}
local watchFrame
_G.BuffFrame, _G.PlayerFrame, _G.UIParent = buffFrame, { unit = "player" }, Frame()
_G.CreateFrame = function() watchFrame = Frame() return watchFrame end
_G.InCombatLockdown = function() return combat end
_G.C_UnitAuras = {
    GetPlayerAuraBySpellID = function(spell)
        if combat or spell ~= TRACK_SPELL then return nil end
        for _, a in ipairs(live) do if a.id == TRACK_ID then return { auraInstanceID = TRACK_ID } end end
        return nil
    end,
    GetAuraDataByIndex = function(_, i)
        local a = live[i]
        if not a then return nil end
        return { auraInstanceID = combat and HIDDEN or a.id }
    end,
}
local chunk = assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Minimap/TrackingBuff.lua"))
chunk("ClassicUIForever", ns)

-- One frame of the watch.
local function Tick()
    if job and job.awake and job.opts.pre() then job.opts.fn() end
end
local function Event(name) watchFrame.scripts.OnEvent(watchFrame, name) end

local FIND, SHIELD, PROC, OTHER = { id = TRACK_ID, icon = 133939, dur = 0, slot = 3 },
    { id = 33, icon = 136051, dur = 600, slot = 5 }, { id = 35, icon = 1381298, dur = 30, slot = 8 },
    { id = 41, icon = 135000, dur = 0, slot = 1 }

-- Out of a fight: read by its id and hidden.
Refill({ FIND, SHIELD, PROC })
ns.MM.TrackingBuff({ spellID = TRACK_SPELL, texture = 133939 })
Check(not frames[1]:IsShown() and frames[2]:IsShown(), "out of a fight: the tracking button hidden by its id")

-- The shaman's fight: a refill hides every id; the one permanent buff is the tracking one.
combat = true
Refill({ FIND, SHIELD, PROC }, true)
Tick()
Check(not frames[1]:IsShown(), "a fight's refill with every id hidden: kept off as the one permanent buff")
Check(frames[2]:IsShown() and frames[3]:IsShown(), "the timed buffs stay shown")
Refill({ FIND, PROC }, true)
Tick()
Check(not frames[1]:IsShown() and frames[2]:IsShown(), "a timed buff gone in the fight: kept off")
-- The fight ends: nothing refills, the bar keeps the hidden info; the live list reads again.
combat = false
Event("PLAYER_REGEN_ENABLED")
frames[1]:Show()            -- shown as if a pass had lost it, so the end's pass is what hides it
Tick()
Check(not frames[1]:IsShown(), "the fight's end: hidden again by the live list, no refill needed")

-- His shaman after a relog (/fcuidev shamfight v6): Lightning Shield first, Find Herbs second. The shield's charges run
-- out in the fight (Find Herbs first), then it is cast again into the freed first slot (Find Herbs second again).
Refill({ SHIELD, FIND }, false)
Tick()
Check(frames[1]:IsShown() and not frames[2]:IsShown(), "second in the list out of a fight: hidden by its id")
combat = true
Refill({ FIND }, true)
Tick()
Check(not frames[1]:IsShown(), "the shield gone in the fight: Find Herbs first now, kept off")
Refill({ SHIELD, FIND }, true)
Tick()
Check(frames[1]:IsShown() and not frames[2]:IsShown(), "the shield cast again before it: the shield shows, Find Herbs kept off")
combat = false
Event("PLAYER_REGEN_ENABLED")
Tick()
Check(frames[1]:IsShown() and not frames[2]:IsShown(), "and still the right one as that fight ends")

-- Two permanent buffs (an aura, a tracking spell): by its rank among them while both stand.
Refill({ OTHER, FIND, SHIELD }, false)
Tick()
Check(frames[1]:IsShown() and not frames[2]:IsShown(), "two permanent buffs out of a fight: the tracking one hidden")
combat = true
Refill({ PROC, OTHER, FIND, SHIELD }, true)
Tick()
Check(frames[1]:IsShown() and frames[2]:IsShown() and not frames[3]:IsShown(),
    "a timed buff gained before them: kept off by its rank among the permanent ones")
Refill({ FIND, SHIELD }, true)
Tick()
Check(frames[1]:IsShown() and frames[2]:IsShown(), "a permanent buff gone in the fight: no guess, none hidden")
combat = false
Event("PLAYER_REGEN_ENABLED")
Tick()
Check(not frames[1]:IsShown() and frames[2]:IsShown(), "the fight's end: found by the live list and hidden")

if failed > 0 then
    print(string.format("tracking buff fight: %d failed", failed))
    os.exit(1)
end
print("tracking buff fight: ok")
