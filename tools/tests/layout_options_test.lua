-- Offline test under Lua 5.4 for the options kept with the edit mode layout (Options/Toggles.lua layout = true,
-- Core/Profiles.lua, UI/WindowLayouts.lua): what a bar piece's edit mode box sets beside its place, such as Hide on
-- the key ring. They were a profile's, so a key ring hidden under one layout was hidden under every other (the
-- author's report, 2026-12-07). On the update a character's layout starts with its profile's picks.
-- Run from the addon root: lua tools/tests/layout_options_test.lua (CI runs every tools/tests/*_test.lua).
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

------------------------------------------------------------------ the real option table: which keys go with the layout

local Stub
local function Method() return function() return Stub() end end
function Stub(fields) return setmetatable(fields or {}, { __index = Method }) end
local tableNs = Stub({ L = setmetatable({}, { __index = function(_, k) return k end }), options = {}, PACKAGE = false,
    OnForever = function() return true end, KeepPerLayout = false })
assert(loadfile(ROOT .. "/Options/Toggles.lua"))("ClassicUIForever", tableNs)
local marked = {}
for _, entry in ipairs(tableNs.TOGGLES) do
    if entry.layout then marked[entry[1]] = true end
end
for _, key in ipairs({ "hideKeyRing", "keyRingShown", "keyRingWithBags", "hideLatencyBar", "hideGryphonLeft",
    "showGryphonLeft", "hideGryphonRight", "showGryphonRight", "hideMicroArt", "hideBagsArt", "keyRingArtHidden" }) do
    Check(marked[key], key .. " is set in its piece's edit mode box: kept with the layout")
end
-- Sizes and the rest of the page stay a profile's.
for _, key in ipairs({ "classicBar", "bagsTight", "hideMicroButtons", "bagsAboveRow" }) do
    Check(not marked[key], key .. " stays an option of the page, with the profile")
end

------------------------------------------------------------------ a stub client, two layouts, two profiles

local ACCOUNT = 1
Enum = { EditModeLayoutType = { Preset = 0, Account = ACCOUNT, Character = 2 } }
local layouts, active = { { layoutName = "One", layoutType = ACCOUNT }, { layoutName = "Two", layoutType = ACCOUNT } }, 1
EditModeManagerFrame = { GetLayouts = function() return layouts end }
function GetTime() return 0 end
function InCombatLockdown() return false end

local ns, applied, logout
local editing = false
local function NewSession(db, char)
    ns = {
        db = db, EMPTY = {}, TOGGLES = { { "hideKeyRing", layout = true }, { "hideBagsArt", layout = true }, { "microTips" } },
        DB_DEFAULTS = { hideKeyRing = false, hideBagsArt = false, microTips = true },
        L = setmetatable({}, { __index = function(_, k) return k end }),
        DbTable = function(key)
            if type(db[key]) ~= "table" then db[key] = {} end
            return db[key]
        end,
        EditMode = { Live = function() return editing end },
        ActiveLayoutInfo = function() return layouts[active] end,
        EventFrame = function(event, fn) if event == "PLAYER_LOGOUT" then logout = fn end end,
        Sched = { NextFrame = function(_, fn) fn() end },
        PackageMask = function() end, PackageRuns = function() return false end, GetCVar = function() end,
        TogglesChanged = function(keys) applied = keys end,
        windowEdit = { WINDOWS = {}, Places = function() return {} end, Scales = function() return {} end,
            Return = function() end, PlaceAll = function() end, LayHandle = function() end, Refresh = function() end },
    }
    ForeverClassicUICharDB = char
    for key, value in pairs(ns.DB_DEFAULTS) do
        if db[key] == nil then db[key] = value end
    end
    assert(loadfile(ROOT .. "/Core/Profiles.lua"))("ClassicUIForever", ns)
    assert(loadfile(ROOT .. "/UI/WindowLayouts.lua"))("ClassicUIForever", ns)
    -- Options/Toggles.lua's last lines, on the stub table.
    ns.KeepPerLayout(ns.LayoutOptionKeys(), function(changed, keys)
        if changed then ns.TogglesChanged(keys) end
    end, { store = "layoutPicks", first = ns.LayoutPicksStart, worn = ns.LayoutPicksWorn, scope = ns.ProfileName })
    applied = nil
    ns.LoadProfile()
    ns.windowEdit.SyncLayoutSpots()
end
local function Pick(name)
    for i, layout in ipairs(layouts) do
        if layout.layoutName == name then active = i end
    end
    ns.windowEdit.SyncLayoutSpots()
end

-- Before the update: two profiles; Tank hides the key ring, Default does not. The last session was Default's.
local db = { profiles = { Default = {}, Tank = { hideKeyRing = true, microTips = false } }, hideKeyRing = false }
local guard, alt = { profile = "Tank" }, { profile = "Default" }

------------------------------------------------------------------ the update: each character's layout takes its profile's picks

active = 1
NewSession(db, guard)
Check(db.hideKeyRing == true, "the Tank character's first login: its profile's hidden key ring stands")
Check(db.layoutPicks and db.layoutPicks.Tank and db.layoutPicks.Tank["account:One"]
    and db.layoutPicks.Tank["account:One"].hideKeyRing == true, "and is its layout's pick now, under its profile")
Check(db.profileLayoutOld and db.profileLayoutOld.Tank.hideKeyRing == true, "each profile's picks were kept once at the update")
ns.StoreProfile()
Check(db.profiles.Tank.hideKeyRing == nil and db.profiles.Tank.microTips == false,
    "a profile stores the page's options and no longer the layout's")

-- The report: hidden under One, not under Two.
Pick("Two")
Check(db.hideKeyRing == true, "a layout picked for the first time starts with its character's profile's old pick")
db.hideKeyRing = false
Pick("One")
Check(db.hideKeyRing == true and applied and applied[1] == "hideKeyRing", "back on One: its hidden key ring, laid again")
Pick("Two")
Check(db.hideKeyRing == false, "Two keeps its own: shown")

-- Each profile keeps its own picks for a layout: a profile made from the defaults starts every layout shown, and the
-- profile left has its own back.
ns.NewProfile("Other", false)
Check(db.hideKeyRing == false and db.microTips == true, "a new profile from the defaults: its layouts start from the defaults")
Pick("One")
Check(db.hideKeyRing == false, "under the new profile One is its own, shown, though Tank hides it there")
ns.UseProfile("Tank")
Check(db.hideKeyRing == true and applied ~= nil, "back on Tank, on One: Tank's hidden key ring again, laid again")
Pick("Two")
Check(db.hideKeyRing == false, "and Two as Tank left it")
Pick("One")
logout()

-- The other character, on the Default profile, shares layout One with the Tank character: each profile keeps its own
-- pick there (it took the first one's in, and a player's two profiles could no longer differ on a shared layout).
active = 1
NewSession(db, alt)
Check(db.hideKeyRing == false, "a second character on another profile keeps its profile's own pick on a shared layout")
Check(alt.layoutPicksTaken == true, "and its first login is done")
db.hideBagsArt = true
logout()
active = 1
NewSession(db, guard)
Check(db.hideKeyRing == true and db.hideBagsArt == false, "the first character back on that layout: its own picks, none of the other profile's")
logout()
active = 1
NewSession(db, alt)
Check(db.hideKeyRing == false and db.hideBagsArt == true, "and the second character's own are kept too")

-- A character alone on its layout keeps its own profile's pick.
db.layoutPicks = nil
local solo = { profile = "Default" }
db.hideKeyRing = true
active = 2
NewSession(db, solo)
Check(db.hideKeyRing == false, "a character's first login on a layout with no picks: its own profile's, not the last session's")

-- A fresh install has no old picks: what stands is the layout's.
local fresh, newChar = {}, {}
active = 1
NewSession(fresh, newChar)
Check(fresh.hideKeyRing == false and fresh.layoutPicks.Default["account:One"].hideKeyRing == false, "a fresh install: the defaults")

------------------------------------------------------------------ a pick made under one layout stays out of the others

-- The update, one profile, nothing hidden. The key ring is hidden under One BEFORE Two or Three was ever picked: each
-- starts as it showed before the update, shown, not as the layout just left stood (it copied the hidden key ring).
layouts[3] = { layoutName = "Three", layoutType = ACCOUNT }
local one, main = { profiles = { Default = {} }, hideKeyRing = false, hideBagsArt = false }, { profile = "Default" }
active = 1
NewSession(one, main)
one.hideKeyRing = true
Pick("Two")
Check(one.hideKeyRing == false, "hidden under One, then Two picked for the first time: Two shows its key ring")
Check(one.layoutPicks.Default["account:One"].hideKeyRing == true, "One keeps its hidden key ring")
Pick("One")
Check(one.hideKeyRing == true, "back on One: hidden")
-- The same across a login: the next session starts on a layout never picked, with One's values standing.
logout()
active = 3
NewSession(one, main)
Check(one.hideKeyRing == false, "a login on a layout never picked, after a session that hid it under One: shown")
Pick("One")
Check(one.hideKeyRing == true, "and One still hides it")
logout()

-- A profile made since the update has no old picks: a layout never picked starts from the defaults under it.
layouts[4] = { layoutName = "Four", layoutType = ACCOUNT }
active = 1
NewSession(one, main)
ns.NewProfile("Later", false)
one.hideBagsArt = true
Pick("Four")
Check(one.hideBagsArt == false and one.hideKeyRing == false, "under a profile made since: a layout never picked starts from the defaults")
Pick("One")
Check(one.hideBagsArt == true and one.hideKeyRing == false, "and One keeps what was set under this profile")
ns.UseProfile("Default")
Check(one.hideBagsArt == false and one.hideKeyRing == true, "back on the Default profile One has that profile's own")
-- A copied or renamed profile keeps the old picks of the one it came from; a deleted one's go.
local old = { profiles = { Default = {}, Tank = { hideKeyRing = true } }, hideKeyRing = false }
local warrior = { profile = "Tank" }
layouts[5] = { layoutName = "Five", layoutType = ACCOUNT }
active = 1
NewSession(old, warrior)
ns.RenameProfile("Tank", "Shield")
old.hideKeyRing = false
Pick("Five")
Check(old.hideKeyRing == true, "a renamed profile: a layout never picked still starts with its old hidden key ring")
Check(old.layoutPicks.Shield ~= nil and old.layoutPicks.Tank == nil, "a renamed profile's picks for each layout go with it")
ns.NewProfile("Copy", true)
Check(old.profileLayoutOld.Copy and old.profileLayoutOld.Copy.hideKeyRing == true, "a copied profile takes the old picks of its source")
Check(old.hideKeyRing == true and old.layoutPicks.Copy and old.layoutPicks.Copy["account:Five"] ~= nil,
    "and its source's picks for each layout: the layout in use looks the same on the copy")
old.hideKeyRing = false
ns.UseProfile("Shield")
Check(old.hideKeyRing == true, "a change on the copy stays out of its source")
ns.UseProfile("Copy")
ns.DeleteProfile("Copy")
Check(old.profileLayoutOld.Copy == nil and old.profileLayoutOld.Shield ~= nil, "a deleted profile's old picks go, the others stay")
Check(old.layoutPicks.Copy == nil and old.layoutPicks.Shield ~= nil, "and its picks for each layout with them")
layouts[3], layouts[4], layouts[5] = nil, nil, nil

-- A layout renamed in edit mode keeps its picks under every profile; one deleted there loses them under every profile.
local two = { profiles = { Default = {}, Tank = { hideKeyRing = true } }, hideKeyRing = false }
local healer, tank = { profile = "Default" }, { profile = "Tank" }
layouts[1], layouts[2] = { layoutName = "One", layoutType = ACCOUNT }, { layoutName = "Two", layoutType = ACCOUNT }
active = 1
NewSession(two, tank)
logout()
active = 1
NewSession(two, healer)
Check(two.layoutPicks.Tank["account:One"].hideKeyRing == true and two.layoutPicks.Default["account:One"].hideKeyRing == false,
    "two profiles each hold their own picks for layout One")
editing = true
layouts[1] = { layoutName = "Uno", layoutType = ACCOUNT }
ns.windowEdit.SyncLayoutSpots()
Check(two.layoutPicks.Tank["account:Uno"] ~= nil and two.layoutPicks.Tank["account:Uno"].hideKeyRing == true
    and two.layoutPicks.Tank["account:One"] == nil, "a renamed layout's picks follow it under the other profile")
Check(two.layoutPicks.Default["account:Uno"] ~= nil and two.layoutPicks.Default["account:One"] == nil,
    "and under the profile in use")
Pick("Two")
table.remove(layouts, 1)
active = 1
ns.windowEdit.SyncLayoutSpots()
Check(two.layoutPicks.Tank["account:Uno"] == nil and two.layoutPicks.Default["account:Uno"] == nil,
    "a deleted layout's picks go under every profile")
editing = false
layouts[1], layouts[2] = { layoutName = "One", layoutType = ACCOUNT }, { layoutName = "Two", layoutType = ACCOUNT }

------------------------------------------------------------------ the page's buttons leave the layouts' picks alone

-- Default toggles (Options/EraScale.lua ns.ResetToggles), for every page and for one.
local resetNs = Stub({ L = setmetatable({}, { __index = function(_, k) return k end }),
    TOGGLES = { { "hideKeyRing", layout = true }, { "microTips" } },
    DB_DEFAULTS = { hideKeyRing = false, microTips = true }, db = { hideKeyRing = true, microTips = false },
    options = Stub({ TITLE = "ClassicUI Forever" }), PackageRuns = function() return false end })
assert(loadfile(ROOT .. "/Options/EraScale.lua"))("ClassicUIForever", resetNs)
resetNs.ResetToggles(nil)
Check(resetNs.db.microTips == true, "Default toggles puts a page's option back")
Check(resetNs.db.hideKeyRing == true, "and leaves a key ring hidden in its edit mode box hidden")
resetNs.db.microTips = false
resetNs.ResetToggles({ hideKeyRing = true, microTips = true })
Check(resetNs.db.hideKeyRing == true and resetNs.db.microTips == true, "a page's own Reset toggles: the same")

if failed > 0 then
    print("layout_options_test: " .. failed .. " failed")
    os.exit(1)
end
print("layout_options_test: ok")
