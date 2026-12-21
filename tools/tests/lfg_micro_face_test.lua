-- Offline test under Lua 5.4 for the Group Finder micro button's picture (Art/TextureData.lua, media/
-- UI-MicroButton-lfg-*.tga). A player: "the group finder microbutton is darker than the rest". Era's eye sheets
-- fill the button's inner panel flat black where every other 1.x micro sheet has the same grey sunken face; the
-- button is drawn with ours, the eye on that face, in every state and with the theme on or off.
-- Loads the real Core/Util.lua, Core/Gamepad.lua, Core/Scheduler.lua, Core/Setters.lua and the Art files, asks for the
-- three state keys as the micro bar does, and reads the shipped pictures.
-- Run from the addon root: lua tools/tests/lfg_micro_face_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

unpack = table.unpack
function issecretvalue() return false end
function GetTime() return 100 end
C_Timer = { After = function() end }
function geterrorhandler() return function(msg) error(msg, 0) end end
function InCombatLockdown() return false end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function CreateFrame()
    return setmetatable({}, { __index = function() return function() end end })
end
GetLocale = GetLocale or function() return "enUS" end

local ns = { db = { bronzeTheme = false }, PassReads = function(fn) return fn end }
function ns.RegisterModule() end
function ns.OnToggle() end
local function Load(path)
    local chunk, err = loadfile(ROOT .. "/" .. path)
    if not chunk then error(err) end
    chunk("ClassicUIForever", ns)
end
Load("Core/Localization.lua")
Load("Locales/enUS.lua")
Load("Core/Util.lua")
Load("Core/Gamepad.lua")
Load("Core/Scheduler.lua")
Load("Core/Setters.lua")
Load("Art/ThemeArt.lua")
Load("Art/TextureData.lua")
Load("Art/ThemeParts.lua")
Load("Art/Textures.lua")
Load("Art/Bronze.lua")

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

-- A shipped picture: 32-bit uncompressed TGA, as pixels[y][x] = { r, g, b, a } from the top.
local function ReadTga(path)
    local handle = io.open(ROOT .. "/" .. path, "rb")
    if not handle then return nil end
    local data = handle:read("a")
    handle:close()
    local idLen, kind = data:byte(1), data:byte(3)
    local w, h = string.unpack("<I2I2", data, 13)
    local bpp, desc = data:byte(17), data:byte(18)
    if kind ~= 2 or bpp ~= 32 then return nil end
    local topDown = desc & 0x20 ~= 0
    local pixels, at = {}, 19 + idLen
    for row = 0, h - 1 do
        local y = topDown and row or (h - 1 - row)
        pixels[y] = {}
        for x = 0, w - 1 do
            local b, g, r, a = data:byte(at, at + 3)
            pixels[y][x] = { r, g, b, a }
            at = at + 4
        end
    end
    return pixels, w, h
end

local function Lum(p) return 0.299 * p[1] + 0.587 * p[2] + 0.114 * p[3] end

local FILES = { Up = "UI-MicroButton-lfg-up.tga", Down = "UI-MicroButton-lfg-down.tga", Disabled = "UI-MicroButton-lfg-disabled.tga" }
-- The inner panel's corners, clear of the eye in every state: Era's eye left them black.
local CORNERS = { { 7, 31 }, { 24, 31 }, { 7, 56 }, { 24, 56 } }

for state, file in pairs(FILES) do
    local key = "microLFG" .. state
    local path = ns.TexPath(key)
    Check(path ~= nil and path:lower():find(file:lower(), 1, true) ~= nil and not path:find("Interface\\Buttons", 1, true),
        state .. ": the button draws our picture, never the client's black-field eye (" .. tostring(path) .. ")")
    ns.db.bronzeTheme = true
    local themed = ns.TexPath(key)
    ns.db.bronzeTheme = false
    Check(themed ~= nil and themed:lower():find(file:lower(), 1, true) ~= nil, state .. ": the theme's copy is the same picture")

    local pixels, w, h = ReadTga("media/" .. file)
    Check(pixels ~= nil and w == 32 and h == 64, state .. ": shipped as a 32x64 picture")
    if pixels then
        local grey = true
        for _, c in ipairs(CORNERS) do
            local p = pixels[c[2]][c[1]]
            if p[4] ~= 255 or Lum(p) < 15 or Lum(p) > 50 or math.max(p[1], p[2], p[3]) - math.min(p[1], p[2], p[3]) > 10 then
                grey = false
            end
        end
        Check(grey, state .. ": the inner panel round the eye is the grey face the other buttons have, not black")
        local eye = pixels[44][16]
        Check(eye[2] > eye[1] and eye[2] > eye[3] and Lum(eye) > 60, state .. ": the green eye is still drawn in the middle")
        Check(pixels[0][0][4] == 0, state .. ": the corners outside the rim stay clear")
    end
end

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("lfg_micro_face_test: ok")
