-- Offline test under Lua 5.4 for the nameplate option Text shadow (#344): the real NamePlateText.lua under Classic fonts.
-- Run from the addon root (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local function Text()
    local t = { off = nil }
    function t:SetShadowColor(r, g, b, a) self.color = { r, g, b, a } end
    function t:SetShadowOffset(x, y) self.off, self.y = x, y end
    function t:GetFont() return "font", 10, "" end
    function t:SetFont() end
    function t:SetTextHeight() end
    return t
end
local plate = { name = Text(), fcui = { level = Text() } }
local classic, watchers = true, {}
local ns = {
    db = { plateNameSize = 0 }, NP = { active = true, PlateScale = function() return 1 end, EachPlate = function(fn) fn(plate) end },
    ClassicFonts = function() return classic end, IsSecret = function() return false end,
    FontFamily = function() end, SetFontFamily = function() end,
    OnToggle = function(fn) watchers[#watchers + 1] = fn end,
}
local env = setmetatable({}, { __index = _G })
rawset(env, "_G", env)
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Nameplates/NamePlateText.lua", "t", env))("ClassicUIForever", ns)
local function Tell(key) for _, fn in ipairs(watchers) do fn(key) end end

Tell("classicFonts")
Check(plate.name.off == 0 and plate.fcui.level.off == 0, "Classic fonts alone: no shadow, as in Era")
ns.db.plateTextShadow = true
Tell("plateTextShadow")
Check(plate.name.off == 1 and plate.name.y == -1, "Text shadow on: the name gets its shadow at once")
Check(plate.fcui.level.off == 1, "Text shadow on: so does the level")
Check(plate.name.color[4] == 1 and plate.name.color[1] == 0, "the shadow is black")
ns.db.plateTextShadow = false
Tell("plateTextShadow")
Check(plate.name.off == 0 and plate.fcui.level.off == 0, "off again: the shadow is gone")
classic = false
Tell("classicFonts")
Check(plate.name.off == 1, "Classic fonts off: the shadow it always had")
os.exit(failed == 0 and 0 or 1)
