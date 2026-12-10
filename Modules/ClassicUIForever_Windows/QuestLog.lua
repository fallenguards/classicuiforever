local _, ns = ...

-- Micro button, quest log key, tracker clicks and every "open the log at this quest" (the game's quest timer, another
-- addon's tracker) open our log instead of the map's quest panel.

local QL = ns.QL

local BIND_NAME = "ForeverClassicUIQuestLogBind"   -- clicked by name via the override binding
local TRACKERS = { "QuestObjectiveTracker", "CampaignQuestObjectiveTracker" }

local bindButton
-- The key and the micro button drop the spellbook's casting layer first (secure; our code cannot in a fight), else the
-- book, hidden under the log by the one-window rule, comes back over it.
local DROP_LAYER = "/click ForeverClassicUISpellBookLayerOff"

-- Override binding for the quest log key: out of combat only, first key only.
local function UpdateBinding()
    if not bindButton or InCombatLockdown() then return end
    ClearOverrideBindings(bindButton)
    if not QL.active then return end
    local key = GetBindingKey("TOGGLEQUESTLOG")
    if key then SetOverrideBindingClick(bindButton, true, key, ns.KeyProxy(BIND_NAME), "LeftButton") end
end

local function BindClick(_, _, down)
    if not down and QL.active then ns.ToggleQuestLog() end
end

-- Quest clicks open the map (the option): a quest's name clicked in a tracker is left to the map.
local function WantsMap() return ns.db ~= nil and ns.db.questClickMap == true end

-- After the game opened the map at a quest: hide the map, never toggle it, and show the quest in ours.
local function QuestDetailsOpened(questID)
    if not QL.active or WantsMap() then return end
    -- The combined map up: picked in its own list, the map stays.
    if ns.QuestMapList and ns.QuestMapList.Take(questID) then return end
    if WorldMapFrame and WorldMapFrame:IsShown() then ns.HidePanel(WorldMapFrame) end
    ns.ShowQuestLog(questID)
end

-- Another addon's tracker may open a quest with no call to the function above: it picks the quest and asks the client
-- for its map. A map opened this soon after a quest was picked counts as that quest's, so every tracker opens alike.
local PICK_WINDOW = 0.3
local picked, pickedAt, ownPick
local function QuestPicked(questID)
    if not ownPick then picked, pickedAt = questID, GetTime() end
end
local function MapOpened()
    local questID = picked
    picked = nil
    if type(questID) ~= "number" or questID <= 0 or GetTime() - pickedAt > PICK_WINDOW then return end
    QuestDetailsOpened(questID)
    -- Our log picks the quest too: that pick is no tracker's.
    picked = nil
end

-- On the map as the game's tracker leaves it (#347): the quest picked in our combined list and lit on the map (the map's
-- focused quest), once the client has shown the map.
local FOCUS_TRIES = 10
local focusID, focusTries = nil, 0
local function FocusQuest()
    local map, questID = WorldMapFrame, focusID
    if not questID or not map then return end
    if not map:IsShown() then
        focusTries = focusTries + 1
        if focusTries < FOCUS_TRIES then ns.Sched.NextFrame("questLog.focus", FocusQuest) else focusID = nil end
        return
    end
    focusID = nil
    if ns.QuestMapList and ns.QuestMapList.Take then
        ownPick = true
        ns.QuestMapList.Take(questID)
        ownPick = false
    end
    if map.SetFocusedQuestID then map:SetFocusedQuestID(questID) end
end

-- A quest's name clicked in a list of ours: our log, or its map with the option or with our log off. The map as the
-- client opens it: the quest picked and its map asked of the client, whose own code then keeps the map's state.
function ns.OpenQuest(questID)
    if QL.active and not WantsMap() then return ns.ShowQuestLog(questID) end
    if InCombatLockdown() then return ns.SayNotInCombat() end
    ownPick = true
    C_QuestLog.SetSelectedQuest(questID)
    ownPick = false
    local mapID = GetQuestUiMapID and GetQuestUiMapID(questID)
    if type(mapID) ~= "number" or mapID <= 0 then mapID = C_Map.GetBestMapForUnit("player") end
    if mapID and C_Map.OpenWorldMap then C_Map.OpenWorldMap(mapID) end
    focusID, focusTries = questID, 0
    ns.Sched.NextFrame("questLog.focus", FocusQuest)
end

-- Inside the client's click pass: add no work.
local function TrackerHeaderClick(_, block, button)
    if button == "RightButton" or IsModifiedClick("CHATLINK") or IsModifiedClick("QUESTWATCHTOGGLE") then return end
    QuestDetailsOpened(block and block.id)
end

-- A gamepad session keeps the game's own click on the button (the windowed map with its quest list beside it, our
-- pane, Quest/QuestMapPane.lua): run from our click, its open taints the gamepad's focus state for the session.
local function MicroClick() ns.ToggleQuestLog() end
local TakeButton = ns.WindowMicro({ "QuestLogMicroButton" }, MicroClick)

-- While the game's spell window leaves the log no room, the key's and the pad's macro close it first, in the player's
-- name (UI/WindowCloser.lua).
local function KeyMacro()
    return (QL.active and ns.GameSpellsCloseLine(QL.Frame and QL.Frame()) or "") .. DROP_LAYER
end
ns.OnGameSpellsRoom(function()
    if bindButton then ns.SetAttributeIf(bindButton, "macrotext", KeyMacro()) end
end)

-- Runs at login with the module on or off; handlers check QL.active.
local hooked = false
local function Init()
    if hooked then return end
    hooked = true
    bindButton = CreateFrame("Button", BIND_NAME, UIParent, "SecureActionButtonTemplate")
    bindButton:RegisterForClicks("AnyDown", "AnyUp")
    bindButton:SetAttribute("useOnKeyDown", false)
    bindButton:SetAttribute("type", "macro")
    bindButton:SetAttribute("macrotext", DROP_LAYER)
    bindButton:SetScript("PostClick", BindClick)
    -- Opened in a fight: the key's and the pad's secure click bind Escape to ours (UI/Escape.lua). The events live on
    -- a side frame: a frame with registrations can be refused by the secure environment.
    if ns.EscArmOnClick then ns.EscArmOnClick(bindButton, "questlog") end
    -- Never in a gamepad session: the button stays the game's there (TakeButton), its click secure.
    if QuestLogMicroButton and ns.MapPad then
        local pad = ns.MapPad(QuestLogMicroButton, nil, MicroClick, KeyMacro, function() return QL.active and ns.padSession ~= true end)
        if pad and ns.EscArmOnClick then ns.EscArmOnClick(pad, "questlog") end
    end
    ns.EventFrame({ "UPDATE_BINDINGS", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }, UpdateBinding)
    -- Tracker quest headers open our log, not the map.
    for _, name in ipairs(TRACKERS) do
        local tracker = _G[name]
        if tracker then ns.HookMethod(tracker, "OnBlockHeaderClick", TrackerHeaderClick) end
    end
    -- Callers outside those trackers: another addon's tracker finds no classic log of its own and opens the map's.
    ns.HookGlobal("QuestMapFrame_OpenToQuestDetails", QuestDetailsOpened)
    if ns.HookGlobal("OpenWorldMap", MapOpened) then ns.HookMethod(C_QuestLog, "SetSelectedQuest", QuestPicked) end
    -- Escape is handled in QuestLogWindow's Build.
    ns.CloseWithGameMenu(QL.Frame, ns.HideQuestLog)
end

local function Apply()
    QL.active = true
    -- The button's own click opens the map's quest panel: ours stands in wherever the pad is not over it (a fight
    -- moves the micro row and the pad cannot follow there). A gamepad session leaves the button the game's.
    TakeButton(ns.padSession ~= true)
    UpdateBinding()
end

local function Restore()
    QL.active = false
    ns.HideQuestLog()
    TakeButton(false)
    UpdateBinding()
end

ns.RegisterModule("questLog", { init = Init, apply = Apply, restore = Restore })
-- Same window, other shape; must register after questLog.
ns.RegisterModule("questLogDual", {
    -- Our own window, nothing protected in it: the toggle answers in a fight.
    inFight = true,
    apply = function() ns.QuestLogSetDual(true) end,
    restore = function() ns.QuestLogSetDual(false) end,
})
