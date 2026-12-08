-- Offline test under Lua 5.4 for the settings kept per edit mode layout (UI/WindowLayouts.lua ns.KeepPerLayout): the
-- classic bar's records of where its pieces stand. They were one value for the account, so a micro menu moved or bags
-- dropped on the bar under one layout showed moved under every other (the author's report, 2026-12-07).
-- Run from the addon root: lua tools/tests/layout_kept_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

------------------------------------------------------------------ the stub client and addon

local PRESET, ACCOUNT, CHARACTER = 0, 1, 2
Enum = { EditModeLayoutType = { Preset = PRESET, Account = ACCOUNT, Character = CHARACTER } }
local layouts, active, editing = {}, 1, false
EditModeManagerFrame = { GetLayouts = function() return layouts end }
function GetTime() return 0 end
local function Layout(name, kind) return { layoutName = name, layoutType = kind } end

local ns
local function Table(key)
    if type(ns.db[key]) ~= "table" then ns.db[key] = {} end
    return ns.db[key]
end
local logout
ns = {
    db = { bagsHeld = false, bagsFirst = false, bagsSnapScale = 0 }, char = {}, EMPTY = {},
    DB_DEFAULTS = { bagsHeld = false, bagsFirst = false, bagsSnapScale = 0 },
    DbTable = Table,
    EditMode = { Live = function() return editing end },
    ActiveLayoutInfo = function() return layouts[active] end,
    EventFrame = function(event, fn) if event == "PLAYER_LOGOUT" then logout = fn end end,
    Sched = { NextFrame = function(_, fn) fn() end },
    windowEdit = {
        WINDOWS = { { key = "gryphonLeft", gameEdit = true } },
        Places = function() return Table("windowPos") end,
        Scales = function() return Table("windowScale") end,
        Return = function() end, PlaceAll = function() end, LayHandle = function() end, Refresh = function() end,
    },
}
assert(loadfile(ROOT .. "/UI/WindowLayouts.lua"))("ClassicUIForever", ns)
local Sync = ns.windowEdit.SyncLayoutSpots

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

-- The bar's file names its settings: the real list, read from the file that registers it.
local named, worn = nil, {}
local B = setmetatable({}, { __index = function() return function() end end })
local barNs = setmetatable({ band = B, L = setmetatable({}, { __index = function(_, k) return k end }),
    KeepPerLayout = function(keys) named = keys end }, { __index = function() return function() end end })
pcall(assert(loadfile(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandShape.lua")), "ClassicUIForever", barNs)
Check(type(named) == "table", "the classic bar names the settings it keeps per layout")
local has = {}
for _, key in ipairs(named or {}) do has[key] = true end
for _, key in ipairs({ "microPos", "bagsHeld", "bagsFirst", "bagsSnapScale", "keyRingPos", "latencyPos", "barDragged" }) do
    Check(has[key], key .. " is kept per layout")
end
-- What a profile holds stays a profile's: two characters on one layout keep their own picks.
for _, key in ipairs({ "hideKeyRing", "hideLatencyBar", "microScale", "microWidth", "barScale" }) do
    Check(not has[key], key .. " stays with the profile, not the layout")
end
ns.KeepPerLayout(named or {}, function(changed) worn[#worn + 1] = changed end)

local function Pick(name)
    for i, layout in ipairs(layouts) do
        if layout.layoutName == name then active = i end
    end
    Sync()
end
local function Micro() return ns.db.microPos and (ns.db.microPos.x .. "," .. ns.db.microPos.y) or "on the bar" end

------------------------------------------------------------------ the update: nothing moves

-- Before it: one set for the account, the micro menu moved and the bags held on the bar.
ns.db.microPos = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 500, y = 90 }
ns.db.bagsHeld, ns.db.bagsSnapScale = true, 0.9
layouts = { Layout("Modern", PRESET), Layout("One", ACCOUNT), Layout("Two", ACCOUNT) }
active = 2
Sync()
Check(Micro() == "500,90" and ns.db.bagsHeld == true, "the first load after the update: the layout in use stands as it did")
Check(worn[#worn] == false, "and nothing is laid again for it")
Pick("Two")
Check(Micro() == "500,90" and ns.db.bagsHeld == true, "another layout picked: it starts with what it showed before")
Pick("Modern")
Check(Micro() == "500,90", "a preset too: what it showed before the update")

------------------------------------------------------------------ the report: a move stays with its layout

Pick("Two")
ns.db.microPos = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 900, y = 300 }
ns.db.bagsHeld = false
Pick("One")
Check(Micro() == "500,90", "the micro menu moved under Two is not moved under One (" .. Micro() .. ")")
Check(ns.db.bagsHeld == true, "the bags taken off the bar under Two are still held on it under One")
Check(worn[#worn] == true, "the bar is laid again as the layout's own values go in")
Pick("Two")
Check(Micro() == "900,300" and ns.db.bagsHeld == false, "Two picked again: its own (" .. Micro() .. ")")
ns.db.microPos = nil
Pick("One")
Pick("Two")
Check(Micro() == "on the bar", "a micro menu put back on the bar under Two stays there under Two")
Pick("One")
Check(Micro() == "500,90", "and One keeps its own")

-- A record is a copy: a later change to the live table is not a change to the layout left.
ns.db.microPos.x = 777
Pick("Two")
Pick("One")
Check(Micro() == "777,90", "the live place when One was left is what One gets back")
ns.db.layoutKept["account:Two"].microPos = nil
Check(Micro() == "777,90", "the settings hold their own copy")

------------------------------------------------------------------ layouts made, renamed, deleted

editing = true
table.insert(layouts, Layout("Copy", ACCOUNT))
Sync()
Check(ns.db.layoutKept["account:Copy"] and ns.db.layoutKept["account:Copy"].microPos.x == 777, "a layout made takes what stood as it was made")
layouts[4] = Layout("Named", ACCOUNT)
Sync()
Check(ns.db.layoutKept["account:Named"] ~= nil and ns.db.layoutKept["account:Copy"] == nil, "a renamed layout keeps its record")
table.remove(layouts, 4)
Sync()
Check(ns.db.layoutKept["account:Named"] == nil and ns.db.layoutKept["preset:Modern"] ~= nil, "a deleted layout's record goes; a preset's stays")
editing = false

------------------------------------------------------------------ another character, its own layout

-- This character logs out on One; the next logs in on Two, with a layout of its own beside it.
Pick("One")
ns.db.microPos = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 111, y = 222 }
logout()
Check(ns.db.layoutKept["account:One"].microPos.x == 111, "at logout the layout in use keeps what stood")
ns.char = {}
table.insert(layouts, Layout("Solo", CHARACTER))
package.loaded.again = nil
ns.KeepPerLayout = nil
assert(loadfile(ROOT .. "/UI/WindowLayouts.lua"))("ClassicUIForever", ns)
ns.KeepPerLayout(named or {}, function(changed) worn[#worn + 1] = changed end)
Sync = ns.windowEdit.SyncLayoutSpots
Pick("Two")
Check(Micro() == "on the bar", "the next character, on Two: Two's own, not what the last one left under One (" .. Micro() .. ")")
Pick("Solo")
Check(Micro() == "500,90", "a layout first seen now takes the account's values from before the update (" .. Micro() .. ")")
ns.db.microPos = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 5, y = 6 }
Pick("One")
Check(ns.char.layoutKept and ns.char.layoutKept.Solo and ns.char.layoutKept.Solo.microPos.x == 5, "a character layout's record is the character's")
Check(ns.db.layoutKept["char:Solo"] == nil and Micro() == "111,222", "not the account's; One has its own back")

-- A layout that turns up later with no record (made outside edit mode) takes what stands, never the old set.
table.insert(layouts, Layout("Late", ACCOUNT))
Pick("Late")
Check(Micro() == "111,222", "a layout first seen after the update takes what stands (" .. Micro() .. ")")

-- The addon handing the interface back at logout resets the settings in that press: no layout takes that.
ns.db.microPos = nil
ns.handingBack = true
logout()
Check(ns.db.layoutKept["account:Late"].microPos ~= nil, "a hand-back at logout writes nothing into the layout")
ns.handingBack = nil
-- A layout switched in the logout press, before the switch was read: the layout left takes nothing either.
active = 2
logout()
Check(ns.db.layoutKept["account:Late"].microPos ~= nil and ns.db.layoutKept["account:One"].microPos ~= nil,
    "a logout on another layout than the one read writes nothing")

if failed > 0 then
    print("layout_kept_test: " .. failed .. " failed")
    os.exit(1)
end
print("layout_kept_test: ok")
