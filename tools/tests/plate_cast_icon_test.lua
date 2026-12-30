-- Offline test under Lua 5.4 for the spell's icon on nameplate cast bars: the real NamePlates.lua, NamePlateText.lua and
-- Core/Util.lua. The client swaps the icon for its shield on a cast that cannot be interrupted, in the icon's own spot.
-- Run from the addon root (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end
local function Read(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end

-- A region that takes any call and keeps its anchor and whether it shows.
local function Region()
    local r = { shown = false }
    function r:Show() self.shown = true end
    function r:Hide() self.shown = false end
    function r:SetShown(on) self.shown = on end
    function r:ClearAllPoints() self.point = nil end
    function r:SetPoint(...) self.point = { ... } end
    function r:GetAtlas() return nil end
    function r:GetWidth() return 4 end
    function r:GetHeight() return 12 end
    return setmetatable(r, { __index = function(_, key)
        if type(key) == "string" and key:find("^Set") then return function() end end
    end })
end
local function Own(frame, key)
    frame.fcui = frame.fcui or {}
    frame.fcui[key] = frame.fcui[key] or Region()
    return frame.fcui[key]
end
local db = {}
local function Nothing() end
local ns = setmetatable({
    db = db,
    DressNew = function(parent, _, spec) return Own(parent, spec.own) end,
    OwnTexture = Own,
    IsSecret = function() return false end,
    IsForbidden = function() return false end,
    GetCVar = function() return "1" end,
    ModuleInForce = function() return true end,
    SetPointIf = function(region, ...) region.point = { ... } end,
}, { __index = function() return Nothing end })
local env = setmetatable({ GetTime = function() return 0 end, wipe = Nothing }, { __index = _G })
rawset(env, "_G", env)

local source = Read("Modules/ClassicUIForever_Nameplates/NamePlates.lua")
local last = assert(source:find("-- From our passes, never a client hook", 1, true), "the layout code is in the file")
local NP, LayCast = assert(load(source:sub(1, last - 1) .. "\nreturn NP, LayCast", "plates", "t", env))(nil, ns)
rawset(ns, "NP", NP)
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Nameplates/NamePlateText.lua", "t", env))("x", ns)

-- A cast that cannot be interrupted, as the client leaves it: icon hidden, shield on the icon's spot.
local function Cast(beside, showIcon)
    db.plateCastBeside = beside
    local cast = setmetatable({ Icon = Region(), BorderShield = Region(), casting = true, showIcon = showIcon },
        { __index = Region() })
    cast.BorderShield:Show()
    cast.BorderShield:SetPoint("RIGHT", cast.Icon, "RIGHT", 0, 0)
    LayCast({ castBar = cast }, {})
    return cast
end

local cast = Cast(true, true)
Check(cast.Icon.shown, "outside the bar: a cast that cannot be interrupted keeps its icon")
local at = cast.BorderShield.point
Check(at and at[1] == "RIGHT" and at[2] == cast.Icon and at[3] == "LEFT", "and the shield stands beside the icon, not on it")
Check(cast.BorderShield.shown, "and the shield still shows")
cast = Cast(false, true)
Check(cast.Icon.shown, "in the bar's slot: the icon stays, as before")
cast = Cast(true, false)
Check(not cast.Icon.shown, "the game's Spell Icon off: no icon outside the bar")
Check(cast.BorderShield.point[3] == "RIGHT", "and the shield keeps the game's own spot")
Check(not Cast(false, false).Icon.shown, "the game's Spell Icon off: no icon in the slot")

-- Whether the options leave our row out, asked of the game's own setting.
local util = Read("Core/Util.lua")
local from = assert(util:find("function ns.PlateIconOff()", 1, true), "the question is in Core/Util.lua")
local to = assert(util:find("\nend\n", from, true))
local bits = { [2] = true }
local ask = { NoteCVarRead = Nothing }
local world = setmetatable({ Enum = { NamePlateCastBarDisplay = { SpellName = 1, SpellIcon = 2 } },
    C_CVar = { GetCVarBitfield = function(name, index)
        assert(name == "nameplateCastBarDisplay")
        return bits[index] == true
    end } }, { __index = _G })
assert(load("local ns = ...\n" .. util:sub(from, to + 4), "util", "t", world))(ask)
Check(ask.PlateIconOff() == false, "Spell Icon on: not off")
bits[2] = nil
Check(ask.PlateIconOff() == true, "Spell Icon off: off")
world.C_CVar = {}
Check(ask.PlateIconOff() == false, "a client with no such setting: the row stays")
os.exit(failed == 0 and 0 or 1)
