-- Offline test under Lua 5.4: the band's pins go back with the Action Bars module off in the game's AddOns list, its
-- code not loaded. Edit mode is shut at logout and a layout write mid-session taints, so the hand-back runs at the next
-- reload press of ours (any of them: Options/Layout.lua ns.ReloadForLayout, here pressed through that real path), with
-- the core's own code (Options/BandHandBack.lua ns.UnpinBandBars via Options/LayoutCopy.lua ns.BandLayoutStep): on the
-- layout of ours every bar the band placed goes back to the game's default; on a player's own layout only bars at a pin
-- of ours, a bar the player moved left where it is. Once per turn-off.
-- Run from the addon root: lua tools/tests/band_handback_test.lua (CI runs every tools/tests/*_test.lua).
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

Enum = { EditModeLayoutType = { Preset = 0, Account = 1, Character = 2 } }
local PIN = { point = "BOTTOMLEFT", relativeTo = "UIParent", relativePoint = "BOTTOM", offsetX = -256, offsetY = 0 }
local MOVED = { point = "CENTER", relativeTo = "UIParent", relativePoint = "CENTER", offsetX = 140, offsetY = -60 }
local resets = {}
local function Bar(name, index, anchor)
    local bar = { system = 0, systemIndex = index, systemInfo = { anchorInfo = anchor }, default = false }
    function bar:IsInDefaultPosition() return self.default end
    function bar:ResetToDefaultPosition()
        self.default = true
        resets[#resets + 1] = name
        return true
    end
    _G[name] = bar
    return bar
end
local saves = 0
EditModeManagerFrame = { SaveLayouts = function() saves = saves + 1 end, UpdateActionBarPositions = function() end }
function InCombatLockdown() return false end

local active
local ns = {
    sessionEnding = false, LAYOUT_NAME = "ClassicUI Forever", band = {},
    EditMode = { Live = function() return false end },
    ActiveLayoutInfo = function() return { layoutName = active, layoutType = 1 } end,
    ClassicLayoutActive = function() return active == "ClassicUI Forever" end,
    LayoutWritable = function() return true end,
    GetMainBar = function() return nil end,
    SafeCall = function(fn, ...) return pcall(fn, ...) end,
    -- The Action Bars module off in the game's list: not running, none of its code here.
    ModuleKeyOff = function(key) return key == "classicBar" end,
}
function ns.DbTable(key)
    ns.db[key] = ns.db[key] or {}
    return ns.db[key]
end
-- The whole layout file for its reload press; anything else it asks for at load answers itself.
local function Anything()
    return setmetatable({}, { __index = function(t, k) local v = Anything() rawset(t, k, v) return v end,
        __call = function() return nil end })
end
local reloads = 0
C_UI = { Reload = function() reloads = reloads + 1 end }
-- The popups by their real table, and what was shown.
StaticPopupDialogs = {}
local shown = {}
function StaticPopup_Show(name) shown[#shown + 1] = name end
function ns.Popup(name, def)
    StaticPopupDialogs[name] = def
    return def
end
function ns.ModuleName(id) return id end
-- The core's reader of another module's setting (Core/Modules.lua ns.ModuleSetting), over this test's stand-ins.
function ns.ModuleSetting(key)
    if not ns.db or ns.ModuleKeyOff(key) then return false end
    return ns.db[key]
end
setmetatable(ns, { __index = function(t, k)
    if k == "PinBandBars" or k == "db" then return nil end
    local v = Anything() rawset(t, k, v) return v
end })
ns.L = setmetatable({}, { __index = function(_, k) return k end })
ns.options = { TITLE = "ClassicUI Forever" }
local env = setmetatable({}, { __index = function(_, k)
    local v = _G[k]
    if v ~= nil then return v end
    return Anything()
end })
assert(loadfile(ROOT .. "/Options/Layout.lua", "t", env))("ClassicUIForever", ns)
assert(loadfile(ROOT .. "/Options/LayoutCopy.lua"))("ClassicUIForever", ns)
assert(loadfile(ROOT .. "/Options/BandHandBack.lua"))("ClassicUIForever", ns)
ns.sessionEnding = false
local function Press()
    ns.ReloadForLayout()
    ns.sessionEnding = false
end
Check(ns.PinBandBars == nil and type(ns.UnpinBandBars) == "function", "the hand-back is the core's, the pinning is not here")

-- The layout of ours: every bar the band placed goes back.
active = "ClassicUI Forever"
ns.db = { barPins = { ["ClassicUI Forever"] = { MainActionBar = PIN } } }
local main, right = Bar("MainActionBar", 1, PIN), Bar("MultiBarRight", 4, MOVED)
Press()
Check(reloads == 1, "the press reloads")
Check(main.default and right.default, "our layout: the band's bars back to the game's default")
Check(ns.db.bandHandedBack == true and ns.db.barPins["ClassicUI Forever"] == nil and saves == 1, "handed back once, saved")
resets = {}
main.default = false
Press()
Check(#resets == 0, "a later press leaves the bars to the player")

-- A player's own layout up: only a bar at a pin of ours goes back; one the player moved stays.
active = "Mine"
saves, resets = 0, {}
ns.db = { barPins = { Mine = { MainActionBar = PIN } } }
main, right = Bar("MainActionBar", 1, PIN), Bar("MultiBarRight", 4, MOVED)
Press()
Check(main.default and not right.default, "a player's layout: our pin back, the player's move kept")
Check(ns.db.bandHandedBack == true, "and marked handed back")

-- The login offer (ns.OfferBandHandBack): with the module off in the game's list no press of ours is due, so a popup
-- asks for one, once. Its button is the same reload press.
local offer = StaticPopupDialogs.FCUI_BAND_HANDBACK
Check(type(offer) == "table" and type(offer.OnAccept) == "function" and offer.button1 ~= nil and offer.button2 ~= nil,
    "the popup is made, with its two buttons")
active = "ClassicUI Forever"
ns.db = { barPins = { ["ClassicUI Forever"] = { MainActionBar = PIN } } }
main, right = Bar("MainActionBar", 1, PIN), Bar("MultiBarRight", 4, MOVED)
reloads, saves, resets = 0, 0, {}
ns.OfferBandHandBack()
Check(#shown == 1 and shown[1] == "FCUI_BAND_HANDBACK", "the module off, pins of ours saved: the popup is shown")
Check(#resets == 0 and reloads == 0, "nothing moves before the button")
ns.OfferBandHandBack()
Check(#shown == 1, "asked once: the next login shows nothing")
offer.OnAccept()
ns.sessionEnding = false
Check(reloads == 1 and main.default and right.default and ns.db.bandHandedBack == true, "the button: the bars go back, then the reload")
-- Later with nothing to hand back, or the module running: no popup; the band's return clears the mark.
shown = {}
ns.db = { barPins = {} }
ns.OfferBandHandBack()
ns.db = { bandHandedBack = true, barPins = { Mine = { MainActionBar = PIN } } }
ns.OfferBandHandBack()
Check(#shown == 0, "no pins of ours, or already handed back: no popup")
ns.ModuleKeyOff = function() return false end
ns.db = { bandHandBackAsked = true, barPins = { Mine = { MainActionBar = PIN } } }
ns.OfferBandHandBack()
Check(#shown == 0 and ns.db.bandHandBackAsked == nil, "the module running: no popup, and the mark is cleared for a later turn-off")

if failed > 0 then
    print(string.format("band hand-back: %d failed", failed))
    os.exit(1)
end
print("band hand-back: ok")
