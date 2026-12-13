-- Offline test under Lua 5.4 for the nameplate cast bar's "cast at you" glow (#223, #276): the game's indicator wears a
-- red copy of our cast border. With "Cast bar: icon beside it" the border is the old one, two halves with no slot, and
-- the copy ran 17 past its right end (Era's cast border, sized for Era's bar): an orange box past the bar (#276).
-- The real constants and AimGlow are cut out of Modules/ClassicUIForever_Nameplates/NamePlates.lua and run on a stub Dress.
-- Run from the addon root: lua tools/tests/plate_cast_aim_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Nameplates/NamePlates.lua", "r"))
local source = handle:read("a")
handle:close()
local c0 = source:find("local BORDER_W, BORDER_H", 1, true)
local c1 = c0 and source:find("local BAR_FILL", c0, true)
local a0 = source:find('-- The game\'s "cast at you" glow', 1, true)
local a1 = a0 and source:find("-- Cast bar: same fill and border", a0, true)
Check(c0 and c1 and a0 and a1, "the border constants and the glow are in NamePlates.lua")
if not (c0 and c1 and a0 and a1) then os.exit(1) end

local dressed
local env = setmetatable({
    Dress = function(tex, key, spec)
        dressed = { key = key, x = spec.x, x2 = spec.x2, coords = spec.coords }
        return tex
    end,
}, { __index = _G })
local chunk = source:sub(c0, c1 - 1) .. source:sub(a0, a1 - 1)
    .. "\nreturn { AimGlow = AimGlow, CAST_BORDER = CAST_BORDER, BORDER_L = BORDER_L, BORDER_R = BORDER_R,"
    .. " INSET_L = INSET_L, INSET_R = INSET_R }"
local P = assert(load(chunk, "plate glow", "t", env))()
local cast = { CastTargetIndicator = {} }

-- Era's cast bar (the default): the copy lies exactly on Era's cast border.
P.AimGlow(cast, false)
Check(dressed.key == "nameplateCastBorder" and dressed.x == P.CAST_BORDER.x and dressed.x2 == P.CAST_BORDER.x2,
    "Era's cast bar: the glow spans Era's cast border, slot and all")
Check(dressed.coords[1] == 0 and dressed.coords[2] == 1, "Era's cast bar: the whole art, its icon slot included")

-- The icon beside: the old border spans the bar plus INSET_L each side (its halves at x -INSET_L and +INSET_L).
P.AimGlow(cast, true)
local borderLeft, borderRight = P.BORDER_L.x, P.BORDER_R.x
Check(borderLeft == -P.INSET_L and borderRight == P.INSET_L, "the old border reaches INSET_L past each end of the bar")
Check(dressed.x2 <= borderRight, string.format("icon beside: the glow ends inside the old border's right end (%.2f, the "
    .. "border at %.2f; before #276 it ran to %.2f)", dressed.x2, borderRight, P.INSET_R))
Check(dressed.x >= borderLeft, "icon beside: the glow starts inside the old border's left end")
Check(math.abs((dressed.x - borderLeft) - 3) < 1e-9 and math.abs((borderRight - dressed.x2) - 3) < 1e-9,
    "icon beside: its gold lines on the old border's, 3 in from each end")
Check(dressed.coords[1] >= 20 / 128, "icon beside: no slot box drawn over the bar (the art cut past its slot)")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("plate_cast_aim_test: ok")
