local _, ns = ...

-- Craftsman's Writs on the world map with the game's Quest Objectives filter off (#326): a writ names no place in its
-- text, its customer is found only by its marker. With the row on (off by default), each writ in the quest log keeps
-- the game's own quest marker where the game puts it; with the filter on the game draws them and ours stand down.

-- Forever's writ quests (Trade Logistics, Craftsman's Writs: 150 dailies, 2026-12-02): 94004, and 94212 to 94360.
local FIRST, LAST, LONE = 94212, 94360, 94004
local PIN_LEVEL = "PIN_FRAME_LEVEL_ACTIVE_QUEST"

local W = {
    markers = {},
    passed = setmetatable({}, { __mode = "k" }),
    spots = {},
    dirty = true,
    laid = {},
}

function W.IsWrit(questID)
    return type(questID) == "number" and (questID == LONE or (questID >= FIRST and questID <= LAST))
end

-- Only while the game hides its own: its filter read off, not missing.
local function On()
    return ns.db ~= nil and ns.db.mapWritMarkers == true and ns.OnForever() and ns.GetCVarBool("questPOI") == false
end

local function Focused()
    return QuestMapFrame_GetFocusedQuestID and QuestMapFrame_GetFocusedQuestID() or nil
end

-- The game's own test for its quest markers (QuestDataProvider:ShouldShowQuest), for a writ.
local function Shows(questID, mapType, focused, tracked)
    if focused and focused ~= questID then return false end
    if not HaveQuestData(questID) then return false end
    if mapType == Enum.UIMapType.Continent and questID == tracked then return true end
    return MapUtil.ShouldMapTypeShowQuests(mapType)
end

-- For the dev addon's log: what the game hands for this map, once per change.
local function Note(mapID, quests, list)
    if not ns.debugSink then return end
    local ids = {}
    for _, spot in ipairs(list) do ids[#ids + 1] = spot.id .. (spot.waypoint and " (waypoint)" or "") end
    local line = string.format("writs: map %s, %d quests on it, writ markers %s", tostring(mapID), #quests,
        #ids > 0 and table.concat(ids, ", ") or "none")
    if line ~= W.noted then
        W.noted = line
        ns.Persist(line)
    end
end

-- The writs on this map where the game's markers stand (C_QuestLog.GetQuestsOnMap), and the tracked writ's next
-- waypoint when it lies elsewhere, as the game's own provider reads them.
local function Read(mapID, focused)
    local list = {}
    local info = mapID and C_Map.GetMapInfo(mapID)
    if not info then return list end
    local tracked = C_SuperTrack.GetSuperTrackedQuestID()
    local quests = C_QuestLog.GetQuestsOnMap(mapID) or ns.EMPTY
    for _, quest in ipairs(quests) do
        local id = quest.questID
        if W.IsWrit(id) and not quest.isMapIndicatorQuest and Shows(id, info.mapType, focused, tracked) then
            list[#list + 1] = { id = id, x = quest.x, y = quest.y }
        end
    end
    local way = focused or tracked
    if W.IsWrit(way) then
        local x, y = C_QuestLog.GetNextWaypointForMap(way, mapID)
        if x and y and Shows(way, info.mapType, focused, tracked) then
            list[#list + 1] = { id = way, x = x, y = y, waypoint = true }
        end
    end
    Note(mapID, quests, list)
    return list
end

-- The game's quest pin hover (QuestPinMixin:OnMouseEnter): the title, what is left, the waypoint while tracked.
local function Tip(marker)
    local id = marker:GetQuestID()
    local title = id and C_QuestLog.GetTitleForQuestID(id)
    if not title then return end
    GameTooltip:SetOwner(marker, "ANCHOR_RIGHT", 5, 2)
    GameTooltip:SetText(SetQuestTitleLevelAndDifficultyColor(id, title))
    QuestUtils_AddQuestTypeToTooltip(GameTooltip, id, NORMAL_FONT_COLOR)
    local index = C_QuestLog.GetLogIndexForQuestID(id)
    local way = (id == C_SuperTrack.GetSuperTrackedQuestID() or id == Focused()) and C_QuestLog.GetNextWaypointText(id)
    if way then
        GameTooltip:AddLine(QUEST_DASH .. way, 1, 1, 1, true)
    elseif index and marker:GetStyle() == POIButtonUtil.Style.QuestInProgress then
        for i = 1, GetNumQuestLeaderBoards(index) do
            local text, _, finished = GetQuestLogLeaderBoard(i, index)
            if text and not finished then GameTooltip:AddLine(QUEST_DASH .. text, 1, 1, 1, true) end
        end
    end
    GameTooltip:Show()
end

-- The game's quest button; a right click goes through to the map, which zooms out on it (set out of a fight).
local function Marker(i, canvas)
    local marker = W.markers[i]
    if not marker then
        marker = ns.NewFrame("Button", nil, canvas, "POIButtonTemplate")
        marker.shouldShowGlow = false
        ns.HookScriptOnce(marker, "OnEnter", Tip)
        W.markers[i] = marker
    end
    if not W.passed[marker] and not InCombatLockdown() then
        W.passed[marker] = pcall(marker.SetPassThroughButtons, marker, "RightButton")
    end
    return marker
end

local function Dress(marker, spot, tracked)
    marker:SetQuestID(spot.id)
    marker:SetStyle(spot.waypoint and POIButtonUtil.Style.Waypoint or POIButtonUtil.GetStyle(spot.id))
    marker:SetSelected(spot.id == tracked)
    marker:UpdateButtonStyle()
    marker:EvaluateManagedHighlight()
end

local function HideAll()
    for _, marker in pairs(W.markers) do ns.SetShownIf(marker, false) end
    wipe(W.laid)
    wipe(W.spots)
    W.dirty = true
end

-- The level the game gives its quest markers, or above the canvas.
local function Level(map, canvas)
    local ok, level = pcall(function() return map:GetPinFrameLevelsManager():GetValidFrameLevel(PIN_LEVEL) end)
    return ok and type(level) == "number" and level or canvas:GetFrameLevel() + 1
end

-- Placed as the game's quest pin: a map pin's scale, its middle on the spot.
local function Lay(map, canvas)
    local scale = map:GetGlobalPinScale() / map:GetCanvasScale()
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    local laid = W.laid
    if laid.scale == scale and laid.w == w and laid.h == h and laid.spots == W.spots then return end
    laid.scale, laid.w, laid.h, laid.spots = scale, w, h, W.spots
    local level, tracked = Level(map, canvas), C_SuperTrack.GetSuperTrackedQuestID()
    for i, spot in ipairs(W.spots) do
        local marker = Marker(i, canvas)
        Dress(marker, spot, tracked)
        marker:SetScale(scale)
        ns.SetLevelIf(marker, level + i)
        ns.SetPointOnce(marker, "CENTER", canvas, "TOPLEFT", w * spot.x / scale, -h * spot.y / scale)
        ns.SetShownIf(marker, true)
    end
    for i = #W.spots + 1, #W.markers do ns.SetShownIf(W.markers[i], false) end
end

local function Pass()
    local map = WorldMapFrame
    local canvas = map and map.ScrollContainer and map.ScrollContainer.Child
    if not canvas then return end
    if not On() then
        if #W.spots > 0 or next(W.laid) then HideAll() end
        return
    end
    local mapID, focused = map:GetMapID(), Focused()
    if W.dirty or mapID ~= W.mapID or focused ~= W.focused then
        W.dirty, W.mapID, W.focused = false, mapID, focused
        W.spots = Read(mapID, focused)
    end
    Lay(map, canvas)
end

local function Stale() W.dirty = true end

local function Attach()
    local map = WorldMapFrame
    if not map or not map.ScrollContainer then return false end
    ns.Sched.OnVisible(map, "map.writs.read", function(shown) if shown then Stale() end end)
    ns.Sched.Attach(map, { name = "map.writs", every = 0, fn = Pass })
    return true
end

ns.AttachWhenLoaded(Attach)

ns.EventFrame({ "QUEST_LOG_UPDATE", "QUEST_POI_UPDATE", "QUEST_WATCH_LIST_CHANGED", "SUPER_TRACKING_CHANGED" }, Stale)
ns.EventFrame("CVAR_UPDATE", function(_, _, name)
    if name == "questPOI" then Stale() end
end)

ns.OnToggle(function(key)
    if key ~= "mapWritMarkers" then return end
    Stale()
    if WorldMapFrame and WorldMapFrame:IsShown() then Pass() end
end)
