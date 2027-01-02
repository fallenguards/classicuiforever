-- Offline test under Lua 5.4 for Hide last names on one frame (party, target or focus): the real Units/LastNames.lua on
-- the real Core/Util.lua and Core/Setters.lua. The chosen frame's names lose the last name after each write of the
-- game's, every other name and every game setting stays, and a choice going off gives back only what it shortened.
-- Run from the addon root (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
function issecretvalue(v) return v == SECRET end

-- Who stands in each unit: { full name, is a player }.
local units = {}
function UnitExists(unit) return units[unit] ~= nil end
function UnitIsPlayer(unit) return units[unit] ~= nil and units[unit][2] end
-- As the game gives names: a player's first and last name apart, a creature's name whole.
function UnitName(unit)
    local who = units[unit]
    if not who then return nil end
    if not who[2] then return who[1] end
    local firstName, lastName = who[1]:match("^(%S+)%s+(.+)$")
    return firstName or who[1], lastName
end
function UnitIsUnit(a, b) return units[a] ~= nil and units[a] == units[b] end
local showOwn = true
C_PlayerInfo = { ShouldDisplaySurname = function() return showOwn end }
function GetTime() return 0 end
function InCombatLockdown() return false end
local cvarWrites = 0
local cvars = { UnitSurnameOwn = "1" }
C_Console = { GetAllCommands = function() return { { command = "UnitSurnameOwn" } } end }
C_CVar = { GetCVar = function(name) return cvars[name] end, SetCVar = function() end }

-- A name text: what shows, and how often anything but the game wrote it.
local function Text()
    local t = { ours = 0, holder = {} }
    function t:GetText() return self.value end
    function t:SetText(v) self.value = v self.ours = self.ours + 1 end
    function t:GetParent() return self.holder end
    return t
end
local function UnitFrame() return { TargetFrameContent = { TargetFrameContentMain = { Name = Text() } }, totFrame = { Name = Text() } } end
TargetFrame, FocusFrame, PlayerName = UnitFrame(), UnitFrame(), Text()
local targetName = TargetFrame.TargetFrameContent.TargetFrameContentMain.Name
local focusName = FocusFrame.TargetFrameContent.TargetFrameContentMain.Name
local party = {}
PartyFrame = { PartyMemberFramePool = {
    GetNumActive = function() return #party end,
    EnumerateActive = function()
        local i = 0
        return function() i = i + 1 return party[i] end
    end } }
local function Member(unit) party[#party + 1] = { Name = Text(), unit = unit } return party[#party] end

local frames, soon, later = {}, {}, {}
function CreateFrame()
    local frame = { events = {} }
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:UnregisterEvent(event) self.events[event] = nil end
    function frame:SetScript(_, fn) self.onEvent = fn end
    frames[#frames + 1] = frame
    return frame
end

local modules = {}
local ns = { db = {}, modules = modules }
for _, file in ipairs({ "Core/Util.lua", "Core/Setters.lua" }) do
    assert(loadfile(ROOT .. "/" .. file))("ClassicUIForever", ns)
end
-- The game's settings and the scheduler stand in here: every settings write is counted, every pass is run by hand.
function ns.RegisterModule(key, spec) modules[key] = spec end
function ns.GetCVar(name) return cvars[name] end
function ns.SetCVar(name, value) cvars[name] = tostring(value) cvarWrites = cvarWrites + 1 end
function ns.TurnCVarBackOn() end
function ns.DbTable(key) ns.db[key] = ns.db[key] or {} end
ns.Sched = { Attach = function() end, OnVisible = function() end,
    Soon = function(_, fn) soon[#soon + 1] = fn end, NextFrame = function(_, fn) soon[#soon + 1] = fn end,
    AfterPerFrame = function(_, _, fn) later[#later + 1] = fn end }
assert(loadfile(ROOT .. "/Units/LastNames.lua"))("ClassicUIForever", ns)

-- The game writes every name in full, its event goes out, and the passes owed this frame and the next run.
local function Passes(list)
    local run = { table.unpack(list) }
    for i = #list, 1, -1 do list[i] = nil end
    for _, fn in ipairs(run) do fn() end
end
local function GameWrites(event)
    local function Write(text, unit)
        local who = units[unit]
        text.value = who and who[1] or nil
    end
    Write(targetName, "target")
    Write(focusName, "focus")
    Write(PlayerName, "player")
    for _, frame in ipairs(party) do Write(frame.Name, frame.unit) end
    for _, frame in ipairs(frames) do
        if frame.events[event] and frame.onEvent then frame.onEvent(frame, event) end
    end
    Passes(soon)
end

units.player = { "Fallen Guard", true }
units.target = { "Mira Stonewell", true }
units.focus = { "Orin Vale", true }
units.party1 = { "Tessa Brightwater", true }
local first = Member("party1")

local partyChoice, targetChoice, toggle = modules.hideLastNamesParty, modules.hideLastNamesTarget, modules.hideLastNames
Check(partyChoice ~= nil and targetChoice ~= nil and modules.hideLastNamesFocus ~= nil, "party, target and focus each have a choice")
if not (partyChoice and targetChoice) then os.exit(1) end

-- Party alone.
GameWrites("GROUP_ROSTER_UPDATE")
partyChoice.apply()
Check(first.Name.value == "Tessa", "party chosen: the party name shows the first name (" .. tostring(first.Name.value) .. ")")
Check(targetName.value == "Mira Stonewell" and focusName.value == "Orin Vale", "  target and focus keep their last names")
Check(PlayerName.value == "Fallen Guard" and PlayerName.ours == 0, "  your own name is never written")
Check(cvarWrites == 0 and cvars.UnitSurnameOwn == "1", "  no game setting is written")

GameWrites("GROUP_ROSTER_UPDATE")
Check(first.Name.value == "Tessa", "the game rewrites the names: the party name is short again")
Check(targetName.ours == 0 and focusName.ours == 0, "  and target and focus were never written by us")

-- A member whose frame the game makes a moment after the roster event.
units.party2 = { "Bram Oakshade", true }
local second = Member("party2")
second.Name.value = "Bram Oakshade"
Passes(later)
Check(second.Name.value == "Bram", "a party frame made after the event is trimmed on the later pass")

-- Target too: players only, and never a name the game keeps from addons.
targetChoice.apply()
Check(targetName.value == "Mira" and focusName.value == "Orin Vale", "target chosen as well: target short, focus whole")
units.target = { "Defias Pillager", false }
GameWrites("PLAYER_TARGET_CHANGED")
Check(targetName.value == "Defias Pillager", "a creature's two-word name on the target frame is left whole")
units.target = { "Mira Stonewell", true }
GameWrites("PLAYER_TARGET_CHANGED")
local before = targetName.ours
targetName.value = SECRET
for _, frame in ipairs(frames) do
    if frame.events.PLAYER_TARGET_CHANGED and frame.onEvent then frame.onEvent(frame, "PLAYER_TARGET_CHANGED") end
end
Passes(soon)
Check(targetName.value == SECRET and targetName.ours == before, "a name the game keeps from addons is not touched")

-- The choice going off gives back what it shortened, and nothing else.
GameWrites("PLAYER_TARGET_CHANGED")
Check(targetName.value == "Mira", "target short again once its name can be read")
targetChoice.restore()
Check(targetName.value == "Mira Stonewell", "target choice off: its last name is back")
Check(first.Name.value == "Tessa", "  and the party stays short")
targetChoice.apply()
targetName.value = "Someone Else"
targetChoice.restore()
Check(targetName.value == "Someone Else", "a name the game has written since is left as it stands")

-- With the toggle: it takes every frame and the game's settings; going off, a chosen frame stays short.
GameWrites("PLAYER_TARGET_CHANGED")
ns.db.hideLastNames = true
toggle.apply()
-- The game answers a changed setting with its event, as it does for the toggle's own write.
for _, frame in ipairs(frames) do
    if frame.events.CVAR_UPDATE and frame.onEvent then frame.onEvent(frame, "CVAR_UPDATE", "UnitSurnameOwn", "0") end
end
Passes(soon)
Check(cvars.UnitSurnameOwn == "0" and targetName.value == "Mira", "Hide last names on: the game's setting off, the target short")
toggle.restore()
Check(cvars.UnitSurnameOwn == "1" and targetName.value == "Mira Stonewell", "Hide last names off: setting and target name back")
Check(first.Name.value == "Tessa", "  the party, still chosen, stays short")

-- Yourself on the target frame: your whole name back, and only your first name while the game hides your own last name.
local mira = units.target
units.target = units.player
GameWrites("PLAYER_TARGET_CHANGED")
targetChoice.apply()
Check(targetName.value == "Fallen", "yourself targeted, target chosen: your first name")
targetChoice.restore()
Check(targetName.value == "Fallen Guard", "  target choice off: your whole name is back")
showOwn = false
targetName.value = "Fallen"
toggle.apply()
toggle.restore()
Check(targetName.value == "Fallen", "  with the game hiding your own last name, Hide last names off writes your first name alone")
showOwn = true
units.target = mira
GameWrites("PLAYER_TARGET_CHANGED")

-- The toggle alone leaves party names to the game's own settings, as before.
partyChoice.restore()
Check(first.Name.value == "Tessa Brightwater", "party choice off: the party's last names are back")
local ours = first.Name.ours
toggle.apply()
GameWrites("GROUP_ROSTER_UPDATE")
Check(first.Name.ours == ours, "Hide last names alone never writes a party name")
toggle.restore()

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("all checks passed")
