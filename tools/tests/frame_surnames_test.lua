-- lua tools/tests/frame_surnames_test.lua
-- luacheck: std lua54
local root = arg[0]:match("^(.*[/\\])tools[/\\]tests[/\\]") or "./"
local callbacks, pending, pool, secret = {}, {}, {}, {}
local function noop() end
local function label(s)
    return { value = s, GetText = function(self) return self.value end,
        SetText = function(self, value) self.value = value end, GetParent = noop, IsVisible = function() return true end }
end
local function host(text)
    return { TargetFrameContent = { TargetFrameContentMain = { Name = text } }, totFrame = { Name = label("Other Name") } }
end
local names = { party1 = "超级 派大星", party2 = "Single", target = "Red Sky", focus = "Blue Cloud", player = "My Name" }
local players = { party1 = true, party2 = true, target = true, focus = true, player = true }
local identities, raw = {}, {}
local party, other, target, focus = label(names.party1), label(names.party2), label(names.target), label(names.focus)
local member = { Name = party, unit = "party1" }
pool[member], pool[{ Name = other, unit = "party2" }] = true, true
local env = setmetatable({
    StaticPopupDialogs = {}, GetBuildInfo = function() return nil, nil, nil, 16001 end,
    TargetFrame = host(target), FocusFrame = host(focus), PlayerName = label(names.player), unpack = table.unpack,
    PartyFrame = { PartyMemberFramePool = { EnumerateActive = function() return pairs(pool) end } },
    UnitIsPlayer = function(unit) return players[unit] end, UnitExists = function(unit) return names[unit] ~= nil end,
    UnitName = function(unit) return names[unit] end, UnitIsUnit = function(a, b) return names[a] == names[b] end,
    UnitGUID = function(unit) return identities[unit] or unit end,
    UnitNameUnmodified = function(unit) return raw[unit] end,
    InCombatLockdown = function() return false end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    CreateFrame = function() return { RegisterEvent = noop, UnregisterEvent = noop, SetScript = noop } end,
    C_PlayerInfo = { ShouldDisplaySurname = function() return false end },
}, { __index = _G })
env._G = env
local db = { unitFrameParty = true, unitFrameTarget = true, unitFrameFocus = true, hideLastNames = false }
local function queue(key, fn) pending[key] = fn end
local selfNames, delayed, visible
local ns = { db = db, IsSecret = function(value) return value == secret end,
    L = {}, RegisterEvents = noop, PackageRuns = function() return true end, WriteHeldCVars = noop,
    SetCVar = function() error("a frame choice must not change the game's settings") end,
    Path = function(node, ...)
        for _, key in ipairs({ ... }) do node = node and node[key] end
        return node
    end,
    Sched = { Soon = queue, NextFrame = queue, OnVisible = function(_, _, fn) visible = fn end,
        AfterPerFrame = function(_, _, fn) delayed = fn end,
        Attach = function(_, spec) if spec.name == "names.self" then selfNames = spec.fn end end },
    EventFrame = function(events, callback, a, b)
        callbacks[#callbacks + 1] = { events, callback, a, b }
    end }
local function fire(event, unit)
    for _, entry in ipairs(callbacks) do
        if not entry[3] or entry[3] == unit or entry[4] == unit then
            for _, name in ipairs(entry[1]) do if name == event then entry[2](nil, event, unit) end end
        end
    end
    for key, fn in pairs(pending) do pending[key] = nil fn() end
end
assert(loadfile(root .. "Core/Core.lua", "t", env))("ClassicUIForever", ns)
assert(loadfile(root .. "Core/Modules.lua", "t", env))("ClassicUIForever", ns)
assert(env.ForeverClassicUI_AttachModule("ClassicUIForever_UnitFrames", ns))
assert(loadfile(root .. "Units/LastNames.lua", "t", env))("ClassicUIForever", ns)
ns.ready = true
function ns.SafeCall(fn, ...) fn(...) return true end
local function toggle(key, on)
    db[key] = on
    ns.ApplyChanged({ key })
end
toggle("hidePartySurnames", true)
assert(party.value == "超级" and other.value == "Single" and target.value == names.target and focus.value == names.focus)
toggle("hideTargetSurname", true)
assert(target.value == "Red" and focus.value == names.focus)
toggle("hideFocusSurname", true)
assert(focus.value == "Blue" and env.TargetFrame.totFrame.Name.value == "Other Name" and env.PlayerName.value == names.player)
toggle("hideTargetSurname", false)
assert(target.value == names.target and focus.value == "Blue" and party.value == "超级")
names.party1, party.value = "新 队友", "新 队友"
fire("GROUP_ROSTER_UPDATE")
assert(party.value == "新")
names.party3 = "Late Member"
players.party3 = true
local late = { Name = label(names.party3), unit = "party3" }
pool[late] = true
delayed()
assert(late.Name.value == "Late", "a member allocated after the roster event")
focus.value = names.focus
visible(true)
fire("draw")
assert(focus.value == "Blue", "the client rewrites the name on show")
players.party1, party.value = false, "Vehicle Name"
fire("UNIT_ENTERED_VEHICLE", "party1")
assert(party.value == "Vehicle Name")
toggle("hidePartySurnames", false)
assert(party.value == "Vehicle Name", "never restore a former occupant")
assert(late.Name.value == names.party3, "give back the full name")
players.focus, focus.value = false, "City Guard"
fire("PLAYER_FOCUS_CHANGED")
assert(focus.value == "City Guard", "NPCs keep their full name")
players.focus, focus.value = secret, "Secret Name"
fire("UNIT_NAME_UPDATE", "focus")
assert(focus.value == "Secret Name")
players.focus, focus.value = true, secret
fire("UNIT_NAME_UPDATE", "focus")
assert(focus.value == secret)
names.focus, focus.value = "New Person", "New Person"
fire("UNIT_NAME_UPDATE", "focus")
assert(focus.value == "New")
names.focus = "New Occupant"
toggle("hideFocusSurname", false)
assert(focus.value == "New Occupant", "restore only the current occupant")
toggle("hideTargetSurname", true)
names.target, target.value = names.player, names.player
fire("PLAYER_TARGET_CHANGED")
selfNames()
assert(target.value == "My", "the self-target name repair respects the frame choice")
toggle("hideLastNames", true)
toggle("hideTargetSurname", false)
assert(target.value == "My", "the global setting still owns the name")
toggle("hideFocusSurname", true)
toggle("hideLastNames", false)
assert(target.value == names.player and focus.value == "New", "global handback keeps the local choice")
toggle("hideFocusSurname", false)
assert(focus.value == names.focus)
for _, row in ipairs({
    { "hidePartySurnames", "party1", party }, { "hideTargetSurname", "target", target },
    { "hideFocusSurname", "focus", focus },
}) do
    local key, unit, frame = row[1], row[2], row[3]
    players[unit], names[unit], frame.value = true, "无聊杀杀妖", "无聊杀杀妖 西风"
    toggle(key, true)
    assert(frame.value == "无聊杀杀妖")
    toggle(key, false)
    assert(frame.value == "无聊杀杀妖 西风", "restore the exact label even when UnitName only has a given name: " .. key)
    toggle(key, true)
    names[unit] = secret
    toggle(key, false)
    assert(frame.value == "无聊杀杀妖", "wait for a readable identity")
    names[unit] = "无聊杀杀妖 西风"
    fire("UNIT_NAME_UPDATE", unit)
    assert(frame.value == names[unit], "last unchecked choice must still retry a deferred restore")
end
toggle("hidePartySurnames", true)
identities.party1, names.party1 = "another", "无聊杀杀妖"
toggle("hidePartySurnames", false)
assert(party.value == "无聊杀杀妖", "never give an old surname to a new party member with the same first name")
toggle("hideFocusSurname", true)
identities.focus, names.focus, raw.focus = "someone-else", "无聊杀杀妖", "无聊杀杀妖 东风"
toggle("hideFocusSurname", false)
assert(focus.value == raw.focus, "the new occupant's unmodified full name takes priority")
env.UNKNOWNOBJECT = "Unknown"
names.target, target.value = "Red Sky", "Red Sky"
toggle("hideTargetSurname", true)
names.target = env.UNKNOWNOBJECT
toggle("hideTargetSurname", false)
names.target = "Red Sky"
fire("UNIT_NAME_UPDATE", "target")
assert(target.value == "Red Sky", "an unknown name must not finish a pending restore")

identities.target, names.target, target.value = secret, "Indigo", "Indigo Sky"
toggle("hideTargetSurname", true)
toggle("hideTargetSurname", false)
assert(target.value == "Indigo", "never use the saved surname without a readable identity")
identities.target, names.target = "current", "Indigo Moon"
fire("UNIT_NAME_UPDATE", "target")
assert(target.value == "Indigo Moon", "restore the current full name once it can be read")

names.party1, party.value = "First Party", "First Party"
names.focus, focus.value = "Blue Cloud", "Blue Cloud"
toggle("hidePartySurnames", true)
toggle("hideTargetSurname", true)
toggle("hideFocusSurname", true)
assert(party.value == "First" and target.value == "Indigo" and focus.value == "Blue")
ns.ModuleHandBack("UnitFrames")
assert(party.value == names.party1 and target.value == names.target and focus.value == names.focus)
names.target, target.value = "New Target", "New Target"
fire("PLAYER_TARGET_CHANGED")
assert(target.value == names.target, "a disabled module must leave new names alone")
env.C_AddOns = { EnableAddOn = noop, DisableAddOn = noop, GetAddOnEnableState = function() return 2 end }
assert(ns.SwitchModule("UnitFrames", true))
assert(party.value == "First" and target.value == "New" and focus.value == "Blue", "restore the saved choices")
print("per-frame secondary names: ok")
