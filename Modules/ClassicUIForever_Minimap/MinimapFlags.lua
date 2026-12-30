local _, ns = ...

-- The battleground flag carriers' frames at Era's spot, 25 under the minimap cluster and 100 in, clear of the durability
-- figure (#371), or at Boss Frames' once those are moved in edit mode. The client stacks them 260 down whatever the map's
-- height. Their inner box holds secure buttons and is anchored once by the client's file: moved out of a fight only.

local MM = ns.MM
local EVENTS = { "EDIT_MODE_LAYOUTS_UPDATED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "PLAYER_ENTERING_WORLD" }
local IN, DOWN = 100, 25
-- Two carriers' room (32 tall, 10 between; 120 wide with the faction badge): short of it the client's spot stays.
local ROOM_H, ROOM_W = 74, 120

local clientPoints, events

-- Era's spot as an offset from the screen's top right corner; nil with no room for it there.
local function EraSpot()
    local cluster = MinimapCluster
    local bottom, right = cluster and cluster:GetBottom(), cluster and cluster:GetRight()
    if not bottom or not right then return end
    local k = cluster:GetEffectiveScale() / UIParent:GetEffectiveScale()
    bottom, right = bottom * k - DOWN, right * k - IN
    if bottom < ROOM_H or right < ROOM_W then return end
    return right - UIParent:GetWidth(), bottom - UIParent:GetHeight()
end

-- Boss Frames' top right corner, as the same offset; nil at the default spot. The rect, since the client leaves the
-- frame on whatever corner is nearest after a drag; saved, it is on its top right one, which stands with no boss shown.
local function BossSpot()
    local boss = BossTargetFrameContainer
    if not boss or ns.InDefaultPosition(boss, true) ~= false then return end
    local k = boss:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local point, rel, relPoint, x, y = boss:GetPoint(1)
    if point == "TOPRIGHT" and relPoint == "TOPRIGHT" and rel == UIParent then return x * k, y * k end
    local top, right = boss:GetTop(), boss:GetRight()
    if not top or not right then return end
    return right * k - UIParent:GetWidth(), top * k - UIParent:GetHeight()
end

-- The carriers' top right corner from the screen's; nil: the client's own spot.
function MM.FlagSpot()
    if not MM.active then return end
    local x, y = BossSpot()
    if x then return x, y end
    return EraSpot()
end

local function Place()
    local box = ArenaEnemyMatchFramesContainer
    if not box then return end
    local x, y = MM.FlagSpot()
    if x then
        clientPoints = clientPoints or ns.PointsOf(box)
        ns.SetPointOnce(box, "TOPRIGHT", UIParent, "TOPRIGHT", x, y)
    elseif clientPoints then
        ns.PutPoints(box, clientPoints)
        clientPoints = nil
    end
end

local function PlaceCalm() ns.WhenCalm("minimap.flags", Place) end

-- A frame on: the cluster has its new place by then.
function MM.PlaceFlags()
    if not ArenaEnemyMatchFramesContainer then return end
    if not events then
        events = ns.EventFrame(EVENTS, MM.PlaceFlags)
        ns.OnEditMode(MM.PlaceFlags)
        if MM.WatchFlagPreview then MM.WatchFlagPreview() end
        if BossTargetFrameContainer then
            ns.HookMethod(BossTargetFrameContainer, "OnDragStop", MM.PlaceFlags)
            ns.HookMethod(BossTargetFrameContainer, "ResetToDefaultPosition", MM.PlaceFlags)
        end
    end
    ns.Sched.NextFrame("minimap.flags", PlaceCalm)
end
