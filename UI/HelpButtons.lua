local _, ns = ...

-- Hide help buttons: the game's tutorial "i" on its windows, faded and deaf, since the game shows it again on its own
-- (the map on every restore from maximized, the spellbook on each tab). Windows loading on demand are caught as they
-- load; the game's one-time "Click here for help" tip, aimed at a faded button, goes out with it.

local SPOTS = {
    { "WorldMapFrame", "BorderFrame", "Tutorial" },
    { "EditModeManagerFrame", "Tutorial" },
    { "SettingsPanel", "Container", "SettingsList", "Header", "TutorialButton" },
    { "ProfessionsBookFrame", "MainHelpButton" },
    { "PlayerSpellsFrame", "SpellBookFrame", "HelpPlateButton" },
    { "ProfessionsFrame", "CraftingPage", "TutorialButton" },
    { "PetJournal", "MainHelpButton" },
    { "WardrobeCollectionFrame", "InfoButton" },
    { "TransmogFrame", "HelpPlateButton" },
    { "EncounterJournal", "MonthlyActivitiesFrame", "HelpButton" },
    { "AuctionHouseFrame", "WoWTokenResults", "HelpButton" },
    { "ArchaeologyFrame", "infoButton" },
    { "GarrisonBuildingFrame", "MainHelpButton" },
    { "StableFrame", "MainHelpButton" },
    { "ClickBindingFrame", "TutorialButton" },
    { "IslandsQueueFrame", "HelpButton" },
    { "CommunitiesFrame", "GuildBenefitsFrame", "GuildRewardsTutorialButton" },
}

local faded = setmetatable({}, { __mode = "k" })
local found = {}   -- spot index -> true once its button is faded
local waiter

local function Button(spot)
    local node = _G[spot[1]]
    for i = 2, #spot do
        node = type(node) == "table" and node[spot[i]] or nil
    end
    return type(node) == "table" and node.SetAlpha and node or nil
end

local function Fade(button, hide)
    if (faded[button] or false) == hide then return end
    faded[button] = hide or nil
    button:SetAlpha(hide and 0 or 1)
    button:EnableMouse(not hide)
end

-- Every spot not yet found: windows that load on demand come in one by one.
local function Sweep()
    local left = 0
    for i, spot in ipairs(SPOTS) do
        if not found[i] then
            local button = Button(spot)
            if button then
                found[i] = true
                Fade(button, true)
            else
                left = left + 1
            end
        end
    end
    if left == 0 and waiter then waiter:UnregisterAllEvents() end
end

local function Apply()
    if waiter then waiter:RegisterEvent("ADDON_LOADED") else waiter = ns.EventFrame("ADDON_LOADED", Sweep) end
    Sweep()
    if HelpPlate and HelpPlateTooltip then
        ns.HookMethod(HelpPlate, "ShowTutorialTooltip", function(_, button)
            if faded[button] then HelpPlateTooltip:Hide() end
        end)
    end
end

local function Restore()
    if waiter then waiter:UnregisterAllEvents() end
    wipe(found)
    for button in pairs(faded) do Fade(button, false) end
end

ns.RegisterModule("hideHelpButtons", { apply = Apply, restore = Restore })

-- Hide help tips: the game's pop-up tips (the gold box with an arrow, as over the micro menu with talent points to
-- spend). The box is the client's own hideHelptips setting: read from the game, written by ns.ToggleChanged
-- (Core/Core.lua KeyEffects). The client then shows no new tip; one already up is faded and deaf, as the buttons are.
local TIPS = "hideHelptips"
local fadedTips = setmetatable({}, { __mode = "k" })

local function Deaf(tip, deaf)
    tip:SetAlpha(deaf and 0 or 1)
    for _, part in ipairs({ tip, tip.CloseButton, tip.OkayButton }) do
        if part and part.EnableMouse then part:EnableMouse(not deaf) end
    end
end

-- The game's tutorial pointers (a glowing box over two chevrons, as retail's over the talents button with points to
-- spend) are no help tips and obey no setting: faded and deaf while the box is on, the ones up and each as it shows.
local POINTERS = { "TutorialPointerFrame", "NPE_TutorialPointerFrame" }
local fadedPointers = setmetatable({}, { __mode = "k" })   -- pointer -> { part -> it took the mouse before }
local pointersWatched = {}
local FadePointers

local function DeafPointer(frame, deaf)
    local was = fadedPointers[frame]
    if deaf == (was ~= nil) then return end
    if deaf then
        was = {}
        for _, part in ipairs({ frame, frame.Content }) do
            if part and part.EnableMouse and part.IsMouseEnabled then
                was[part] = part:IsMouseEnabled() and true or false
                part:EnableMouse(false)
            end
        end
        fadedPointers[frame] = was
    else
        for part, mouse in pairs(was) do part:EnableMouse(mouse) end
        fadedPointers[frame] = nil
    end
    frame:SetAlpha(deaf and 0 or 1)
end

local function PointerShown()
    if ns.db and ns.db.hideHelpTips == true then FadePointers(true) end
end

FadePointers = function(hide)
    if not hide then
        for frame in pairs(fadedPointers) do DeafPointer(frame, false) end
        return
    end
    for _, name in ipairs(POINTERS) do
        local system = _G[name]
        if type(system) == "table" and type(system.InUseFrames) == "table" then
            if not pointersWatched[name] then pointersWatched[name] = ns.HookMethod(system, "Show", PointerShown) end
            for _, frame in pairs(system.InUseFrames) do
                if type(frame) == "table" and frame.SetAlpha then DeafPointer(frame, true) end
            end
        end
    end
end

local tipsWatched = false
local FadeTips
local function TipShown()
    if ns.db and ns.db.hideHelpTips == true then FadeTips(true) end
end

-- A tip the game shows while the box is on is faded as it shows: a client without the game's setting (retail 12.x
-- reads none) refuses no tip itself.
FadeTips = function(hide)
    FadePointers(hide)
    local pool = HelpTip and HelpTip.framePool
    if hide and not tipsWatched and HelpTip and type(HelpTip.Show) == "function" then
        tipsWatched = ns.HookMethod(HelpTip, "Show", TipShown)
    end
    if hide and pool and pool.EnumerateActive then
        for tip in pool:EnumerateActive() do
            fadedTips[tip] = true
            Deaf(tip, true)
        end
    elseif not hide then
        for tip in pairs(fadedTips) do Deaf(tip, false) end
        wipe(fadedTips)
    end
end

-- The box mirrors the game's setting where the client has one; where it reads none (retail 12.x, the author's client
-- 2026-12-08: the option ticked, the talent points box drawn whole), the box is ours alone. Either way it fades.
local function ReadTips()
    if not ns.db then return end
    local value = ns.GetCVar(TIPS)
    if value ~= nil and not ns.IsSecret(value) then
        local on = tostring(value) == "1"
        if ns.db.hideHelpTips ~= on then
            ns.db.hideHelpTips = on
            if ns.RefreshOptionsWindow then ns.RefreshOptionsWindow() end
        end
    end
    FadeTips(ns.db.hideHelpTips == true)
end

ns.RegisterModule("hideHelpTips", { apply = ReadTips, restore = ReadTips })
-- Changed in the game's own settings or by another addon: the box follows. In the world: the game's tutorials are
-- loaded by then, and start a moment later.
ns.EventFrame({ "CVAR_UPDATE", "PLAYER_ENTERING_WORLD" }, function(_, event, name)
    if event ~= "CVAR_UPDATE" or name == TIPS then ReadTips() end
end)
