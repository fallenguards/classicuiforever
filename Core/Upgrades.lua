local _, ns = ...

-- The saved settings' upgrades (Core/Core.lua Migrate, at the core's ADDON_LOADED, before the defaults fill). In the
-- core: a module addon's files load after that, and its settings in the account and profiles upgrade even while it
-- is off. Each takes the account and every profile from one dbVersion to the next.

-- The windows Classic style windows dressed at dbVersion 19 (the Windows module's Panels.lua WINDOWS, its keyed
-- entries; tools/tests/windows_switch_test.lua holds the two lists equal).
local GAME_WINDOW_KEYS = { "panelMerchant", "panelMail", "panelSocial", "panelChannels", "panelQuest",
    "panelGossip", "panelTrade", "panelTaxi", "panelDressUp", "panelStable", "panelBooks", "panelTabard",
    "panelCharter", "panelGuildControl", "panelBank", "panelInspect", "panelMacros", "panelAuction",
    "panelCommunities", "panelJournal", "panelAchievements", "panelGuildBank", "panelCalendar", "panelSocketing",
    "panelAddons", "panelHelp", "panelClock", "panelClickBinding", "panelCooldowns", "panelLootHistory" }
-- Our options button's name among the minimap's addon buttons: the one value, the Minimap module's MM.OUR_BUTTON too.
local OUR_BUTTON = "ForeverClassicUIMinimapButton"
ns.MINIMAP_OUR_BUTTON = OUR_BUTTON
-- The minimap's pieces with a Show, Hover and Hide pick (Map/Minimap.lua).
ns.MINIMAP_SHOW_IDS = { "MinimapZone", "MinimapTracking", "MinimapTrackingIcon", "MinimapMail", "MinimapZoomIn", "MinimapZoomOut",
    "MinimapClock", "MinimapDiel", "MinimapCalendar", "MinimapCoords", "MinimapDifficulty", "MinimapAddonButtons" }

-- Turned on with One bar from 0.31.0 to 0.34.0 and left on when it was turned off (Bar/BandShape.lua reads it too).
-- t: the account's full values or a profile's differences. Any art still hidden counts: a save had the micro and bag
-- art hidden with the key ring's shown again.
local ONE_BAR_ART = { "hideBagsArt", "hideMicroArt", "keyRingArtHidden" }
function ns.OneBarArtLeftOn(t)
    if t.oneBar == true then return false end
    for _, k in ipairs(ONE_BAR_ART) do
        if t[k] == true then return true end
    end
    return false
end

-- fn(profile) for every saved profile (its differences from the account's values).
function ns.EachProfile(fn)
    for _, shot in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
        if type(shot) == "table" then fn(shot) end
    end
end
local EachProfile = ns.EachProfile

-- The eye showed only with the micro button hidden: an install from before with that button showing keeps no eye, in the
-- account and every profile. Runs before the defaults fill.
function ns.KeepGroupFinderEye()
    local db = ns.db
    local function Keep(t)
        if t.hideMicroButtons == false or t.hideMicroGroupFinder == false then t.lfgMinimapButton = false end
    end
    Keep(db)
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" then Keep(shot) end
    end
    db.dbVersion = 8
end

-- Runs before the defaults fill.
function ns.KeepBarArt()
    ns.db.barArtKeep = true
    ns.db.dbVersion = 9
end

-- Legacy on the minimap by default, where its micro button is hidden (it had no other way in): an install from before
-- with that button showing gets no icon, in the account and every profile. Runs before the defaults fill.
function ns.KeepLegacyIcon()
    local db = ns.db
    local function Keep(t)
        if t.hideMicroButtons == false or t.hideMicroLegacy == false then t.legacyMinimapButton = false end
    end
    Keep(db)
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" then Keep(shot) end
    end
    db.dbVersion = 10
end

-- The tracker's three boxes became one choice: an install from before keeps what it showed (the watch over hidden, hidden
-- over the look), in the account and every profile. Runs before the defaults fill.
function ns.OneTrackerChoice()
    local db = ns.db
    local function Keep(t)
        if t.questWatch == true then
            t.questTracker, t.hideObjectiveTracker = false, false
        elseif t.hideObjectiveTracker == true then
            t.questTracker = false
        elseif t.questTracker == false then
            t.gameObjectiveTracker = true
        end
    end
    Keep(db)
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" then Keep(shot) end
    end
    db.dbVersion = 11
end

-- The options button's default spot left the tracking glass (200 to 213): one never dragged follows, in the account and
-- every profile. Runs before the defaults fill.
function ns.FreeOptionsButton()
    local db = ns.db
    if db.minimapButtonAngle == 200 then db.minimapButtonAngle = nil end
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" and shot.minimapButtonAngle == 200 then shot.minimapButtonAngle = nil end
    end
    db.dbVersion = 12
end

-- The saved default (132) stood on the group finder eye: one never dragged takes a clear spot, in the account and
-- every profile. Runs before the defaults fill.
function ns.FreeAddonBag()
    local db = ns.db
    if db.minimapCollectorAngle == 132 then db.minimapCollectorAngle = nil end
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" and shot.minimapCollectorAngle == 132 then shot.minimapCollectorAngle = nil end
    end
    db.dbVersion = 13
end

-- The achievements button (retail's; 1.x had none) became hidden by default: an install from before keeps it showing, in
-- the account and every profile, until a classic layout reset. Runs before the defaults fill.
function ns.KeepAchievementsButton()
    local db = ns.db
    if db.hideMicroAchievements == nil then db.hideMicroAchievements = false end
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" and shot.hideMicroAchievements == nil then shot.hideMicroAchievements = false end
    end
    db.dbVersion = 14
end

-- Side tabs always up, or (the option off) seen only while the mouse is near one. The client re-shows them on every
-- open, so they are made transparent, never hidden, and keep the mouse to be found.
-- dbVersion 16: the tabs' checkbox became three picks; where Always was ticked, on hover is not on as well.
function ns.OneProfTabsChoice()
    if ns.db.professionTabs == true then ns.db.professionTabsHover = false end
end

-- dbVersion 18: Snap to minimap is new. Existing installs decide at the first look (Decide), in the account and every
-- profile; the active profile is read after.
function ns.EyeSnapToDecide()
    local db = ns.db
    local function Mark(t)
        if t.eyeSnapMinimap == nil then t.eyeSnapMinimap = "auto" end
    end
    Mark(db)
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" then Mark(shot) end
    end
    db.dbVersion = 18
end

-- dbVersion 19: Hide buff arrow became this drop down; unticked, it picks shown (the account and every profile).
function ns.BuffArrowChoice()
    local db = ns.db
    local function Pick(t)
        if t.hideBuffArrow == false then t.buffArrowShown, t.buffArrowHover = true, false end
        t.hideBuffArrow = nil
    end
    Pick(db)
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" then Pick(shot) end
    end
end

-- dbVersion 19: Elite frames forced the dragon on every target; on before, NPCs keep it (the account and every profile).
function ns.KeepEliteNPCs()
    local db = ns.db
    local function Keep(t)
        if t.eliteFrames == true and t.eliteUnitNPCs == nil then t.eliteUnitNPCs = true end
    end
    Keep(db)
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" then Keep(shot) end
    end
end

-- dbVersion 19: Window frames became Classic style windows, which every window option needs. Off before, it stays as it
-- looked: the switch on, every one of its windows unticked (the account and every profile).
function ns.KeepGameWindowsOff()
    local db = ns.db
    local function Keep(t, profile)
        if t.panels ~= false then return end
        t.panels = not profile or nil
        for _, key in ipairs(GAME_WINDOW_KEYS) do t[key] = false end
    end
    Keep(db)
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" then Keep(shot, true) end
    end
    db.dbVersion = 19
end

-- dbVersion 19: a save with One bar on keeps its band as it was (latency bar, key ring and page arrows on it).
function ns.KeepOneBarLook()
    local function Keep(t)
        if t.oneBar == true and t.oneBarAlone == nil then t.oneBarAlone = false end
    end
    Keep(ns.db)
    for _, shot in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
        if type(shot) == "table" then Keep(shot) end
    end
end

-- The options button's own pick (always or on hover) became its pick among the addon buttons: one that differed from
-- Addon buttons' is kept over it, in the account and every profile. Runs before the defaults fill.
function ns.KeepOptionsButtonPick()
    local function Keep(t)
        local ours = t.hoverOptionsButton == true and "hover" or "show"
        local all = t.hideMinimapAddonButtons == true and "hide" or t.hoverMinimapAddonButtons == true and "hover" or "show"
        if ours ~= all then
            local picks = type(t.minimapButtonPicks) == "table" and t.minimapButtonPicks or {}
            picks[OUR_BUTTON] = picks[OUR_BUTTON] or ours
            t.minimapButtonPicks = picks
        end
        t.showOptionsButton, t.hoverOptionsButton = nil, nil
    end
    local db = ns.db
    Keep(db)
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" then Keep(shot) end
    end
    db.dbVersion = 20
end

-- dbVersion 22: Main bar alone is gone; One bar alone sets its pieces' own options. A band that was alone keeps its
-- look through them; one that kept its pieces keeps its page arrows, now the modern ones on the gryphon.
function ns.OneBarAloneGone()
    local function Move(t)
        if t.oneBar == true and t.oneBarAlone ~= false then
            t.hideLatencyBar, t.keyRingWithBags = true, true
        elseif t.oneBar == true then
            t.modernPageArrows = true
        end
        t.oneBarAlone = nil
    end
    Move(ns.db)
    for _, shot in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
        if type(shot) == "table" then Move(shot) end
    end
    ns.db.dbVersion = 22
end

-- dbVersion 23: a save left so is told at each login until the player picks (ns.AnnounceOneBarArt); nothing changes unasked.
function ns.NoteOneBarArt()
    local db = ns.db
    local left = ns.OneBarArtLeftOn(db)
    EachProfile(function(shot) left = left or ns.OneBarArtLeftOn(shot) end)
    if left then db.oneBarArtNote = true end
    db.dbVersion = 23
end

-- dbVersion 24: retail's own picks, As key art by default; a Full slot pick stays the one on.
function ns.KeepReagentSlot()
    local function Keep(t)
        if t.reagentBagSlot == true then t.reagentBagKeyArt = false end
    end
    Keep(ns.db)
    for _, shot in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
        if type(shot) == "table" then Keep(shot) end
    end
    ns.db.dbVersion = 24
end

-- dbVersion 25: on by default for new installs; a save from before keeps it off as it was (a profile's too).
function ns.KeepLootRollOff()
    if ns.db.lootRoll == nil then ns.db.lootRoll = false end
    for _, shot in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
        if type(shot) == "table" and shot.lootRoll == nil then shot.lootRoll = false end
    end
    ns.db.dbVersion = 25
end

-- dbVersion 26: Classic style windows is gone, each window its own box, ticked as it was (the account and every profile).
-- Only the switch's own value goes: nothing else is flipped.
function ns.DropWindowsSwitch()
    local db = ns.db
    local function Drop(t) t.panels = nil end
    Drop(db)
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" then Drop(shot) end
    end
    db.dbVersion = 26
end

-- dbVersion 27: an install from before keeps 1.12's spot.
function ns.KeepSideBarSpot()
    local db = ns.db
    if db.sideBarsEra == nil then db.sideBarsEra = false end
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" and shot.sideBarsEra == nil then shot.sideBarsEra = false end
    end
    db.dbVersion = 27
end

-- dbVersion 30: the shop can sit on the 1.x row, hidden by default. A classic bar never showed it, so it stays hidden
-- there; the game's own micro menu keeps the shop as it was (the account and every profile).
function ns.ShopOffRow()
    local db = ns.db
    local function Keep(t)
        if t.classicBar == false then
            if t.hideMicroShop == nil then t.hideMicroShop = false end
        else
            t.hideMicroShop = true
        end
    end
    Keep(db)
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" then Keep(shot) end
    end
    db.dbVersion = 30
end

-- dbVersion 32: Hide key ring art too (with the bags' art) is one row with Hide key ring art (#205), in every profile.
function ns.OneKeyRingArtRow()
    local function Fold(t)
        if t.keyRingArtWithBags == true and t.hideBagsArt == true then t.keyRingArtHidden = true end
        t.keyRingArtWithBags = nil
    end
    Fold(ns.db)
    for _, shot in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
        if type(shot) == "table" then Fold(shot) end
    end
    ns.db.dbVersion = 32
end

-- The page became the default (0.47.0): on for everyone, in the account and every profile. Runs before the defaults fill.
function ns.PaneOnPaper()
    local db = ns.db
    db.questMapPanePaper = true
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" then shot.questMapPanePaper = nil end
    end
    db.dbVersion = 33
end

-- dbVersion 34: hidden by default (Era had no such tabs); only Always kept, on hover moves to hidden.
function ns.ProfTabsHidden()
    local db = ns.db
    if db.professionTabs ~= true then
        db.professionTabsHover, db.professionTabsHidden = false, true
    end
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" and shot.professionTabs ~= true then
            shot.professionTabsHover, shot.professionTabsHidden = nil, nil
        end
    end
    db.dbVersion = 34
end

-- dbVersion 35: the finder's Who side tab hidden for every install (dbVersion 28 had kept it for installs from before);
-- Hide Who side tab under Social turns it back.
function ns.HideFinderWhoNow()
    local db = ns.db
    db.hideFinderWho = true
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" then shot.hideFinderWho = nil end
    end
    db.dbVersion = 35
end

-- dbVersion 37: autorun came to the left stick's press, as the gamepad interface has it; a save from before had none.
function ns.PadAutorunStick()
    local function Take(t)
        if t.padAutorunKey == "" then t.padAutorunKey = "PADLSTICK" end
    end
    Take(ns.db)
    for _, shot in pairs(type(ns.db.profiles) == "table" and ns.db.profiles or {}) do
        if type(shot) == "table" then Take(shot) end
    end
    ns.db.dbVersion = 37
end

-- dbVersion 38: bags already moved stay where the player sees them (the old hold above) until moved in edit mode.
function ns.KeepBagsSpot()
    ns.db.bagsOldSpot = {}
    ns.db.dbVersion = 38
end

-- dbVersion 39: the key ring's Show, one pick of three in its edit mode box (shown, with the bags, hidden), kept with
-- the layout as Hide key ring was. Key ring with the bags was a profile's box: each profile's goes into the picks its
-- layouts keep and the old picks they start from; a hidden key ring stays hidden. A record that has the pick is left.
local function KeyRingPick(record, withBags)
    if type(record) ~= "table" or record.keyRingShown ~= nil then return end
    local hidden = record.hideKeyRing == true
    record.keyRingWithBags = not hidden and withBags == true
    record.keyRingShown = not hidden and withBags ~= true
end

-- Every record under a store of layout picks (by profile, then by layout), each with its profile's old box.
local function KeyRingPicksUnder(root, withBags)
    if type(root) ~= "table" then return end
    for profile, records in pairs(root) do
        if type(records) == "table" then
            for _, record in pairs(records) do KeyRingPick(record, withBags[profile]) end
        end
    end
end

function ns.KeyRingShowPicks()
    local db = ns.db
    local profiles = type(db.profiles) == "table" and db.profiles or {}
    local withBags = {}
    for name, shot in pairs(profiles) do
        if type(shot) == "table" then withBags[name] = shot.keyRingWithBags == true end
    end
    -- Kept for the layouts a character keeps for itself, read at its login (ns.KeyRingShowOwn).
    db.keyRingWithBagsOld = withBags
    KeyRingPick(db, db.keyRingWithBags)
    -- A profile's own values too: a save from before the layouts kept these takes its old picks from them.
    for name, shot in pairs(profiles) do
        if type(shot) == "table" then KeyRingPick(shot, withBags[name]) end
    end
    KeyRingPicksUnder(db.layoutPicks, withBags)
    if type(db.profileLayoutOld) == "table" then
        for name, record in pairs(db.profileLayoutOld) do KeyRingPick(record, withBags[name]) end
    end
    db.dbVersion = 39
end

-- dbVersion 41: Era's bank bags on for every install. A save at 40 had them written off (the account and every profile)
-- by a step since dropped: that off goes, so the default stands.
function ns.BankBagsOn(saved)
    local db = ns.db
    if saved == 40 then
        if db.bankBags == false then db.bankBags = nil end
        for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
            if type(shot) == "table" and shot.bankBags == false then shot.bankBags = nil end
        end
    end
    db.dbVersion = 41
end

-- This character's own layouts' picks (the account's upgraded with the save), once their store is read.
function ns.KeyRingShowOwn()
    if not ns.char then return end
    local withBags = type(ns.db.keyRingWithBagsOld) == "table" and ns.db.keyRingWithBagsOld or {}
    KeyRingPicksUnder(ns.char.layoutPicks, withBags)
end

-- Old saves: one hide key for both zoom buttons, the calendar and the tracking icon on or off.
function ns.MigrateMinimapShow(db)
    if db.classicTracking ~= nil then
        if db.classicTracking == false then db.hideMinimapTrackingIcon = true end
        db.classicTracking = nil
    end
    if db.hideMinimapZoom ~= nil then
        if db.hideMinimapZoom then db.hideMinimapZoomIn, db.hideMinimapZoomOut = true, true end
        db.hideMinimapZoom = nil
    end
    if db.minimapCalendar ~= nil then
        if db.minimapCalendar == false then db.hideMinimapCalendar = true end
        db.minimapCalendar = nil
    end
    for _, list in ipairs({ db.windowPos, db.windowScale }) do
        if type(list) == "table" then list.minimapZoom = nil end
    end
    for _, id in ipairs(ns.MINIMAP_SHOW_IDS) do
        if db["hide" .. id] or db["hover" .. id] then db["show" .. id] = false end
        if db["hide" .. id] then db["hover" .. id] = false end
    end
end

-- Hide professions button moved under Hide micro buttons: its parent turns on for it once.
function ns.MergeMicroHide()
    local db = ns.db
    if db.microHideMerged then return end
    if db.hideProfessionsButton then db.hideMicroButtons = true end
    db.microHideMerged = true
end
