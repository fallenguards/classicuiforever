-- Offline test under Lua 5.4 for retail's crafting window (Modules/ClassicUIForever_Windows/TradeSkillRetail.lua), #233.
-- Read on the author's client 2026-12-08 (/fcuidev prof233): the game shows the window 1 wide and empty, picks its tab
-- 64 ms on, sets its page's 942 and lays its windows by that width in the same call; beside the 575 it counts for the
-- professions book that ran past his 1517 wide screen and it shut the book. And its 35 offset, put back at every lay,
-- stood our book 35 aside for two frames. Now ours stands on the window's first frame, is back at its width before the
-- game's lay reads it (a hook on the window's SetWidth; the game's manager is never called), and the row of our
-- windows is laid again in the frame the window moves.
-- Run from the addon root: lua tools/tests/crafting_spot_test.lua (CI runs every tools/tests/*_test.lua).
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

local NOOP = function() end
local ROW_LEFT, ROW_TOP, OFFSET, SPACING, BOOK_W, ROOM = 16, -116, 35, 32, 575, 1437

UIParent = {}
local fight = false
function InCombatLockdown() return fight end
local npc = false
C_TradeSkillUI = { IsRuneforging = function() return false end, IsNPCCrafting = function() return npc end }

-- The game's crafting window: its size, where it stands, its pages.
local function Page()
    return { shown = false, IsShown = function(self) return self.shown end, SetSize = NOOP, ClearAllPoints = NOOP, SetAllPoints = NOOP }
end
local frame = { x = 0, y = 0, w = 1, h = 658, protected = false, CraftingPage = Page(), SpecPage = Page(), OrdersPage = Page(), TabSystem = {} }
function frame:GetNumPoints() return 1 end
function frame:GetPoint() return "TOPLEFT", UIParent, "TOPLEFT", self.x, self.y end
function frame:GetWidth() return self.w end
function frame:GetHeight() return self.h end
function frame:SetWidth(width) self.w = width end
function frame:SetSize(width, height) self.w, self.h = width, height end
function frame:IsProtected() return self.protected end
ProfessionsFrame = frame

local book = { name = "ProfessionsBookFrame", shown = false }
local slots, bookOurs = {}, true
function GetUIPanel(slot) return slots[slot] end

-- The game's manager, as its UpdateUIPanelPositions: the center window must fit the room by its width, or the left one
-- (the book) is shut; then the center one is laid past it, its 35 offset and the spacing on.
local function ManagerLays()
    if slots.center == frame then
        local centerStart = ROW_LEFT + BOOK_W
        if centerStart + frame:GetWidth() >= ROOM then
            book.shown, slots.left, slots.center = false, frame, nil
            frame.x = ROW_LEFT + OFFSET
        else
            frame.x = centerStart + OFFSET + SPACING
        end
    else
        frame.x = ROW_LEFT + OFFSET
    end
    frame.y = frame:GetHeight() > 600 and -55 or ROW_TOP
end
-- The game's tab pick (its ProfessionsMixin:SetTab): the tab's page up, the others down, its width, its lay.
local GAME_WIDTH = { recipes = 942, spec = 1000 }
local function GameSetTab(tab)
    frame.CraftingPage.shown, frame.SpecPage.shown = tab == "recipes", tab == "spec"
    frame:SetWidth(GAME_WIDTH[tab])
    ManagerLays()
end

local tick, onVisible
local rowLaid, pageKept, hooked = 0, 0, {}
local ourPage
local active, size = true, { 338, 424 }
local ns = {
    L = {}, tradeReagents = {},
    OnForever = function() return false end,
    Safe = function(v, fallback) if v == nil then return fallback end return v end,
    Near = function(a, b, tol) return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= tol end,
    MoverHolds = function() return false end,
    FramePlaced = function() return false end,
    WindowRatio = function() return 1 end,
    GameRow = function() return ROW_LEFT, ROW_TOP end,
    GameXOffset = function() return OFFSET end,
    BookPageWindow = function(f) if bookOurs and f == book then return book end end,
    TradeSkillActive = function() return active end,
    TradeSkillPage = function() return {} end,
    TradeSkillWindowSize = function() return size[1], size[2] end,
    SetPointOnce = NOOP, SetAlphaIf = NOOP,
    SetShownIf = function(region, shown) if region.SetSize == nil then ourPage = shown end end,
    SystemTabRow = NOOP,
    LayWindowsNow = function() rowLaid = rowLaid + 1 end,
    KeepBookPageSpot = function() pageKept = pageKept + 1 end,
    -- As Core/Hooks.lua: the game's method first, then ours with the same arguments.
    HookMethod = function(owner, method, fn)
        local game = owner[method]
        hooked[#hooked + 1] = method
        owner[method] = function(...)
            game(...)
            fn(...)
        end
        return true
    end,
    Sched = {
        Attach = function(_, spec) tick = spec.fn end,
        OnVisible = function(_, _, fn) onVisible = fn end,
    },
    EventFrame = function(_, fn) fn({ UnregisterAllEvents = NOOP }) end,
}
ns.windowParts = {
    TopLeft = function(f, x, y)
        f.x, f.y = x, y
        return true
    end,
}

assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/TradeSkillRetail.lua"))("ClassicUIForever", ns)
Check(tick ~= nil, "the window's tick is attached")
Check(#hooked == 1 and hooked[1] == "SetWidth", "one hook, on the window's own width (" .. table.concat(hooked, ", ") .. ")")

-- Opened from our book: the book in the game's left slot, the window shown 1 wide in its center slot, no tab yet.
local function Open()
    onVisible(false)
    frame.w, frame.h, frame.CraftingPage.shown, frame.SpecPage.shown = 1, 658, false, false
    book.shown, slots = true, { left = book, center = frame }
    ManagerLays()
end
Open()
rowLaid, pageKept, ourPage = 0, 0, nil
tick()
Check(ourPage == true, "on its first frame, before the game picks a tab, ours stands")
Check(frame.w == 338 and frame.h == 424, "fitted to our page at once (" .. frame.w .. " x " .. frame.h .. ")")
Check(frame.x == ROW_LEFT and frame.y == ROW_TOP, "on the row's start and line, the book past it (" .. frame.x .. ", " .. frame.y .. ")")
Check(rowLaid == 1 and pageKept == 1, "and our row is laid again in that same frame, the book's page with it")

-- 64 ms on the game picks Recipes and lays its windows by the window's width: ours by then, so the book fits and stays.
GameSetTab("recipes")
Check(frame.w == 338, "the game's tab pick finds ours at its own width (" .. frame.w .. ")")
Check(book.shown == true and slots.left == book, "and the game keeps the book open beside it")
rowLaid = 0
tick()
Check(frame.x == ROW_LEFT and frame.y == ROW_TOP and ourPage == true, "ours stands where it stood, the game's offset off again")
Check(rowLaid == 1, "with our row laid again for that move, in the same frame")
rowLaid = 0
tick()
Check(rowLaid == 0 and frame.x == ROW_LEFT, "standing still, nothing is laid again")

-- The game's own Specializations page: its width is left alone (the game's page, the game's lay).
GameSetTab("spec")
Check(frame.w == 1000, "the game's Specializations page keeps the game's width (" .. frame.w .. ")")
tick()
Check(ourPage == false, "and ours leaves for it")
GameSetTab("recipes")
Check(frame.w == 338, "back on Recipes: ours at its width again before the game's lay")

-- An NPC's crafting: the game's page, the game's width.
npc = true
Open()
tick()
GameSetTab("recipes")
Check(frame.w == 942 and ourPage == false, "an NPC's crafts stay the game's page at the game's width")
npc = false

-- The classic trade skill window off: nothing of ours, the game's width.
active = false
Open()
tick()
GameSetTab("recipes")
Check(frame.w == 942 and ourPage == false, "the classic window off: the game's width")
active = true

-- In a fight a protected window is left as the game sets it.
Open()
tick()
frame.protected, fight = true, true
GameSetTab("recipes")
Check(frame.w == 942, "in a fight a protected window keeps the game's width")
frame.protected, fight = false, false

-- The double pane picked: its own width.
size = { 700, 424 }
Open()
tick()
GameSetTab("recipes")
Check(frame.w == 700, "the double pane: its width, not the single one's (" .. frame.w .. ")")
size = { 338, 424 }

-- Opened alone: the game's left slot, its offset off.
Open()
book.shown, slots = false, { left = frame }
ManagerLays()
tick()
GameSetTab("recipes")
tick()
Check(frame.x == ROW_LEFT, "alone: on the row's start, the game's 35 off")

-- Beside the game's own book (ours off): the game's center slot kept, its offset off.
bookOurs = false
size = { 338, 424 }
Open()
tick()
GameSetTab("recipes")
tick()
Check(frame.x == ROW_LEFT + BOOK_W + SPACING, "beside the game's own book: the game's center slot (" .. frame.x .. ")")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("crafting_spot_test: all checks passed")
