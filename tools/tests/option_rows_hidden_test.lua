-- Offline test under Lua 5.4 for option rows left out where they do nothing: the real Options/Toggles.lua, on Forever and on Retail.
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

local classic, iconOff = true, false
local function Rows(forever)
    local ns = setmetatable({
        L = setmetatable({}, { __index = function(_, key) return key end }),
        OnForever = function() return forever end,
        ClassicFonts = function() return classic end,
        PlateIconOff = function() return iconOff end,
        ModuleSetting = function() return true end,
        TransmogOff = function() return false end,
        GetCVarBool = function() return false end,
    }, { __index = function() return nil end })
    local env = setmetatable({ GetLocale = function() return "enUS" end }, { __index = _G })
    rawset(env, "_G", env)
    assert(loadfile(ROOT .. "/Options/Toggles.lua", "t", env))("ClassicUIForever", ns)
    local byKey = {}
    for _, entry in ipairs(ns.TOGGLES) do byKey[entry[1]] = entry end
    return function(key)
        local entry = assert(byKey[key], key)
        return not (entry.hideIf and entry.hideIf()) and true or false
    end
end

local forever, retail = Rows(true), Rows(false)
Check(not forever("panelJournal") and not forever("panelSocketing"), "Forever: no Adventure Guide or Sockets rows (#210)")
Check(retail("panelJournal") and retail("panelSocketing"), "Retail: both rows stand")
Check(not forever("themePartBagIcons"), "the full addon: no row for a package's bag icons")
Check(forever("plateTextShadow"), "Classic fonts on: Text shadow is offered")
classic = false
Check(not forever("plateTextShadow"), "Classic fonts off: names have their shadow, so no row")
Check(forever("plateCastBeside"), "the game's Spell Icon on: where the icon goes is offered")
iconOff = true
Check(not forever("plateCastBeside") and forever("plateCastBar"), "Spell Icon off: no row for its place, Cast bar stays")
os.exit(failed == 0 and 0 or 1)
