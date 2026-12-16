-- Offline tests for Modules/ClassicUIForever_Windows/QuestWatch.lua under Lua 5.4: Classic Era's quest watch lines over the game's watch list.
-- Run from the addon root: lua tools/tests/quest_watch_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

------------------------------------------------------------------ the stub client

-- A font string: 6 wide a letter; wrapped, a line of 13 per started width.
local Text = {}
Text.__index = Text
function Text:SetJustifyH() end
function Text:SetJustifyV() end
function Text:SetIndentedWordWrap() end
function Text:SetText(text) self.text = text end
function Text:GetText() return self.text end
function Text:SetWidth(w) self.width = w end
function Text:SetHeight(h) self.height = h end
function Text:SetSize(w, h) self.width, self.height = w, h end
-- Its widest paragraph; wrapped, each paragraph (a blank one too) takes its own lines.
function Text:GetStringWidth()
    local widest = 0
    for part in (self.text .. "\n"):gmatch("(.-)\n") do widest = math.max(widest, #part * 6) end
    return widest
end
function Text:GetStringHeight()
    local rows = 0
    for part in (self.text .. "\n"):gmatch("(.-)\n") do rows = rows + math.max(1, math.ceil(#part * 6 / self.width)) end
    return rows * 13
end
function Text:SetTextColor(r, g, b) self.rgb = string.format("%.2f %.2f %.2f", r, g, b) end
function Text:Show() self.shown = true end
function Text:Hide() self.shown = false end

local Frame = {}
Frame.__index = Frame
local made = {}
local function NewFrame() return setmetatable({ scripts = {} }, Frame) end
function Frame:CreateFontString()
    local line = setmetatable({}, Text)
    made[#made + 1] = line
    return line
end
function Frame:SetFrameStrata() end
function Frame:SetSize(w, h) self.w, self.h = w, h end
function Frame:SetShown(on) self.shown = on end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:GetScale() return 1 end
function Frame:RegisterForClicks() end
function Frame:SetScript(name, fn) self.scripts[name] = fn end
function Frame:SetAllPoints() end
function Frame:IsMouseOver() return false end
function Frame:UnregisterAllEvents() end

function CreateFrame() return NewFrame() end
UIParent = NewFrame()
function IsModifiedClick() return false end

local FERRY = "Go to the Decrepit Ferry.\n\nSearch for the reason the Scourge are there."
local quests = {
    { id = 1, title = "Tumors", goals = { { text = "0/5 Mossy Tumor", finished = false } } },
    { id = 2, title = "The Decrepit Ferry", goals = {}, done = true, text = FERRY },
    { id = 3, title = "Crown of the Earth", goals = { { text = "Bring the Filled Vessel to Arch Druid Fandral Staghelm in Darnassus.",
        finished = true } }, done = true },
    { id = 4, title = "Darkness", goals = { { text = "1/1 Amulet", finished = true }, { text = "0/1 Other Amulet", finished = false } } },
}
-- A quest's log index is its id here.
local function Q(id)
    for _, q in ipairs(quests) do if q.id == id then return q end end
end
local superTracked, focused
C_QuestLog = {
    GetNumQuestWatches = function() return #quests end,
    GetQuestIDForQuestWatchIndex = function(i) return quests[i].id end,
    GetQuestObjectives = function(id) return Q(id).goals end,
    GetTitleForQuestID = function(id) return Q(id).title end,
    IsComplete = function(id) return Q(id).done == true end,
    IsFailed = function(id) return Q(id).failed == true end,
    GetLogIndexForQuestID = function(id) return id end,
    GetInfo = function(index) return { questID = index, isAutoComplete = Q(index).auto == true } end,
    GetNextWaypointText = function(id) return Q(id).way end,
}
C_SuperTrack = { GetSuperTrackedQuestID = function() return superTracked end }
function QuestMapFrame_GetFocusedQuestID() return focused end
function GetQuestLogCompletionText(index) return Q(index).text end
QUEST_WATCH_QUEST_READY, QUEST_WATCH_QUEST_COMPLETE, QUEST_WATCH_CLICK_TO_COMPLETE = "Ready for turn-in", "Quest Complete!",
    "(click to complete)"
FAILED, WAYPOINT_OBJECTIVE_FORMAT_OPTIONAL = "Failed", "%s (optional)"

------------------------------------------------------------------ the addon

local apply, toggle
local noop = function() end
local framesMade = {}
local ns = {
    db = { questWatch = true },
    NewFrame = function() local f = NewFrame() framesMade[#framesMade + 1] = f return f end,
    SetPointOnce = noop, SyncGameTracker = noop, OnToggle = function(fn) toggle = fn end, RegisterEvents = noop,
    EventFrame = function() return NewFrame() end,
    IsSecret = function() return false end,
    RegisterModule = function(_, spec) apply = spec.apply end,
    TOGGLE_RADIO = {},
    Sched = { OnVisible = noop },
}
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/QuestWatch.lua"))("ClassicUIForever", ns)
assert(loadfile(ROOT .. "/Core/Upgrades.lua"))("ClassicUIForever", ns)
apply()

------------------------------------------------------------------ checks

local failures = 0
local function Check(ok, what)
    if not ok then
        failures = failures + 1
        print("FAIL: " .. what)
    end
end
local shown = {}
for _, line in ipairs(made) do
    if line.shown then shown[#shown + 1] = line end
end
local DIM, GOLD, GREY, WHITE = "0.75 0.61 0.00", "1.00 0.82 0.00", "0.80 0.80 0.80", "1.00 1.00 1.00"

Check(#shown == 9, "four quests make nine lines, the finished one with no objectives too (" .. #shown .. ")")
Check(shown[1].text == "Tumors" and shown[1].rgb == DIM, "a title with work left is dim gold")
Check(shown[2].text == " - Mossy Tumor: 0/5" and shown[2].rgb == GREY, "a count the Era way, grey until done: " .. tostring(shown[2].text))
Check(shown[3].text == "The Decrepit Ferry" and shown[3].rgb == GOLD, "a finished quest with no objectives: its title bright gold")
Check(shown[4].text == " - " .. FERRY and shown[4].rgb == WHITE, "under it the game's turn-in text, white: "
    .. tostring(shown[4].text))
Check(shown[4].width == 280 and shown[4].height == 39, "its paragraphs on their own lines, blank one kept (" ..
    tostring(shown[4].width) .. " x " .. tostring(shown[4].height) .. ")")
Check(shown[5].text == "Crown of the Earth" and shown[5].rgb == GOLD, "a title with every objective done is bright gold")
Check(shown[6].text == " - Bring the Filled Vessel to Arch Druid Fandral Staghelm in Darnassus." and shown[6].rgb == WHITE,
    "a sentence objective is left as written, white when done")
Check(shown[6].width == 280 and shown[6].height == 26, "a long line wraps at Era's 280 (" .. tostring(shown[6].width) .. " x "
    .. tostring(shown[6].height) .. ")")
Check(shown[2].height == 13, "a short line is one line of 13")
Check(shown[7].rgb == DIM and shown[8].text == " - Amulet: 1/1" and shown[9].text == " - Other Amulet: 0/1",
    "one objective left keeps the title dim")

-- Room for a block above the quests: the first title moves under it, the watch grows by it and the gap, and is as wide
-- as the widest of the two.
local points = {}
ns.SetPointOnce = function(frame, _, _, _, _, y) points[frame] = y end
local home = ns.QuestWatchFrame()
local plainH = home.h
Check(ns.QuestWatchRoom("top", 40, 400) == true, "room is kept while the watch is the pick")
Check(points[shown[1]] == -44, "the first title under the room and a gap (" .. tostring(points[shown[1]]) .. ")")
Check(home.h == plainH + 44 and home.w == 410, "taller by the room and gap, as wide as the block (" .. home.w .. ")")
ns.QuestWatchRoom("top", nil)
ns.QuestWatchRoom("bottom", 30, 100)
Check(points[shown[1]] == 0 and home.h == plainH + 34, "room under the quests: the titles stay, the watch grows")
local saved = quests
quests = {}
ns.QuestWatchRoom("bottom", 30, 100)
Check(home.shown == true and home.h == 30, "no quests: the watch shows for the block alone, its height")
quests = saved
ns.QuestWatchRoom("bottom", nil)
Check(home.h == plainH, "given back, the watch is as before")

-- As wide as its longest line, as Era, and held by its right side: its text slides when the longest line goes (the
-- author, 2026-12-10, untracking by shift-click: "it's moving to the right"). Kept in place (the option), it holds its
-- full width whatever the quests, so the text's left edge stays.
local wideAll = home.w
quests = { saved[1] }
ns.QuestWatchRoom("top", nil)
Check(home.w == 124 and wideAll == 290, "as Era: the watch narrows when its longest line goes (" .. home.w .. " from " .. wideAll .. ")")
ns.db.questWatchSteady = true
toggle("questWatchSteady")
Check(home.w == 290, "kept in place: its full width at once, Era's 280 and 10 (" .. home.w .. ")")
quests = saved
ns.QuestWatchRoom("top", nil)
Check(home.w == 290, "the same with every quest back (" .. home.w .. ")")
ns.QuestWatchRoom("top", 40, 400)
Check(home.w == 410, "a wider block above still widens it (" .. home.w .. ")")
ns.QuestWatchRoom("top", nil)
quests = { saved[1] }
ns.db.questWatchSteady = false
toggle("questWatchSteady")
Check(home.w == 124, "the option off: as wide as its longest line again, as Era (" .. home.w .. ")")
quests = saved
ns.QuestWatchRoom("top", nil)

-- A shift-click on a title: its link into an open chat box first, as Era's log; only with none open, untracked (a
-- player's report 2026-12-09: with the chat box open it untracked the quest instead of linking it).
local hit
for _, f in ipairs(framesMade) do
    if f.scripts.OnClick and f.questID == 1 then hit = f end
end
Check(hit ~= nil, "the first title takes clicks")
if hit then
    local untracked, linked, chatOpen = {}, {}, true
    ns.QL = { SetWatched = function(id, on) if not on then untracked[#untracked + 1] = id end end }
    GetQuestLink = function(id) return "|Hquest:" .. id .. "|h[quest]|h" end
    ChatFrameUtil = { InsertLink = function(link) if chatOpen then linked[#linked + 1] = link return true end return false end }
    IsModifiedClick = function(kind) return kind == "CHATLINK" or kind == "QUESTWATCHTOGGLE" end
    hit.scripts.OnClick(hit, "LeftButton")
    Check(#linked == 1 and #untracked == 0, "chat box open: shift-click links the quest, it stays tracked")
    chatOpen = false
    hit.scripts.OnClick(hit, "LeftButton")
    Check(#untracked == 1 and untracked[1] == 1, "no chat box open: shift-click untracks it, as Era's log")
    IsModifiedClick = function() return false end
end

-- The game tracker's lines where Era had none, one watched quest at a time: the lines shown, and its title's hit.
local function Watch(q)
    quests = { q }
    ns.QuestWatchRoom("top", nil)
    local now, texts = {}, {}
    for _, line in ipairs(made) do
        if line.shown then
            now[#now + 1] = line
            texts[#texts + 1] = line.text
        end
    end
    local found
    for _, f in ipairs(framesMade) do
        if f.scripts.OnClick and f.questID == q.id and f.shown then found = f end
    end
    return now, table.concat(texts, "|"), found
end
local rows, text = Watch({ id = 5, title = "Ready", goals = {}, done = true })
Check(text == "Ready| - Ready for turn-in" and rows[1].rgb == GOLD and rows[2].rgb == WHITE,
    "finished with no turn-in text: Ready for turn-in (" .. text .. ")")
_, text = Watch({ id = 6, title = "Fly", goals = {}, done = true, way = "Take the boat" })
Check(text == "Fly| - Take the boat", "no turn-in text but a waypoint: the waypoint (" .. text .. ")")
superTracked = 7
_, text = Watch({ id = 7, title = "Lit", goals = {}, done = true, way = "Take the boat", text = "Speak to Podrig." })
Check(text == "Lit| - Take the boat (optional)| - Speak to Podrig.", "super tracked: the waypoint over the turn-in text ("
    .. text .. ")")
superTracked = nil
rows, text = Watch({ id = 8, title = "Open", goals = {} })
Check(text == "Open" and rows[1].rgb == DIM, "open with no objectives: the title alone, dim (" .. text .. ")")
focused = 9
_, text = Watch({ id = 9, title = "Shown", goals = {}, way = "Go north" })
Check(text == "Shown| - Go north (optional)", "open and focused on the map: its waypoint (" .. text .. ")")
focused = nil
rows, text = Watch({ id = 10, title = "Lost", goals = {}, failed = true })
Check(text == "Lost| - Failed" and rows[2].rgb == GREY, "failed with no objectives: Failed (" .. text .. ")")

-- A finished quest that completes from the watch: the game's two lines, and a click on its title completes it.
local completed, opened = {}, {}
ShowQuestComplete = function(id) completed[#completed + 1] = id end
ns.OpenQuest = function(id) opened[#opened + 1] = id end
local hitAuto
rows, text, hitAuto = Watch({ id = 11, title = "Auto", goals = { { text = "1/1 Boar", finished = true } }, done = true, auto = true })
Check(text == "Auto| - Quest Complete!| - (click to complete)" and rows[1].rgb == GOLD, "completes from the watch: the game's"
    .. " two lines (" .. text .. ")")
if hitAuto then hitAuto.scripts.OnClick(hitAuto, "LeftButton") end
Check(completed[1] == 11 and #opened == 0, "its title click completes it")
local hitPlain
_, _, hitPlain = Watch({ id = 12, title = "Plain", goals = {}, done = true })
if hitPlain then hitPlain.scripts.OnClick(hitPlain, "LeftButton") end
Check(#completed == 1 and opened[1] == 12, "any other title click opens the quest")
quests = saved

-- The tracker's three boxes as one choice: an install from before keeps what it showed.
ns.db = {
    questTracker = false, dbVersion = 10,
    profiles = {
        watch = { questWatch = true, hideObjectiveTracker = true },
        hidden = { hideObjectiveTracker = true },
        look = {},
    },
}
ns.OneTrackerChoice()
Check(ns.db.gameObjectiveTracker == true, "the classic look off before: the game's own tracker picked")
local watch, hidden, look = ns.db.profiles.watch, ns.db.profiles.hidden, ns.db.profiles.look
Check(watch.questWatch == true and watch.questTracker == false and watch.hideObjectiveTracker == false, "the watch stays the pick")
Check(hidden.hideObjectiveTracker == true and hidden.questTracker == false, "hidden stays the pick")
Check(next(look) == nil, "the default look is left alone")
Check(ns.db.dbVersion == 11, "writes dbVersion 11")

if failures > 0 then
    print(string.format("quest watch: %d failed", failures))
    os.exit(1)
end
print("quest watch: ok")
