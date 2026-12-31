local _, ns = ...
local L = ns.L

-- Module addons: game addons grouped under this one (## Group), loaded only while the game's AddOns list has them on
-- for this character; that list is the switch. Desired (the list), running (attached) and each owned setting's
-- outcome (the ledger) stay apart. A module's game settings go back through the ledger when it is turned off.

-- keys: the settings that need the module's code (grayed while it is off). Out of them: rows that only mirror a game
-- setting from the core (Core/Core.lua KeyEffects: quest levels, colors, auto track) and the Bags page's bag bar (the band's).
-- cvars: name -> the older builds' saved copy (a db key) and the value we wrote, or true when there is none.
local MODULES = {
    ActionBars = { addon = "ClassicUIForever_ActionBars", label = "GROUP_ACTION_BARS",
        keys = { bagsAboveRow = true, bagsBackpackOnly = true, bagsBesideBars = true, bagsFoldAlt = true, bagsFoldAltRight = true, bagsFoldCtrl = true, bagsFoldCtrlRight = true, bagsFoldShift = true, bagsFoldShiftRight = true, bagsTight = true, bandHoldsBars = true, bar2Left = true, bar2Over = true, bar2Right = true, buttons = true, castAnim = true, classicBar = true, classicBarSize = true, eraBagSize = true, gryphonsOverBars = true, hideBagsAlways = true, hideBagsArt = true, hideBagsHover = true, hideBagsOpen = true, hideGryphonLeft = true, hideGryphonRight = true, hideKeyRing = true, hideKeyText = true, hideLatencyBar = true, hideMicroAchievements = true, hideMicroArt = true, hideMicroButtons = true, hideMicroCharacter = true, hideMicroCollections = true, hideMicroGameMenu = true, hideMicroGroupFinder = true, hideMicroGuild = true, hideMicroHelp = true, hideMicroKeepSize = true, hideMicroKeepWidth = true, hideMicroLegacy = true, hideMicroQuestLog = true, hideMicroShop = true, hideMicroSpellbook = true, hideMicroSpread = true, hideMicroTalents = true, hideMicroWorldMap = true, hideProfessionsButton = true, hideStanceBar = true, keyRingArtHidden = true, keyRingShown = true, keyRingWithBags = true, microTips = true, modernPageArrows = true, oneBar = true, reagentBagHidden = true, reagentBagHover = true, reagentBagKeyArt = true, reagentBagRound = true, reagentBagSlot = true, reagentBagSquished = true, showBags = true, showGryphonLeft = true, showGryphonRight = true, squareIcons = true, statusBarBacking = true, xpBarText = true, xpTipRested = true },
        cvars = {} },
    Gamepad = { addon = "ClassicUIForever_Gamepad", label = "GROUP_GAMEPAD",
        keys = { padClassic = true, padCursorMenu = true, padCursorSticks = true, padFace = true, padFaceAbove = true, padFaceBar = true, padFaceLeft = true, padFaceRight = true, padGlowDim = true, padGlowLit = true, padGlowOff = true, padGroupsBars = true, padGroupsCustom = true, padGroupsRun = true, padInteract = true, padMarkBoth = true, padMarkIcon = true, padMarkNone = true, padMarkPlate = true, padRangeFar = true, padRangeNear = true, padRangeNormal = true, padTargetCone = true, padTargetGamepad = true, padTargetLock = true, padTargetTab = true, padTrigSwap = true },
        cvars = {} },
    UnitFrames = { addon = "ClassicUIForever_UnitFrames", label = "GROUP_UNIT_FRAMES",
        keys = { barUnitTips = true, buffArrow = true, buffArrowHidden = true, buffArrowHover = true, buffArrowShown = true, castBarInterrupter = true, cooldownManager = true, castBarShake = true, castBars = true, classColorHealth = true, classColorHealthEnemies = true, classColorHealthFocus = true, classColorHealthFriends = true, classColorHealthPlayer = true, classColorHealthTarget = true, classColorNames = true, classColorNamesEnemies = true, classColorNamesFocus = true, classColorNamesFriends = true, classColorNamesPlayer = true, classColorNamesTarget = true, classicStatusFont = true, comboPoints = true, damageFlash = true, druidMana = true, druidManaGlowAround = true, druidManaGlowBehind = true, druidManaGlowOver = true, eliteFrameFocus = true, eliteFramePlayer = true, eliteFrameTarget = true, eliteFrames = true, eliteUnitNPCs = true, eliteUnitPlayers = true, hideCombatGlow = true, hideFrameHint = true, hideRestGlow = true, hideThreatGlow = true, honorBadge = true, hoverBothNumbers = true, mirrorTimers = true, nameBoxFocus = true, nameBoxPlayer = true, nameBoxTarget = true, plainNumbers = true, raidManagerEdge = true, raidManagerHover = true, resourceDisplay = true, swingFlash = true, swingTimers = true, thickHealth = true, thickHealthFocus = true, thickHealthMana = true, thickHealthName = true, thickHealthPlayer = true, thickHealthTarget = true, threatNumber = true, threatNumberGrouped = true, unitClassIcons = true, unitFrameBoss = true, unitFrameFocus = true, unitFrameParty = true, unitFramePet = true, unitFramePlayer = true, unitFrameTarget = true, unitFrames = true },
        cvars = {} },
    DamageMeter = { addon = "ClassicUIForever_DamageMeter", label = "GROUP_DAMAGE_METER",
        keys = { damageMeter = true },
        cvars = {} },
    Bags = { addon = "ClassicUIForever_Bags", label = "GROUP_BAGS",
        keys = { bags = true, bankBags = true, hideBankTabs = true, hideBagCleanup = true, hideBagSearch = true, hideItemQuality = true, hideJunkCoin = true, hideLockedSlots = true, oneBag = true, oneBagBagSlots = true, oneBagKeyring = true, oneBagPlainSlots = true, oneBagSplitBag = true, oneBagSplitNone = true, oneBagSplitType = true, plainQuestItems = true, reagentBagCombined = true, reagentBagTint = true, reagentSlotsFirst = true, reagentSlotsLast = true },
        cvars = {} },
    WorldMap = { addon = "ClassicUIForever_WorldMap", label = "GROUP_MAP",
        keys = { hideMapQuestButton = true, mapCoords = true, mapCursorCoords = true, mapFade = true, mapMarkers = true, mapNavBar = true, mapNavClassic = true, mapNavNone = true, mapOptions = true, mapOptionsHidden = true, mapOptionsHover = true, mapPlayerCoords = true, mapQuestCombined = true, mapQuestCombinedPaper = true, mapUnlocked = true, mapWritMarkers = true, questMapPane = true, questMapPanePaper = true, worldMap = true },
        cvars = {} },
    Windows = { addon = "ClassicUIForever_Windows", label = "MODULE_NAME_WINDOWS",
        keys = { characterSheet = true, clientMenus = true, collectionsWindow = true, communitiesButton = true, communitiesNoGuildTab = true, equipmentQuickButton = true, gameMenu = true, gameObjectiveTracker = true, groupFinder = true, guildClassColors = true, guildRoster = true, hideFinderWho = true, hideObjectiveTracker = true, hideBuybackArrow = true, hideSellJunk = true, hideSheetQuality = true, hideTrackerHeader = true, hideWhoTab = true, legacyWindow = true, lootRoll = true, lootWindow = true, panelAchievements = true, panelAddons = true, panelAuction = true, panelBank = true, panelBooks = true, panelCalendar = true, panelChannels = true, panelCharter = true, panelClickBinding = true, panelClock = true, panelCommunities = true, panelCooldowns = true, panelDressUp = true, panelGossip = true, panelGuildBank = true, panelGuildControl = true, panelHelp = true, panelInspect = true, panelJournal = true, panelLootHistory = true, panelMacros = true, panelMail = true, panelMerchant = true, panelQuest = true, panelSocial = true, panelSocketing = true, panelStable = true, panelTabard = true, panelTaxi = true, panelTrade = true, panels = true, profBookBands = true, profBookBig = true, professionTabs = true, professionTabsHidden = true, professionTabsHover = true, professionsBook = true, questLog = true, questLogDual = true, questLogSearch = true, questTracker = true, questWatch = true, questWatchSteady = true, settingsPanel = true, sheetEnchantGlow = true, socialTitleDrag = true, spellBook = true, spellBookCollectionsTab = true, spellBookOutfitsTab = true, spellBookFlyouts = true, spellBookHidePassives = true, spellBookSearch = true, spellBookTopRank = true, statPanes = true, statsSearch = true, talents = true, tooltips = true, tradeSkill = true, tradeSkillByDifficulty = true, tradeSkillByLevel = true, tradeSkillDual = true, tradeSkillSearch = true, trainer = true, trainerSearch = true, trainingOwnWindow = true, weaponSkillDetail = true, whoList = true },
        cvars = {} },
    Minimap = { addon = "ClassicUIForever_Minimap", label = "GROUP_MINIMAP",
        keys = { calendarBehind = true, calendarRing = true, calendarZone = true, characterMinimapButton = true, collectionsMinimapButton = true, gameMenuMinimapButton = true, guildMinimapButton = true, helpMinimapButton = true, hideBorderAddons = true, hideBorderCalendar = true, hideBorderClock = true, hideBorderDayNight = true, hideBorderIcons = true, hideBorderMail = true, hideBorderTracking = true, hideBorderZoom = true, hideButtonBorders = true, hideMinimapAddonButtons = true, hideMinimapBorder = true, hideMinimapCalendar = true, hideMinimapClock = true, hideMinimapCoords = true, hideMinimapDiel = true, hideMinimapHeader = true, hideMinimapMail = true, hideMinimapNorth = true, hideMinimapTracking = true, hideMinimapTrackingIcon = true, hideMinimapZone = true, hideMinimapZoomIn = true, hideMinimapZoomOut = true, hoverAddonBag = true, hoverGroupFinderButton = true, hoverMinimapAddonButtons = true, hoverMinimapCalendar = true, hoverMinimapClock = true, hoverMinimapCoords = true, hoverMinimapDiel = true, hoverMinimapMail = true, hoverMinimapTracking = true, hoverMinimapTrackingIcon = true, hoverMinimapZone = true, hoverMinimapZoomIn = true, hoverMinimapZoomOut = true, legacyMinimapButton = true, lfgMinimapButton = true, microMinimapButtons = true, minimap = true, minimapButton = true, minimapCollector = true, minimapShiftDrag = true, minimapSquare = true, minimapToggleButton = true, professionsMinimapButton = true, questLogMinimapButton = true, shopMinimapButton = true, showAddonBag = true, showGroupFinderButton = true, showMinimapAddonButtons = true, showMinimapCalendar = true, showMinimapClock = true, showMinimapCoords = true, showMinimapDiel = true, showMinimapMail = true, showMinimapTracking = true, showMinimapTrackingIcon = true, showMinimapZone = true, showMinimapZoomIn = true, showMinimapZoomOut = true, spellbookMinimapButton = true, talentsMinimapButton = true, trackingSameSize = true, worldMapMinimapButton = true },
        cvars = {} },
    Chat = { addon = "ClassicUIForever_Chat", label = "GROUP_CHAT",
        keys = { chatScrollBar = true, classicChat = true, hideChatBottom = true, hideChatButtons = true, hideChatButtonsHover = true, hideChatChannels = true, hideChatEditFrame = true, hideChatFriends = true, hideChatMenu = true, hideChatScroll = true, hideChatTabs = true, hoverChatEditFrame = true, hoverChatTabs = true, showChatEditFrame = true, showChatTabs = true },
        cvars = {} },
    Nameplates = { addon = "ClassicUIForever_Nameplates", label = "GROUP_NAMEPLATES",
        keys = { namePlates = true, classColorPlates = true, fullPlates = true, platesOneSize = true },
        cvars = { nameplateSimplifiedTypes = { key = "savedSimplifiedTypes", ours = 0 } } },
}

local moduleOfKey, ownerOfCVar, legacyOf, idOfAddon = {}, {}, {}, {}
for id, m in pairs(MODULES) do
    m.id = id
    idOfAddon[m.addon] = id
    for key in pairs(m.keys) do moduleOfKey[key] = id end
    for name, legacy in pairs(m.cvars) do
        ownerOfCVar[name] = id
        if type(legacy) == "table" then legacyOf[name] = legacy end
    end
end

-- A game setting a module owns: the whole addon's generic hand-back (cvarWas) leaves it to the module's own path.
function ns.ModuleOwnsCVar(name)
    return ownerOfCVar[name] ~= nil or (ns.db ~= nil and ns.db.cvarOwner ~= nil and ns.db.cvarOwner[name] ~= nil)
end

local running = {}   -- id -> true once its addon attached this session
local released = {}  -- id -> true after its hand-back while it still runs: its writers stand down

-- This character as the game's AddOns list names it (Options/Layout.lua's scope).
local function Me() return UnitGUID("player") end

function ns.ModuleReleased(id) return released[id] == true end

-- The AddOns list's state for this character; nil when the game cannot say.
function ns.ModuleDesired(id)
    local m, me = MODULES[id], Me()
    local state = C_AddOns and C_AddOns.GetAddOnEnableState
    if not (m and state and me) then return nil end
    local ok, value = pcall(state, m.addon, me)
    if not ok or type(value) ~= "number" then return nil end
    return value > 0
end

-- Installed: the game knows the folder (a missing one answers MISSING).
function ns.ModuleInstalled(id)
    local m = MODULES[id]
    local info = C_AddOns and C_AddOns.GetAddOnInfo
    if not (m and info) then return false end
    local ok, _, _, _, _, reason = pcall(info, m.addon)
    return ok and reason ~= "MISSING"
end

-- A feature setting of a module that does not run now, or was handed back this session, is off whatever its saved box
-- says. A standalone piece has no module addons: its package filter decides, as before.
function ns.ModuleKeyOff(key)
    if ns.PACKAGE then return false end
    local id = moduleOfKey[key]
    return id ~= nil and (not running[id] or released[id] == true)
end

-- A module's setting for a reader outside that module (the core, another module): false while the module is off, else
-- the saved value. The one way to read it there: the checker (MODULEKEY) takes no raw read of another module's setting.
function ns.ModuleSetting(key)
    if not ns.db or ns.ModuleKeyOff(key) then return false end
    return ns.db[key]
end


-- A module addon's first file: its namespace reads and writes ours. In a standalone piece its files are ours already.
function ForeverClassicUI_AttachModule(addon, moduleNs)
    local id = idOfAddon[addon]
    if not id then return false end
    if moduleNs ~= ns and getmetatable(moduleNs) == nil then
        setmetatable(moduleNs, { __index = ns, __newindex = ns })
    end
    running[id] = true
    return true
end

-- The game names a module addon, not the core, where moved code is blamed (a blocked call) or listed (the AddOns list).
function ns.IsModuleAddon(addon) return idOfAddon[addon] ~= nil end

-- The modules not running this session, for the status report.
function ns.ModulesNotRunning()
    local off = {}
    if ns.PACKAGE then return off end
    for id in pairs(MODULES) do
        if not running[id] then off[#off + 1] = id end
    end
    table.sort(off)
    return off
end

------------------------------------------------------------------ ledger: game settings a module wrote

-- Per CVar: { owner, was, ours, outcome }. Character-kept CVars under this character's GUID, the rest account-wide.
local function Scope(name)
    return ns.GetCVarPerCharacter(name) and "char" or "account"
end

local function Book(scope, make)
    local db = ns.db
    if not db then return nil end
    local ledger = db.ledger
    if not ledger then
        if not make then return nil end
        ledger = { account = {}, char = {} }
        db.ledger = ledger
    end
    if scope == "account" then return ledger.account end
    local me = Me()
    if not me then return nil end
    if not ledger.char[me] and make then ledger.char[me] = {} end
    return ledger.char[me]
end

local function Live(name)
    local value = ns.GetCVar(name)
    if value ~= nil then return tostring(value) end
end

-- The game's answer is not enough (a refused write can return nothing): a write counts once it reads back.
local function Write(name, value)
    ns.WriteCVar(name, value)
    return Live(name) == tostring(value)
end

-- The dev probes: a setting's ledger entry, and each module's three facts.
function ns.LedgerEntry(name)
    local book = Book(Scope(name))
    return book and book[name]
end

-- A module's write of a game setting it owns: refused while it is released or in a fight (the plate family refuses
-- every addon write there); the value before is kept once, at the first write.
function ns.LedgerWrite(name, value)
    local owner = ownerOfCVar[name]
    if not owner or released[owner] or InCombatLockdown() then return false end
    value = tostring(value)
    local live = Live(name)
    if live == nil then return false end
    local book = Book(Scope(name), true)
    if not book then return false end
    local entry = book[name]
    if live == value and (not entry or entry.ours == value) then return true end
    -- The live value is not ours: the player's (or another addon's) since our last write, so it is the one to give back.
    local before = live
    if entry and entry.ours ~= nil and live == entry.ours then before = entry.was end
    if not Write(name, value) then
        -- A failed write leaves an earlier entry as it was.
        if not entry then book[name] = { owner = owner, was = before, outcome = "failed" } end
        return false
    end
    book[name] = { owner = owner, was = before, ours = value, outcome = "applied" }
    return true
end

-- One setting back: the value before, if the live one is still ours; a newer value (the player's, another addon's) is
-- kept and the entry dropped. A failed write keeps the entry for the next logout.
local function RestoreOne(book, name)
    local entry = book[name]
    if not entry then return end
    local live = Live(name)
    if live == nil then
        entry.outcome = "failed"
        return
    end
    if entry.ours ~= nil and live ~= entry.ours then
        book[name] = nil
        return
    end
    if entry.ours == nil or Write(name, entry.was) then
        book[name] = nil
    else
        entry.outcome = "failed"
    end
end

function ns.LedgerRestoreCVar(name)
    local book = Book(Scope(name))
    if book then RestoreOne(book, name) end
end

-- An older build's copies let go: the live value is no longer the one they were saved under.
function ns.LegacyLetGo(name)
    local legacy, db = legacyOf[name], ns.db
    if not (legacy and db) then return end
    db[legacy.key] = nil
    if db.cvarWas then db.cvarWas[name] = nil end
end

-- An older build's saved copy (Full plates: savedSimplifiedTypes), the one path for it: given back only over the
-- value we wrote (a newer one is kept and the copy let go), kept while the setting reads nothing or the write is
-- refused. The whole addon's older copy of the same setting (cvarWas) goes with it, never written on its own.
function ns.LegacyRestore(name)
    local legacy, db = legacyOf[name], ns.db
    if not (legacy and db) then return true end
    if db.cvarWas then db.cvarWas[name] = nil end
    local saved = db[legacy.key]
    if saved == nil then return true end
    local live = Live(name)
    if live == nil then return false end
    if tonumber(saved) == nil or tonumber(live) ~= legacy.ours then
        db[legacy.key] = nil
        return true
    end
    if not Write(name, saved) then return false end
    db[legacy.key] = nil
    return true
end

-- Every entry of one owner, or of every owner but those still running unreleased (owner nil).
local function RestoreWhere(match)
    local ledger = ns.db and ns.db.ledger
    if not ledger then return end
    local books = { ledger.account, ledger.char[Me() or ""] }
    for _, book in pairs(books) do
        local names = {}
        for name, entry in pairs(book) do
            if match(entry.owner) then names[#names + 1] = name end
        end
        for _, name in ipairs(names) do RestoreOne(book, name) end
    end
end

-- A module's own copy of a game setting's value before ours (cvarWas, kept by ns.SetCVar), noted with its owner and the
-- value we applied (the Gamepad layer's engine settings): given back only over ours and once it reads back, kept while
-- unread or refused, retried by the core at each logout while that module does not run. A newer value stands.
function ns.NoteCVarOwner(name, id, ours)
    if ns.db then ns.DbTable("cvarOwner")[name] = { owner = id, ours = tostring(ours) } end
end
function ns.GiveBackWas(name)
    local db = ns.db
    if not db then return false end
    local owned = db.cvarOwner and db.cvarOwner[name]
    local was = db.cvarWas and db.cvarWas[name]
    if was ~= nil then
        local live = Live(name)
        if live == nil then return false end
        local newer = type(owned) == "table" and owned.ours ~= nil and live ~= owned.ours
        if not newer and not Write(name, was) then return false end
        db.cvarWas[name] = nil
    end
    if db.cvarOwner then db.cvarOwner[name] = nil end
    return true
end
local function GiveBackOwned(match)
    local owners = ns.db and ns.db.cvarOwner
    if not owners then return end
    local names = {}
    for name, entry in pairs(owners) do
        if match(type(entry) == "table" and entry.owner or entry) then names[#names + 1] = name end
    end
    for _, name in ipairs(names) do ns.GiveBackWas(name) end
end

-- Off as if each of its rows were turned off (their own restores, older builds' saved values included, as before),
-- then whatever the ledger holds for it. Its writers stand down for the rest of the session.
function ns.ModuleHandBack(id)
    released[id] = true
    for _, mod in ipairs(ns.modules) do
        if moduleOfKey[mod.key] == id and mod.restore then ns.SafeCall(mod.restore) end
    end
    GiveBackOwned(function(owner) return owner == id end)
    RestoreWhere(function(owner) return owner == id end)
end

-- A held write (Core/Settings.lua) of a released module's setting is dropped, not written after the fight.
function ns.CVarReleased(name)
    local owner = ownerOfCVar[name]
    return owner ~= nil and released[owner] == true
end

------------------------------------------------------------------ switching

local function SetNative(id, on)
    local m, me = MODULES[id], Me()
    local A = C_AddOns
    if not (m and me and A and A.EnableAddOn and A.DisableAddOn) then return false end
    pcall(on and A.EnableAddOn or A.DisableAddOn, m.addon, me)
    if ns.ModuleDesired(id) ~= on then return false end
    if A.SaveAddOns and not pcall(A.SaveAddOns) then
        pcall(on and A.DisableAddOn or A.EnableAddOn, m.addon, me)
        return false
    end
    return true
end

-- Only from a popup's button (ns.ReloadForLayout: the layout work first, as every reload of ours). The options show the
-- new state if the session runs on.
local function Reload()
    if ns.RefreshOptionsWindow then ns.RefreshOptionsWindow() end
    ns.ReloadForLayout()
end

-- Its settings taken again in this session (turned back on, or the list refused the change): its own passes only.
local function Reapply(id)
    released[id] = nil
    for _, mod in ipairs(ns.modules) do
        if moduleOfKey[mod.key] == id then ns.RunModule(mod) end
    end
    if ns.RefreshOptionsWindow then ns.RefreshOptionsWindow() end
end

-- Our options' switch, on the popup's button. Off: hand back first, then the list; if the list refuses, the module
-- takes its settings again (released cleared, its own pass). On while it still runs released this session: no reload.
function ns.SwitchModule(id, on)
    if InCombatLockdown() then return false end
    if on then
        if not SetNative(id, true) then return false end
        if running[id] and released[id] then
            Reapply(id)
            return true
        end
        Reload()
        return true
    end
    ns.ModuleHandBack(id)
    if not SetNative(id, false) then
        Reapply(id)
        return false
    end
    Reload()
    return true
end

-- The popups are made on first use: this file loads before the popup helper (UI/Dialogs.lua) in some builds' order.
-- Each popup carries its own module (its data), so two pages' questions open at once never answer for each other.
local popupsMade
local function MakePopups()
    if popupsMade then return end
    popupsMade = true
    ns.Popup("FCUI_MODULE_OFF", { text = "%s", button1 = L["OPTWIN_TURN_OFF"], button2 = CANCEL,
        OnAccept = function(_, id) if id then ns.SwitchModule(id, false) end end })
    ns.Popup("FCUI_MODULE_ON", { text = "%s", button1 = OKAY, button2 = CANCEL,
        OnAccept = function(_, id) if id then ns.SwitchModule(id, true) end end })
end

-- A module's name, and the options pages it holds (each page's group row names its module, Options/Toggles.lua).
function ns.ModuleName(id)
    local m = MODULES[id]
    return m and L[m.label] or id
end
function ns.ModulePages(id)
    local pages = {}
    for _, entry in ipairs(ns.TOGGLES or {}) do
        if entry.module == id and entry.group then pages[#pages + 1] = entry.group end
    end
    return pages
end

-- The options box's click: nothing changes until the popup's button. A module of several pages names them.
function ns.AskModuleSwitch(id, on)
    local m = MODULES[id]
    if not m or InCombatLockdown() then return end
    MakePopups()
    local text = L[on and "MODULE_ON_ASK" or "MODULE_OFF_ASK"]:format(ns.ModuleName(id))
    local pages = ns.ModulePages(id)
    if #pages > 1 then text = text .. "\n\n" .. L["MODULE_PAGES"]:format(table.concat(pages, ", ")) end
    StaticPopup_Show(on and "FCUI_MODULE_ON" or "FCUI_MODULE_OFF", text, nil, id)
end

------------------------------------------------------------------ the session's end

-- At logout, the last moment our code runs before a reload or a quit: a running module the list now has off (or the
-- whole suite off) gives its settings back; entries of modules that did not run this session (off, missing, a failed
-- hand-back) are tried again here, never at login.
function ns.ModulesLogout()
    if ns.PACKAGE or not ns.db then return end
    local suiteOff = ns.BeingTurnedOff and ns.BeingTurnedOff()
    for id in pairs(MODULES) do
        if running[id] and (suiteOff or ns.ModuleDesired(id) == false) then ns.ModuleHandBack(id) end
    end
    RestoreWhere(function(owner) return owner ~= nil and not running[owner] end)
    GiveBackOwned(function(owner) return not running[owner] end)
    -- Older builds' copies for modules not running here: the same path their own rows use.
    for name, owner in pairs(ownerOfCVar) do
        if not running[owner] then ns.LegacyRestore(name) end
    end
end

function ns.ModuleFacts(id)
    return { installed = ns.ModuleInstalled(id), desired = ns.ModuleDesired(id), running = running[id] == true,
        released = released[id] == true }
end

------------------------------------------------------------------ legacy

-- Builds that set the game's plate style kept the player's: it goes back as the session ends, with or without the
-- Nameplates module. The game's Classic style does not fit the plates it locks (friends in dungeons).
function ns.GiveBackPlateStyle()
    local db = ns.db
    if not db then return end
    local was = db.cvarWas and db.cvarWas.nameplateStyle
    if was == nil then was = db.savedNamePlateStyle end
    db.savedNamePlateStyle = nil
    if db.cvarWas then db.cvarWas.nameplateStyle = nil end
    if was ~= nil then ns.WriteCVar("nameplateStyle", tostring(was)) end
end
