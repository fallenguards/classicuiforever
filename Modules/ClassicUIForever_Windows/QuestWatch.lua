local _, ns = ...

-- Classic Era's quest watch in place of the game's objective tracker (#98): each watched quest's title and its
-- objectives as plain lines (Era's QuestWatch_Update), under the minimap left of the side bars, below the durability
-- figure while it shows. The game's tracker is parked by Quest/QuestTracker.lua, out of a fight.

local KEY = "questWatch"
local LINE_H, TITLE_GAP, MAX_LINES, PAD_W = 13, 4, 30, 10
-- Era's frame is 280 wide and its lines never wrap; Forever's sentence objectives would run past it, so ours wrap there.
local MAX_W = 280
-- Era's colors: a title dark gold, gold once every objective is done; an objective grey, white once done.
local TITLE, TITLE_DONE = { 0.75, 0.61, 0 }, { 1, 0.82, 0 }
local GOAL, GOAL_DONE = { 0.8, 0.8, 0.8 }, { 1, 1, 1 }
local WHITE = { 1, 1, 1 }
-- Era's right-side container: 5 in from the side bars, 192 down; the watch 10 under the durability figure.
local SIDE_GAP, TOP_Y, STACK_GAP = 5, -192, 10
-- The client's battleground flag carrier frames, which the watch stands under too.
local FLAGS = 5
local EVENTS = { "QUEST_WATCH_LIST_CHANGED", "QUEST_LOG_UPDATE", "PLAYER_ENTERING_WORLD" }

local home, lines, hits, events, unitEvents, menu
local active = false
-- Room another addon's block keeps above the quests (top) or under them (bottom): { height, width } in the watch's scale.
local rooms = {}

local function Line(i)
    local line = lines[i]
    if line then return line end
    line = home:CreateFontString(nil, "BACKGROUND", "GameFontHighlight")
    line:SetJustifyH("LEFT")
    line:SetJustifyV("TOP")
    line:SetIndentedWordWrap(true)
    lines[i] = line
    return line
end

-- The text on one line of 13, or wrapped at Era's width (a turn-in text's paragraphs too); returns its width and height.
local function Fill(line, text)
    line:SetWidth(0)
    line:SetText(text)
    local width = line:GetStringWidth()
    if width <= MAX_W and not text:find("\n", 1, true) then
        line:SetSize(width, LINE_H)
        return width, LINE_H
    end
    line:SetWidth(MAX_W)
    local height = math.max(LINE_H, line:GetStringHeight())
    line:SetHeight(height)
    return math.min(width, MAX_W), height
end

-- Era wrote a count after the name ("Mossy Tumor: 0/5"); this client puts it first.
local function EraText(text)
    local have, need, rest = text:match("^(%d+)/(%d+)%s+(.+)$")
    if rest then return string.format("%s: %s/%s", rest, have, need) end
    return text
end

-- The lower of y and the spot under a frame while it shows.
local function Under(frame, y)
    local bottom = frame and frame:IsVisible() and frame:GetBottom()
    if not bottom or ns.IsSecret(bottom) then return y end
    local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return math.min(y, bottom * k - UIParent:GetHeight() - STACK_GAP)
end

-- Its top right corner at Era's spot unless placed in edit mode; offsets in its own scale.
local function Lay()
    if not home or (ns.WindowPlaced and ns.WindowPlaced(KEY)) then return end
    local y = Under(DurabilityFrame, TOP_Y)
    for i = 1, FLAGS do y = Under(_G["ArenaEnemyMatchFrame" .. i], y) end
    local side = ns.band and ns.band.SideColumnsWidth and ns.band.SideColumnsWidth() or 0
    local scale = home:GetScale()
    ns.SetPointOnce(home, "TOPRIGHT", UIParent, "TOPRIGHT", -(side + SIDE_GAP) / scale, y / scale)
end

-- A frame on: a carrier's frame is shown before the client lays it.
local function LaySoon() ns.Sched.NextFrame("questWatch.lay", Lay) end

local function Color(line, rgb) line:SetTextColor(rgb[1], rgb[2], rgb[3]) end

-- A title's right-click menu, from the client's own words.
local function Menu()
    menu = menu or ns.RowMenu({
        { OBJECTIVES_VIEW_IN_QUESTLOG or "Open Quest Details", function(hit) ns.ShowQuestLog(hit.questID) end,
            function() return ns.QL ~= nil and ns.QL.active == true end },
        { OBJECTIVES_STOP_TRACKING or "Untrack", function(hit) ns.QL.SetWatched(hit.questID, false) end },
        { ABANDON_QUEST or "Abandon Quest", function(hit) ns.QL.AbandonPrompt(hit.questID) end },
    })
    return menu
end

-- The quest's link into the open chat box; false with none open.
local function LinkToChat(questID)
    local link = GetQuestLink and GetQuestLink(questID)
    return link ~= nil and ChatFrameUtil ~= nil and ChatFrameUtil.InsertLink ~= nil and ChatFrameUtil.InsertLink(link) == true
end

-- Left: the quest in our quest log, or on the map with Quest clicks open the map or with our log off, or completed if it
-- completes from the watch (the game's tracker); shift: its link into an open chat box, else no longer watched, in that
-- order as Era's log. Right: its menu.
local function TitleClick(hit, button)
    if button == "RightButton" then
        Menu():Follow(home)
        Menu():Open(hit, hit.title:GetText())
    elseif IsModifiedClick("CHATLINK") and LinkToChat(hit.questID) then
        return
    elseif IsModifiedClick("QUESTWATCHTOGGLE") then
        ns.QL.SetWatched(hit.questID, false)
    elseif hit.completes and ShowQuestComplete then
        ShowQuestComplete(hit.questID)
    else
        ns.OpenQuest(hit.questID)
    end
end

-- The mouse area over a title: the lines themselves take none.
local function Hit(i)
    local hit = hits[i]
    if hit then return hit end
    hit = ns.NewFrame("Button", nil, home)
    hit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    hit:SetScript("OnEnter", function(self) Color(self.title, WHITE) end)
    hit:SetScript("OnLeave", function(self) Color(self.title, self.rgb) end)
    hit:SetScript("OnClick", TitleClick)
    hits[i] = hit
    return hit
end

local function Row(text, finished) return { text = text, finished = finished } end

-- The lines under a title: Era's objectives, or the game tracker's (QuestObjectiveTracker UpdateSingle) where Era had
-- none: a quest with no objectives, one finished that completes from the watch. Second: a title click completes it.
local function Rows(questID, goals)
    local done = C_QuestLog.IsComplete and C_QuestLog.IsComplete(questID) == true
    local index = done and C_QuestLog.GetLogIndexForQuestID(questID)
    local info = index and C_QuestLog.GetInfo(index)
    if info and info.isAutoComplete then
        return { Row(QUEST_WATCH_QUEST_COMPLETE or "Quest Complete!", true),
            Row(QUEST_WATCH_CLICK_TO_COMPLETE or "(click to complete)", true) }, true
    end
    if #goals > 0 then return goals, false end
    local way = C_QuestLog.GetNextWaypointText and C_QuestLog.GetNextWaypointText(questID)
    local focused = QuestMapFrame_GetFocusedQuestID and QuestMapFrame_GetFocusedQuestID()
    local seen = way and (questID == focused or (C_SuperTrack and questID == C_SuperTrack.GetSuperTrackedQuestID()))
    local optional = seen and (WAYPOINT_OBJECTIVE_FORMAT_OPTIONAL or "%s"):format(way)
    local rows = {}
    if done then
        local text = index and GetQuestLogCompletionText(index)
        if text and optional then rows[1] = Row(optional, true) end
        rows[#rows + 1] = Row(text or way or QUEST_WATCH_QUEST_READY or "Ready for turn-in", true)
    elseif C_QuestLog.IsFailed and C_QuestLog.IsFailed(questID) then
        rows[1] = Row(FAILED or "Failed", false)
    elseif optional then
        rows[1] = Row(optional, false)
    end
    return rows, false
end

-- Era's QuestWatch_Update over the game's watch list.
local function Update()
    if not active then return end
    local top, bottom = rooms.top, rooms.bottom
    local used, quests = 0, 0
    local widest = math.max(top and top.width or 0, bottom and bottom.width or 0)
    local tall = top and top.height or 0
    for i = 1, C_QuestLog.GetNumQuestWatches() do
        local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        local goals, completes = questID and C_QuestLog.GetQuestObjectives(questID), false
        if goals then goals, completes = Rows(questID, goals) end
        if goals and used + 1 + #goals <= MAX_LINES then
            used, quests = used + 1, quests + 1
            local title = Line(used)
            local width, height = Fill(title, C_QuestLog.GetTitleForQuestID(questID) or "")
            if used == 1 then
                ns.SetPointOnce(title, "TOPLEFT", home, "TOPLEFT", 0, top and -(top.height + TITLE_GAP) or 0)
                if top then tall = tall + TITLE_GAP end
            else
                ns.SetPointOnce(title, "TOPLEFT", lines[used - 1], "BOTTOMLEFT", 0, -TITLE_GAP)
                tall = tall + TITLE_GAP
            end
            title:Show()
            widest, tall = math.max(widest, width), tall + height
            local done = 0
            for _, goal in ipairs(goals) do
                used = used + 1
                local line = Line(used)
                width, height = Fill(line, " - " .. EraText(goal.text or ""))
                ns.SetPointOnce(line, "TOPLEFT", lines[used - 1], "BOTTOMLEFT", 0, 0)
                Color(line, goal.finished and GOAL_DONE or GOAL)
                if goal.finished then done = done + 1 end
                line:Show()
                widest, tall = math.max(widest, width), tall + height
            end
            local hit = Hit(quests)
            hit.title, hit.questID, hit.completes = title, questID, completes
            hit.rgb = #goals > 0 and done == #goals and TITLE_DONE or TITLE
            hit:SetAllPoints(title)
            hit:Show()
            Color(title, hit:IsMouseOver() and WHITE or hit.rgb)
        end
    end
    if bottom then tall = tall + (used > 0 and TITLE_GAP or 0) + bottom.height end
    for i = used + 1, #lines do lines[i]:Hide() end
    for i = quests + 1, #hits do hits[i]:Hide() end
    home:SetShown(used > 0 or top ~= nil or bottom ~= nil)
    -- Era's frame is as wide as its longest line and held by its right side, so its text slides as quests come and go.
    -- Kept in place (the option): always its full width, the text's left edge where it is.
    if ns.db.questWatchSteady then widest = math.max(widest, MAX_W) end
    home:SetSize(math.max(1, widest + PAD_W), math.max(1, tall))
    Lay()
end

-- Edit mode's reset and size steps.
function ns.LayQuestWatch(key)
    if key == KEY then Lay() end
end

-- The watch while it is the pick, else nil.
function ns.QuestWatchFrame()
    return active and home or nil
end

-- Keeps room for a block at side "top" or "bottom" (one block a side), height nil gives it back; false while the watch
-- is not the pick. The block draws itself: at the watch's top left, or its bottom left.
function ns.QuestWatchRoom(side, height, width)
    if side ~= "top" and side ~= "bottom" then return false end
    rooms[side] = height and { height = height, width = width or 0 } or nil
    if not active then return false end
    Update()
    return true
end

local function Apply()
    if not home then
        home = CreateFrame("Frame", "ForeverClassicUIQuestWatch", UIParent)
        home:SetFrameStrata("LOW")
        home:SetSize(1, 1)
        lines, hits = {}, {}
        events = ns.EventFrame(EVENTS, Update)
        unitEvents = ns.EventFrame({ "UNIT_QUEST_LOG_CHANGED" }, Update, "player")
        if ns.PlaceSavedWindows then ns.PlaceSavedWindows() end
        if DurabilityFrame then ns.Sched.OnVisible(DurabilityFrame, "questWatch.durability", Lay) end
        for i = 1, FLAGS do
            local flag = _G["ArenaEnemyMatchFrame" .. i]
            if flag then ns.Sched.OnVisible(flag, "questWatch.flag", LaySoon) end
        end
    elseif not active then
        ns.RegisterEvents(events, EVENTS)
        ns.RegisterEvents(unitEvents, { "UNIT_QUEST_LOG_CHANGED" }, "player")
    end
    active = true
    ns.SyncGameTracker()
    Update()
end

local function Restore()
    active = false
    if home then
        home:Hide()
        events:UnregisterAllEvents()
        unitEvents:UnregisterAllEvents()
    end
    ns.SyncGameTracker()
end

-- afterBars: it stands left of the band's side columns, so the bars' own pass lays it again too.
ns.RegisterModule(KEY, { apply = Apply, restore = Restore, afterBars = true })

-- Any pick of the tracker's choice is seen at once in a fight; the game's tracker follows when it ends.
ns.OnToggle(function(key)
    if key == "questWatchSteady" then
        Update()
        return
    end
    local group = ns.TOGGLE_RADIO[KEY]
    if not group or ns.TOGGLE_RADIO[key] ~= group then return end
    if ns.db.questWatch then Apply() elseif home then Restore() end
end)
