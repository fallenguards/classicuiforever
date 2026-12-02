-- Offline test under Lua 5.4: with the Chat module addon off, the core leaves the game's chat alone. The layout's frame
-- spots (Options/Layout.lua FrameSpots) give ChatFrame1 a spot only while the module runs, and the chat icon faces the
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
local source = Read("/Options/Layout.lua")
local first = source:find("local function FrameSpots()", 1, true)
local last = first and source:find("\nend\n", first, true)
assert(first and last, "FrameSpots is in Options/Layout.lua")
local chatOff = false
local ns = { ModuleKeyOff = function(key) return key == "classicChat" and chatOff end }
local chunk = "local ns, ERA_FRAME_SPOTS, METER_X, METER_Y, CHAT_X, ChatY = ...\n" .. source:sub(first, last + 4)
    .. "return FrameSpots"
local era = { PlayerFrame = { -1, 0 }, TargetFrame = { 232, 0 }, FocusFrame = { 174, -178 } }
local FrameSpots = assert(load(chunk, "@Options/Layout.lua", "t", _G))(ns, era, 22, -399, 35, function() return 145 end)

local function HasChat(spots)
    for _, spot in ipairs(spots) do if spot[1] == "ChatFrame1" then return true end end
    return false
end
Check(HasChat(FrameSpots()), "the Chat module on: the layout gives the chat its 1.x spot")
chatOff = true
local spots = FrameSpots()
Check(not HasChat(spots), "the Chat module off: the layout leaves the game's chat where it is")
Check(#spots == 4, "the other spots stay (" .. #spots .. ")")

-- The pager's faces: the core's helper, with no file of the Chat module loaded.
local icons = { ART = { HILIGHT = "hilight" }, BronzeCopy = function() return nil end }
assert(loadfile(ROOT .. "/UI/ChatIcons.lua"))("ClassicUIForever", icons)
Check(type(icons.ChatIconButton) == "function", "ns.ChatIconButton is the core's, there with the Chat module off")

if failed > 0 then
    print(string.format("chat module off: %d failed", failed))
    os.exit(1)
end
print("chat module off: ok")
