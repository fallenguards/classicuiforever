-- Offline test under Lua 5.4 for a drag on our classic scroll knob (UI/ScrollBars.lua ns.ClassicKnob). The client's own
-- thumb is as long as the page's share of its content, so it travels a shorter way than our small knob: dragged, the
-- knob ran ahead of the cursor and reached the foot first. The thumb is now kept the knob's travel short of the track
-- and under the knob, so the client's own drag moves the knob with the cursor. The bar here follows the client's
-- ScrollBar.lua: Update sizes and places the thumb, a press reads the thumb's length, the drag sets the fraction.
-- Run from the addon root: lua tools/tests/scroll_knob_drag_test.lua (CI runs every tools/tests/*_test.lua).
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
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.01 end

function hooksecurefunc(owner, name, hook)
    local original = owner[name]
    owner[name] = function(...)
        original(...)
        hook(...)
    end
end
function InCombatLockdown() return false end

-- The scheduler's per-frame watches, run by hand.
local watches = {}
local function Tick()
    for _, fn in ipairs(watches) do fn() end
end

local KNOB_H, REACH, TRACK, TRACK_TOP = 24, 3, 200, 500
local ns = setmetatable({
    FadeKeys = function() end,
    KEYS = { THUMB = {} },
    NewFrame = function() return {} end,
}, { __index = function(_, key)
    if type(key) == "string" and key:match("^%u") then return function() end end
end })
ns.Sched = { NextFrame = function() end, OnFrame = function(_, spec) watches[#watches + 1] = spec.fn end }
local once = {}
function ns.Once(owner, key)
    once[owner] = once[owner] or {}
    if once[owner][key] then return false end
    once[owner][key] = true
    return true
end
-- The knob: our texture on the track, placed by its top under the track's.
local knobOf = {}
function ns.DressNew(track)
    local knob = knobOf[track]
    if not knob then
        knob = { shown = false, y = 0 }
        function knob:Show() self.shown = true end
        function knob:Hide() self.shown = false end
        function knob:GetTop() return TRACK_TOP + self.y end
        knobOf[track] = knob
    end
    return knob
end
function ns.SetPointOnce(region, _, _, _, _, y) region.y = y end
assert(loadfile(ROOT .. "/UI/ScrollBars.lua"))("ClassicUIForever", ns)

-- A client thin bar (ScrollBar.lua): visible is the page's share of its content.
local function NewBar(visible)
    local thumb = { height = 0, y = 0, shown = true }
    function thumb:SetHeight(h) self.height = h end
    function thumb:GetHeight() return self.height end
    function thumb:SetWidth() end
    function thumb:SetPoint(_, _, _, _, y) self.y = y end
    function thumb:GetTop() return TRACK_TOP + self.y end
    function thumb:GetBottom() return TRACK_TOP + self.y - self.height end
    function thumb:SetShown(on) self.shown = on end
    local track = { Thumb = thumb }
    function track:GetHeight() return TRACK end
    function track:GetCenter() return 10, 400 end
    function track:HookScript() end
    local function Stepper()
        local button = {}
        function button:SetSize() end
        function button:HookScript() end
        function button:IsEnabled() return true end
        function button:GetCenter() return 10, 400 end
        return button
    end
    local bar = { Track = track, visible = visible, pct = 0, thumbAnchor = "TOP", minThumbExtent = 23, Back = Stepper(),
        Forward = Stepper() }
    function bar:HasScrollableExtent() return self.visible < 1 end
    function bar:IsProtected() return false end
    function bar:GetScrollPercentage() return self.pct end
    function bar:GetVisibleExtentPercentage() return self.visible end
    -- Update: the thumb as long as the page's share of the track, placed by the fraction over what is left.
    function bar:Update()
        local extent = math.min(TRACK, math.max(self.minThumbExtent, TRACK * self.visible))
        thumb:SetHeight(extent)
        thumb:SetPoint(self.thumbAnchor, track, self.thumbAnchor, 0, -(TRACK - extent) * self.pct)
        thumb:SetShown(self:HasScrollableExtent())
    end
    function bar:SetScrollPercentageInternal(pct)
        self.pct = pct
        self:Update()
    end
    function bar:SetScrollPercentage(pct) self:SetScrollPercentageInternal(pct) end
    -- OnThumbMouseDown and its OnUpdate: the cursor's range from the thumb's length at the press.
    function bar:Press(cursor)
        if cursor > thumb:GetTop() or cursor < thumb:GetBottom() then return false end
        local left = TRACK - thumb:GetHeight()
        self.min, self.max = cursor - (1 - self.pct) * left, cursor + self.pct * left
        return true
    end
    function bar:Drag(cursor)
        local c = math.min(self.max, math.max(self.min, cursor))
        self:SetScrollPercentage(self.max > self.min and 1 - (c - self.min) / (self.max - self.min) or 0)
    end
    return bar, track, thumb
end

local TRAVEL = (TRACK - KNOB_H) + REACH + REACH

local function Run(what, Skin, settle)
    local bar, track, thumb = NewBar(0.6)
    bar:Update()
    Skin(bar)
    settle()
    local knob = knobOf[track]
    Check(knob ~= nil and knob.shown, what .. ": something to scroll, the knob shows")
    if not knob then return end
    -- The client's thumb lies under the knob, the knob's travel short of the track.
    Check(Near(thumb:GetHeight(), KNOB_H - 2 * REACH), what .. ": the client's thumb is the knob's travel short of the track (" ..
        tostring(thumb:GetHeight()) .. ")")
    Check(thumb:GetTop() <= knob:GetTop() and thumb:GetBottom() >= knob:GetTop() - KNOB_H, what .. ": and lies under the knob")
    -- Pressed at the knob's middle, the cursor then taken 50 down.
    local cursor = knob:GetTop() - 12
    Check(bar:Press(cursor), what .. ": a press on the knob's middle takes the client's thumb")
    if not bar.min then return end
    cursor = cursor - 50
    bar:Drag(cursor)
    settle()
    Check(Near(knob:GetTop() - cursor, 12), what .. ": the cursor 50 down, the knob still 12 over it (" ..
        string.format("%.1f", knob:GetTop() - cursor) .. ")")
    Check(Near(bar.pct * TRAVEL, 50), what .. ": the knob moved the cursor's 50")
    cursor = cursor - 37.5
    bar:Drag(cursor)
    settle()
    Check(Near(knob:GetTop() - cursor, 12), what .. ": 37.5 more, still under the cursor")
    -- To the foot: the knob and the cursor arrive together.
    cursor = cursor - (TRAVEL - 87.5)
    bar:Drag(cursor)
    settle()
    Check(Near(bar.pct, 1) and Near(knob:GetTop() - cursor, 12), what .. ": at the foot together with the cursor")
    -- Released and pressed again at the foot: the thumb is under the knob there too.
    bar.min, bar.max = nil, nil
    Check(bar:Press(knob:GetTop() - 12), what .. ": pressed again at the foot, the thumb is under the knob")
    -- The client's own pass gives the thumb the page's share again with nothing else changed: fitted again.
    bar:Update()
    settle()
    Check(Near(thumb:GetHeight(), KNOB_H - 2 * REACH), what .. ": after the client's own pass the thumb is fitted again")
    -- Nothing to scroll: no knob.
    bar.visible = 1
    bar:SetScrollPercentageInternal(0)
    settle()
    Check(not knob.shown, what .. ": nothing to scroll, the knob is away")
end

-- The hooked bar (ns.SkinMinimalScrollBar): placed in the client's own setter and Update.
Run("hooked bar", function(bar) ns.SkinMinimalScrollBar(bar) end, function() end)
-- The quiet bar (ns.QuietScrollBar): no client hook, a watch each frame.
Run("quiet bar", function(bar) ns.QuietScrollBar(bar, "test.knob") end, Tick)

if failed > 0 then
    print("scroll knob drag: " .. failed .. " failures")
    os.exit(1)
end
print("scroll knob drag: ok")
