-- Offline test under Lua 5.4: with the Bags module addon off the band still wraps the game's open bag windows
-- (Modules/ClassicUIForever_ActionBars/BandWatch.lua WrapOpenBags) and none is taken for parked: ns.BagIsParked is the Bags module's (its Bags.lua), so
-- the game's reagent window takes its place in the column like any other.
-- Run from the addon root: lua tools/tests/bags_module_off_test.lua (CI runs every tools/tests/*_test.lua).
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

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandWatch.lua", "r"))
local source = handle:read("a"):gsub("\r\n", "\n")
handle:close()
local first = source:find("local function WrapOpenBags(shown)", 1, true)
local last = first and source:find("\nlocal function AnchorOpenBags()", first, true)
assert(first and last, "WrapOpenBags is in Modules/ClassicUIForever_ActionBars/BandWatch.lua")

local placed = {}
local ns = { SetPointOnce = function(frame, point, rel, relPoint, x, y) placed[frame] = { point, rel, relPoint, x, y } end }
local UIParent = { GetEffectiveScale = function() return 1 end, GetTop = function() return 1000 end }
local Wrap = assert(load("local ns, UIParent = ...\n" .. source:sub(first, last) .. "\nreturn WrapOpenBags",
    "@Modules/ClassicUIForever_ActionBars/BandWatch.lua", "t", _G))(ns, UIParent)

local function Bag(name, bottom, right)
    return { name = name, GetEffectiveScale = function() return 1 end, GetBottom = function() return bottom end,
        GetRight = function() return right end, GetWidth = function() return 200 end, GetHeight = function() return 150 end,
        GetPoint = function() return nil end }
end
local backpack, reagents = Bag("backpack", 100, 1900), Bag("reagents", 0, 0)
local ok, err = pcall(Wrap, { backpack, reagents })
Check(ok, "wrapping runs with the Bags module off (" .. tostring(err) .. ")")
Check(placed[reagents] and placed[reagents][2] == backpack, "the game's reagent window stands over the backpack in the column")

-- The module on: its parked reagent window keeps out of the column.
placed = {}
ns.BagIsParked = function(frame) return frame == reagents end
Wrap({ backpack, reagents })
Check(placed[reagents] == nil, "with the module on, a parked window is left where the Bags module put it")

if failed > 0 then
    print(string.format("bags module off: %d failed", failed))
    os.exit(1)
end
print("bags module off: ok")
