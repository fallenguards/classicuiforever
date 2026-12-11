local _, ns = ...

-- Public API for other addons (global ClassicUIForeverAPI): whether this addon's version of a window stands in for the
-- client's right now, opening it the way its own key does, and its parts under stable names. version rises only when a
-- call changes in a way that breaks callers.

local API = { version = 1 }
ClassicUIForeverAPI = API

local function Shown(frame) return frame ~= nil and frame:IsShown() end

-- "name:<n>" parts: the n in a number, or nil.
local function Numbered(part, prefix)
    local n = type(part) == "string" and part:match("^" .. prefix .. ":(%d+)$")
    return n and tonumber(n)
end

-- "<kind>:<id>" (a collection entry): the kind and the number, or nil.
local function Entry(arg)
    if type(arg) ~= "string" then return nil end
    local kind, id = arg:match("^(%a+):(%d+)$")
    if kind then return kind, tonumber(id) end
end

-- Windows Open and GetFrame support: open(arg) -> shown now; frame() -> the window, nil until built; parts: name -> field;
-- part(frame, part) for numbered parts (patterns lists them for Windows); forever: ours stands in on Forever only.
local WINDOWS = {
    guildRoster = {
        open = function() return ns.OpenGuildRoster() end,
        frame = function() return ns.guild and ns.guild.panel end,
        parts = { list = "listBox", info = "info", control = "control", addMember = "add", showOffline = "offline",
            motd = "motdBox", status = "status" },
    },
    questLog = {
        -- arg: a quest ID to select.
        open = function(questID)
            if not ns.ShowQuestLog then return false end   -- the Quests module off
            ns.ShowQuestLog(questID)
            return Shown(ns.QL.Frame())
        end,
        frame = function() return ns.QL and ns.QL.Frame and ns.QL.Frame() end,
        parts = { abandon = "abandon", share = "share", close = "close" },
    },
    spellBook = {
        -- arg: "pet" for the pet's book, or "spell:<spellID>" for the tab and page that show that spell (out of a fight).
        open = function(which)
            local id = Numbered(which, "spell")
            if not (id and ns.SpellBookShowSpell(id)) then ns.ShowSpellBookBank(which == "pet") end
            return Shown(_G.ForeverClassicUISpellBook)
        end,
        frame = function() return _G.ForeverClassicUISpellBook end,
        parts = { search = "Search", prevPage = "PrevPage", nextPage = "NextPage" },
        -- tab:<n> skill line tabs down the side, bookTab:<n> the foot tabs, spell:<id> the button showing that spell.
        patterns = { "tab:<n>", "bookTab:<n>", "spell:<spellID>" },
        part = function(frame, part)
            local n = Numbered(part, "tab")
            if n then return frame.SkillTabs[n] end
            n = Numbered(part, "bookTab")
            if n then return frame.BookTabs[n] end
            n = Numbered(part, "spell")
            if n then return ns.SpellBookButtonFor(n) end
        end,
    },
    talents = {
        forever = true,
        -- arg: a tree tab number, or "talent:<spellID>" for the tab that holds that talent.
        open = function(tab)
            local id = Numbered(tab, "talent")
            if id then return ns.ShowTalentSpell(id) end
            return ns.ShowTalents(tab)
        end,
        frame = function() return _G.ClassicUIForeverTalents end,
        parts = { learn = "learn", reset = "reset" },
        -- tab:<n> the tree tabs, talent:<spellID> its button on the tab shown, scrolled into view.
        patterns = { "tab:<n>", "talent:<spellID>" },
        part = function(frame, part)
            local n = Numbered(part, "tab")
            if n then return frame.tabs[n] end
            n = Numbered(part, "talent")
            if n then return ns.TalentWindowButtonFor(frame, n) end
        end,
    },
    legacyWindow = {
        forever = true,
        -- arg: a page (rewards, challenges, tree) or its tab number.
        open = function(page) return ns.ShowLegacy(page) end,
        frame = function() return _G.ClassicUIForeverLegacy end,
        parts = { learn = "learn", reset = "reset" },
        -- tab:<n> the page tabs down the right edge, talent:<spellID> a button on the tree page.
        patterns = { "tab:<n>", "talent:<spellID>" },
        part = function(frame, part)
            local n = Numbered(part, "tab")
            if n then return ns.LegacyPageTab(n) end
            n = Numbered(part, "talent")
            if n then return ns.TalentWindowButtonFor(frame, n) end
        end,
    },
    collectionsWindow = {
        -- arg: a page (mounts, pets, toys, heirlooms, appearances, campsites), or an entry: mount:<mountID>,
        -- pet:<speciesID>, toy:<itemID>, heirloom:<itemID>, appearance:<sourceID>, campsite:<id>, shown on its page and
        -- picked (false while it is not listed: filtered or searched out).
        open = function(arg)
            local kind, id = Entry(arg)
            if kind then return ns.ShowCollectionEntry(kind, id) end
            return ns.ShowCollections(arg)
        end,
        frame = function() return _G.ClassicUIForeverCollections end,
        parts = {},
        -- tab:<n> or tab:<page> a collection tab down the right edge; entry:<kind>:<id> the cell drawing that entry now.
        patterns = { "tab:<n>", "tab:<page>", "entry:<kind>:<id>" },
        part = function(_, part)
            local n = Numbered(part, "tab")
            if n then return ns.CollectionsPageTab(n) end
            if type(part) ~= "string" then return nil end
            local key = part:match("^tab:(%a+)$")
            if key then return ns.CollectionsTabOf(key) end
            local kind, id = Entry(part:match("^entry:(.+)$"))
            if kind then return ns.CollectionEntryCell(kind, id) end
        end,
    },
    tradeSkill = {
        -- arg: "recipe:<recipeID>": picked in the window open now (unfolded, scrolled to). Opening a profession is the
        -- game's protected call, refused to addons: the player's own click (its spell or button) opens it first.
        open = function(arg)
            local id, panel = Numbered(arg, "recipe"), ns.TradeSkillPanel()
            if not (id and panel and panel:IsShown()) then return false end
            ns.TradeSkillWant(id)
            return true
        end,
        frame = function() return ns.TradeSkillPanel() end,
        parts = { create = "create", createAll = "createAll", count = "count", search = "searchBox" },
        -- recipe:<recipeID> its row, scrolled into view and its header unfolded.
        patterns = { "recipe:<recipeID>" },
        part = function(_, part)
            local id = Numbered(part, "recipe")
            if id then return ns.TradeSkillRowFor(id) end
        end,
    },
    trainer = {
        -- No open: a trainer's window opens at the trainer.
        frame = function() return ns.TrainerPanel() end,
        parts = { train = "train" },
        -- service:<index> the row of the game's service index, scrolled into view and its header unfolded.
        patterns = { "service:<index>" },
        part = function(_, part)
            local n = Numbered(part, "service")
            if n then return ns.TrainerRowFor(n) end
        end,
    },
    professionsBook = {
        forever = true,
        open = function() return ns.OpenProfessionsBook() end,
        frame = function() return ns.prof and ns.prof.Page and ns.prof.Page() end,
        parts = {},
        -- primary:<n> (1-2) and secondary:<n> (1-3) a profession's card; its spell buttons are the game's own.
        patterns = { "primary:<n>", "secondary:<n>" },
        part = function(_, part)
            local n = Numbered(part, "primary")
            if n then return ns.prof.BookCard("primary", n) end
            n = Numbered(part, "secondary")
            if n then return ns.prof.BookCard("secondary", n) end
        end,
    },
    microMenu = {
        -- No window: a micro button by the game's name (CharacterMicroButton, ...) where it stands now, on the bar or as
        -- its minimap icon; nil while neither shows.
        frame = function() return _G.MicroMenu or UIParent end,
        parts = {},
        patterns = { "<micro button name>" },
        part = function(_, part)
            if ns.MicroButtonNow then return ns.MicroButtonNow(part) end
            -- The Minimap module off: the game's own button, where it shows.
            local button = type(part) == "string" and _G[part]
            return button and button.IsShown and button:IsShown() and button or nil
        end,
    },
    worldMap = {
        -- No open: the game's own key and button. The frame: the Era border drawn now, its right edge the art's outer
        -- edge (the quest pane counted); nil in the game's own look.
        frame = function() return ns.ClassicMapBorder and ns.ClassicMapBorder() end,
        parts = {},
    },
    questWatch = {
        -- No open: the Era quest watch shows while picked and anything is in it. Room for a block: API.WatchRoom.
        frame = function() return ns.QuestWatchFrame and ns.QuestWatchFrame() end,
        parts = {},
    },
    whoList = {
        open = function() return ns.OpenWhoList() end,
        frame = function() return ns.WhoPanel() end,
        parts = { search = "query", list = "listBox", refresh = "refresh", addFriend = "add", invite = "invite" },
    },
}

-- Whether the toggle name's replacement is in force now (a change still owed a reload counts as not made yet). A
-- window of ours only on Forever never is on retail: there the game's own stays, dressed at most.
function API.IsOn(name)
    if type(name) ~= "string" then return false end
    local window = WINDOWS[name]
    if window and window.forever and not ns.OnForever() then return false end
    return ns.ModuleInForce(name)
end

-- Opens this addon's version as its own key does. False when it is not in force, not supported, or can't open now
-- (a window the client keeps shut in combat opens after it).
function API.Open(name, arg)
    local window = WINDOWS[name]
    if not (window and window.open) or not API.IsOn(name) then return false end
    local ok, shown = pcall(window.open, arg)
    return ok and shown == true
end

-- The window (part nil) or one of its parts; nil when unknown or not built yet.
function API.GetFrame(name, part)
    local window = WINDOWS[name]
    -- Its module addon off or let go this session: none of its frames (nor its code to ask).
    if not window or ns.ModuleKeyOff(name) then return nil end
    local frame = window.frame()
    if not frame or part == nil then return frame end
    local field = window.parts[part]
    if field then return frame[field] end
    return window.part and window.part(frame, part) or nil
end

-- The secure buttons that open these windows as their keys do; see API.SecureOpener.
local OPENERS = { spellBook = "ForeverClassicUISpellBookBind", talents = "ClassicUIForeverTalentsBind",
    legacyWindow = "ClassicUIForeverLegacyBind", questLog = "ForeverClassicUIQuestLogBind",
    collectionsWindow = "ClassicUIForeverCollectionsBind" }

-- The global name of the secure button that opens this window as its own key does, or nil. Pressed from another
-- addon's secure button (a click in the player's name: type "click" with it as clickbutton, or "/click <name>"), it
-- also closes the game's spell window first where that leaves ours no room, which a plain Open cannot. Toggles.
function API.SecureOpener(name)
    local opener = OPENERS[name]
    if not opener or not API.IsOn(name) or not _G[opener] then return nil end
    return opener
end

-- The spell a spellbook page button shows right now (nil once its page turned away, or for any other frame): the stable way
-- to tell a button from GetFrame("spellBook", "spell:<id>") still shows that spell.
function API.SpellOnButton(button)
    return ns.SpellBookButtonSpell and ns.SpellBookButtonSpell(button) or nil
end

-- Another addon's round button wearing the game's minimap ring (MiniMap-TrackingBorder) where our scan of the map
-- cannot see it (not a child of the map): our ring, its tint and Hide button borders, as the map's buttons get.
-- Safe to call again each time the button repaints.
function API.ThemeMinimapButton(button)
    if button and ns.ThemeAddonRing then ns.ThemeAddonRing(button) end
end

-- Room in the Era quest watch for another addon's block, above the quests (side "top") or under them ("bottom"), one
-- block a side: height and width in the watch's scale, height nil gives it back. The block draws itself at
-- GetFrame("questWatch")'s top left or bottom left; false while the watch is not the pick.
function API.WatchRoom(side, height, width)
    if not ns.QuestWatchRoom then return false end   -- the Quests module off: no watch of ours
    return ns.QuestWatchRoom(side, height, width)
end

-- The windows Open and GetFrame support, each with its part names.
function API.Windows()
    local list = {}
    for name, window in pairs(WINDOWS) do
        local parts = {}
        for part in pairs(window.parts) do parts[#parts + 1] = part end
        for _, pattern in ipairs(window.patterns or {}) do parts[#parts + 1] = pattern end
        table.sort(parts)
        list[name] = parts
    end
    return list
end

-- Our own companion addons (ClassicUI Forever: LFG Forever) dress another addon's window with our pieces: fn(kit), kit
-- a table of our look and window calls under stable names. kit.version rises only when a call changes in a way that
-- breaks callers.
local kit
local function Kit()
    if kit then return kit end
    -- The social window's calls, at call time: nothing while the Windows and Menus module is off.
    local function S(name) return ns.social and ns.social[name] or function() end end
    kit = {
        version = 1,
        IsOn = function(name) return API.IsOn(name) end,
        -- A toggle as the player left it, while another addon's window stands in for its module wearing our look (a
        -- companion rides it): on unless unchecked, off while its module addon does not run.
        LookOn = function(name) return ns.db ~= nil and ns.db[name] ~= false and not ns.ModuleKeyOff(name) end,
        OnToggle = function(fn) ns.OnToggle(fn) end,
        -- Art by our keys, following the theme; tiled floors; the dark shade our panes wear.
        SetTex = function(tex, key, ...) return ns.SetTex(tex, key, ...) end,
        TileTex = function(tex, key, how, shade) return ns.TileTex(tex, key, how, shade) end,
        PANE_SHADE = ns.PANE_SHADE,
        -- Old skins on the client's controls.
        SkinRedButton = function(button) ns.SkinRedButton(button) end,
        SkinCheckbox = function(check) ns.SkinCheckbox(check) end,
        -- The red button's art again where another addon painted over it (SkinRedButton dresses a button once).
        RedButtonArt = function(button) return ns.RedButtonArt(button, ns.RED_STATES) end,
        -- Era silver whatever the theme: an input box's client edges, or one piece of client art (its bronze drained).
        DrainInput = function(box) ns.DrainInput(box) end,
        Silver = function(texture) ns.DrainBronze(texture, ns.INPUT_GREY) end,
        SkinDropdown = function(dropdown) ns.SkinDropdown(dropdown) end,
        -- Its spot is ours alone: numbers a companion passes are not read.
        EraDropdownArt = function(dropdown) return ns.EraDropdownArt(dropdown) end,
        SkinScrollBarsUnder = function(frame, depth) ns.SkinScrollBarsUnder(frame, depth) end,
        -- One thin client bar in the old knob and arrows; column: our track column behind it too.
        SkinScrollBar = function(bar, column)
            ns.SkinMinimalScrollBar(bar)
            if column then ns.ScrollTrackArt(bar) end
        end,
        SkinCloseButton = function(button) ns.SkinCloseButton(button, true) end,
        -- Another addon's dialog in our old dialog box (the theme's metal) and header plate, its own title on the plate.
        DialogBox = function(frame, title)
            ns.Backdrop(frame, ns.BACKDROP.DIALOG)
            if title then ns.DialogHeader(frame, nil, { restyle = true, fontObject = "GameFontNormal" }, nil, title) end
        end,
        SkinTopTab = function(tab, padding, widest, level) ns.SkinTopTab(tab, padding, widest, level) end,
        -- A foot tab of the game's panel tab template in ours (whole: a tab system's tab, which flips its own faces).
        SkinBottomTab = function(tab, whole) ns.SkinBottomTab(tab, whole) end,
        ClassicScrollBar = function(parent, anchorTo, onValue) return ns.ClassicScrollBar(parent, anchorTo, onValue) end,
        -- Side tabs: another addon's game side tabs as ours (AdoptSideTabs(window, under, own, first)).
        AdoptSideTabs = function(window, under, own, first) ns.AdoptSideTabs(window, under, own, first) end,
        -- Our window row: register(frame, Era's pushable), open and close, room for side tabs past the art.
        RegisterWindow = function(frame, pushable) ns.RegisterClassicWindow(frame, pushable) end,
        ShowPanel = function(frame) return ns.ShowPanel(frame) end,
        HidePanel = function(frame) return ns.HidePanel(frame) end,
        SetSlotWidth = function(frame, width) ns.SetSlotWidth(frame, width) end,
        SIDE_TAB_SLOT = ns.SIDE_TAB_SLOT,
        -- The group finder: its pages turned by the client's own tabs over another window's (S.LendFinderTabs).
        LendFinderTabs = function(window, hosts, onLit) S("LendFinderTabs")(window, hosts, onLit) end,
        -- Our finder tabs by page (1 Create Listing, 2 Group Browser, 3 Who): { icon, text } each.
        FinderTabs = function() return S("FinderTabEntries")() end,
        FinderWhoOwn = function() return S("FinderWhoOwn")() end,
        FinderWhoHidden = function() return ns.ModuleSetting("hideFinderWho") == true end,
        -- The finder's spot unlocked in our window options (a window sharing it drags only then); nil: no answer.
        FinderFree = function()
            local W = ns.windowEdit
            local entry = W and W.ByKey and W.ByKey.groupFinder
            if entry then return W.IsFree(entry) == true end
        end,
        -- A window sharing the finder's spot gets the finder's lock and reset on its title bar, as the finder's.
        FinderWindowLock = function(frame)
            local W = ns.windowEdit
            local entry = W and W.ByKey and W.ByKey.groupFinder
            if entry and ns.MakePartnerLock then ns.MakePartnerLock(entry, frame) end
        end,
        WarmGroupFinder = function() if ns.WarmGroupFinder then ns.WarmGroupFinder() end end,
        -- The finder's Browse page in a companion's wider window: fn() -> its art's width and height while it holds
        -- the page (nil: ours). We size the window to it and keep the close button and side tabs; the page's art, eye
        -- and pieces are the companion's, counted from FinderOrigin() (our art's top left).
        HoldFinderBrowse = function(fn) S("HoldFinderBrowse")(fn) end,
        FinderOrigin = function() return ns.FinderOrigin and ns.FinderOrigin() end,
        -- Fits the finder now (out of a fight), as after its host sized it.
        FitFinder = function() if ns.FitGroupFinder then ns.FitGroupFinder() end end,
        OpenWhoList = function() return ns.OpenWhoList and ns.OpenWhoList() end,
        SayNotInCombat = function() ns.SayNotInCombat() end,
        -- Era's eye: frame n of its sheet on tex; its frame count and beat.
        EraEyeFrame = function(tex, n, first) ns.EraEyeFrame(tex, n, first) end,
        ERA_EYE_FRAMES = ns.ERA_EYE_FRAMES,
        ERA_EYE_TIME = ns.ERA_EYE_TIME,
        -- The scheduler: a watch while host shows, a show or hide heard, once next frame.
        Attach = function(host, spec) return ns.Sched.Attach(host, spec) end,
        OnVisible = function(host, name, fn) ns.Sched.OnVisible(host, name, fn) end,
        NextFrame = function(key, fn) ns.Sched.NextFrame(key, fn) end,
        NewFrame = function(kind, name, parent, template) return ns.NewFrame(kind, name, parent, template) end,
    }
    return kit
end

function ForeverClassicUI_AttachSkin(fn)
    fn(Kit())
end
