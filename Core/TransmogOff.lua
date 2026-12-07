local _, ns = ...

-- Transmog switched off at a transmogrifier (its "enable / disable transmogrification" line). Nothing the client reads
-- follows that switch (2026-12-06: the game's IsTransmogEnabled, 1,779 console settings, auras, each slot's record and
-- tooltip, a model of the character); only the NPC's own line tells, so it is read there and kept per character.

local IsSecret = ns.IsSecret
-- The line offered while transmog is off (enable) and on (disable): by the game's option id where one is known, else by
-- the server's own English. A line met goes to the dev log with its id, to be added here for the other languages.
local ENABLE_IDS, DISABLE_IDS = { [141520] = true }, { [141521] = true }
local ENABLE_WORDS, DISABLE_WORDS = "enable transmogrification", "disable transmogrification"
local EVENTS = { "GOSSIP_SHOW", "GOSSIP_CONFIRM", "GOSSIP_CLOSED" }
local listeners = {}
-- The line in the open window: its option id, the state it told, a pick of it, and the game's confirm box for it.
local line = { id = nil, off = false, picked = false, confirming = false }

local function Guid()
    local guid = UnitGUID("player")
    if IsSecret(guid) or type(guid) ~= "string" then return nil end
    return guid
end

-- True while this character's transmog is known to be switched off (kept with the settings). A character not yet seen
-- at a transmogrifier counts as on. The game's own answer still counts where it does say off.
function ns.TransmogOff()
    local api = _G.C_TransmogOutfitInfo
    if api and api.IsTransmogEnabled then
        local ok, on = pcall(api.IsTransmogEnabled)
        if ok and not IsSecret(on) and on == false then return true end
    end
    local guid, kept = Guid(), ns.db and ns.db.transmogOffChars
    return guid ~= nil and type(kept) == "table" and kept[guid] == true
end

-- fn(off) when the kept answer changes (the spellbook's Transmogrify tab comes and goes with it).
function ns.OnTransmogOff(fn) listeners[#listeners + 1] = fn end

local function Set(off)
    local guid = Guid()
    if not (guid and ns.db) then return end
    local kept = ns.db.transmogOffChars
    if (type(kept) == "table" and kept[guid] == true) == off then return end
    if type(kept) ~= "table" then kept = {} end
    kept[guid] = off or nil
    ns.db.transmogOffChars = kept
    for _, fn in ipairs(listeners) do fn(off) end
end

-- What an option of the open window tells: true, transmog is off (it offers to enable); false, on; nil, another option.
local function Tells(option)
    local id, name = option.gossipOptionID, option.name
    if IsSecret(id) or IsSecret(name) then return nil end
    if id ~= nil and ENABLE_IDS[id] then return true end
    if id ~= nil and DISABLE_IDS[id] then return false end
    if type(name) ~= "string" then return nil end
    local low = name:lower()
    if low:find(ENABLE_WORDS, 1, true) then return true end
    if low:find(DISABLE_WORDS, 1, true) then return false end
    return nil
end

-- An NPC's window opened: a transmogrifier's line says which state the character is in.
local function ReadWindow()
    line.id, line.picked, line.confirming = nil, false, false
    local gossip = _G.C_GossipInfo
    if not (gossip and gossip.GetOptions) then return end
    local ok, options = pcall(gossip.GetOptions)
    if not ok or type(options) ~= "table" then return end
    for _, option in ipairs(options) do
        local off
        if type(option) == "table" then off = Tells(option) end
        if off ~= nil then
            line.id, line.off = option.gossipOptionID, off
            if ns.debugSink then
                ns.Persist(string.format("transmog: the transmogrifier's line \"%s\" has option id %s (transmog now %s)", tostring(option.name),
                    tostring(option.gossipOptionID), off and "off" or "on"))
            end
            Set(off)
            return
        end
    end
end

-- The line picked: the switch is thrown once the game's confirm box is accepted (the pick comes again, confirmed), or
-- at once where the game asks nothing (the window shuts with no box asked for).
local function Picked(id, _, confirmed)
    if line.id == nil or id ~= line.id then return end
    if confirmed then
        Set(not line.off)
        line.id = nil
    else
        line.picked = true
    end
end

ns.EventFrame(EVENTS, function(_, event, id)
    if event == "GOSSIP_SHOW" then
        ReadWindow()
    elseif event == "GOSSIP_CONFIRM" then
        if line.id ~= nil and id == line.id then line.confirming = true end
    elseif line.id ~= nil then
        if line.picked and not line.confirming then Set(not line.off) end
        line.picked = false
        if not line.confirming then line.id = nil end
    end
end)
if _G.C_GossipInfo then ns.HookMethod(_G.C_GossipInfo, "SelectOption", Picked) end
