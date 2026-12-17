local _, ns = ...
local L = ns.L

-- Every piece ClassicUI Forever Windows moves and sizes (UI/WindowHandles.lua), one entry each.

-- w, h: box before made; cut: bare edges; stripRight, stripH; toggle: unlock key; quests: the map; section; piece and laid
-- (a window): reset by ns.LayPiece; ringKey (while ringIf); stays (while its switch); fixedIf; choice; switch; client; follows
-- (while followIf), followSize; gameEdit; row; spot(w, h): a shut window's box top left; frame(): its window now.
local SNAP = L["MAP_EYE_SNAP"]
-- A game window's Classic style window box dresses it now (Windows/Panels.lua, the Windows and Menus module's).
local function Dressing(key)
    local P = ns.panels
    return P ~= nil and P.Dressing ~= nil and P.Dressing(key) or false
end

-- Edit mode's reset and size steps: a piece laid at its picked spot again, by whichever layer lays it (the minimap's,
-- the gryphons', the quest watch's); a layer whose module is off is not there.
function ns.LayPiece(key, anyway)
    if ns.MM and ns.MM.LayPiece then ns.MM.LayPiece(key) end
    if ns.LayGryphon then ns.LayGryphon(key, anyway) end
    if ns.LayQuestWatch then ns.LayQuestWatch(key) end
    if ns.LayBagStack then ns.LayBagStack(key) end
end

-- A choice's rows: its radio group's toggles, the label past "Calendar: " as the item's own words.
function ns.WindowChoiceRows(group)
    local rows = {}
    for _, toggle in ipairs(ns.TOGGLES) do
        if toggle.radio == group then
            local text = toggle[2]:match(":%s*(.+)$") or toggle[2]
            rows[#rows + 1] = { key = toggle[1], text = (text:gsub("^%l", string.upper)) }
        end
    end
    return rows
end

-- note: said in red under an item's choice while something else overrules it. A gryphon goes with bar 1's art under
-- the game's Hide Bar Art (Bar/BandBare.lua), whatever its own Show says: its box read "Shown" over nothing.
local function GryphonNote()
    local B = ns.band
    return B ~= nil and B.BarBare ~= nil and B.BarBare(ns.GetMainBar()) and L["UI_GRYPHON_BARE"] or nil
end

ns.WINDOW_LIST = {
    -- Where every window that opens side by side starts (UI/Windows.lua RowStart, UI/GameSpot.lua for the game's own): one
    -- box moves them all (#162). No frame of its own: its box stands at the row's start, one window's size.
    { key = "windowRow", label = L["UI_WINDOW_ROW"], name = "ForeverClassicUIWindowRow", w = 350, h = 433, row = true,
        tipSpec = { text = L["UI_WINDOW_ROW"], r = 1, g = 1, b = 1, lines = { { L["UI_WINDOW_ROW_TIP"], nil, nil, nil, true } } } },
    -- dressed: a game window is ours while its restyle is on; off, nothing of ours goes on it (#192).
    { key = "character", label = L["UI_CHARACTER"], name = "CharacterFrame", w = 354, h = 467, cut = { 30, 45 }, client = true,
        dressed = function() return ns.ModuleInForce("characterSheet") end },
    -- The classic professions book wears the spellbook's frame, its corner on the book's art (homes 0, -104 and 12, -118);
    -- zoom: full size draws it bigger (Skills/ProfessionsBook.lua).
    { key = "professions", label = L["UI_PROFESSIONS"], name = ns.OnForever() and "ProfessionsFrame" or "ProfessionsBookFrame",
        w = 339, h = 425, client = true, zoom = function() return ns.ProfessionsZoom and ns.ProfessionsZoom() or 1 end,
        dressed = function() return ns.ModuleInForce("professionsBook") or ns.ModuleInForce("tradeSkill") end,
        follows = "spellBook", followIf = "professionsBook", followX = 12, followY = -14, followSize = true },
    { key = "talents", label = L["UI_TALENTS"], name = "ClassicUIForeverTalents", w = 354, h = 467, cut = { 30, 45 } },
    { key = "legacy", label = L["UI_LEGACY"], name = "ClassicUIForeverLegacy", w = 354, h = 467, cut = { 30, 45 } },
    -- A page of the spellbook: on its spot, at its size, moved with it; page: no box of its own while it follows.
    { key = "collections", label = L["UI_COLLECTIONS"], name = "ClassicUIForeverCollections", w = 350, h = 433, cut = { 34, 79 },
        follows = "spellBook", followX = 0, followY = 0, followSize = true },
    -- The Windows and Menus module's frame: no box while that module is off.
    { key = "questLog", label = L["UI_QUEST_LOG"], name = "ForeverClassicUIQuestLog", w = 349, h = 437, cut = { 35, 75 },
        dressed = function() return not ns.ModuleKeyOff("questLog") end },
    { key = "map", label = L["UI_WORLD_MAP"], name = "WorldMapFrame", w = 1035, h = 534, stripH = 24, toggle = "mapUnlocked",
        quests = true, dressed = function() return ns.db.worldMap ~= false and not ns.ModuleKeyOff("worldMap") end },
    { key = "calendar", label = L["UI_CALENDAR"], name = "ForeverClassicUICalendarHome", w = 28, h = 28, section = L["UI_MINIMAP"],
        piece = true, ringKey = "calendarAngle", ringIf = "calendarRing", fixedIf = "calendarBehind", choice = "calendarSpot",
        choiceLabel = L["UI_MODE"], stays = true, switch = "calendarSnap", switchLabel = SNAP },
    -- The spellbook art ends 34 short of its frame's right and 79 short of its foot (its foot tabs hang there).
    { key = "spellBook", label = L["UI_SPELLBOOK"], name = "ForeverClassicUISpellBook", w = 350, h = 433, cut = { 34, 79 },
        calm = true },
    { key = "minimapZone", label = L["UI_ZONE_NAME"], name = "ForeverClassicUIMinimapZoneHome", w = 140, h = 12,
        section = L["UI_MINIMAP"], piece = true, choice = "minimapZoneShow", choiceLabel = L["UI_SHOW"], stays = true,
        switch = "minimapZoneSnap", switchLabel = SNAP },
    { key = "minimapTracking", label = L["UI_TRACKING"], name = "ForeverClassicUIMinimapTrackingHome", w = 32, h = 32,
        section = L["UI_MINIMAP"], piece = true, choice = "minimapTrackingShow", choiceLabel = L["UI_SHOW"], stays = true,
        switch = "minimapTrackingSnap", switchLabel = SNAP },
    -- The tracking spell's icon: Era's spot until dragged round the ring (Map/Minimap.lua).
    { key = "minimapTrackingIcon", label = L["OPT_classicTracking"], name = "ForeverClassicUIMinimapTrackingIcon", w = 32,
        h = 32, section = L["UI_MINIMAP"], piece = true, ringKey = "trackingIconAngle", ringIf = "minimapTrackingIconSnap",
        switch = "minimapTrackingIconSnap", switchLabel = SNAP },
    { key = "minimapMail", label = L["UI_MAIL"], name = "ForeverClassicUIMinimapMailHome", w = 33, h = 33,
        section = L["UI_MINIMAP"], piece = true, choice = "minimapMailShow", choiceLabel = L["UI_SHOW"], stays = true,
        switch = "minimapMailSnap", switchLabel = SNAP },
    { key = "minimapZoomIn", label = L["UI_ZOOM_IN"], name = "ForeverClassicUIMinimapZoomInHome", w = 32, h = 32,
        section = L["UI_MINIMAP"], piece = true, ringKey = "zoomInAngle", choice = "minimapZoomInShow", choiceLabel = L["UI_SHOW"],
        ringIf = "minimapZoomInSnap", switch = "minimapZoomInSnap", switchLabel = SNAP },
    { key = "minimapZoomOut", label = L["UI_ZOOM_OUT"], name = "ForeverClassicUIMinimapZoomOutHome", w = 32, h = 32,
        section = L["UI_MINIMAP"], piece = true, ringKey = "zoomOutAngle", choice = "minimapZoomOutShow", choiceLabel = L["UI_SHOW"],
        ringIf = "minimapZoomOutSnap", switch = "minimapZoomOutSnap", switchLabel = SNAP },
    { key = "minimapClock", label = L["UI_CLOCK"], name = "ForeverClassicUIMinimapClockHome", w = 60, h = 28,
        section = L["UI_MINIMAP"], piece = true, choice = "minimapClockShow", choiceLabel = L["UI_SHOW"], stays = true,
        switch = "minimapClockSnap", switchLabel = SNAP },
    { key = "minimapDiel", label = L["UI_DAY_AND_NIGHT"], name = "ForeverClassicUIMinimapDielHome", w = 40, h = 40,
        section = L["UI_MINIMAP"], piece = true, choice = "minimapDielShow", choiceLabel = L["UI_SHOW"], stays = true,
        switch = "minimapDielSnap", switchLabel = SNAP },
    { key = "minimapCoords", label = L["UI_COORDINATES"], name = "ForeverClassicUIMinimapCoordsHome", w = 90, h = 10,
        section = L["UI_MINIMAP"], piece = true, choice = "minimapCoordsShow", choiceLabel = L["UI_SHOW"], stays = true,
        switch = "minimapCoordsSnap", switchLabel = SNAP },
    -- Our buttons on the ring (Map/MinimapButton.lua); the options button is fixed while the addon bag holds it.
    { key = "minimapOptionsButton", label = L["OPT_minimapButton"], name = "ForeverClassicUIMinimapButton", w = 32, h = 32,
        section = L["UI_MINIMAP"], piece = true, ringKey = "minimapButtonAngle", fixedIf = "minimapCollector",
        ringIf = "minimapButtonSnap", switch = "minimapButtonSnap", switchLabel = SNAP },
    { key = "minimapAddonBag", label = L["MAP_ADDON_BUTTONS"], name = "ForeverClassicUIMinimapCollector", w = 32, h = 32,
        section = L["UI_MINIMAP"], piece = true, ringKey = "minimapCollectorAngle", choice = "addonBagShow", choiceLabel = L["UI_SHOW"],
        ringIf = "minimapCollectorSnap", switch = "minimapCollectorSnap", switchLabel = SNAP },
    -- Era's quest watch (Quest/QuestWatch.lua), under the minimap until placed; moved in the game's own edit mode as the
    -- objective tracker it stands for (#347), one place for every layout as it always had.
    { key = "questWatch", label = L["UI_QUEST_WATCH"], name = "ForeverClassicUIQuestWatch", w = 200, h = 80, piece = true,
        gameEdit = true, global = true, dressed = function() return ns.LayQuestWatch ~= nil end,
        gameIf = function() return ns.QuestWatchFrame ~= nil and ns.QuestWatchFrame() ~= nil end },
    -- The classic bar's gryphons (Bar/BandArt.lua), on the band ends until placed.
    { key = "gryphonLeft", label = L["UI_GRYPHON_LEFT"], name = "ForeverClassicUIGryphonLeft", w = 128, h = 128,
        piece = true, gameEdit = true, choice = "gryphonLeftShow", choiceLabel = L["UI_SHOW"], note = GryphonNote },
    { key = "gryphonRight", label = L["UI_GRYPHON_RIGHT"], name = "ForeverClassicUIGryphonRight", w = 128, h = 128,
        piece = true, gameEdit = true, choice = "gryphonRightShow", choiceLabel = L["UI_SHOW"], note = GryphonNote },
    -- Its status row hangs 26 under the title: the drag strip is the title bar alone, or it took the status button's clicks.
    { key = "social", label = L["UI_SOCIAL"], name = "FriendsFrame", w = 338, h = 424, client = true,
        stripH = function() return ns.db.socialTitleDrag == true and 24 or nil end,
        over = { "FriendsFrameStatusDropdown", "FriendsFrameBattlenetFrame" },   -- lifted over the drag strip, so they keep their clicks
        dressed = function() return Dressing("panelSocial") end },
    -- Dressed as the social window, the group finder stands in its place at its size.
    { key = "groupFinder", label = L["OPT_groupFinder"], name = "LFGParentFrame", w = 338, h = 424, client = true,
        follows = "social", followIf = "groupFinder", followX = 0, followY = 0,
        dressed = function() return ns.ModuleInForce("groupFinder") end },
    -- An NPC's windows (quest, gossip, shop, trainer) open one at a time on one spot: one place, lock and size.
    { key = "questGiver", label = L["UI_QUEST_GIVER"], name = "QuestFrame", w = 338, h = 427, client = true,
        dressed = function() return Dressing("panelQuest") end },
    { key = "gossip", label = L["UI_GOSSIP"], name = "GossipFrame", w = 338, h = 427, client = true,
        follows = "questGiver", followX = 0, followY = 0, followSize = true,
        dressed = function() return Dressing("panelGossip") end },
    -- The trainer's Train pad is laid by measure (UI/SecurePad.lua), so it follows the window's size.
    { key = "merchant", label = L["UI_MERCHANT"], name = "MerchantFrame", w = 336, h = 444, client = true,
        follows = "questGiver", followX = 0, followY = 0, followSize = true,
        dressed = function() return Dressing("panelMerchant") end },
    { key = "trainer", label = L["UI_TRAINER"], name = "ClassTrainerFrame", w = 338, h = 424, client = true,
        follows = "questGiver", followX = 0, followY = 0, followSize = true,
        dressed = function() return ns.ModuleInForce("trainer") end },
    -- The bag windows as one window (Modules/ClassicUIForever_Bags/BagStack.lua): its frame is the bag window in use (the
    -- one bag, else the backpack), so its lock, drag strip and grip are on that window as on any other; the rest of the
    -- stack follows it at its size. While the classic bags are on.
    { key = "bags", label = L["GROUP_BAGS"], name = "ContainerFrameCombinedBags", w = 192, h = 240, laid = true,
        stripH = 24, frame = function() return ns.BagWindowFrame and ns.BagWindowFrame() or nil end,
        spot = function(w, h) return ns.BagStackSpot and ns.BagStackSpot(w, h) end,
        dressed = function() return ns.LayBagStack ~= nil and ns.ModuleInForce("bags") end },
}

-- The other micro buttons on the minimap ring: Map/MinimapMicro.lua names its frames and angles the same way.
local RING_MICROS = { { "Character", L["OPT_hideMicroCharacter"] }, { "Spellbook", L["OPT_hideMicroSpellbook"] },
    { "Talents", L["OPT_hideMicroTalents"] }, { "Professions", L["OPT_hideProfessionsButton"] },
    { "QuestLog", L["OPT_hideMicroQuestLog"] }, { "Legacy", L["OPT_hideMicroLegacy"] },
    { "WorldMap", L["OPT_hideMicroWorldMap"] }, { "Guild", L["OPT_hideMicroGuild"] },
    { "Collections", L["OPT_hideMicroCollections"] }, { "Help", L["OPT_hideMicroHelp"] },
    { "GameMenu", L["OPT_hideMicroGameMenu"] }, { "Shop", L["OPT_hideMicroShop"] },
    { "Housing", L["OPT_hideMicroHousing"] } }
-- Retail's alone (Map/MinimapMicro.lua makes them only there). The queue eye too: retail's game edit mode has no box
-- for it (Forever's has), so ours holds its Stay on minimap and drags it round the ring; off the rim it stays put.
if not ns.OnForever() then
    RING_MICROS[#RING_MICROS + 1] = { "Achievements", L["OPT_hideMicroAchievements"] }
    RING_MICROS[#RING_MICROS + 1] = { "Journal", L["OPT_hideMicroJournal"] }
    local function OnRim() return ns.EyeOnRing ~= nil and ns.EyeOnRing() end
    ns.WINDOW_LIST[#ns.WINDOW_LIST + 1] = { key = "minimapEye", label = L["OPT_hideMicroGroupFinder"],
        name = "ForeverClassicUIEyeSize", w = 32, h = 32, section = L["UI_MINIMAP"], piece = true, ringKey = "lfgButtonAngle",
        switch = "eyeSnapMinimap", switchLabel = L["MAP_EYE_SNAP"], fixedIf = function() return not OnRim() end,
        dressed = function() return ns.MM ~= nil and ns.MM.active end,
        sizeBase = function() return OnRim() and Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale() or 1 end }
end
for _, micro in ipairs(RING_MICROS) do
    ns.WINDOW_LIST[#ns.WINDOW_LIST + 1] = { key = "minimap" .. micro[1], label = micro[2],
        name = "ForeverClassicUIMinimap" .. micro[1] .. "Button", w = 32, h = 32, section = L["UI_MINIMAP"], piece = true,
        ringKey = "minimap" .. micro[1] .. "Angle", choice = "groupFinderButtonShow", choiceLabel = L["UI_SHOW"],
        ringIf = "minimap" .. micro[1] .. "Snap", switch = "minimap" .. micro[1] .. "Snap", switchLabel = SNAP }
end

-- An entry's window; none for a padHost one inside the game's spell window (gamepad on at login), which places it.
-- frame: the window is whichever its function names now (the bags': the one bag or the backpack).
function ns.WindowFrame(entry)
    if entry.padHost and ns.padSession then return nil end
    if entry.frame then return entry.frame() end
    return _G[entry.name]
end
