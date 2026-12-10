local _, ns = ...

-- The pieces moved in the game's edit mode (the gryphons) keep their place and size per edit mode layout, as the game's
-- own pieces do: a layout picked puts them where it had them, Save writes them into the active one, a preset holds none.
-- db.windowPos and db.windowScale stay the places everything reads; a layout's record is worn into them.

local W = ns.windowEdit
local Places, Scales = W.Places, W.Scales
local PIECES = {}
for _, entry in ipairs(W.WINDOWS) do
    if entry.gameEdit and not entry.global then PIECES[#PIECES + 1] = entry end
end
local EVENTS = { "EDIT_MODE_LAYOUTS_UPDATED", "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_ENTERING_WORLD" }

local current   -- the layout the live places belong to: "account:Name", "char:Name" or "preset:Name"
local known     -- every layout as last seen, in the game's order; nil before the first look
local carry     -- places left unsaved as edit mode shut, for a layout the game makes as it shuts
local carryAt   -- when: a layout made later than CARRY_FOR is no part of that press
local CARRY_FOR = 10

local function IdOf(layout)
    local name = layout and layout.layoutName
    if type(name) ~= "string" then return nil end
    local types = Enum.EditModeLayoutType
    if layout.layoutType == types.Preset then return "preset:" .. name end
    if layout.layoutType == types.Character then return "char:" .. name end
    return "account:" .. name
end

-- An account layout's records are the account's, a character's own layout's that character's; a preset has none.
local function StoreOf(id, make)
    local kind, name = id:match("^(%a+):(.*)$")
    if kind == "char" and ns.char then
        if make and type(ns.char.layoutSpots) ~= "table" then ns.char.layoutSpots = {} end
        return ns.char.layoutSpots, name
    elseif kind == "account" then
        return make and ns.DbTable("layoutSpots") or ns.db.layoutSpots, name
    end
end

local function Get(id)
    local store, name = StoreOf(id)
    local record = type(store) == "table" and store[name]
    return type(record) == "table" and record or nil
end

local function Put(id, record)
    local store, name = StoreOf(id, record ~= nil)
    if type(store) == "table" then store[name] = record end
    return store ~= nil
end

-- What stands now, as a record.
local function Live()
    local record = { pos = {}, scale = {} }
    local places, scales = Places(), Scales()
    for _, entry in ipairs(PIECES) do
        local pos = places[entry.key]
        if pos then record.pos[entry.key] = { pos[1], pos[2] } end
        record.scale[entry.key] = scales[entry.key]
    end
    return record
end

-- A record worn: each piece at its place and size, home and its own size where the record has none (nil: all home).
local function Wear(record)
    local places, scales = Places(), Scales()
    local pos, scale = record and record.pos or ns.EMPTY, record and record.scale or ns.EMPTY
    for _, entry in ipairs(PIECES) do
        local key = entry.key
        local placed, spot = places[key] ~= nil, pos[key]
        local valid = type(spot) == "table" and type(spot[1]) == "number" and type(spot[2]) == "number"
        places[key] = valid and { spot[1], spot[2] } or nil
        scales[key] = type(scale[key]) == "number" and scale[key] or nil
        if placed and not places[key] then W.Return(entry) end
    end
    W.PlaceAll()
    for _, entry in ipairs(PIECES) do W.LayHandle(entry) end
    W.Refresh()
    if W.GameSettled then W.GameSettled() end
end

-- Flat settings kept per layout too, in groups (ns.KeepPerLayout): the classic bar's records of where its pieces stand,
-- and the options set in a piece's edit mode box. They stay what the code reads: a layout picked wears its own, a
-- layout left keeps what stood.
local PLACES = { store = "layoutKept", old = "layoutKeptOld", taken = "layoutKeptTaken" }
local groups = {}
-- onWorn(changed, keys): after a layout's values went in. spec (default: the places): store, the records' name in the
-- settings; old and taken, upgraders' one set for the account; first(), a record for a layout with none, or nil;
-- worn(), after a session's first wear.
function ns.KeepPerLayout(keys, onWorn, spec)
    spec = spec or PLACES
    local group
    for _, g in ipairs(groups) do
        if g.spec == spec then group = g end
    end
    if not group then
        group = { keys = {}, hooks = {}, spec = spec }
        groups[#groups + 1] = group
    end
    for _, key in ipairs(keys) do group.keys[#group.keys + 1] = key end
    group.hooks[#group.hooks + 1] = onWorn
end

local function CopyValue(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, item in pairs(value) do copy[k] = item end
    return copy
end

-- A record's own copy of a set.
local function CopyKept(from)
    local record = {}
    for key, value in pairs(from) do record[key] = CopyValue(value) end
    return record
end

local function SameValue(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, item in pairs(a) do
        if b[k] ~= item then return false end
    end
    for k, item in pairs(b) do
        if a[k] ~= item then return false end
    end
    return true
end

-- A group's root tables: the account's, and this character's for its own layouts.
local function KeptRoots(g, make)
    local key = g.spec.store
    if make and ns.char and type(ns.char[key]) ~= "table" then ns.char[key] = {} end
    return make and ns.DbTable(key) or ns.db[key], ns.char and ns.char[key]
end

-- A preset has its record here too: these settings are kept without the game's Save. A group with a scope (the
-- options: the profile) keeps a set of records under each, so two profiles on one layout each keep their own.
local function KeptStore(g, id, make)
    local kind, name = id:match("^(%a+):(.*)$")
    local account, own = KeptRoots(g, make)
    local root = account
    if kind == "char" then root = own else name = id end
    local scope = g.spec.scope and g.spec.scope()
    if scope == nil or type(root) ~= "table" then return root, name end
    if make and type(root[scope]) ~= "table" then root[scope] = {} end
    return root[scope], name
end

-- Every table of a group that holds records by layout: its roots, or with a scope each scope's under them.
local function KeptTables(g)
    local account, own = KeptRoots(g)
    local tables = { account = {}, char = {} }
    for kind, root in pairs({ account = account, char = own }) do
        if type(root) == "table" then
            if not g.spec.scope then
                tables[kind][1] = root
            else
                for _, under in pairs(root) do
                    if type(under) == "table" then tables[kind][#tables[kind] + 1] = under end
                end
            end
        end
    end
    return tables
end

local function KeptOf(g, id)
    local store, name = KeptStore(g, id)
    local record = type(store) == "table" and store[name]
    return type(record) == "table" and record or nil
end

local function KeptNow(g)
    local record = {}
    for _, key in ipairs(g.keys) do record[key] = CopyValue(ns.db[key]) end
    return record
end

-- record nil: what stands now.
local function KeepStood(g, id, record)
    local store, name = KeptStore(g, id, true)
    if type(store) == "table" then store[name] = record or KeptNow(g) end
end

-- Upgraders from one set for the account: that set, once, into each listed layout without a record (account layouts
-- and presets once, a character's own on its first login), so nothing moves on the update.
local function TakeOldKept(g, ids)
    local old, taken = g.spec.old, g.spec.taken
    if not old then return end
    if ns.db[old] == nil then ns.db[old] = KeptNow(g) end
    local account = not ns.db[taken]
    local open = { account = account, preset = account, char = ns.char ~= nil and not ns.char[taken] }
    for _, id in ipairs(ids) do
        if open[id:match("^(%a+):")] and not KeptOf(g, id) then KeepStood(g, id, CopyKept(ns.db[old])) end
    end
    ns.db[taken] = true
    if ns.char then ns.char[taken] = true end
end

-- The layout's own values into the settings. One with no record starts from the group's first() set (the options: what
-- the layout showed before each kept its own, so a key ring hidden under one layout stays out of a layout picked for
-- the first time after it); a group with none, from what stands.
local function WearKept(g, id)
    local record = KeptOf(g, id)
    if not record then
        local start = g.spec.first and g.spec.first()
        KeepStood(g, id, type(start) == "table" and CopyKept(start) or nil)
        record = KeptOf(g, id) or ns.EMPTY
    end
    local defaults, changed = ns.DB_DEFAULTS or ns.EMPTY, {}
    for _, key in ipairs(g.keys) do
        local value = record[key]
        if value == nil then value = defaults[key] end
        if not SameValue(ns.db[key], value) then
            ns.db[key] = CopyValue(value)
            changed[#changed + 1] = key
        end
    end
    if ns.debugSink then
        ns.Persist(string.format("layout %s: %s worn, %d changed", g.spec.store, id, #changed))
    end
    for _, hook in ipairs(g.hooks) do hook(#changed > 0, changed) end
    if g.spec.worn then g.spec.worn() end
end

local function Layouts()
    local mgr = EditModeManagerFrame
    local list = mgr and mgr.GetLayouts and mgr:GetLayouts()
    if type(list) ~= "table" then return nil end
    local ids = {}
    for i, layout in ipairs(list) do ids[i] = IdOf(layout) or "" end
    return ids
end

local function Has(ids, id)
    for i = 1, #ids do
        if ids[i] == id then return true end
    end
    return false
end

-- A renamed layout keeps its record: the list is as long as before and differs in one spot.
local function Renamed(before, after)
    if not before or #before ~= #after then return nil end
    local from, to
    for i = 1, #after do
        if before[i] ~= after[i] then
            if from then return nil end
            from, to = before[i], after[i]
        end
    end
    return from, to
end

-- Records of layouts the player deleted; only while edit mode is up, where layouts are deleted (at login the game's
-- list may not be whole yet).
local function Prune(ids)
    local stores = { account = ns.db.layoutSpots, char = ns.char and ns.char.layoutSpots }
    for kind, store in pairs(stores) do
        if type(store) == "table" then
            for name in pairs(store) do
                if not Has(ids, kind .. ":" .. name) then store[name] = nil end
            end
        end
    end
    for _, g in ipairs(groups) do
        local tables = KeptTables(g)
        for _, records in ipairs(tables.account) do
            for id in pairs(records) do
                if not Has(ids, id) then records[id] = nil end
            end
        end
        for _, records in ipairs(tables.char) do
            for name in pairs(records) do
                if not Has(ids, "char:" .. name) then records[name] = nil end
            end
        end
    end
end

-- A renamed layout's records under its new name, in every scope of the group.
local function RenameKept(g, from, to)
    local kind, was = from:match("^(%a+):(.*)$")
    local now = to:match("^%a+:(.*)$")
    for _, records in ipairs(KeptTables(g)[kind == "char" and "char" or "account"]) do
        local old, new = kind == "char" and was or from, kind == "char" and now or to
        if type(records[old]) == "table" then records[new], records[old] = records[old], nil end
    end
end

local function CopyRecord(record)
    local copy = { pos = {}, scale = {} }
    for key, spot in pairs(record.pos or ns.EMPTY) do copy.pos[key] = { spot[1], spot[2] } end
    for key, size in pairs(record.scale or ns.EMPTY) do copy.scale[key] = size end
    return copy
end

-- Upgraders from before records per layout: the one old place, once, into each listed layout without a record of its
-- own (account layouts once, a character's own on its first login); never a preset, never a fallback after.
local function TakeOldPlaces(ids)
    local old = ns.db.layoutSpotsOld
    if type(old) ~= "table" then return end
    local open = { account = not ns.db.layoutSpotsTaken, char = ns.char ~= nil and not ns.char.layoutSpotsTaken }
    for _, id in ipairs(ids) do
        if open[id:match("^(%a+):")] and not Get(id) then
            Put(id, CopyRecord(old))
            if ns.debugSink then ns.Persist("layout spots: " .. id .. " takes the old places") end
        end
    end
    ns.db.layoutSpotsTaken = true
    if ns.char then ns.char.layoutSpotsTaken = true end
end

-- The active layout changed, or the game's list did: the pieces wear the active layout's record, home with none, as
-- the game's own pieces stand. A preset is always home: it cannot be saved, so a place worn there could never go.
local function Sync()
    if not ns.db then return end
    local id = IdOf(ns.ActiveLayoutInfo())
    local ids = id and Layouts()
    if not ids then return end
    local editing = ns.EditMode.Live()
    local left = not editing and carry and GetTime() - carryAt <= CARRY_FOR and carry or nil
    -- Layouts are made, renamed and deleted in edit mode only (or as it shuts): at login the list may come in parts.
    if known and editing then
        local from, to = Renamed(known, ids)
        if from then
            Put(to, Get(from))
            Put(from, nil)
            for _, g in ipairs(groups) do RenameKept(g, from, to) end
            if current == from then current = to end
        end
    end
    if known and (editing or left) then
        -- A layout just made (new, a copy, the one Save asks for on a preset) takes what stood as it was made.
        for i = 1, #ids do
            local made = ids[i]
            if made ~= "" and not Has(known, made) then
                for _, g in ipairs(groups) do
                    if not KeptOf(g, made) then KeepStood(g, made) end
                end
                if not Get(made) and Put(made, left or Live()) then
                    carry = nil
                    if ns.debugSink then ns.Persist("layout spots: " .. made .. " made, takes what stood") end
                end
            end
        end
    end
    TakeOldPlaces(ids)
    for _, g in ipairs(groups) do
        TakeOldKept(g, ids)
        if id ~= current then
            if current then KeepStood(g, current) end
            WearKept(g, id)
        end
    end
    if id ~= current then
        local record = Get(id)
        if ns.debugSink then
            ns.Persist(string.format("layout spots: %s worn (%s), was %s", id, record and "its record" or "home",
                tostring(current)))
        end
        Wear(record)
        current = id
    end
    known = ids
    if editing then Prune(ids) end
end

local function QueueSync() ns.Sched.NextFrame("windows.layoutSpots", Sync) end
-- After the game's own listener: it reads the layouts in on the same events.
ns.EventFrame(EVENTS, QueueSync)
W.SyncLayoutSpots = Sync
-- The session's last layout keeps what stood: the next character may log in on another. Not while the addon hands
-- the interface back (it switches layouts and resets the settings in that press).
ns.EventFrame("PLAYER_LOGOUT", function()
    if not current or not ns.db or ns.handingBack then return end
    if ns.BeingTurnedOff and ns.BeingTurnedOff() then return end
    if IdOf(ns.ActiveLayoutInfo()) ~= current then return end
    for _, g in ipairs(groups) do KeepStood(g, current) end
end)

-- A scope about to change (this character switched to another profile): the layout in use keeps what stands under the
-- old one, change() makes the switch, and the layout's record under the new one is worn.
function ns.LayoutScopeChange(change)
    for _, g in ipairs(groups) do
        if g.spec.scope and current then KeepStood(g, current) end
    end
    change()
    for _, g in ipairs(groups) do
        if g.spec.scope and current then WearKept(g, current) end
    end
end

-- A scope renamed (to), copied (to, keep) or gone (no to): its records go with it, the account's and this character's.
function ns.LayoutScopeMoved(from, to, keep)
    for _, g in ipairs(groups) do
        local account, own = KeptRoots(g)
        for _, root in pairs(g.spec.scope and { account = account, char = own } or ns.EMPTY) do
            local records = type(root) == "table" and root[from]
            if type(records) == "table" then
                if to and keep then
                    root[to] = {}
                    for id, record in pairs(records) do root[to][id] = CopyKept(record) end
                elseif to then
                    root[to] = records
                end
                if not keep then root[from] = nil end
            end
        end
    end
end

-- The game's Save pressed: the active layout takes what stands. False on a preset, which the game cannot save: it asks
-- for a new layout, and that one takes the places as it is made.
function W.SaveLayoutSpots()
    local id = IdOf(ns.ActiveLayoutInfo())
    if not (id and Put(id, Live())) then return false end
    current = id
    if ns.debugSink then ns.Persist("layout spots: " .. id .. " saved") end
    return true
end

-- Edit mode shut with a change unsaved (the caller drops it): kept a moment for a layout made in the same press.
function W.LayoutEditLeft() carry, carryAt = Live(), GetTime() end
function W.LayoutEditBegan() carry = nil end

-- A place written outside edit mode (an old place carried over) goes into the active layout; on a preset, which keeps
-- none, the player's layouts without a record take it.
function ns.KeepLayoutSpots()
    if W.SaveLayoutSpots() then return end
    ns.db.layoutSpotsOld, ns.db.layoutSpotsTaken = Live(), nil
    if ns.char then ns.char.layoutSpotsTaken = nil end
end

-- Upgrade to records per layout: the one place each piece had on every layout, for the player's layouts to take.
function ns.KeepPieceSpots()
    local record = Live()
    if next(record.pos) or next(record.scale) then ns.db.layoutSpotsOld = record end
    ns.db.dbVersion = 15
end

-- The classic layout set up (no record yet) or reset (anyway): its pieces at home, never the old places. The
-- player's other layouts keep theirs.
function ns.HomeLayoutSpots(name, anyway)
    local id = "account:" .. name
    if anyway or not Get(id) then Put(id, { pos = {}, scale = {} }) end
end
