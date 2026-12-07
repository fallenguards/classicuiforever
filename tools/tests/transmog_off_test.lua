-- Offline test under Lua 5.4 for telling that transmog is switched off at a transmogrifier (Core/TransmogOff.lua).
-- Nothing the client reads follows that switch: the game's IsTransmogEnabled stayed true with it off, the equipped
-- items' "Transmogrified to" tooltip line came with enabling but stayed after disabling, and a model of the character,
-- 1,779 console settings and the auras did not move (the author's client, 2026-12-06). The transmogrifier's own line
-- ("I'd like to enable / disable transmogrification.") is the one place it shows: read there, kept per character.
-- The whole real file is loaded on a stub client.
-- Run from the addon root: lua tools/tests/transmog_off_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

------------------------------------------------------------------ the stub client and addon

local SECRET = {}
local guid = "Player-1-00000001"
function UnitGUID() return guid end
local enabled = true
C_TransmogOutfitInfo = { IsTransmogEnabled = function() return enabled end }

-- The open NPC window's options, and the game's own pick call (hooked by the file).
local options = {}
C_GossipInfo = { GetOptions = function() return options end, SelectOption = function() end }
local CHANGE = { name = "I'd like to change the appearance of my equipment.", gossipOptionID = 11 }
local ENABLE = { name = "I'd like to enable transmogrification.", gossipOptionID = 141520 }
local DISABLE = { name = "I'd like to disable transmogrification.", gossipOptionID = 22 }

local handler, events, hook, logged = nil, {}, nil, {}
local ns = {
    db = {},
    debugSink = true,
    Persist = function(line) logged[#logged + 1] = line end,
    IsSecret = function(v) return v == SECRET end,
    EventFrame = function(list, fn)
        for _, e in ipairs(list) do events[e] = true end
        handler = fn
    end,
    HookMethod = function(tbl, method, fn)
        if tbl == C_GossipInfo and method == "SelectOption" then hook = fn end
        return true
    end,
}
assert(loadfile(ROOT .. "/Core/TransmogOff.lua"))("ClassicUIForever", ns)

local heard = {}
ns.OnTransmogOff(function(off) heard[#heard + 1] = off end)
local function Open(...)
    options = { ... }
    handler(nil, "GOSSIP_SHOW")
end
-- The player's click on an option, as the game's window calls it; then the game's confirm box and its Accept.
local function Pick(option) hook(option.gossipOptionID) end
local function AskConfirm(option) handler(nil, "GOSSIP_CONFIRM", option.gossipOptionID) end
local function Accept(option) hook(option.gossipOptionID, "", true) end
local function Shut() handler(nil, "GOSSIP_CLOSED") end

Check(hook ~= nil, "the game's own pick call is listened to")
Check(events.GOSSIP_SHOW and events.GOSSIP_CONFIRM and events.GOSSIP_CLOSED, "an NPC's window opening, its confirm box and its shutting are heard")

------------------------------------------------------------------ read at the transmogrifier

Check(ns.TransmogOff() == false, "a character never seen at a transmogrifier counts as on")

Open(CHANGE, ENABLE)
Check(ns.TransmogOff() == true, "the transmogrifier offers to enable: transmog is off (the author's snip)")
Check(#heard == 1 and heard[1] == true, "those who listen are told")
Check(ns.db.transmogOffChars[guid] == true, "kept for this character")
Check(#logged == 1 and logged[1]:find("option id 141520", 1, true) ~= nil, "the line and its id go to the dev log")
Shut()
Check(ns.TransmogOff() == true and #heard == 1, "the window shut with nothing picked: nothing changes")

Open(CHANGE, DISABLE)
Check(ns.TransmogOff() == false and heard[2] == false, "the transmogrifier offers to disable: transmog is on")
Check(ns.db.transmogOffChars[guid] == nil, "and the character is no longer kept as off")
Open(CHANGE, DISABLE)
Check(#heard == 2, "seen again in the same state: nobody told twice")

-- Another NPC's window says nothing either way.
Open({ name = "Tell me about transmogrification.", gossipOptionID = 5 }, { name = "Train me.", gossipOptionID = 6 })
Check(ns.TransmogOff() == false and #heard == 2, "a window with neither line changes nothing")

------------------------------------------------------------------ the switch thrown

-- With the game's confirm box: the state turns at Accept, not at the click.
Open(CHANGE, DISABLE)
Pick(DISABLE)
Check(ns.TransmogOff() == false, "the line clicked: not yet, the game asks first")
AskConfirm(DISABLE)
Check(ns.TransmogOff() == false, "its confirm box up: not yet")
Accept(DISABLE)
Check(ns.TransmogOff() == true and heard[3] == true, "accepted: off, and told")
Shut()
Check(ns.TransmogOff() == true and #heard == 3, "the window shutting after it changes nothing more")

-- The box refused: the window shuts with the pick turned down.
Open(CHANGE, ENABLE)
Pick(ENABLE)
AskConfirm(ENABLE)
Shut()
Check(ns.TransmogOff() == true and #heard == 3, "the confirm box refused: still off")

-- A client where the game asks nothing: the window shuts on the pick, and that is the switch.
Open(CHANGE, ENABLE)
Pick(ENABLE)
Shut()
Check(ns.TransmogOff() == false and heard[4] == false, "picked with no confirm box asked: on once the window shuts")

-- Another option picked at the transmogrifier, or the same id confirmed with no window read, is no switch.
Open(CHANGE, DISABLE)
Pick(CHANGE)
Shut()
Check(ns.TransmogOff() == false and #heard == 4, "the appearance option picked: no switch")
Accept(DISABLE)
Check(ns.TransmogOff() == false and #heard == 4, "a confirmed pick with no line read in an open window: no switch")

------------------------------------------------------------------ per character, and what cannot be read

Open(CHANGE, ENABLE)
Check(ns.TransmogOff() == true, "this character off again")
local first = guid
guid = "Player-1-00000002"
Check(ns.TransmogOff() == false, "another character, never seen at a transmogrifier: on")
Open(CHANGE, ENABLE)
Check(ns.TransmogOff() == true and ns.db.transmogOffChars[first] == true and ns.db.transmogOffChars[guid] == true, "each character kept on its own")
guid = SECRET
Check(ns.TransmogOff() == false, "the character's id held back: counts as on")
Open(CHANGE, DISABLE)
Check(ns.db.transmogOffChars[first] == true, "and nothing is written for nobody")
guid = first

-- The line known by its id alone (another language's client) and by the server's English alone.
ns.db.transmogOffChars = nil
Open({ name = "Ich möchte die Transmogrifikation aktivieren.", gossipOptionID = 141520 })
Check(ns.TransmogOff() == true, "the enable line in another language, known by its id: off")
Open({ name = "Ich möchte die Transmogrifikation deaktivieren.", gossipOptionID = 141521 })
Check(ns.TransmogOff() == false, "the disable line in another language, known by its id: on")
Open({ name = "Ich möchte die Transmogrifikation aktivieren.", gossipOptionID = 141520 })
Check(ns.TransmogOff() == true, "and off again by the enable line's id")
Open({ name = "I'd like to DISABLE Transmogrification.", gossipOptionID = 987 })
Check(ns.TransmogOff() == false, "the disable line by the server's English, whatever its id: on")
Open({ name = SECRET, gossipOptionID = 141520 })
Check(ns.TransmogOff() == false, "an option the game holds back tells nothing")

-- The game's own answer still counts where it does say off; and missing pieces break nothing.
enabled = false
Check(ns.TransmogOff() == true, "the game's own answer false: off")
enabled = SECRET
Check(ns.TransmogOff() == false, "its answer held back: the kept answer alone")
enabled = true
local keptDb = ns.db
ns.db = nil
Check(ns.TransmogOff() == false, "the settings not loaded yet: on")
Open(CHANGE, ENABLE)
ns.db = keptDb
Check(ns.TransmogOff() == false, "and nothing was kept without them")
local api = C_TransmogOutfitInfo
C_TransmogOutfitInfo = nil
Open(CHANGE, ENABLE)
Check(ns.TransmogOff() == true, "a client without the outfit calls still reads the transmogrifier's line")
C_TransmogOutfitInfo = api
options = nil
handler(nil, "GOSSIP_SHOW")
Check(ns.TransmogOff() == true, "a window with no option list: nothing changes, no error")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("transmog_off_test: all checks passed")
