-- Offline test under Lua 5.4 for the dressing room tried on at the auction house (#360): the game opens its Appearance
-- List as its setting (showCustomSetDetails) says, and with the list there was no room beside the auction house, so the
-- game closed the auction house. Ours holds the setting off while the auction house is up and gives the player's back
-- as it closes or at logout; a list the player turns on there stays theirs; nothing is written at load.
-- The real Modules/ClassicUIForever_Windows/DressUpAuction.lua runs with the real ns.SetCVar and ns.WriteCVar
-- (Core/Settings.lua) on a stub game.
-- Run from the addon root: lua tools/tests/dressup_auction_list_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local FILE = ROOT .. "/Modules/ClassicUIForever_Windows/DressUpAuction.lua"

-- The game: its saved settings, the auction house, the dressing room's list rule.
local store, writes = {}, 0
local inCombat = false
C_CVar = {
    GetCVar = function(name) return store[name] end,
    SetCVar = function(name, value)
        writes = writes + 1
        store[name] = tostring(value)
        return true
    end,
}
InCombatLockdown = function() return inCombat end
local auction = { shown = false }
function auction:IsShown() return self.shown end
AuctionHouseFrame = auction

local handlers, toggles = {}, {}
local db = { dressUpAuctionNoList = true }
local dressed = true
local ns = {
    db = db,
    GetCVar = function(name) return C_CVar.GetCVar(name) end,
    ModuleInForce = function(key) return key == "panelDressUp" and dressed end,
    EventFrame = function(events, fn)
        for _, event in ipairs(events) do handlers[event] = fn end
    end,
    OnToggle = function(fn) toggles[#toggles + 1] = fn end,
}
assert(loadfile(ROOT .. "/Core/Settings.lua"))("ClassicUIForever", ns)
assert(loadfile(FILE))("ClassicUIForever", ns)
Check(handlers.AUCTION_HOUSE_SHOW and handlers.AUCTION_HOUSE_CLOSED and handlers.PLAYER_LOGOUT and #toggles == 1,
    "the hold listens for the auction house, logout and its setting")

local function Fire(event)
    if event == "AUCTION_HOUSE_SHOW" then auction.shown = true end
    if event == "AUCTION_HOUSE_CLOSED" then auction.shown = false end
    handlers[event](nil, event)
end
local function Toggle(key, value)
    db[key] = value
    for _, fn in ipairs(toggles) do fn(key) end
end
-- The game's DressUpFrame_Show: the list as the setting says; with it the room does not fit and the auction house goes.
local function TryOn()
    local list = store.showCustomSetDetails == "1"
    if list and auction.shown then Fire("AUCTION_HOUSE_CLOSED") end
    return list
end
local function ListButton()
    store.showCustomSetDetails = store.showCustomSetDetails == "1" and "0" or "1"
end
local function Reset(list)
    store.showCustomSetDetails = list and "1" or "0"
    db.cvarWas = nil
    auction.shown = false
end

-- The reporter's case: the list left open, an item tried on at the auction house.
Reset(true)
Fire("AUCTION_HOUSE_SHOW")
local list = TryOn()
Check(not list and auction.shown, "list left open: tried on at the auction house, the room opens without it and the auction house stays")
Fire("AUCTION_HOUSE_CLOSED")
Check(store.showCustomSetDetails == "1" and (db.cvarWas or {}).showCustomSetDetails == nil,
    "the auction house closed: the player's open list is back and our copy let go")
Check(TryOn(), "away from the auction house the room opens with the list again")

-- The list turned on there with its button: the player's pick, kept.
Reset(true)
Fire("AUCTION_HOUSE_SHOW")
ListButton()
Fire("AUCTION_HOUSE_CLOSED")
Check(store.showCustomSetDetails == "1" and (db.cvarWas or {}).showCustomSetDetails == nil,
    "a list turned on at the auction house stays on after it closes")

-- A list the player keeps shut: nothing written, nothing kept.
Reset(false)
writes = 0
Fire("AUCTION_HOUSE_SHOW")
Fire("AUCTION_HOUSE_CLOSED")
Check(writes == 0 and store.showCustomSetDetails == "0" and db.cvarWas == nil, "a shut list: no write at all")

-- Logged out at the auction house: given back at logout.
Reset(true)
Fire("AUCTION_HOUSE_SHOW")
handlers.PLAYER_LOGOUT(nil, "PLAYER_LOGOUT")
Check(store.showCustomSetDetails == "1", "logged out at the auction house: the open list is back for the next login")

-- The setting off: the game's own way.
Reset(true)
db.dressUpAuctionNoList = false
Fire("AUCTION_HOUSE_SHOW")
Check(TryOn() == true and not auction.shown, "setting off: the list opens and the game closes the auction house, as before")
db.dressUpAuctionNoList = true

-- Ticked off or on at the auction house: given back or held at once.
Reset(true)
Fire("AUCTION_HOUSE_SHOW")
Toggle("dressUpAuctionNoList", false)
Check(store.showCustomSetDetails == "1", "unticked at the auction house: the list setting is back at once")
Toggle("dressUpAuctionNoList", true)
Check(store.showCustomSetDetails == "0", "ticked again there: held off again")
Fire("AUCTION_HOUSE_CLOSED")

-- Our dressing room off (the window frames' row): the game's own.
Reset(true)
dressed = false
Fire("AUCTION_HOUSE_SHOW")
Check(store.showCustomSetDetails == "1", "our dressing room off: nothing held")
dressed = true

-- In a fight the write is refused (ns.SetCVar): nothing held, nothing kept.
Reset(true)
inCombat = true
Fire("AUCTION_HOUSE_SHOW")
Check(store.showCustomSetDetails == "1" and db.cvarWas == nil, "in a fight: no write, no copy")
inCombat = false

-- A session that ended at the auction house without a logout: nothing written at load; the next close gives it back.
Reset(false)
db.cvarWas = { showCustomSetDetails = "1" }
writes = 0
assert(loadfile(FILE))("ClassicUIForever", ns)
Check(writes == 0, "loaded with a copy left over: no write at load")
Fire("AUCTION_HOUSE_SHOW")
Fire("AUCTION_HOUSE_CLOSED")
Check(store.showCustomSetDetails == "1" and db.cvarWas.showCustomSetDetails == nil,
    "the left-over copy goes back as the next auction house closes")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("dressup_auction_list_test: ok")
