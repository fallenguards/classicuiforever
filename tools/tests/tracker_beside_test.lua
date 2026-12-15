-- Offline test under Lua 5.4 for the quest tracker beside the side bars mid-session (#324, Options/Layout.lua
-- ns.LayTrackerBeside, run at each band pass's end in Modules/ClassicUIForever_ActionBars/ClassicBar.lua): bars 4 and 5
-- placed further in move the tracker's frame just clear of them; it never goes past its layout spot, the layout is not
-- written, and a default, otherwise anchored, mid-fight or Edit Mode tracker is left alone.
-- Run from the addon root: lua tools/tests/tracker_beside_test.lua (CI runs every tools/tests/*_test.lua).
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

local function Source(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a")
    handle:close()
    return text
end

local layout = Source("Options/Layout.lua")
local classic = Source("Modules/ClassicUIForever_ActionBars/ClassicBar.lua")
local body = layout:match("function ns%.LayTrackerBeside%(%)\n(.-)\nend\n")
Check(body ~= nil, "ns.LayTrackerBeside is found")
Check(layout:find("local TRACKER_X, TRACKER_GAP = -110, 10", 1, true) ~= nil, "10 px left of the side bars, as the logout write")
Check(classic:find("if ok and ns.LayTrackerBeside then ns.SafeCall(ns.LayTrackerBeside) end", 1, true) ~= nil,
    "each band pass that laid the side bars lays the tracker beside them")

local placed, combat, editing = nil, false, false
local tracker = {}
local system
local side = 0
local ns = {
    EditMode = { Live = function() return editing end },
    ActiveLayoutInfo = function() return { systems = { { system = 7 }, system } } end,
    band = { SideColumnsWidth = function() return side end },
    SetPointIf = function(region, point, rel, relPoint, x, y)
        placed = { region = region, point = point, rel = rel, relPoint = relPoint, x = x, y = y }
        return true
    end,
}
local UIParent = {}
local env = setmetatable({ ns = ns, ObjectiveTrackerFrame = tracker, UIParent = UIParent, TRACKER_GAP = 10,
    TRACKER_EDGE_POINTS = { RIGHT = true, TOPRIGHT = true }, InCombatLockdown = function() return combat end,
    Enum = { EditModeSystem = { ObjectiveTracker = 12 } } }, { __index = _G })
local LayTrackerBeside = assert(load(body or "", "LayTrackerBeside", "t", env))

local function Run(width, info, default)
    side, placed = width, nil
    system = { system = 12, isInDefaultPosition = default or false, anchorInfo = info }
    local moved = LayTrackerBeside()
    return placed, moved
end
local function Spot(x, point)
    return { point = point or "TOPRIGHT", relativeTo = "UIParent", relativePoint = point or "TOPRIGHT", offsetX = x,
        offsetY = -275 }
end

-- #324 on the author's druid: the layout's -110, bars 4 and 5 placed one column further in (124 wide).
local p = Run(124, Spot(-110))
Check(p and p.x == -134 and p.y == -275 and p.point == "TOPRIGHT" and p.rel == UIParent and p.region == tracker,
    "bars placed further in: the tracker 10 left of them (got " .. tostring(p and p.x) .. ")")
Check(system.anchorInfo.offsetX == -110 and system.isInDefaultPosition == false, "the layout is not written")
p = Run(81, Spot(-110))
Check(p and p.x == -110, "bars at their spots: the tracker on its layout spot")
p = Run(0, Spot(-110))
Check(p and p.x == -110, "no side bar: the tracker on its layout spot")
p = Run(124, Spot(-400))
Check(p and p.x == -400, "a tracker placed further in than the bars need stays on its spot")
p = Run(124, Spot(-110, "RIGHT"))
Check(p and p.x == -134 and p.point == "RIGHT", "Forever's RIGHT anchor kept")
Check(Run(124, Spot(-110), true) == nil, "a default tracker is the client's container's to lay")
local other = Spot(-110)
other.relativeTo = "MinimapCluster"
Check(Run(124, other) == nil, "a tracker hung on another frame is left alone")
local mid = Spot(-110)
mid.point = "CENTER"
mid.relativePoint = "CENTER"
Check(Run(124, mid) == nil, "a tracker by its centre is left alone")
combat = true
Check(Run(124, Spot(-110)) == nil, "in a fight: left for the next pass")
combat, editing = false, true
Check(Run(124, Spot(-110)) == nil, "with Edit Mode open: the player's to move")
editing = false
env.ObjectiveTrackerFrame = nil
Check(Run(124, Spot(-110)) == nil, "no tracker frame: nothing to do")

if failed > 0 then
    print(string.format("tracker beside: %d failed", failed))
    os.exit(1)
end
print("tracker beside: ok")
