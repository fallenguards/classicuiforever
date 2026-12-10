-- Offline test under Lua 5.4 for the party frames' disconnect icon (Modules/ClassicUIForever_UnitFrames/
-- PartyPetFrames.lua PlaceDisconnect). #359 and the author's snip 2026-12-10: the lightning icon stood off the portrait,
-- as the game hangs it on the overlay's left middle (LEFT -7, -1) and our portrait stands 8 lower than Era's.
-- Run from the addon root: lua tools/tests/party_disconnect_test.lua (CI runs every tools/tests/*_test.lua).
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
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end

-- Era's own spots (Blizzard_UnitFrame/Classic/PartyFrameTemplates.xml): the frame 128 x 53, the overlay on all of
-- it, the icon 64 square at LEFT -7, -1, the portrait 37 square at TOPLEFT 7, -6. The icon's middle from the
-- portrait's middle:
local iconX, iconY = -7 + 64 / 2, -53 / 2 - 1
local portraitX, portraitY = 7 + 37 / 2, -6 - 37 / 2
local wantX, wantY = iconX - portraitX, iconY - portraitY

local source = Read("Modules/ClassicUIForever_UnitFrames/PartyPetFrames.lua")
local a = assert(source:find("local DISCONNECT_X", 1, true), "PlaceDisconnect's spot is in the file")
local b = assert(source:find("\nend\n", source:find("local function PlaceDisconnect(frame)", a, true), true))
local placed
local env = { ns = { SetPointOnce = function(region, ...) placed = { region, ... } end } }
local Place = assert(load(source:sub(a, b + 4) .. "return PlaceDisconnect", "@PartyPetFrames.lua", "t", env))()

local icon, portrait = {}, {}
Place({ PartyMemberOverlay = { Disconnect = icon }, Portrait = portrait })
Check(placed ~= nil and placed[1] == icon and placed[2] == "CENTER" and placed[3] == portrait and placed[4] == "CENTER",
    "the icon hangs on our portrait's middle")
Check(placed ~= nil and placed[5] == wantX and placed[6] == wantY,
    string.format("where Era has it on the portrait (%s, %s; Era's %s, %s)", tostring(placed and placed[5]),
        tostring(placed and placed[6]), wantX, wantY))
placed = nil
Place({ PartyMemberOverlay = {}, Portrait = portrait })
Check(placed == nil, "a frame without the icon is left alone")

-- Laid with the rest of the frame, and again by the keeper after the game lays the party out.
local _, skins = source:gsub("PlaceDisconnect%(frame%)", "")
Check(skins >= 2, "placed by the skin and by the keeper (" .. skins .. ")")

if failed > 0 then
    print(string.format("party disconnect: %d failed", failed))
    os.exit(1)
end
print("party disconnect: ok")
