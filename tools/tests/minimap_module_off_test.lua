-- Offline test under Lua 5.4: with the Minimap module addon off (none of its files loaded) the core's own users of the
-- minimap's look keep working: the guild window's Communities button wears the round button look and the group finder
-- turns Era's eye (UI/RingArt.lua), edit mode lays the pieces of the modules that are there (UI/WindowList.lua
-- ns.LayPiece) and shows no minimap piece (UI/WindowHandles.lua Worn), and the public API finds a micro button by the
-- game's name (Core/API.lua).
-- Run from the addon root: lua tools/tests/minimap_module_off_test.lua (CI runs every tools/tests/*_test.lua).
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
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end
local function Cut(path, from, to)
    local source = Read(path)
    local first = source:find(from, 1, true)
    local last = first and source:find(to, first, true)
    assert(first and last, path .. ": the code to test is in the file (" .. from .. ")")
    return source:sub(first, last + #to - 1)
end

local dressed = {}
local ns = {
    L = setmetatable({}, { __index = function(_, k) return k end }),
    OnForever = function() return true end, db = {},
    ModuleInForce = function() return false end, panels = { Dressing = function() return false end },
    DressNew = function(_, name) dressed[#dressed + 1] = name return { name = name } end,
    RoundIcon = function() end,
}
assert(loadfile(ROOT .. "/UI/RingArt.lua"))("ClassicUIForever", ns)
assert(loadfile(ROOT .. "/UI/WindowList.lua"))("ClassicUIForever", ns)
Check(ns.MM == nil and ns.MinimapButtonBorder == nil, "no file of the Minimap module is loaded")

-- The Communities button: the round look off the map, its face and highlight.
local frame = { CreateTexture = function() return {} end }
local faced
local icon = ns.RingLook(frame, function(tex) faced = tex end, nil, true)
Check(icon ~= nil and faced == icon, "the round look dresses its face with the module off")
Check(dressed[1] == "portraitMask" and dressed[2] == "trackingBorder", "with the disc and the ring")
local ok = pcall(ns.RingLook, frame, function() end, nil, false)
Check(ok, "a look on the map with no border switch there does not error")
Check(type(ns.RING_ICON_FACE) == "table" and type(ns.RING_HIGHLIGHT) == "table", "the face and highlight are the core's")

-- The group finder's eye: Era's sheet, frame by frame.
local coords
local tex = { SetTexCoord = function(_, a, b, c, d) coords = { a, b, c, d } end }
ns.EraEyeFrame(tex, 9, { 0, 0.125, 0, 0.25 })
Check(coords and math.abs(coords[1] - 0.125) < 1e-9 and math.abs(coords[3] - 0.25) < 1e-9,
    "frame 9 is the second row's second frame")
Check(ns.ERA_EYE_FRAMES == 29 and ns.ERA_EYE_TIME == 0.1, "the sheet's frame count and beat are the core's")

-- Edit mode's reset of a piece: the gryphons and the quest watch are laid, the minimap's layer is not there.
local laid = {}
ns.LayGryphon = function(key) laid[#laid + 1] = "gryphon " .. key end
ns.LayQuestWatch = function(key) laid[#laid + 1] = "watch " .. key end
ok = pcall(ns.LayPiece, "gryphonLeft", true)
Check(ok and laid[1] == "gryphon gryphonLeft" and laid[2] == "watch gryphonLeft", "a piece is laid with the module off")
ns.MM = { LayPiece = function(key) laid[#laid + 1] = "minimap " .. key end }
ns.LayPiece("minimapClock")
Check(laid[3] == "minimap minimapClock", "with it loaded the minimap's layer lays its own pieces")
ns.MM = nil

-- Edit mode shows no minimap piece without the module's frames.
local Worn = assert(load("local ns, L = ...\n" .. Cut("/UI/WindowHandles.lua", "local function Worn(entry)", "\nend\n")
    .. "return Worn", "@UI/WindowHandles.lua"))(ns, ns.L)
local byKey = {}
for _, entry in ipairs(ns.WINDOW_LIST) do byKey[entry.key] = entry end
local minimapPieces = 0
for _, entry in ipairs(ns.WINDOW_LIST) do
    if entry.section == ns.L["UI_MINIMAP"] then
        minimapPieces = minimapPieces + 1
        Check(not Worn(entry), entry.key .. ": no edit mode box with the module off")
    end
end
Check(minimapPieces >= 10, "the minimap's pieces are listed (" .. minimapPieces .. ")")
Check(Worn(byKey.gryphonLeft) and Worn(byKey.questWatch), "the other pieces keep theirs")
ns.MM = { active = true }
Check(Worn(byKey.minimapClock), "with the module loaded its pieces have their boxes")
ns.MM = nil

-- The public API's micro button by the game's name: the game's own, where it shows.
local body = Cut("/Core/API.lua", "part = function(_, part)\n            if ns.MicroButtonNow", "\n        end,")
local part = assert(load("local ns = ...\nreturn " .. body:gsub("^part = ", ""):gsub(",$", ""),
    "@Core/API.lua", "t", setmetatable({}, { __index = _G })))(ns)
_G.CharacterMicroButton = { IsShown = function() return true end }
_G.SpellbookMicroButton = { IsShown = function() return false end }
Check(part(nil, "CharacterMicroButton") == _G.CharacterMicroButton, "a shown micro button is found with the module off")
Check(part(nil, "SpellbookMicroButton") == nil and part(nil, "NoSuchButton") == nil, "a hidden or missing one is nil")

if failed > 0 then
    print(string.format("minimap module off: %d failed", failed))
    os.exit(1)
end
print("minimap module off: ok")
