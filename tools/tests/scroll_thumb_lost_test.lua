-- Offline test under Lua 5.4: a client thin scroll bar whose thumb the client left with no size (UI/ScrollBars.lua
-- ns.ClassicKnob; #341). The client lays the bar out while its track has no height yet (the group finder's activity
-- list, first shown): the thumb gets height 0, so it has no rect, and a press on the track, where our knob is drawn,
-- raised "ScrollBar.lua:281: attempt to compare nil with number". Our code asks the client's own layout again once
-- the track has its height, and draws no knob until the thumb has its rect. The bar here follows the client's
-- ScrollBar.lua: Update sizes the thumb from the track, a press compares the cursor with the thumb's edges.
-- Run from the addon root: lua tools/tests/scroll_thumb_lost_test.lua (CI runs every tools/tests/*_test.lua).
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

-- The game's hook: the method runs, then the hook.
function hooksecurefunc(owner, name, hook)
    local original = owner[name]
    owner[name] = function(...)
        local results = table.pack(original(...))
        hook(...)
        return table.unpack(results, 1, results.n)
    end
end
local combat = false
function InCombatLockdown() return combat end

-- One frame at a time: what was queued for the next frame runs, what that queues waits for the one after.
local queue = {}
local function Frame()
    local now = queue
    queue = {}
    for _, fn in ipairs(now) do fn() end
end
local function Frames(n)
    for _ = 1, n do Frame() end
end

local knobs = {}
local ns = setmetatable({
    FadeKeys = function() end,
    KEYS = { THUMB = {} },
    Sched = { NextFrame = function(_, fn) queue[#queue + 1] = fn end },
    SetPointOnce = function() end,
    DressNew = function(track)
        local knob = { shown = false }
        function knob:Show() self.shown = true end
        function knob:Hide() self.shown = false end
        knobs[track] = knob
        return knob
    end,
}, { __index = function(_, key)
    if type(key) == "string" and key:match("^%u") then return function() end end
end })
local once = {}
function ns.Once(owner, key)
    once[owner] = once[owner] or {}
    if once[owner][key] then return false end
    once[owner][key] = true
    return true
end
assert(loadfile(ROOT .. "/UI/ScrollBars.lua"))("ClassicUIForever", ns)

-- A client thin bar. trackHeight: what the track answers now (0 before its first layout pass); visible: the list's
-- share of its content on screen (1: nothing to scroll).
local function NewBar(trackHeight, visible, protected)
    local thumb = { height = 0, shown = false }
    function thumb:SetHeight(height) self.height = height end
    function thumb:GetHeight() return self.height end
    -- A frame with no height has no rect: its edges answer nil.
    function thumb:GetTop() if self.height > 0 then return 500 end end
    function thumb:GetBottom() if self.height > 0 then return 500 - self.height end end
    function thumb:SetShown(shown) self.shown = shown end
    local track = { Thumb = thumb, height = trackHeight }
    function track:GetHeight() return self.height end
    function track:GetCenter() return 10, 10 end
    function track:HookScript() end
    local bar = { Track = track, visible = visible, minThumbExtent = 23, updates = 0 }
    function bar:HasScrollableExtent() return self.visible > 0 and self.visible < 1 end
    function bar:IsProtected() return protected == true end
    function bar:SetScrollPercentageInternal() end
    -- The client's Update: the thumb as long as its share of the track, never under its least, never over the track.
    function bar:Update()
        self.updates = self.updates + 1
        local trackExtent = track:GetHeight()
        local extent = math.max(self.minThumbExtent, trackExtent * self.visible)
        local clamped = extent > trackExtent
        if clamped then extent = trackExtent end
        thumb:SetHeight(extent)
        thumb:SetShown(self:HasScrollableExtent() and not clamped)
    end
    -- The client's press on the track: the cursor against the thumb's edges (CanCursorStepInDirection).
    function bar:PressTrack(cursor)
        if not self:HasScrollableExtent() then return end
        return cursor > thumb:GetTop() or cursor < thumb:GetBottom()
    end
    return bar, track, thumb
end

-- The report: the list first shown. The client's layout ran while the track had no height; the track then has its
-- height with no size event after it, so the client's own repair never comes.
do
    local bar, track, thumb = NewBar(0, 0.145)
    bar:Update()
    Check(thumb:GetTop() == nil and not pcall(bar.PressTrack, bar, 544), "the model: a thumb with no size has no rect, and a press on the track errs")
    ns.ClassicKnob(bar)
    Check(knobs[track].shown == false, "no knob of ours while the client's thumb has no rect")
    local before = bar.updates
    track.height = 300
    Frames(3)
    Check(bar.updates > before, "the client's own layout is asked again once the track has its height")
    Check(thumb:GetTop() ~= nil, "the thumb has its rect")
    Check(pcall(bar.PressTrack, bar, 544), "a press on the track no longer errs")
    Check(knobs[track].shown == true, "our knob is drawn again")
    local settled = bar.updates
    Frames(40)
    Check(bar.updates == settled and #queue == 0, "once whole, nothing more is asked and nothing waits")
end

-- As it comes on the client: the bar skinned at login with nothing to scroll, the list filled later while the track
-- still answers no height, the height there a few frames on.
do
    local bar, track, thumb = NewBar(0, 1)
    bar:Update()
    ns.ClassicKnob(bar)
    Frames(2)
    Check(#queue == 0, "a bar with nothing to scroll is left alone")
    bar.visible = 0.145
    bar:Update()
    Check(thumb:GetTop() == nil and knobs[track].shown == false, "filled before its track has a height: no rect, no knob")
    Frames(4)
    Check(thumb:GetTop() == nil, "no layout is asked while the track still has no height")
    track.height = 300
    Frames(2)
    Check(thumb:GetTop() ~= nil and knobs[track].shown == true and pcall(bar.PressTrack, bar, 544),
        "whole once the track has its height: rect, knob, and a press that does not err")
end

-- A track that never gets a height: the asking ends, and no knob invites a press.
do
    local bar, track = NewBar(0, 0.145)
    bar:Update()
    ns.ClassicKnob(bar)
    local before = bar.updates
    Frames(200)
    Check(#queue == 0, "the asking ends after its frames")
    Check(bar.updates == before, "a track with no height is never laid out from here")
    Check(knobs[track].shown == false, "and no knob is drawn over a thumb with no rect")
end

-- A whole bar costs nothing more: no layout asked, nothing queued.
do
    local bar, track, thumb = NewBar(300, 0.145)
    bar:Update()
    local before = bar.updates
    ns.ClassicKnob(bar)
    Frames(5)
    Check(bar.updates == before and #queue == 0, "a bar whose thumb has its rect is not laid out again")
    Check(knobs[track].shown == true and thumb:GetTop() ~= nil, "its knob is drawn at once")
end

-- A track shorter than the thumb's least: the client hides its thumb at the track's own length, which is a rect.
do
    local bar, _, thumb = NewBar(12, 0.5)
    bar:Update()
    local before = bar.updates
    ns.ClassicKnob(bar)
    Frames(5)
    Check(thumb:GetTop() ~= nil and bar.updates == before, "a thumb clamped to a short track has its rect and is left as it is")
end

-- Nothing to scroll (#89): a bar told to keep its knob (the macro window's text box) keeps it, at the top, and no
-- layout is asked of it though the client hides its thumb there; any other bar has no knob.
do
    local bar, track = NewBar(300, 1)
    bar:Update()
    ns.KnobStays(bar)
    local before = bar.updates
    ns.ClassicKnob(bar)
    Frames(3)
    Check(knobs[track].shown == true, "a bar told to keep its knob shows it with nothing to scroll")
    Check(bar.updates == before and #queue == 0, "and is not laid out again for it")
    local plain, plainTrack = NewBar(300, 1)
    plain:Update()
    ns.ClassicKnob(plain)
    Check(knobs[plainTrack].shown == false, "a bar with nothing to scroll and no such word has no knob")
end

-- A protected bar in a fight: its layout is not asked until the fight ends.
do
    local bar, track, thumb = NewBar(0, 0.145, true)
    bar:Update()
    ns.ClassicKnob(bar)
    track.height = 300
    combat = true
    local before = bar.updates
    Frames(5)
    Check(bar.updates == before and thumb:GetTop() == nil, "in a fight a protected bar's layout is not asked")
    combat = false
    Frames(2)
    Check(thumb:GetTop() ~= nil and knobs[track].shown == true, "after the fight it is whole")
end

if failed > 0 then
    print("scroll thumb lost: " .. failed .. " failed")
    os.exit(1)
end
print("scroll thumb lost: ok")
