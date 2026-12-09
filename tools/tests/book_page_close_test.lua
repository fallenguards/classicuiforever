-- Offline test under Lua 5.4: the spellbook's key and tab turns shut the book's professions page, never retail's
-- crafting window (Modules/ClassicUIForever_Windows/SpellBook.lua BookMacro, ShutPage; #233). On Forever that page is
-- the professions window itself; on retail it is the professions book, and the crafting window is a window of its own
-- that stands beside the book. The key's macro named Forever's window on both clients, so on retail a click on the
-- professions page's Spellbook or Pet tab shut the crafting window (the author, 2026-12-08: "if i then click on the
-- spellbook or pet tab (though curiously, nto the collections one), it closes the professions window").
-- Run from the addon root: lua tools/tests/book_page_close_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

local function Read(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end
local source = Read("Modules/ClassicUIForever_Windows/SpellBook.lua")
local function Cut(head)
    local first = assert(source:find(head, 1, true), head .. " is in SpellBook.lua")
    local last = assert(source:find("\nend\n", first, true))
    return source:sub(first, last + 4)
end

-- The book's page functions as one client sees them.
local function Client(forever)
    local world = { fight = false, shows = 0, hidden = {} }
    local function Window(name)
        local w = { name = name, shown = true }
        function w:IsShown() return self.shown end
        return w
    end
    world.crafting, world.book = Window("ProfessionsFrame"), Window("ProfessionsBookFrame")
    local globals = { ProfessionsFrame = world.crafting }
    if not forever then globals.ProfessionsBookFrame = world.book end
    local ns = {
        OnForever = function() return forever end,
        HidePanel = function(panel)
            panel.shown = false
            world.hidden[#world.hidden + 1] = panel.name
        end,
        SayNotInCombat = function() end,
    }
    local book = { IsShown = function() return true end, Refresh = function() end, LayerUp = function() return false end }
    world.state = {}
    local env = setmetatable({ ns = ns, _G = globals, active = true, book = book, state = world.state, BANK_PET = 2,
        BANK_PLAYER = 1, CreateBook = function() return book end,
        InCombatLockdown = function() return world.fight end, Show = function() world.shows = world.shows + 1 end },
        { __index = _G })
    local chunk = Cut("local PAGE_WINDOW = ") .. Cut("local function ShutPage()") .. Cut("function ns.ShowSpellBookBank(pet)")
        .. Cut("function ns.ShowSpellBookTraining()") .. "return BookMacro"
    world.BookMacro = assert(load(chunk, "@Modules/ClassicUIForever_Windows/SpellBook.lua", "t", env))()
    world.ns = ns
    return world
end

-- Retail: the page is the professions book; the crafting window is never named, never shut.
do
    local w = Client(false)
    local macro = w.BookMacro()
    Check(macro:find("/click ProfessionsBookFrameCloseButton\n", 1, true) == 1,
        "retail: the key's macro shuts the professions book first (" .. macro:gsub("\n", " | ") .. ")")
    Check(macro:find("ProfessionsFrameCloseButton", 1, true) == nil, "retail: the key's macro never clicks the crafting window's close")
    Check(macro:find("\n/click ForeverClassicUISpellBookClicks", 1, true) ~= nil, "retail: then the book's own click, as before")
    w.ns.ShowSpellBookBank(false)
    Check(w.book.shown == false and w.crafting.shown == true,
        "retail: a turn to the spells shuts the professions book and leaves the crafting window up")
    Check(w.shows == 1, "retail: and the book shows")
    w.book.shown = true
    w.ns.ShowSpellBookBank(true)
    Check(w.book.shown == false and w.crafting.shown == true, "retail: the Pet tab's turn the same")
    w.book.shown = true
    w.ns.ShowSpellBookTraining()
    Check(w.book.shown == false and w.crafting.shown == true, "retail: the trainer list's page the same")
    -- His snip 2026-12-09: turned to with no list carried in, the book showed its slots empty on every open after.
    Check(w.state.training == false, "no list to carry in: the book stays on its spells (" .. tostring(w.state.training) .. ")")
    w.ns.TrainingList = function() return "list" end
    w.book.shown = true
    Check(w.ns.ShowSpellBookTraining() == true and w.state.training == true, "its list carried in: the book on its page")
    w.ns.TrainingList = nil
    -- In a fight neither is touched by our code (the macro's own click shuts the page there).
    w.book.shown, w.fight, w.hidden = true, true, {}
    w.ns.ShowSpellBookBank(false)
    Check(#w.hidden == 0, "retail: in a fight our code hides neither window")
end

-- Forever: the page is the professions window itself, as it was.
do
    local w = Client(true)
    local macro = w.BookMacro()
    Check(macro == "/click ProfessionsFrameCloseButton\n/click ForeverClassicUISpellBookClicks",
        "Forever: the key's macro is as it was (" .. macro:gsub("\n", " | ") .. ")")
    w.ns.ShowSpellBookBank(false)
    Check(w.crafting.shown == false and #w.hidden == 1, "Forever: a turn to the spells shuts the professions window, as before")
end

-- No other line of the book names Forever's window for a close on both clients.
do
    local live = 0
    for line in source:gmatch("[^\n]+") do
        if line:find("ProfessionsFrameCloseButton", 1, true) and not line:find("SpellbookMicroButton", 1, true) then live = live + 1 end
    end
    Check(live == 0, "SpellBook.lua names the crafting window's close nowhere but the gamepad host's line (" .. live .. ")")
    local foot = Read("Modules/ClassicUIForever_Windows/ProfessionsFootTabs.lua")
    Check(foot:find('"/click " .. frame:GetName() .. "CloseButton\\n/click CollectionsMicroButton"', 1, true) ~= nil,
        "the page's gamepad Collections pad shuts its own window (the book on retail), not the crafting window")
    Check(foot:find("ProfessionsFrameCloseButton", 1, true) == nil, "ProfessionsFootTabs.lua names no window's close by hand")
end

if failed > 0 then
    print(string.format("book page close: %d failed", failed))
    os.exit(1)
end
print("book page close: ok")
