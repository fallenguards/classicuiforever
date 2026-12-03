-- Offline test under Lua 5.4 for Craftsman's Writ markers on the world map (Modules/ClassicUIForever_WorldMap/WorldMapWrits.lua, #326: a writ's text
-- never says where its customer is, so with the map's Quest Objectives filter off a player had to turn the filter on
-- to find one). The row, off by default, keeps the game's quest marker on each writ in the log while the filter is off.
-- The real module runs against a fake map and quest log, the game's own quest-marker rules copied from Forever's
-- QuestDataProvider. Run from the addon root: lua tools/tests/map_writ_markers_test.lua (CI runs every *_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

---------------------------------------------------------------- the game

local ZONE, CONTINENT = 1437, 1415
local MAPS = { [ZONE] = { mapID = ZONE, mapType = 3 }, [CONTINENT] = { mapID = CONTINENT, mapType = 2 } }
local cvars = { questPOI = false }
local onMap = {}        -- mapID -> list of { questID, x, y, isMapIndicatorQuest }
local waypoints = {}    -- questID -> { mapID = { x, y } }
local tracked, focused, combat = nil, nil, false
local complete = {}
local log = { [94250] = { title = "Craftsman's Writ: Ornate Spyglass", index = 3, goals = { { "Ornate Spyglass: 0/1", false } } },
    [94004] = { title = "Craftsman's Writ: Practice Lock", index = 4, goals = {} },
    [26000] = { title = "Wolves", index = 5, goals = {} } }

Enum = { UIMapType = { Cosmic = 0, World = 1, Continent = 2, Zone = 3 } }
MapUtil = { ShouldMapTypeShowQuests = function(t) return t ~= 1 and t ~= 2 and t ~= 0 end }
C_Map = { GetMapInfo = function(id) return MAPS[id] end }
C_SuperTrack = { GetSuperTrackedQuestID = function() return tracked end }
C_QuestLog = {
    GetQuestsOnMap = function(id) return onMap[id] end,
    GetNextWaypointForMap = function(q, id)
        local spot = waypoints[q] and waypoints[q][id]
        if spot then return spot[1], spot[2] end
    end,
    GetTitleForQuestID = function(q) return log[q] and log[q].title end,
    GetLogIndexForQuestID = function(q) return log[q] and log[q].index end,
    GetNextWaypointText = function() return nil end,
}
function QuestMapFrame_GetFocusedQuestID() return focused end
function HaveQuestData(q) return log[q] ~= nil end
function InCombatLockdown() return combat end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function SetQuestTitleLevelAndDifficultyColor(_, title) return title end
function QuestUtils_AddQuestTypeToTooltip() end
NORMAL_FONT_COLOR, QUEST_DASH = {}, "- "
local function ByIndex(index)
    for _, q in pairs(log) do if q.index == index then return q end end
end
function GetNumQuestLeaderBoards(index) return #ByIndex(index).goals end
function GetQuestLogLeaderBoard(i, index)
    local goal = ByIndex(index).goals[i]
    return goal[1], "item", goal[2]
end
POIButtonUtil = { Style = { Waypoint = 1, QuestInProgress = 2, QuestComplete = 3 } }
function POIButtonUtil.GetStyle(q) return complete[q] and 3 or 2 end

GameTooltip = { lines = {} }
function GameTooltip:SetOwner(owner) self.owner, self.lines = owner, {} end
function GameTooltip:SetText(text) self.lines[#self.lines + 1] = text end
function GameTooltip:AddLine(text) self.lines[#self.lines + 1] = text end
function GameTooltip:Show() self.shown = true end

local canvas = { w = 1000, h = 700 }
function canvas:GetWidth() return self.w end
function canvas:GetHeight() return self.h end
function canvas:GetFrameLevel() return 10 end
local map = { mapID = ZONE, pinScale = 1, canvasScale = 2, shown = true, ScrollContainer = { Child = canvas } }
function map:GetMapID() return self.mapID end
function map:GetGlobalPinScale() return self.pinScale end
function map:GetCanvasScale() return self.canvasScale end
function map:IsShown() return self.shown end
function map:GetPinFrameLevelsManager()
    return { GetValidFrameLevel = function(_, kind) return kind == "PIN_FRAME_LEVEL_ACTIVE_QUEST" and 40 or nil end }
end
WorldMapFrame = map

---------------------------------------------------------------- our helpers

local made = {}
local ns = { db = {}, EMPTY = {}, Sched = {} }
function ns.OnForever() return ns.forever ~= false end
function ns.GetCVarBool(name) return cvars[name] end
function ns.NewFrame(kind, _, parent, template)
    local b = { kind = kind, parent = parent, template = template, shown = true, scripts = {} }
    function b:SetQuestID(q) self.questID = q end
    function b:GetQuestID() return self.questID end
    function b:SetStyle(s) self.style = s end
    function b:GetStyle() return self.style end
    function b:SetSelected(on) self.selected = on end
    function b:UpdateButtonStyle() self.styled = self.style end
    function b:EvaluateManagedHighlight() end
    function b:SetScale(s) self.scale = s end
    function b:SetPassThroughButtons(button) self.through = button end
    made[#made + 1] = b
    return b
end
function ns.HookScriptOnce(frame, script, fn) frame.scripts[script] = fn end
function ns.SetShownIf(r, on) r.shown = on and true or false end
function ns.SetLevelIf(r, level) r.level = level end
function ns.SetPointOnce(r, point, rel, relPoint, x, y) r.point = { point, rel, relPoint, x, y } end
local pass
function ns.Sched.OnVisible() end
function ns.Sched.Attach(_, spec) pass = spec.fn end
function ns.AttachWhenLoaded(fn) fn() end
local events = {}
function ns.EventFrame(names, fn)
    for _, name in ipairs(type(names) == "table" and names or { names }) do events[name] = fn end
end
local toggled
function ns.OnToggle(fn) toggled = fn end

local logged = {}
function ns.Persist(line) logged[#logged + 1] = line end
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_WorldMap/WorldMapWrits.lua"))("ClassicUIForever", ns)

local function Shown()
    local list = {}
    for _, m in ipairs(made) do
        if m.shown then list[#list + 1] = m end
    end
    table.sort(list, function(a, b) return a.questID < b.questID end)
    return list
end
local function Fire(event, ...) events[event](nil, event, ...) end

---------------------------------------------------------------- off by default

local defaults = assert(io.open(ROOT .. "/Core/Defaults.lua")):read("a")
Check(defaults:find("\n    mapWritMarkers = false,\n", 1, true) ~= nil, "the row is off by default")
onMap[ZONE] = { { questID = 94250, x = 0.4, y = 0.6 }, { questID = 26000, x = 0.5, y = 0.5 },
    { questID = 94004, x = 0.2, y = 0.3 } }
pass()
Check(#Shown() == 0, "row off, filter off: no marker of ours (the player's own choice stands)")

---------------------------------------------------------------- on, filter off

ns.db.mapWritMarkers = true
toggled("mapWritMarkers")
local shown = Shown()
Check(#shown == 2 and shown[1].questID == 94004 and shown[2].questID == 94250, "row on, filter off: each writ on the map gets a marker, other quests none")
local m = shown[2]
Check(m.template == "POIButtonTemplate" and m.parent == canvas, "the game's own quest button, on the map's canvas")
Check(m.point and m.point[1] == "CENTER" and m.point[3] == "TOPLEFT" and math.abs(m.point[4] - 1000 * 0.4 / 0.5) < 1e-9
    and math.abs(m.point[5] + 700 * 0.6 / 0.5) < 1e-9 and m.scale == 0.5, "placed as the game's pin: its middle on the quest's spot, a pin's scale")
Check(m.style == 2 and m.styled == 2 and m.selected == false, "styled as the game styles an unfinished quest")
Check(m.level and m.level > 40, "at the game's quest marker level")
Check(m.through == "RightButton", "a right click goes through to the map (it zooms out)")

complete[94250] = true
Fire("QUEST_LOG_UPDATE")
pass()
Check(Shown()[2].style == 3, "the writ done: the marker turns to the game's finished style")

map.canvasScale = 4
pass()
m = Shown()[2]
Check(m.scale == 0.25 and math.abs(m.point[4] - 1000 * 0.4 / 0.25) < 1e-9, "the map zoomed: laid again at the new scale")

---------------------------------------------------------------- the game draws its own

cvars.questPOI = true
Fire("CVAR_UPDATE", "questPOI")
pass()
Check(#Shown() == 0, "filter on: ours stand down, the game draws the writs itself")
cvars.questPOI = nil
pass()
Check(#Shown() == 0, "filter unreadable: none of ours")
cvars.questPOI = false
Fire("CVAR_UPDATE", "questPOI")
pass()
Check(#Shown() == 2, "filter off again: the writs' markers back")
ns.forever = false
pass()
Check(#Shown() == 0, "retail: none (no writs there)")
ns.forever = nil

---------------------------------------------------------------- the game's own rules

focused = 26000
pass()
Check(#Shown() == 0, "another quest focused on the map: no writ marker, as the game's")
focused = 94250
pass()
shown = Shown()
Check(#shown == 1 and shown[1].questID == 94250, "the writ focused: only it")
focused = nil
map.mapID = CONTINENT
onMap[CONTINENT] = { { questID = 94250, x = 0.6, y = 0.4 } }
pass()
Check(#Shown() == 0, "continent map: no writ marker unless tracked, as the game's")
tracked = 94250
Fire("SUPER_TRACKING_CHANGED")
pass()
shown = Shown()
Check(#shown == 1 and shown[1].questID == 94250 and shown[1].selected == true, "the tracked writ on the continent map, marked selected")
map.mapID = ZONE
onMap[ZONE] = {}
waypoints[94250] = { [ZONE] = { 0.9, 0.1 } }
pass()
shown = Shown()
Check(#shown == 1 and shown[1].style == 1, "the tracked writ's customer elsewhere: the game's waypoint marker on this map")

---------------------------------------------------------------- hover

onMap[ZONE] = { { questID = 94250, x = 0.4, y = 0.6 } }
waypoints[94250], tracked, complete[94250] = nil, nil, nil
Fire("QUEST_LOG_UPDATE")
pass()
m = Shown()[1]
m.scripts.OnEnter(m)
Check(GameTooltip.owner == m and GameTooltip.lines[1] == "Craftsman's Writ: Ornate Spyglass"
    and GameTooltip.lines[2] == "- Ornate Spyglass: 0/1" and GameTooltip.shown, "hover: the quest's title and what is left, as the game's marker")

---------------------------------------------------------------- which quests are writs

local EDGES = { 94004, 94211, 94212, 94300, 94360, 94361 }
onMap[ZONE] = {}
for i, id in ipairs(EDGES) do
    log[id] = log[id] or { title = "Quest " .. id, index = 10 + i, goals = {} }
    onMap[ZONE][i] = { questID = id, x = i / 10, y = 0.5 }
end
Fire("QUEST_LOG_UPDATE")
pass()
local ids = {}
for _, marker in ipairs(Shown()) do ids[#ids + 1] = marker.questID end
Check(table.concat(ids, " ") == "94004 94212 94300 94360", "writs 94004 and 94212 to 94360 get markers, their neighbors none (" .. table.concat(ids, " ") .. ")")

---------------------------------------------------------------- made in a fight, the dev log

combat = true
onMap[ZONE][#onMap[ZONE] + 1] = { questID = 94301, x = 0.7, y = 0.7 }
log[94301] = { title = "Craftsman's Writ: Big Bronze Bomb", index = 30, goals = {} }
Fire("QUEST_LOG_UPDATE")
pass()
local late = made[#made]
Check(late.questID == 94301 and late.shown and late.through == nil, "a marker first made in a fight: shown, its right click not yet passed")
combat = false
map.canvasScale = 3
pass()
Check(late.through == "RightButton", "out of the fight: its right click passed to the map")
local last = logged[#logged] or ""
logged = {}
ns.debugSink = function() end
Fire("QUEST_LOG_UPDATE")
pass()
Check(#logged == 1 and logged[1]:find("map 1437, 7 quests on it, writ markers 94004, 94212, 94300, 94360, 94301", 1, true) ~= nil,
    "the dev log: what the game handed for the map, once (" .. tostring(logged[1] or last) .. ")")
Fire("QUEST_LOG_UPDATE")
pass()
Check(#logged == 1, "the same read again: no second line")
ns.debugSink = nil

---------------------------------------------------------------- the row turned off

ns.db.mapWritMarkers = false
toggled("mapWritMarkers")
Check(#Shown() == 0, "row turned off with the map open: the markers go at once")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("map_writ_markers_test: ok")
