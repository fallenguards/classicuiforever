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

-- Plates that come into view (#372): the real NamePlates.lua lays them, the real Core/Util.lua gives the name its font, and
-- a font object brings its own shadow, as in the client. The client puts its own font back as it hands a plate out.
local function Read(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end
local function Nothing() end
local function Region()
    return setmetatable({}, { __index = function(_, key)
        if type(key) == "string" and (key:find("^Set") or key == "Hide" or key == "Show") then return Nothing end
    end })
end
local function Font(size)
    local f = { size = size, x = 0, y = 0 }
    function f:GetName() return "SystemFont_NamePlate" end
    function f:GetFont() return "friz", self.size, "" end
    function f:GetFontObjectForAlphabet() return self end
    function f:GetTextColor() return 1, 1, 1, 1 end
    function f:GetShadowColor() return 0, 0, 0, 1 end
    function f:GetShadowOffset() return self.x, self.y end
    function f:SetTextColor() end
    function f:SetShadowColor() end
    function f:SetShadowOffset(x, y) self.x, self.y = x, y end
    return f
end
local function Drawn()
    local t = Region()
    function t:SetFontObject(font) self.size, self.off = font.size, font.x end
    function t:SetTextHeight(size) self.size = size end
    function t:GetFont() return "friz", self.size, "" end
    function t:GetTextColor() return 1, 1, 1, 1 end
    function t:SetShadowOffset(x) self.off = x end
    return t
end
local clientFont = Font(17.5)
local function Own(frame, key)
    frame.fcui = frame.fcui or {}
    frame.fcui[key] = frame.fcui[key] or Region()
    return frame.fcui[key]
end
local live = setmetatable({
    db = { plateNameSize = 0 }, ClassicFonts = function() return true end, IsSecret = function() return false end,
    AnySecret = function() return false end, IsForbidden = function() return false end, GetCVar = function() return "1" end,
    DressNew = function(parent, _, spec) return Own(parent, spec.own) end, OwnTexture = Own,
    ModuleInForce = function(key) return key ~= "plateCastBar" end,
}, { __index = function() return Nothing end })
local world = setmetatable({ SystemFont_NamePlate = clientFont, wipe = Nothing, GetTime = function() return 0 end,
    CreateFontFamily = function(_, members) return Font(members[1].height) end }, { __index = _G })
rawset(world, "_G", world)
local util = Read("Core/Util.lua")
local from = assert(util:find("local ALPHABETS = ", 1, true), "the font helpers are in Core/Util.lua")
local _, to = util:find("function ns.SetFontFamily.-\nend\n", from)
assert(load("local ns = ...\n" .. util:sub(from, to), "util", "t", world))(live)
local source = Read("Modules/ClassicUIForever_Nameplates/NamePlates.lua")
local last = assert(source:find("-- From our passes, never a client hook", 1, true), "the layout code is in the file")
local NP, Layout = assert(load(source:sub(1, last - 1) .. "\nreturn NP, Layout", "plates", "t", world))(nil, live)
NP.active, NP.ClassColor = true, Nothing
rawset(live, "NP", NP)
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Nameplates/NamePlateText.lua", "t", world))("x", live)

local function InView(unitFrame)
    unitFrame.name:SetFontObject(clientFont)
    Layout(unitFrame)
    return unitFrame
end
local function NewPlate()
    local health = setmetatable({ CreateFontString = Drawn, CreateTexture = Region, GetStatusBarTexture = Region }, { __index = Region() })
    return InView({ name = Drawn(), HealthBarsContainer = { healthBar = health }, CastBarsContainer = {} })
end
local early = NewPlate()
Check(early.name.size == 10 and early.name.off == 0 and early.fcui.level.off == 0, "a new plate, Text shadow off: Era's font, no shadow")
live.db.plateTextShadow = true
local new = NewPlate()
Check(new.name.off == 1, "Text shadow on: the name on a plate that comes into view has its shadow")
Check(new.fcui.level.off == 1, "and so has its level")
InView(early)
Check(early.name.off == 1, "a plate out of view as the option was turned on: its name has the shadow as it comes back")
Check(early.fcui.level.off == 1, "and its level too")
live.db.plateTextShadow = false
InView(new)
Check(new.name.off == 0 and new.fcui.level.off == 0, "off while a plate was out of view: no shadow as it comes back")
os.exit(failed == 0 and 0 or 1)
