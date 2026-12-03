-- Offline test under Lua 5.4: with the Chat module addon off, the core leaves the game's chat alone. The layout's frame
-- spots (Options/LayoutSpots.lua FrameSpots) give ChatFrame1 a spot only while the module runs, and the chat icon faces the
-- loot history pager wears (UI/ChatIcons.lua ns.ChatIconButton) stay in the core, there without the module's files.
-- Run from the addon root: lua tools/tests/chat_module_off_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

unpack = unpack or table.unpack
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
local chatOff = false
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }),
    ModuleKeyOff = function(key) return key == "classicChat" and chatOff end,
    LAYOUT_SPOTS = { era = { PlayerFrame = { -1, 0 }, TargetFrame = { 232, 0 }, FocusFrame = { 174, -178 } },
        meterX = 22, meterY = -399, chatX = 35, ChatY = function() return 145 end } }
local source = Read("/Options/LayoutSpots.lua")
local first = source:find("local function FrameSpots()", 1, true)
local last = first and source:find("\nend\n", first, true)
assert(first and last, "FrameSpots is in Options/LayoutSpots.lua")
local FrameSpots = assert(load("local ns = ...\n" .. source:sub(first, last + 4) .. "return FrameSpots",
    "@Options/LayoutSpots.lua", "t", _G))(ns)

local function HasChat(spots)
    for _, spot in ipairs(spots) do if spot[1] == "ChatFrame1" then return true end end
    return false
end
Check(HasChat(FrameSpots()), "the Chat module on: the layout gives the chat its 1.x spot")
chatOff = true
local spots = FrameSpots()
Check(not HasChat(spots), "the Chat module off: the layout leaves the game's chat where it is")
Check(#spots == 4, "the other spots stay (" .. #spots .. ")")
-- The same for the Unit Frames and Damage Meter modules: each leaves the game's own frames where they are.
ns.ModuleKeyOff = function(key) return key == "unitFrames" or key == "damageMeter" end
local left = {}
for _, spot in ipairs(FrameSpots()) do left[#left + 1] = spot[1] end
Check(table.concat(left, " ") == "ChatFrame1", "Unit Frames and Damage Meter off: only the chat's spot (" .. table.concat(left, " ") .. ")")

-- The layout builder itself (Options/Layout.lua DressLayoutData), on a layout's data: a new Classic layout places the
-- chat, the damage meter and the player frame only while their modules run; off, the preset's own spots stand.
local layoutSource = Read("/Options/Layout.lua")
local from = layoutSource:find("local function DressLayoutData(layout, counts, pins, fresh)", 1, true)
local to = from and layoutSource:find("\nend\n", from, true)
assert(from and to, "DressLayoutData is in Options/Layout.lua")
Enum = { EditModeSystem = { ObjectiveTracker = 1, ChatFrame = 2, DamageMeter = 3, UnitFrame = 4, ActionBar = 5 },
    EditModeUnitFrameSystemIndices = { Player = 1, Target = 2, Focus = 3 } }
local keysOff = {}
local lns = { ModuleKeyOff = function(key) return keysOff[key] == true end, PinLayoutData = function() end }
local Dress = assert(load("local ns, ERA_FRAME_SPOTS, ChatY, CHAT_X, METER_X, METER_Y, FitTracker, PlaceTracker, PlaceEraSpot, "
    .. "LAYOUT_NAME = ...\n" .. layoutSource:sub(from, to + 4) .. "return DressLayoutData", "@Options/Layout.lua", "t", _G))(
    lns, { PlayerFrame = { -1, 0 }, TargetFrame = { 232, 0 }, FocusFrame = { 174, -178 } }, function() return 145 end, 35, 22, -399,
    function() end, function() end, function() end, "ClassicUI Forever")
local function Preset()
    local function System(kind, index, point, y)
        return { system = kind, systemIndex = index, isInDefaultPosition = true,
            anchorInfo = { point = point, relativeTo = "UIParent", relativePoint = point, offsetX = 5, offsetY = y } }
    end
    return { systems = { System(2, nil, "BOTTOMLEFT", 100), System(3, nil, "TOPLEFT", -10), System(4, 1, "TOPLEFT", -4) } }
end
local function Placed()
    local layout, moved = Preset(), {}
    Dress(layout, {}, {}, true)
    for i, name in ipairs({ "chat", "meter", "player" }) do
        if not layout.systems[i].isInDefaultPosition then moved[#moved + 1] = name end
    end
    return table.concat(moved, " ")
end
Check(Placed() == "chat meter player", "every module on: a new layout places chat, meter and player frame (" .. Placed() .. ")")
keysOff = { classicChat = true }
Check(Placed() == "meter player", "the Chat module off: the preset's chat spot stands (" .. Placed() .. ")")
keysOff = { damageMeter = true }
Check(Placed() == "chat player", "the Damage Meter module off: the preset's meter spot stands (" .. Placed() .. ")")
keysOff = { unitFrames = true }
Check(Placed() == "chat meter", "the Unit Frames module off: the preset's frame spots stand (" .. Placed() .. ")")

-- The pager's faces: the core's helper, with no file of the Chat module loaded.
local icons = { ART = { HILIGHT = "hilight" }, BronzeCopy = function() return nil end }
assert(loadfile(ROOT .. "/UI/ChatIcons.lua"))("ClassicUIForever", icons)
Check(type(icons.ChatIconButton) == "function", "ns.ChatIconButton is the core's, there with the Chat module off")

if failed > 0 then
    print(string.format("chat module off: %d failed", failed))
    os.exit(1)
end
print("chat module off: ok")
