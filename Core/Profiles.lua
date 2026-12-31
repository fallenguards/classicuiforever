local _, ns = ...
local L = ns.L

-- Named profiles: the look settings (every toggle, bar and micro scale, bag columns) kept by name and picked per
-- character. ns.db stays the one flat table the code reads: a switch stores it into the old profile and fills it from the
-- new. Band places, layout state, hand-back records and the once-only repairs stay account-wide.

local DEFAULT = "Default"
local NAME_MAX = 32
local EXTRA = { "themeColor", "themeDarkness", "barScale", "microScale", "microWidth", "oneBagColumns", "keyTextSize", "plateNameSize",
    "swingColorMain", "swingColorOff", "swingColorRanged", "swingBorder", "meterBackground", "prdGap", "meterHeader", "unitNameSize", "partyNameSize", "partyValueSize", "thickEnemyColor", "unitBarTexture", "meterArtPan",
    "meterPanPreview", "statPaneLeft", "statPaneRight", "statListOrder", "statListFolded", "minimapButtonPicks", "minimapCollectorKeep",
    "fadeBar1", "fadeBar2", "fadeBar3", "fadeBar4", "fadeBar5", "fadeBar6", "fadeBar7", "fadeBar8", "fadeStance", "fadePet",
    "fadeLinkBar1", "fadeLinkBar2", "fadeLinkBar3", "fadeLinkBar4", "fadeLinkBar5", "fadeLinkBar6", "fadeLinkBar7",
    "fadeLinkBar8", "fadeLinkStance", "fadeLinkPet" }
-- The English text picks (read before the profile loads): account-wide.
-- platesOneSize mirrors two game settings the game keeps per character: a profile would write them on every one.
local SKIP = { englishSettings = true, englishNews = true, englishMessages = true,
    englishWindows = true, platesOneSize = true }
ns.PROFILE_DEFAULT = DEFAULT

-- layoutKeys: the options set in a piece's edit mode box (entry.layout), kept with the edit mode layout instead.
local keys, layoutKeys
local function Keys()
    if keys then return keys end
    keys, layoutKeys = {}, {}
    for _, entry in ipairs(ns.TOGGLES) do
        if entry.layout then
            layoutKeys[#layoutKeys + 1] = entry[1]
        elseif not SKIP[entry[1]] then
            keys[#keys + 1] = entry[1]
        end
    end
    for i = 1, #EXTRA do keys[#keys + 1] = EXTRA[i] end
    return keys
end
ns.ProfileKeys = Keys
function ns.LayoutOptionKeys()
    Keys()
    return layoutKeys
end

-- Those options were a profile's until they went to the layouts: each profile's picks, kept once at the update
-- (profileLayoutOld), are what its characters' layouts start with. nil for a profile made since.
local NO_PICKS = {}
local function PicksFrom(old)
    local picks, defaults = {}, ns.DB_DEFAULTS
    for _, k in ipairs(ns.LayoutOptionKeys()) do
        local v = old[k]
        if v == nil then v = defaults[k] end
        picks[k] = v
    end
    return picks
end
local function OldLayoutPicks(name)
    local old = type(ns.db.profileLayoutOld) == "table" and ns.db.profileLayoutOld[name]
    return type(old) == "table" and PicksFrom(old) or nil
end

-- This character's first login since the update: its profile's picks, to stand until its layout is read. After, nil.
function ns.FirstLayoutPicks()
    if not ns.char or ns.char.layoutPicksTaken then return nil end
    return OldLayoutPicks(ns.char.profile)
end
function ns.LayoutPicksWorn()
    if ns.char then ns.char.layoutPicksTaken = true end
end
-- A layout worn with no picks of its own starts from what it showed before the layouts kept them: this character's
-- profile's old picks, the defaults under a profile made since. Never the picks of the layout just left, or a key
-- ring hidden under one layout would be hidden under every layout picked for the first time after it.
function ns.LayoutPicksStart()
    return OldLayoutPicks(ns.char and ns.char.profile) or PicksFrom(NO_PICKS)
end
-- A profile renamed, copied or deleted: its old picks go with it.
local function MoveOldPicks(from, to, keep)
    -- Each layout's picks under the profile too (UI/WindowLayouts.lua keeps them by profile).
    if ns.LayoutScopeMoved then ns.LayoutScopeMoved(from, to, keep) end
    local old = ns.db.profileLayoutOld
    if type(old) ~= "table" then return end
    if to then old[to] = old[from] end
    if not keep then old[from] = nil end
end

-- A table setting (the addon buttons' picks) goes in and out as a copy, so no two profiles share one; empty is none.
local function Copy(v)
    if type(v) ~= "table" then return v end
    if next(v) == nil then return nil end
    local copy = {}
    for k, item in pairs(v) do copy[k] = item end
    return copy
end

-- Only what differs from the defaults is kept.
local function Snapshot()
    local db, defaults, shot = ns.db, ns.DB_DEFAULTS, {}
    for _, k in ipairs(Keys()) do
        local v = db[k]
        if v ~= nil and v ~= defaults[k] then shot[k] = Copy(v) end
    end
    return shot
end

-- Fills ns.db from a profile; returns the keys whose value changed.
local function Fill(shot)
    local db, defaults, changed = ns.db, ns.DB_DEFAULTS, {}
    for _, k in ipairs(Keys()) do
        local v = shot[k]
        if v == nil then v = defaults[k] end
        if db[k] ~= v then
            db[k] = Copy(v)
            changed[#changed + 1] = k
        end
    end
    ns.PackageMask(db)
    return changed
end

local function List() return ns.db.profiles end

function ns.ProfileName()
    return ns.char and ns.char.profile or DEFAULT
end

-- Into the character's profile: at logout and before any switch.
function ns.StoreProfile()
    local list = ns.db and List()
    if list and ns.char and list[ns.char.profile] then list[ns.char.profile] = Snapshot() end
end

-- A change in the game's own bag menu or settings goes into the profile in use: One Bag mirrors Combined Bags.
local oneBagWatch
local function OneBagChanged(_, _, name)
    if name ~= "combinedBags" or not ns.db or not ns.PackageRuns("oneBag") then return end
    ns.db.oneBag = tostring(ns.GetCVar("combinedBags")) == "1"
    if ns.RefreshOptionsWindow then ns.RefreshOptionsWindow() end
end

-- ADDON_LOADED: the first run keeps the current settings as Default; a renamed profile is followed. True when the
-- profiles were made just now (nothing in them was picked yet).
function ns.LoadProfile()
    ForeverClassicUICharDB = ForeverClassicUICharDB or {}
    local char = ForeverClassicUICharDB
    ns.char = char
    local db = ns.db
    local made = type(db.profiles) ~= "table"
    if made then db.profiles = { [DEFAULT] = Snapshot() } end
    local list = db.profiles
    -- A damaged entry is dropped, not filled in (settings outlive sessions; one bad value erred every login).
    for name, shot in pairs(list) do
        if type(name) ~= "string" or type(shot) ~= "table" then list[name] = nil end
    end
    list[DEFAULT] = list[DEFAULT] or {}
    if db.profileMoved ~= nil and type(db.profileMoved) ~= "table" then db.profileMoved = nil end
    local name, moved = char.profile, db.profileMoved
    for _ = 1, 10 do
        if name == nil or list[name] or type(moved) ~= "table" or not moved[name] then break end
        name = moved[name]
    end
    if name == nil or not list[name] then name = DEFAULT end
    -- A renamed profile followed: this character's own layouts' picks under its old name go with it.
    if char.profile and char.profile ~= name and name ~= DEFAULT and ns.LayoutScopeMoved then
        ns.LayoutScopeMoved(char.profile, name)
    end
    char.profile = name
    -- Once, before a store drops them: what each profile held of the options now kept with the layouts.
    if db.profileLayoutOld == nil then
        db.profileLayoutOld = {}
        for profile, shot in pairs(list) do
            local old = {}
            for _, k in ipairs(ns.LayoutOptionKeys()) do old[k] = shot[k] end
            db.profileLayoutOld[profile] = old
        end
    end
    Fill(list[name])
    -- This character's first login since: its profile's picks stand until its layout is read.
    local first = ns.FirstLayoutPicks()
    if first then
        for k, v in pairs(first) do db[k] = v end
    end
    oneBagWatch = oneBagWatch or ns.EventFrame("CVAR_UPDATE", OneBagChanged)
    return made
end

-- One Bag is the game's Combined Bags, which the game keeps once per account: the value to write at a load so this
-- character has its profile's pick, or nil. Profiles made this load take the game's setting as their first pick; a
-- package without our bags never touches it.
function ns.ProfileOneBagWant(made)
    if not ns.PackageRuns("oneBag") then return nil end
    local combined = ns.GetCVar("combinedBags")
    if made then
        if combined ~= nil then ns.db.oneBag = tostring(combined) == "1" end
        ns.StoreProfile()
        return nil
    end
    if combined == nil or (tostring(combined) == "1") == (ns.db.oneBag == true) then return nil end
    return ns.db.oneBag == true and "1" or "0"
end

-- Default first, the rest by name.
function ns.ProfileNames()
    local names = {}
    for name in pairs(List()) do
        if name ~= DEFAULT then names[#names + 1] = name end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    table.insert(names, 1, DEFAULT)
    return names
end

-- A trimmed name, or nil and why not.
function ns.CheckProfileName(text, except)
    local name = type(text) == "string" and text:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if name == "" then return nil, L["CORE_TYPE_A_NAME"] end
    if #name > NAME_MAX then return nil, string.format(L["CORE_NAMES_AT_MOST_N_LETTERS"], NAME_MAX) end
    for other in pairs(List()) do
        if other ~= except and other:lower() == name:lower() then return nil, "A profile has that name already." end
    end
    return name
end

function ns.UseProfile(name)
    local list = List()
    if not list[name] or name == ns.ProfileName() then return end
    ns.StoreProfile()
    -- The layout in use keeps its picks under the profile left and wears its own under this one.
    local function Switch() ns.char.profile = name end
    if ns.LayoutScopeChange then ns.LayoutScopeChange(Switch) else Switch() end
    ns.TogglesChanged(Fill(list[name]), true)
end

-- copy: from the settings in use, else from the defaults. Switches to it.
function ns.NewProfile(text, copy)
    local name, why = ns.CheckProfileName(text)
    if not name then return nil, why end
    List()[name] = copy and Snapshot() or {}
    if copy then MoveOldPicks(ns.ProfileName(), name, true) end
    ns.UseProfile(name)
    return name
end

function ns.RenameProfile(old, text)
    local list = List()
    if old == DEFAULT or not list[old] then return nil, L["CORE_DEFAULT_KEEPS_ITS_NAME"] end
    local name, why = ns.CheckProfileName(text, old)
    if not name then return nil, why end
    list[name], list[old] = list[old], nil
    MoveOldPicks(old, name)
    -- Other characters on it follow at their next login.
    ns.DbTable("profileMoved")
    ns.db.profileMoved[old] = name
    ns.db.profileMoved[name] = nil
    if ns.char.profile == old then ns.char.profile = name end
    if ns.RefreshOptionsWindow then ns.RefreshOptionsWindow() end
    return name
end

-- Characters on it go to Default; the one in use switches there now.
function ns.DeleteProfile(name)
    local list = List()
    if name == DEFAULT or not list[name] then return end
    if ns.char.profile == name then ns.UseProfile(DEFAULT) end
    list[name] = nil
    MoveOldPicks(name)
    if ns.db.profileMoved then ns.db.profileMoved[name] = nil end
    if ns.RefreshOptionsWindow then ns.RefreshOptionsWindow() end
end
