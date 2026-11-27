local _, ns = ...

-- Quest log data for QuestLogWindow.lua; ns.QL is the quest log's private table.

local QL = {}
ns.QL = QL

QL.active = false        -- questLog module on; written by QuestLog.lua

local entries = {}       -- visible headers and quests, in log order
local collapsed = {}     -- header key -> true while shut in our list

local function HeaderKey(info)
    return info.headerSortKey or info.title or info.questLogIndex
end

-- The search box's words (Quest/QuestLogSearch.lua), lower case; "" lists the whole log.
local query = ""
function QL.SetSearch(text) query = (text or ""):lower():match("^%s*(.-)%s*$") end
local function Matches(text) return type(text) == "string" and text:lower():find(query, 1, true) ~= nil end

-- Count re-read each pass: ExpandQuestHeader grows the log mid-walk. A search lists the quests whose name or zone holds
-- the words, folded zones too, each zone only with a quest listed.
function QL.CollectEntries()
    wipe(entries)
    local skipping, header, zoneHit, headerIn = false, nil, false, false
    local i = 1
    while i <= (C_QuestLog.GetNumQuestLogEntries() or 0) do
        local info = C_QuestLog.GetInfo(i)
        if info and info.isHeader then
            -- A client-collapsed header hides its quests: expand it, collapse in our list instead.
            if info.isCollapsed and ExpandQuestHeader then ExpandQuestHeader(info.questLogIndex) end
            skipping = collapsed[HeaderKey(info)] == true and query == ""
            info.isCollapsed = skipping
            if query == "" then entries[#entries + 1] = info end
            header, zoneHit, headerIn = info, Matches(info.title), false
        elseif info and not skipping and not info.isHidden and not info.isTask and not info.isBounty
            and (query == "" or zoneHit or Matches(info.title)) then
            if query ~= "" and header and not headerIn then
                entries[#entries + 1] = header
                headerIn = true
            end
            entries[#entries + 1] = info
        end
        i = i + 1
    end
    return entries
end

function QL.SetAllCollapsed(shut)
    wipe(collapsed)
    if shut then
        for _, info in ipairs(entries) do
            if info.isHeader then collapsed[HeaderKey(info)] = true end
        end
    end
end

-- True when the header is now shut.
function QL.ToggleHeader(info)
    local key = HeaderKey(info)
    if collapsed[key] then
        collapsed[key] = nil
        return false
    end
    collapsed[key] = true
    return true
end

function QL.QuestInLog(questID)
    for _, info in ipairs(entries) do
        if not info.isHeader and info.questID == questID then return info end
    end
end

function QL.FirstQuest()
    for _, info in ipairs(entries) do
        if not info.isHeader then return info.questID end
    end
end

function QL.TagFor(info)
    if C_QuestLog.IsFailed and C_QuestLog.IsFailed(info.questID) then return FAILED or "Failed" end
    if C_QuestLog.IsComplete(info.questID) then return COMPLETE or "Complete" end
    if info.frequency == Enum.QuestFrequency.Daily then return DAILY or "Daily" end
    if info.frequency == Enum.QuestFrequency.Weekly then return WEEKLY or "Weekly" end
    local tag = C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(info.questID)
    if tag and tag.tagName and tag.tagName ~= "" then return tag.tagName end
    if info.suggestedGroup and info.suggestedGroup > 0 then return (GROUP or "Group") end
    return nil
end

-- Forever's titles carry the game's level prefix whatever Show Quest Levels says (build 70291, #140): taken off
-- while it is off, read live (the map's filter rebuilds its list before our copy of the setting hears the change).
-- "[17] " or "[17+] ", in a color code, after the party count "[2] " the game puts first (kept); level: the quest's own.
function ns.StripQuestLevel(text, level)
    if not text or not ns.OnForever() or tostring(ns.GetCVar("showQuestLevel")) == "1" then return end
    local title = text:GetText()
    if ns.IsSecret(title) or type(title) ~= "string" then return end
    local lead, rest = title:match("^(|c%x%x%x%x%x%x%x%x)(.*)$")
    if not lead then lead, rest = "", title end
    local party, number, tail = rest:match("^(%[%d+%] )%[(%d+)%+?%] (.*)$")
    if not party then
        party = ""
        number, tail = rest:match("^%[(%d+)%+?%] (.*)$")
    end
    if not number or (level and tonumber(number) ~= tonumber(level)) then return end
    text:SetText(lead .. party .. tail)
end

-- Forever's map filter Quest Difficulty Color: off, quest titles are plain everywhere; a client without it colors.
function ns.QuestTitlesColored()
    return not ns.OnForever() or tostring(ns.GetCVar("showQuestDifficultyColor")) ~= "0"
end

-- questLevels and questColors mirror the map's two quest filters, questAutoTrack the game's Automatic Quest Tracking
-- (Era's options had it, Forever's do not); ns.ToggleChanged writes them, the map's menu changes the filters too.
function QL.ReadFilters()
    if not ns.db then return end
    local levels, colors = ns.GetCVar("showQuestLevel"), ns.GetCVar("showQuestDifficultyColor")
    local track = ns.GetCVar("autoQuestWatch")
    if levels ~= nil then ns.db.questLevels = tostring(levels) == "1" end
    if colors ~= nil then ns.db.questColors = tostring(colors) ~= "0" end
    if track ~= nil then ns.db.questAutoTrack = tostring(track) ~= "0" end
end

-- Once a session, the first log opened with the game's quest colors off: the row that brings them back.
local colorsSaid
function QL.SayColorsOff()
    if colorsSaid or ns.QuestTitlesColored() then return end
    colorsSaid = true
    if ns.db.addonMessages == false or ns.db.questColorsNote == false then return end
    ns.Print(string.format(ns.L["QUEST_COLORS_OFF"], _G.MAP_QUEST_DIFFICULTY_TEXT or "Quest Difficulty Color",
        ns.ChatLink("questcolors", ns.L["OPT_questColors"])))
end

-- Reward items the detail pane drew before their data came: only their arrival redraws it.
local waitingItems = {}
function QL.WaitForItem(itemID) waitingItems[itemID] = true end
function QL.ItemArrived(itemID)
    if not (itemID and waitingItems[itemID]) then return false end
    waitingItems[itemID] = nil
    return true
end

-- Headers: the client's header colour or grey; quests: the 1.x difficulty colour, or the plain yellow with it off.
function QL.LevelColor(info)
    if info.isHeader then
        local header = QuestDifficultyColors and QuestDifficultyColors["header"]
        if header then return header.r, header.g, header.b end
        return 0.7, 0.7, 0.7
    end
    if not ns.QuestTitlesColored() then return ns.QuestYellow() end
    local level = info.difficultyLevel or info.level or 0
    return ns.QuestLevelColor(level, info.questID)
end

function QL.IsWatched(questID)
    return C_QuestLog.GetQuestWatchType(questID) ~= nil
end

function QL.SetWatched(questID, watched)
    if watched then
        C_QuestLog.AddQuestWatch(questID, Enum.QuestWatchType and Enum.QuestWatchType.Manual)
    elseif not QuestUtil or not QuestUtil.CanRemoveQuestWatch or QuestUtil.CanRemoveQuestWatch() then
        C_QuestLog.RemoveQuestWatch(questID)
    end
end

-- The game's own abandon prompt for a quest in the log, naming the items it takes with it.
function QL.AbandonPrompt(questID)
    if not questID then return end
    C_QuestLog.SetSelectedQuest(questID)
    C_QuestLog.SetAbandonQuest()
    local info = QL.QuestInLog(questID)
    local name = C_QuestLog.GetAbandonQuestName and C_QuestLog.GetAbandonQuestName() or info and info.title or ""
    local items = C_QuestLog.GetAbandonQuestItems and C_QuestLog.GetAbandonQuestItems() or {}
    if #items > 0 then
        local names = {}
        for _, item in ipairs(items) do
            local itemName = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item)
            names[#names + 1] = itemName or tostring(item)
        end
        StaticPopup_Hide("ABANDON_QUEST")
        StaticPopup_Show("ABANDON_QUEST_WITH_ITEMS", name, table.concat(names, ", "))
    else
        StaticPopup_Hide("ABANDON_QUEST_WITH_ITEMS")
        StaticPopup_Show("ABANDON_QUEST", name)
    end
end

-- Party members on the quest; solo returns the shared ns.EMPTY, no allocation.
function QL.PartyOnQuest(questID)
    if not questID or not IsInGroup or not IsInGroup() then return ns.EMPTY end
    if not (C_QuestLog and C_QuestLog.IsUnitOnQuest) then return ns.EMPTY end
    local names = {}
    for i = 1, (GetNumSubgroupMembers and GetNumSubgroupMembers() or 0) do
        local unit = "party" .. i
        local ok, on = pcall(C_QuestLog.IsUnitOnQuest, unit, questID)
        if ok and on == true then
            -- Names are secret in dungeons (no test, no concat): use the unit token.
            names[#names + 1] = ns.Safe(UnitName(unit), unit)
        end
    end
    return names
end
