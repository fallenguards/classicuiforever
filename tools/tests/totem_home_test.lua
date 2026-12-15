-- Offline test under Lua 5.4 for the totem bar's buttons on a twin of the bar (#324,
-- Modules/ClassicUIForever_ActionBars/TotemBar.lua): as a fight starts the game re-stacks a default totem bar on bar 1,
-- onto a bar 2 the player raised (the author's shaman, /fcuidev totemfight: 22 px over bar 2 the whole fight). The twin
-- follows every move of the bar outside a fight and stays where the bar stood in one; with Edit Mode open (a drag) or the
-- band off it lies on the bar itself. Nothing is moved in a fight.
-- Run from the addon root: lua tools/tests/totem_home_test.lua (CI runs every tools/tests/*_test.lua).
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

local combat, editing = false, false
local moves = 0          -- protected frames moved in a fight
local queue = {}         -- next-frame jobs
local function Frame(name, l, b, w, h, protected)
    local f = { name = name, l = l, b = b, w = w or 30, h = h or 30, shown = true, scale = 1, points = {},
        protected = protected }
    function f.GetLeft(self) return self.l end
    function f.GetBottom(self) return self.b end
    function f.GetWidth(self) return self.w end
    function f.GetHeight(self) return self.h end
    function f.GetEffectiveScale(self) return self.scale end
    function f.IsShown(self) return self.shown end
    function f.SetScale(self, s) self.scale = s end
    function f.SetSize(self, wide, tall) self.w, self.h = wide, tall end
    function f.ClearAllPoints(self)
        if combat and self.protected then moves = moves + 1 end
        self.points = {}
    end
    function f.SetPoint(self, p, rel, rp, x, y)
        if combat and self.protected then moves = moves + 1 end
        self.points[#self.points + 1] = { p, rel, rp, x, y }
        if p == "BOTTOMLEFT" and type(rel) == "table" and rel.l then self.l, self.b = rel.l + x, rel.b + y end
    end
    function f.GetPoint(self, i)
        local p = self.points[i or 1]
        if p then return p[1], p[2], p[3], p[4], p[5] end
    end
    function f.SetAllPoints(self, other)
        self.points = { { "ALL", other } }
        self.l, self.b, self.w, self.h = other.l, other.b, other.w, other.h
    end
    function f.RegisterEvent() end
    function f.SetScript() end
    return f
end
_G.UIParent = Frame("UIParent", 0, 0, 1920, 1080)
local bar = Frame("MultiCastActionBarFrame", 530, 95, 230, 38)
-- The game's re-stack (and our band pass) move the bar by its mixin's SetPoint.
bar.SetPointBase = bar.SetPoint
_G.MultiCastActionBarFrame = bar
_G.MultiCastSummonSpellButton = Frame("summon", 0, 0, 30, 30, true)
_G.MultiCastRecallSpellButton = Frame("recall", 0, 0, 30, 30, true)
for i = 1, 4 do _G["MultiCastSlotButton" .. i] = Frame("slot" .. i, 0, 0, 30, 30, true) end
for i = 1, 3 do _G["MultiCastActionPage" .. i] = Frame("page" .. i, 0, 0, 144, 30, true) end
for i = 1, 12 do _G["MultiCastActionButton" .. i] = Frame("action" .. i, 0, 0, 30, 30, true) end
bar.numActiveSlots = 4

local hooks = {}
local function HookMethod(t, name, fn)
    local orig = t[name]
    t[name] = function(...) orig(...) fn(...) end
    hooks[name] = true
    return true
end
local created = {}
_G.CreateFrame = function() local f = Frame("frame") created[#created + 1] = f return f end
_G.InCombatLockdown = function() return combat end
_G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end

local events = {}
local art = Frame("ForeverClassicUIBar", 500, 0, 1024, 53)
local mainBar = Frame("MainActionBar", 510, 4, 498, 36)
local placedByPlayer = false
local band = { active = true, art = art, SystemMoved = function() return placedByPlayer end }
local editFns = {}
local ns = {
    L = setmetatable({}, { __index = function(_, k) return k end }), band = band,
    db = { totemOrientation = "horizontal", totemRows = 1, totemSize = 100, totemPadding = 8, totemKeepRoom = false },
    EditMode = { Live = function() return editing end },
    DialogExtra = function() end,
    EventFrame = function(list, fn)
        for _, e in ipairs(type(list) == "table" and list or { list }) do events[e] = fn end
        return Frame("events")
    end,
    RegisterEvents = function() end,
    Sched = { NextFrame = function(key, fn) queue[key] = fn end },
    WhenCalm = function(_, fn) queue.calm = fn end,
    OnEditMode = function(fn) editFns[#editFns + 1] = fn end,
    SetScaleIf = function(region, s) region:SetScale(s) end,
    SetPointOnce = function(region, ...) region:ClearAllPoints() region:SetPoint(...) end,
    HookMethod = HookMethod,
    IsAt = function() return false end,
    AnySecret = function() return false end,
}
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_ActionBars/TotemBar.lua"))("ClassicUIForever", ns)

-- The game and the band move the bar by its anchor alone (its old points cleared first).
local function MoveBar(rel, x, y)
    bar.points = {}
    bar:SetPoint("BOTTOMLEFT", rel, "BOTTOMLEFT", x, y)
end
local function Frames()
    local jobs = queue
    queue = {}
    for _, fn in pairs(jobs) do fn() end
end
local function Home() return _G.MultiCastSummonSpellButton.points[1][2] end

-- Login: the game's own spot first (on bar 1): the twin lies on the bar till the band lays it.
MoveBar(mainBar, 30, 54)
events.PLAYER_LOGIN()
Frames()
local home = Home()
Check(home and home ~= bar, "the summon button hangs on the twin, not the bar")
Check(_G.MultiCastSlotButton1.points[1][2] == home and _G.MultiCastActionPage1.points[1][2] == home
    and _G.MultiCastActionPage3.points[1][2] == home, "the first slot and the action pages too")
Check(home.points[1][1] == "ALL", "before the band lays the bar the twin lies on it")
Check(hooks.SetPoint and hooks.SetPointBase, "every move of the bar is watched")

-- The band lays the bar on its row (bar 2 raised: the row stands higher): the twin is its copy.
MoveBar(art, 30, 108)
Frames()
Check(home.l == 530 and home.b == 108 and home.w == 230 and home.h == 38 and home.points[1][2] == _G.UIParent,
    "the band's spot: the twin is the bar's copy (got " .. tostring(home.b) .. ")")

-- His shaman (the author, 2026-12-15): "as soon as i target someone it moves". The game re-stacks a default totem bar
-- on bar 1 at a target change, outside a fight, and the band leaves its frame there: the twin stays.
MoveBar(mainBar, 30, 54)
Frames()
Check(home.b == 108, "a target change re-stacks the bar on bar 1: the twin stays on the band's spot (got "
    .. tostring(home.b) .. ")")

-- A fight: the game re-stacks it again; the twin stays, nothing of ours moves.
combat = true
MoveBar(mainBar, 30, 54)
Frames()
Check(home.b == 108 and moves == 0, "in a fight the twin stays, nothing moved (moves " .. moves .. ")")

-- The fight ends: the twin stays till the band lays the bar again.
combat = false
events.PLAYER_REGEN_ENABLED()
Frames()
Check(home.b == 108, "after the fight the twin is still on the band's spot")
MoveBar(art, 30, 95)
Frames()
Check(home.b == 95, "the band lays the bar lower (bar 2 back home): the twin follows")

-- A totem bar the player placed in Edit Mode: the twin follows the player's spot.
placedByPlayer = true
MoveBar(_G.UIParent, 10, 330)
Frames()
Check(home.l == 10 and home.b == 330, "placed by the player: the twin on the player's spot")
placedByPlayer = false
MoveBar(art, 30, 95)
Frames()

-- Edit Mode opened while a target change's re-stack holds the bar on bar 1 (barstack: 0.49 s before the band laid it):
-- the twin stays on the band's spot, then lies on the bar once the band lays it.
MoveBar(mainBar, 30, 54)
Frames()
editing = true
for _, fn in ipairs(editFns) do fn() end
Frames()
Check(home.points[1][1] == "BOTTOMLEFT" and home.b == 95, "Edit Mode opened on the game's re-stack: the twin stays")
MoveBar(art, 30, 95)
Frames()
Check(home.points[1][1] == "ALL" and home.points[1][2] == bar and home.b == 95,
    "the band lays the bar in Edit Mode: the twin lies on it, at the same spot")
editing = false
for _, fn in ipairs(editFns) do fn() end
Frames()

-- Edit Mode open: the twin lies on the bar, so a drag carries the buttons; shut, a copy again.
editing = true
for _, fn in ipairs(editFns) do fn() end
Frames()
Check(home.points[1][1] == "ALL" and home.points[1][2] == bar, "Edit Mode open: the twin lies on the bar itself")
editing = false
for _, fn in ipairs(editFns) do fn() end
Frames()
Check(home.points[1][1] == "BOTTOMLEFT" and home.points[1][2] == _G.UIParent, "Edit Mode shut: a copy again")

-- The band off: on the bar, as the game's own buttons; a fight then moves them with the bar, as without the addon.
band.active = false
MoveBar(mainBar, 30, 54)
Frames()
Check(home.points[1][1] == "ALL" and home.points[1][2] == bar, "the band off: the twin lies on the bar")
band.active = true

-- A layout of ours off the defaults (rows, size): the cells on the twin too.
ns.db.totemRows = 2
MoveBar(art, 30, 95)
Frames()
events.UPDATE_MULTI_CAST_ACTIONBAR()
Frames()
Check(_G.MultiCastSlotButton2.points[1][2] == home and _G.MultiCastActionButton6.points[1][2] == home,
    "our own layout's cells hang on the twin too")

if failed > 0 then
    print(string.format("totem home: %d failed", failed))
    os.exit(1)
end
print("totem home: ok")
