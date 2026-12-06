-- Offline test under Lua 5.4 for Enemy health "By reaction" on a mob another player tagged (#355):
-- the thick health bar stood red (or yellow) under a name box the game had turned gray. The real
-- color code is cut out of UI/Colors.lua and run: under By reaction a tagged mob's bar is the name
-- box's gray; every other pick, and every unit that is not such a mob, is as before.
-- Run from the addon root: lua tools/tests/reaction_tagged_test.lua (CI runs every *_test.lua).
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

local function Read(path)
    local handle = assert(io.open(ROOT .. path, "r"))
    local text = handle:read("a")
    handle:close()
    return text
end

local source = Read("/UI/Colors.lua")
local first = source:find("ns.ENEMY_HEALTH_COLORS = {", 1, true)
local last = source:find("-- dbVersion 19:", 1, true)
assert(first and last and last > first, "the enemy health color code is in UI/Colors.lua")

local SECRET = setmetatable({}, { __tostring = function() return "SECRET" end })
-- reaction: 2 hostile, 4 neutral, 5 friendly. tagged: another player's. owned: a player's pet or
-- guardian.
local units = {}
local thick = true
local ns = { db = { thickEnemyColor = "reaction" }, UF = { Thick = function() return thick end },
    ClassRGB = function() return 0.5, 0.25, 0.75 end, ModuleSetting = function() return false end }
local env = setmetatable({
    ns = ns,
    L = setmetatable({}, { __index = function(_, k) return k end }),
    IsSecret = function(v) return v == SECRET end,
    UnitReaction = function(unit) return units[unit].reaction end,
    UnitThreatSituation = function(_, unit) return units[unit].fighting and 1 or nil end,
    UnitCanAttack = function(_, unit) return units[unit].reaction < 5 end,
    UnitIsTapDenied = function(unit) return units[unit].tagged end,
    UnitPlayerControlled = function(unit) return units[unit].owned end,
    UnitIsPlayer = function() return false end,
}, { __index = _G })
assert(load(source:sub(first, last - 1), "enemy health color", "t", env))()

local NAMES = { ["1,0,0"] = "red", ["1,1,0"] = "yellow", ["0.5,0.5,0.5"] = "gray", ["0,1,0"] = "green", ["0,0,1"] = "blue" }
local function Look(unit)
    local r, g, b = ns.HealthColor(unit)
    return NAMES[string.format("%s,%s,%s", r, g, b):gsub("%.0", "")] or string.format("%s,%s,%s", r, g, b)
end
local function Unit(reaction, flags)
    local unit = { reaction = reaction, tagged = false, owned = false, fighting = false }
    for k, v in pairs(flags or {}) do unit[k] = v end
    units.target = unit
    return Look("target")
end

------------------------------------------------------------------ By reaction

Check(Unit(2) == "red", "a hostile mob: red (" .. Unit(2) .. ")")
Check(Unit(4) == "yellow", "a neutral mob: yellow")
Check(Unit(4, { fighting = true }) == "red", "a neutral mob fighting you: red")
Check(Unit(2, { tagged = true }) == "gray", "a hostile mob another player tagged: gray (" .. Unit(2, { tagged = true }) .. ")")
Check(Unit(4, { tagged = true }) == "gray", "a neutral mob another player tagged: gray (" .. Unit(4, { tagged = true }) .. ")")
Check(Unit(4, { tagged = true, fighting = true }) == "gray", "tagged and on your threat list: still gray")
-- The game's own test for the name box (TargetFrame CheckFaction): never a unit a player controls.
Check(Unit(2, { tagged = true, owned = true }) == "red", "an enemy player's pet is no tagged mob: red")
-- An answer the game keeps secret: the reaction stands, nothing is compared.
Check(Unit(2, { tagged = SECRET }) == "red", "the tag kept secret: red, no error")
Check(Unit(2, { tagged = true, owned = SECRET }) == "red", "its owner kept secret: red, no error")
Check(Unit(5, { tagged = true }) == "green", "a friendly unit is no enemy: green")

-- The same gray as the name box on that frame.
local box = Read("/Modules/ClassicUIForever_UnitFrames/TargetFrame.lua")
Check(box:find("if not controlled and denied then\n        ns.SetVertexColorIf(box, 0.5, 0.5, 0.5, 1)", 1, true) ~= nil,
    "the name box's gray for a tagged mob is 0.5, the bar's too")

------------------------------------------------------------------ every other pick is as before

ns.db.thickEnemyColor = "green"
Check(Unit(2, { tagged = true }) == "green", "Health green: a tagged mob stays green, as in Era")
ns.db.thickEnemyColor = "red"
Check(Unit(2, { tagged = true }) == "red" and Unit(4, { tagged = true }) == "red", "a fixed color: a tagged mob keeps it")
ns.db.thickEnemyColor = "mana"
Check(Unit(2, { tagged = true }) == "blue", "another fixed color: kept")
ns.db.thickEnemyColor = "reaction"
thick = false
Check(Unit(2, { tagged = true }) == "green", "no thick bar on that frame: green")
thick = true

------------------------------------------------------------------ the bar is colored again as the tag changes

-- The game says so with UNIT_FACTION (its own name box follows that event); our driver hears it
-- for the units our frames show and fills every bar again, color with it.
local frames = Read("/Modules/ClassicUIForever_UnitFrames/UnitFrames.lua")
local driver = frames:match("local DRIVER_EVENTS = (%b{})")
Check(driver ~= nil and driver:find('"UNIT_FACTION"', 1, true) ~= nil, "the unit frames' driver hears UNIT_FACTION")
local handler = frames:match("local function OnEvent%(_, event, unit%)(.-)\nend\n")
Check(handler ~= nil and handler:find("\n    UpdateAll()\n", 1, true) ~= nil, "and fills every bar again on it")
Check(source:find("function ns.SetHealth(bar, unit)\n    FillBar(bar, UnitHealth(unit), UnitHealthMax(unit))\n    ns.SetBarColorIf(bar, ns.HealthColor(unit))", 1, true) ~= nil,
    "a fill sets the bar's color from this code")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("reaction_tagged_test: ok")
