-- Offline test under Lua 5.4 for where our bags put their slots on the 1.x art (Modules/ClassicUIForever_Bags/Bags.lua
-- Place): on Era's own numbers (Blizzard_UIPanels_Game/Classic/ContainerFrame_Shared.lua, classic_era). The backpack's
-- first slot stood 3 lower than Era's (-211 for -208), so each drawn hole's top edge showed over the slots (#351).
-- Then the search box and Clean Up button over them (BagHeader.lua PlaceSearch).
-- Run from the addon root: lua tools/tests/bag_slot_spots_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

-- Era: the first slot BOTTOMRIGHT at the frame's TOPRIGHT -12, -208 in the backpack (41 lower per row past four), at
-- its BOTTOMRIGHT -12, 9 in a bag; each next slot 5 left of the last (37 wide), each row 4 over the one below (37 tall).
local ERA_X, ERA_BACKPACK_Y, ERA_BAG_Y, ERA_COL, ERA_ROW, ERA_PER_EXTRA_ROW = -12, -208, 9, 37 + 5, 37 + 4, 41

Enum = { BagIndex = { Keyring = -2, Backpack = 0, ReagentBag = 5 } }
local placed = {}
local ns = setmetatable({
    EMPTY = {},
    bags = { NewBand = function() return {} end },
    SetPointIf = function(region, point, relative, relativePoint, x, y)
        placed[region] = { point = point, relativePoint = relativePoint, x = x, y = y }
    end,
}, { __index = function() return function() return {} end end })
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Bags/Bags.lua"))("ClassicUIForever", ns)
local Place = ns.bags.Place
Check(type(Place) == "function", "the slot placer loads")

local frame = {}
local function Spot(index, backpackExtra)
    local region = {}
    Place(region, index, 0, 0, frame, 4, 4, 16, false, backpackExtra)
    return placed[region]
end

local first = Spot(0, 0)
Check(first.point == "BOTTOMRIGHT" and first.relativePoint == "TOPRIGHT" and first.x == ERA_X and first.y == ERA_BACKPACK_Y,
    string.format("backpack, first slot at Era's -12, -208 from the top right (got %s, %s)", first.x, first.y))
local second = Spot(1, 0)
Check(second.x == ERA_X - ERA_COL and second.y == ERA_BACKPACK_Y, "backpack, the next slot one column left")
local up = Spot(4, 0)
Check(up.x == ERA_X and up.y == ERA_BACKPACK_Y + ERA_ROW, "backpack, the fifth slot one row up")
local extended = Spot(0, 1)
Check(extended.y == ERA_BACKPACK_Y - ERA_PER_EXTRA_ROW, "backpack with a fifth row: the first slot 41 lower, as Era's")
local bag = Spot(0, nil)
Check(bag.relativePoint == "BOTTOMRIGHT" and bag.x == ERA_X and bag.y == ERA_BAG_Y, "a bag: the first slot at Era's -12, 9")

-- The search box and Clean Up button over the backpack's top row, raised by #351 (his snip, 2026-12-13: both touched
-- it). The box's border is the template's own (20 tall, centered on the box, whatever the box's height), so its foot
-- is the box's center less half the border's height, 2 clear of the top row. The button draws high in its frame: on his
-- next snip (2026-12-13) its frame on the box's center read 2 high, so its center stands 1 to 2 under the box's, its
-- foot on the row's edge, never over it, and 1 left of where it stood. Both a tad smaller than before (20; 24 x 22).
local SLOT, CLEAR = 37, 2
local topRow = Spot(12, 0).y + SLOT
local function Tex(w, h)
    local t = { w = w, h = h }
    function t:SetSize(nw, nh) self.w, self.h = nw, nh end
    function t:SetHeight(nh) self.h = nh end
    function t:GetSize() return self.w, self.h end
    return t
end
local box = { Left = Tex(8, 20), Right = Tex(8, 20), Middle = Tex(10, 20), points = {} }
local sort = { points = {}, glow = Tex(24, 23) }
for _, f in ipairs({ box, sort }) do
    function f:GetParent() return frame end
    function f:SetPoint(point, _, _, x, y) self.points[point] = { x = x, y = y } end
    function f:SetHeight(h) self.h = h end
    function f:SetSize(w, h) self.w, self.h = w, h end
end
function sort:GetHighlightTexture() return self.glow end
rawset(ns, "SetPointOnce", function(region, point, rel, relPoint, x, y) region:SetPoint(point, rel, relPoint, x, y) end)
rawset(ns, "SetSizeIf", function(region, w, h) region:SetSize(w, h) end)
rawset(ns, "db", { bags = true })
BagItemSearchBox, BagItemAutoSortButton = box, sort
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Bags/BagHeader.lua"))("ClassicUIForever", ns)
Check(type(ns.bags.PlaceSearch) == "function", "the search step loads")
if ns.bags.PlaceSearch then ns.bags.PlaceSearch(frame) end
local boxTop, artH = box.points.TOPLEFT and box.points.TOPLEFT.y, box.Middle.h
local center = boxTop and box.h and boxTop - box.h / 2
local boxFoot = center and center - math.max(artH, box.Left.h, box.Right.h) / 2
local sortTop = sort.points.TOPRIGHT and sort.points.TOPRIGHT.y
local sortFoot = sortTop and sort.h and sortTop - sort.h
Check(boxFoot ~= nil and boxFoot >= topRow + CLEAR, string.format("the search box's border ends %d over the top row (%s, the row at %d)",
    CLEAR, tostring(boxFoot), topRow))
Check(sortFoot ~= nil and sortFoot >= topRow, string.format("the Clean Up button never stands over the top row (%s)",
    tostring(sortFoot)))
Check(artH < 20 and box.Left.h == artH and box.Right.h == artH, "the search box's border is smaller than the template's 20 (" .. tostring(artH) .. ")")
Check(sort.w and sort.h and sort.w < 24 and sort.h < 22 and sort.glow.w < sort.w and sort.glow.h < sort.h,
    string.format("the Clean Up button is smaller than before, its glow inside it (%sx%s)", tostring(sort.w), tostring(sort.h)))
local drop = center and sortTop and sort.h and center - (sortTop - sort.h / 2)
Check(drop ~= nil and drop >= 1 and drop <= 2, "the button's center stands 1 to 2 under the box's, level to the eye (" .. tostring(drop) .. ")")
local sortX = sort.points.TOPRIGHT and sort.points.TOPRIGHT.x
Check(sortX == -11, "the button stands 11 in from the right, 1 left of before (" .. tostring(sortX) .. ")")
Check(box.points.TOPRIGHT and sortX and box.points.TOPRIGHT.x == sortX - sort.w - 4 and box.points.TOPRIGHT.y == boxTop,
    "the box ends 4 short of the button")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("bag_slot_spots_test: ok")
