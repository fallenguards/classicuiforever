-- Offline test under Lua 5.4: a module's setting as a reader outside it sees it (Core/Modules.lua ns.ModuleSetting):
-- false while that module does not run, whatever the saved box says, and the saved value once it runs. The options' gray
-- rules for the bag bar's choices and the finder's rows (Options/Toggles.lua) read through it, so a module off in the
-- game's AddOns list answers as its feature turned off.
-- Run from the addon root: lua tools/tests/module_setting_test.lua (CI runs every tools/tests/*_test.lua).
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

function UnitGUID() return "Player-1-0001" end
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }), OnForever = function() return true end }
assert(loadfile(ROOT .. "/Core/Modules.lua"))("ClassicUIForever", ns)

-- The gray rules, as the file has them.
local handle = assert(io.open(ROOT .. "/Options/Toggles.lua", "r"))
local lines = {}
for line in handle:read("a"):gsub("\r\n", "\n"):gmatch("[^\n]+") do
    for _, name in ipairs({ "OurFinderOff", "ForeverGameBags", "RetailGameBags", "NoFold" }) do
        if line:sub(1, #name + 17) == "local function " .. name .. "()" then lines[#lines + 1] = line end
    end
end
handle:close()
assert(#lines == 4, "the four gray rules are in Options/Toggles.lua")
local OurFinderOff, ForeverGameBags, RetailGameBags, NoFold = assert(load("local ns = ...\n" .. table.concat(lines, "\n")
    .. "\nreturn OurFinderOff, ForeverGameBags, RetailGameBags, NoFold", "@Options/Toggles.lua"))(ns)

Check(ns.ModuleSetting("oneBag") == false, "no saved table yet: false")
ns.db = { oneBag = true, lootToast = true, classicBar = true, bagsBackpackOnly = true, groupFinder = true }

-- No module attached: every module's setting reads false; a setting no module owns reads as saved.
Check(ns.ModuleSetting("oneBag") == false, "the Bags module off: its checked box reads false")
Check(ns.ModuleSetting("lootToast") == true, "a setting no module owns reads as saved")
Check(ForeverGameBags() == true, "Action Bars off in the AddOns list: the bag bar's choices gray as with the bar off")
Check(NoFold() == true, "and the fold rows gray, the backpack-only pick being its module's")
Check(OurFinderOff() == true, "Windows and Menus off: the finder's rows hide as with our finder off")

ForeverClassicUI_AttachModule("ClassicUIForever_Bags", {})
ForeverClassicUI_AttachModule("ClassicUIForever_ActionBars", {})
ForeverClassicUI_AttachModule("ClassicUIForever_Windows", {})
Check(ns.ModuleSetting("oneBag") == true, "the Bags module running: its saved value")
Check(ForeverGameBags() == false and NoFold() == false and OurFinderOff() == false, "the modules running: no row grays or hides")
ns.db.classicBar, ns.db.groupFinder = false, false
Check(ForeverGameBags() == true and OurFinderOff() == true, "the features turned off by their own boxes: gray and hidden as before")
ns.OnForever = function() return false end
Check(RetailGameBags() == true and ForeverGameBags() == false, "the other client's rule takes its turn")

-- A standalone piece has no module addons: the saved value, as before.
ns.db.classicBar = true
ns.PACKAGE = {}
Check(ns.ModuleSetting("unitFrames") == nil and ns.ModuleSetting("classicBar") == true, "a standalone piece reads the saved value")
ns.PACKAGE = nil
Check(ns.ModuleSetting("unitFrames") == false, "and the suite, that module not running: false")

if failed > 0 then
    print(string.format("module setting: %d failed", failed))
    os.exit(1)
end
print("module setting: ok")
