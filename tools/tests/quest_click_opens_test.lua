-- Offline test under Lua 5.4: what a click on a quest's name in a tracker opens (Modules/ClassicUIForever_Windows/
-- QuestLog.lua; #349, #347). Another addon's tracker opened the map for some quests and our log for others: it picks
-- the quest and asks the client for its map, a route our log did not take over, while the game's own tracker and
-- callers of the game's open-at-quest function landed in our log. Every route opens alike now: our log, or the map
-- with Quest clicks open the map. A click in our own Era watch opened nothing with our log off: it opens the map.
-- Run from the addon root: lua tools/tests/quest_click_opens_test.lua (CI runs every tools/tests/*_test.lua).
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

-- The client: a hook runs after its function; the map opens when the client is asked for it, through the game's own
-- global, as its WORLD_MAP_OPEN handler does.
function hooksecurefunc(owner, name, hook)
    if type(owner) == "string" then owner, name, hook = _G, owner, name end
    local original = owner[name]
    owner[name] = function(...)
        local results = table.pack(original(...))
        hook(...)
        return table.unpack(results, 1, results.n)
    end
end
local now, combat = 100, false
function GetTime() return now end
function InCombatLockdown() return combat end
function IsModifiedClick() return false end
function GetBindingKey() end
function ClearOverrideBindings() end
local mapShown, mapAt, selected = false, nil, nil
local focused
WorldMapFrame = { IsShown = function() return mapShown end, SetFocusedQuestID = function(_, questID) focused = questID end }
-- The next frame's work, run by the test.
local nextFrame = {}
local function RunNextFrame()
    local fns = nextFrame
    nextFrame = {}
    for _, fn in pairs(fns) do fn() end
end
function OpenWorldMap(mapID) mapShown, mapAt = true, mapID end
function QuestMapFrame_OpenToQuestDetails(questID)
    selected = questID
    mapShown = true
end
C_QuestLog = { SetSelectedQuest = function(questID) selected = questID end }
C_Map = { OpenWorldMap = function(mapID) OpenWorldMap(mapID) end, GetBestMapForUnit = function() return 1429 end }
function GetQuestUiMapID(questID) return questID == 77 and 0 or 1436 end
local frameStub = setmetatable({}, { __index = function() return function() end end })
function CreateFrame() return frameStub end
UIParent = frameStub
QuestObjectiveTracker = { OnBlockHeaderClick = function() mapShown = true end }
CampaignQuestObjectiveTracker = nil
QuestLogMicroButton = nil

local logAt, said = nil, 0
local modules = {}
local ns = setmetatable({
    db = { questClickMap = false },
    QL = { Frame = function() end },
    -- The combined map's own quest list (the World Map module) is not loaded here.
    QuestMapList = false,
    Sched = { NextFrame = function(key, fn) nextFrame[key] = fn end },
    ShowQuestLog = function(questID) logAt = questID end,
    HideQuestLog = function() logAt = nil end,
    HidePanel = function(frame) if frame == WorldMapFrame then mapShown = false end end,
    SayNotInCombat = function() said = said + 1 end,
    HookGlobal = function(name, fn)
        if type(_G[name]) ~= "function" then return false end
        hooksecurefunc(name, fn)
        return true
    end,
    HookMethod = function(owner, name, fn) hooksecurefunc(owner, name, fn) end,
    RegisterModule = function(key, spec) modules[key] = spec end,
    WindowMicro = function() return function() end end,
    OnGameSpellsRoom = function() end,
    EventFrame = function() end,
    CloseWithGameMenu = function() end,
    KeyProxy = function(name) return name end,
    L = setmetatable({}, { __index = function(_, key) return key end }),
}, { __index = function(_, key)
    if type(key) == "string" and key:match("^%u") then return function() end end
end })
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/QuestLog.lua"))("ClassicUIForever", ns)
local QL = ns.QL
Check(type(modules.questLog) == "table" and type(ns.OpenQuest) == "function", "the quest log's module and ns.OpenQuest are there")
modules.questLog.init()
modules.questLog.apply()

local function Reset()
    mapShown, mapAt, selected, logAt = false, nil, nil, nil
    now = now + 10
end
-- The routes a tracker opens a quest by.
local function OtherTracker(questID, mapID)
    C_QuestLog.SetSelectedQuest(questID)
    C_Map.OpenWorldMap(mapID)
end
local function Opened() return (logAt and "our log at " .. logAt or "no log") .. ", the map " .. (mapShown and "up" or "down") end

------------------------------------------------------------------ the default: every route opens our log

Reset()
OtherTracker(31, 1436)
Check(logAt == 31 and not mapShown, "another tracker picking a quest and asking for its map: our log at the quest, no map (" .. Opened() .. ")")
Reset()
QuestMapFrame_OpenToQuestDetails(32)
Check(logAt == 32 and not mapShown, "the game's open-at-quest function: our log, no map (" .. Opened() .. ")")
Reset()
QuestObjectiveTracker:OnBlockHeaderClick({ id = 33 }, "LeftButton")
Check(logAt == 33 and not mapShown, "the game's own tracker header: our log, no map (" .. Opened() .. ")")
Reset()
ns.OpenQuest(34)
Check(logAt == 34 and not mapShown, "a quest's name in our own watch: our log (" .. Opened() .. ")")

-- A map opened for anything else stays a map.
Reset()
C_Map.OpenWorldMap(1436)
Check(logAt == nil and mapShown, "a map asked for with no quest picked stays up, no log (" .. Opened() .. ")")
Reset()
C_QuestLog.SetSelectedQuest(35)
now = now + 5
C_Map.OpenWorldMap(1436)
Check(logAt == nil and mapShown, "a quest picked long before a map was asked for: the map stays (" .. Opened() .. ")")
Reset()
OtherTracker(36, 1436)
C_Map.OpenWorldMap(1436)
Check(mapShown, "the map asked for again right after our log opened is a map (our log's own pick is no tracker's)")

------------------------------------------------------------------ Quest clicks open the map: every route is left to the map

ns.db.questClickMap = true
Reset()
OtherTracker(41, 1436)
Check(logAt == nil and mapShown, "with the option, another tracker's route: the map stays, no log (" .. Opened() .. ")")
Reset()
QuestMapFrame_OpenToQuestDetails(42)
Check(logAt == nil and mapShown, "with the option, the game's open-at-quest function: the map (" .. Opened() .. ")")
Reset()
QuestObjectiveTracker:OnBlockHeaderClick({ id = 43 }, "LeftButton")
Check(logAt == nil and mapShown, "with the option, the game's own tracker header: the map (" .. Opened() .. ")")
Reset()
ns.OpenQuest(44)
Check(logAt == nil and mapShown and selected == 44 and mapAt == 1436,
    "with the option, a quest's name in our own watch: the quest picked and its map asked of the client (" .. Opened() .. ")")
RunNextFrame()
-- A player's report (#347): the game's tracker leaves the quest lit on the map; our watch only opened its zone.
Check(focused == 44, "with the option, a frame on: the quest lit on the map, as the game's tracker leaves it ("
    .. tostring(focused) .. ")")
local taken
ns.QuestMapList = { Take = function(questID) taken = questID return true end }
Reset()
ns.OpenQuest(46)
RunNextFrame()
Check(taken == 46 and focused == 46, "the combined map up: the quest picked in its own list and lit on the map")
ns.QuestMapList = false
Reset()
mapShown = false
focused = nil
OpenWorldMap = function() end
ns.OpenQuest(47)
for _ = 1, 12 do RunNextFrame() end
Check(focused == nil, "a map that never shows lights nothing, and the waiting ends")
OpenWorldMap = function(mapID) mapShown, mapAt = true, mapID end
Reset()
ns.OpenQuest(77)
Check(mapShown and mapAt == 1429, "a quest with no map of its own: the map of where the player stands (" .. tostring(mapAt) .. ")")
Reset()
combat = true
ns.OpenQuest(45)
combat = false
Check(not mapShown and said == 1, "in a fight the map is not asked for, and the player is told")

------------------------------------------------------------------ our log off: a click in our watch opens the map (#347)

ns.db.questClickMap = false
modules.questLog.restore()
Check(QL.active == false, "the quest log's module is off")
Reset()
ns.OpenQuest(51)
Check(logAt == nil and mapShown and selected == 51, "our log off: a quest's name in our own watch opens the map, where it opened nothing (" .. Opened() .. ")")
Reset()
OtherTracker(52, 1436)
Check(logAt == nil and mapShown, "our log off: another tracker's map stays (" .. Opened() .. ")")

if failed > 0 then
    print("quest click opens: " .. failed .. " failed")
    os.exit(1)
end
print("quest click opens: ok")
