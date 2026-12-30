local _, ns = ...

-- The game's search box and Clean Up button on the bags: placed and sized on each bag layout (PlaceSearch, called by
-- Bags.lua's layout pass), each with a Hide option (both shown by default) that the game's own layout would undo.
function ns.ShowBagHeader()
    local skin = ns.db and ns.db.bags ~= false
    local box, sort = _G.BagItemSearchBox, _G.BagItemAutoSortButton
    if box then ns.SetShownIf(box, not (skin and ns.db.hideBagSearch == true)) end
    if sort then ns.SetShownIf(sort, not (skin and ns.db.hideBagCleanup == true)) end
end

-- The gamepad's bag bar in the combined bag: since beta 70291 the client no longer hides it without a controller, and its
-- unplaced buttons pile up over the sort button. Faded and deaf, never hidden: its buttons' close code would run as ours.
local function Deaf(frame, depth)
    if frame.IsMouseEnabled and frame:IsMouseEnabled() then frame:EnableMouse(false) end
    if depth < 3 then ns.EachChild(frame, Deaf, depth + 1) end
end

-- Returns the bar while it is off, for the sort button to stand above it.
local function GamepadBarOff()
    local bar = _G.GamepadBagBar
    if not bar or ns.GamepadUI() then return nil end
    ns.SetAlphaIf(bar, 0)
    -- Its buttons' dropdowns take the mouse too.
    Deaf(bar, 0)
    return bar
end

-- The search box over the top row (48 down), its border (the template's own 20 tall whatever the box) cut to 17, its
-- foot 2 clear. The sort button (near the client's 28 x 26, glow 24 x 23) draws high in its frame: 2 under the box's
-- center it reads level with the box (his snip, 2026-12-13), its foot on the row's edge; the box ends 4 short of it.
local SORT_W, SORT_H, SORT_GLOW_W, SORT_GLOW_H, SORT_X, SORT_Y = 21, 19, 18, 17, -11, -29
local SEARCH_Y, SEARCH_H, SEARCH_ART_H, SEARCH_END_W = -30, 14, 17, 7
local function PlaceSearch(frame)
    local box = BagItemSearchBox
    if box and box:GetParent() == frame then
        ns.SetPointOnce(box, "TOPLEFT", frame, "TOPLEFT", 52, SEARCH_Y)
        box:SetPoint("TOPRIGHT", frame, "TOPRIGHT", SORT_X - SORT_W - 4, SEARCH_Y)
        box:SetHeight(SEARCH_H)
        ns.OldInput(box)
        if box.Left then ns.SetSizeIf(box.Left, SEARCH_END_W, SEARCH_ART_H) end
        if box.Right then ns.SetSizeIf(box.Right, SEARCH_END_W, SEARCH_ART_H) end
        if box.Middle then box.Middle:SetHeight(SEARCH_ART_H) end
    end
    if BagItemAutoSortButton and BagItemAutoSortButton:GetParent() == frame then
        ns.SetPointOnce(BagItemAutoSortButton, "TOPRIGHT", frame, "TOPRIGHT", SORT_X, SORT_Y)
        ns.SetSizeIf(BagItemAutoSortButton, SORT_W, SORT_H)
        local glow = BagItemAutoSortButton:GetHighlightTexture()
        if glow then ns.SetSizeIf(glow, SORT_GLOW_W, SORT_GLOW_H) end
    end
    local bar = frame.IsCombinedBagContainer and frame:IsCombinedBagContainer() and GamepadBarOff()
    if bar and BagItemAutoSortButton then ns.SetLevelIf(BagItemAutoSortButton, bar:GetFrameLevel() + 5) end
    ns.ShowBagHeader()
end
ns.bags.PlaceSearch = PlaceSearch

ns.OnToggle(function(key)
    if key == "hideBagSearch" or key == "hideBagCleanup" or key == "bags" then ns.ShowBagHeader() end
end)
