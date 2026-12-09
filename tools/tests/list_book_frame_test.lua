-- Offline test under Lua 5.4 for the list pages on the spellbook's frame (Modules/ClassicUIForever_Windows/
-- ProfessionsWindow.lua T.FrameKind, BookTraining.lua's marble and spots, ProfessionsTraining.lua's floor). The author's
-- snip 2026-12-08: "why can't you simply have whats training and att windows look exactly like spellbook but instead of
-- the parchment portion of it, have the contents of those addons". A list's page now wears the spellbook's frame on
-- every face (a profession's wore Era's trade skill window), the marble takes the parchment's place alone (it covered
-- the book's header band too), and the lists' search stands on the book's own search spot.
-- Run from the addon root: lua tools/tests/list_book_frame_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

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

------------------------------------------------------------------ the frame a face wears

local window = Read("Modules/ClassicUIForever_Windows/ProfessionsWindow.lua")
local first = window:find("function T.FrameKind(", 1, true)
Check(first ~= nil, "the window says which Era frame a face wears (T.FrameKind)")
if first then
    local last = assert(window:find("\nend\n", first, true))
    local T = {}
    assert(load(window:sub(first, last + 4), "@ProfessionsWindow.lua", "t", { T = T }))()
    Check(T.FrameKind(true, false, false, "trade") == "book",
        "the book, full size too (#187: the classic book drawn bigger by T.Zoom): the spellbook's frame")
    Check(T.FrameKind(false, true, false, "trade") == "trade", "a profession: Era's trade skill window")
    Check(T.FrameKind(false, true, false, "tradeDual") == "tradeDual", "a profession on the double pane: that pane")
    Check(T.FrameKind(false, true, true, "trade") == "book", "a list's page over a profession: the spellbook's frame")
    Check(T.FrameKind(false, true, true, "tradeDual") == "book", "over the double pane too")
    Check(T.FrameKind(true, false, true, "trade") == "book", "over the book: the spellbook's frame")
    Check(T.FrameKind(false, false, false, "trade") == nil, "neither: the client's own")
end
Check(window:find("T.EraFrame(kind)", 1, true) ~= nil and window:find("local kind = T.FrameKind(bookUp, craftUp, listUp, trade)", 1, true) ~= nil,
    "the window's pass wears that frame")
Check(window:find("SizeButton(bookUp and not listUp, craftUp and not listUp)", 1, true) ~= nil,
    "a list's page has only the X, as the spellbook")
Check(window:find("if bookUp or listUp then", 1, true) ~= nil, "a list's page sizes the window as the book")
local foot = Read("Modules/ClassicUIForever_Windows/ProfessionsFootTabs.lua")
Check(foot:find("function T.ListPageUp()", 1, true) ~= nil and foot:find("T.PassSoon()", 1, true) ~= nil,
    "a list's page coming or going asks the pass this frame")

------------------------------------------------------------------ the marble and the spots

local AnyMT = {}
local function Any() return setmetatable({}, AnyMT) end
AnyMT.__index = function(t, k)
    if type(k) ~= "string" then return nil end
    local v = Any()
    rawset(t, k, v)
    return v
end
AnyMT.__call = function() return Any() end
AnyMT.__concat = function() return "" end

local function Holder(name)
    local holder = { name = name }
    function holder:CreateTexture()
        local tex = { owner = holder, shown = true }
        function tex:Hide() self.shown = false end
        function tex:Show() self.shown = true end
        function tex:SetShown(on) self.shown = on end
        return tex
    end
    return holder
end
local book, trade = Holder("book"), Holder("trade")
local ns, T = Any(), Any()
rawset(ns, "prof", T)
rawset(T, "EraKind", function() return "trade" end)
rawset(T, "EraHolder", function(kind) return kind == "book" and book or kind == "trade" and trade or nil end)
rawset(ns, "MarbleFloor", function(parent) return parent:CreateTexture() end)
rawset(ns, "SetTwoPointsIf", function(f, p1, r1, rp1, x1, y1, p2, r2, rp2, x2, y2)
    f.points = { { p1, r1, rp1, x1, y1 }, { p2, r2, rp2, x2, y2 } }
    return true
end)
local env = setmetatable({}, { __index = function(_, k)
    local real = _G[k]
    if real ~= nil then return real end
    return Any()
end })
local function Load(path)
    assert(load(Read(path), "@" .. path, "t", env))("ClassicUIForever", ns)
end
Load("Modules/ClassicUIForever_Windows/BookTraining.lua")
Load("Modules/ClassicUIForever_Windows/ProfessionsTraining.lua")

-- The art's header band runs to row 72, its rule 73 to 75, the parchment from 76 (UI-SpellbookPanel-TopLeft).
local marble = ns.TrainingMarble(Holder("spellbook"))
Check(marble.points[1][1] == "TOPLEFT" and marble.points[1][4] == 19 and marble.points[1][5] == -76,
    "the marble starts at the parchment's top, under the header band and its rule (" .. tostring(marble.points[1][5]) .. ")")
Check(marble.points[2][1] == "BOTTOMRIGHT" and marble.points[2][4] == -41 and marble.points[2][5] == 82,
    "and ends inside the art's inset lines, as before")

local spots = rawget(ns, "LIST_SPOTS")
Check(type(spots) == "table" and spots.left == 26 and spots.top == -86 and spots.right == -65 and spots.foot == 81,
    "the spellbook list page's rows box is shared")
-- His snip 2026-12-09: at 47 down the spellbook page's 32 high button, centered on the search, lay on the band's rule.
Check(type(spots) == "table" and spots.searchLeft == 81 and spots.searchTop == -45 and spots.searchW == 124
    and spots.rowEnd == -42, "its search in the header band (45 down: its button clear of the band's rule at 73), the row "
        .. "ending where the book's does")
Check(Read("Modules/ClassicUIForever_Windows/BookTraining.lua"):find(
    'ns.SetPointOnce(page.searchBox, "TOPLEFT", book, "TOPLEFT", SEARCH_X, SEARCH_Y)', 1, true) ~= nil,
    "the spellbook's own list page puts its search there (its buttons after it stay inside the frame)")

-- A profession's face up (Era's trade skill window the kind), the list's floor still on the spellbook frame.
local floor = T.ListFloor()
Check(floor ~= nil and floor.owner == book, "the list's floor lies on the spellbook frame on a profession's face too ("
    .. tostring(floor and floor.owner and floor.owner.name) .. ")")
Check(T.ListHolder() == book, "and the lists lay out on that frame")

------------------------------------------------------------------ the search row's one placer

-- His snips 2026-12-09: the search stayed where FitTraining laid it for the wide window (62 in, 16 under the page's
-- top) over every other placement; it now lays it in the spellbook's header band, its Filter ending at the book's
-- search end. Run on the real function with its file's constants.
do
    local text = Read("Modules/ClassicUIForever_Windows/ProfessionsFootTabs.lua")
    local a = text:find("local FILTER_W, FILTER_GAP", 1, true)
    local f = text:find("local function FitTraining()", 1, true)
    Check(a ~= nil and f ~= nil, "FitTraining and its constants are in ProfessionsFootTabs.lua")
    if a and f then
        local stop = assert(text:find("\nend\n", f, true))
        local consts = text:sub(a, text:find("\n", a, true))
        local holder2 = { GetWidth = function() return 384 end }
        local search = { width = 440, points = {} }
        function search:GetWidth() return self.width end
        function search:SetWidth(w) self.width = w end
        local env2 = {
            ns = { LIST_SPOTS = rawget(ns, "LIST_SPOTS"), Near = function(x, y, d) return math.abs(x - y) <= d end,
                SetPointOnce = function(r, ...) r.points = { { ... } } end },
            T = { ListHolder = function() return holder2 end },
            TrainingOurs = function() return true end,
            _G = { WhatsTrainingCraftingSearchBox = search },
        }
        local chunk = "local titleTaken = false\n" .. consts .. text:sub(f, stop + 4) .. "return FitTraining"
        local Fit = assert(load(chunk, "@ProfessionsFootTabs.lua", "t", env2))()
        Fit({ GetWidth = function() return 333 end })
        local p = search.points[1]
        Check(p ~= nil and p[1] == "TOPLEFT" and p[2] == holder2 and p[4] == 81 and p[5] == -45,
            "its search in the header band on the spellbook list page's spot (81 in, 45 down)")
        Check(search.width == 384 - 42 - 108 - 4 - 81, "as wide as leaves its Filter ending where the book's search ends ("
            .. tostring(search.width) .. ")")
    end
    local training = Read("Modules/ClassicUIForever_Windows/ProfessionsTraining.lua")
    Check(training:find("HeaderRow", 1, true) == nil and training:find("searchBox, \"TOP", 1, true) == nil
        and training:find("Place(view.searchBox", 1, true) == nil, "no second placer of its search in ProfessionsTraining.lua")
end

------------------------------------------------------------------ the spellbook's portrait on its list page

-- His ask 2026-12-09: the spellbook's own list page should wear its tab's icon in the portrait, as the professions
-- window's does; the book icon drawn again over it went with the marble off the ring.
do
    local src = Read("Modules/ClassicUIForever_Windows/BookTraining.lua")
    local a = src:find("local PORTRAIT_CROP", 1, true)
    local f = src:find("local function WearPortrait(book, on)", 1, true)
    Check(a ~= nil and f ~= nil, "the book's portrait is worn by the list's page (WearPortrait)")
    if a and f then
        local stop = assert(src:find("\nend\n", f, true))
        local consts = src:sub(a, src:find("\n", a, true))
        local rounded
        local icon = { file = "sbIcon", coords = { 0, 1, 0, 1 } }
        function icon:SetTexture(file) self.file = file end
        function icon:SetTexCoord(l, r, t, b) self.coords = { l, r, t, b } end
        local env3 = { ns = {
            TrainingTabIcon = function(crafting) return crafting and "craft icon" or "Interface\\Icons\\INV_Misc_QuestionMark" end,
            RoundIcon = function(tex, inset, crop) rounded = crop; tex:SetTexCoord(crop, 1 - crop, crop, 1 - crop) end,
            SetTex = function(tex, key) tex.file = key end,
        } }
        local Wear = assert(load(consts .. src:sub(f, stop + 4) .. "return WearPortrait", "@BookTraining.lua", "t", env3))()
        local owner = { PortraitIcon = icon }
        Wear(owner, true)
        Check(icon.file == "Interface\\Icons\\INV_Misc_QuestionMark" and rounded == 0.07 and icon.coords[1] == 0.07,
            "its page up: the portrait wears the spellbook tab's icon, cropped and cut round (" .. tostring(icon.file) .. ")")
        Wear(owner, false)
        Check(icon.file == "sbIcon" and icon.coords[1] == 0 and icon.coords[2] == 1, "its page down: the book's own art")
    end
    Check(src:find("WearPortrait(book, on)", 1, true) ~= nil, "the page's coming and going wears it")
    Check(src:find('"sbIcon", layer', 1, true) == nil, "no copy of the book icon drawn over the portrait")
    Check(Read("Modules/ClassicUIForever_Windows/SpellBook.lua"):find("f.PortraitIcon = icon", 1, true) ~= nil,
        "the book hands its portrait over")
end

------------------------------------------------------------------ the spellbook's list page, only with its list

-- His snip 2026-12-09: the book turned to the list's page with no list carried in showed its slots empty, on every
-- open after.
do
    local bookSrc = Read("Modules/ClassicUIForever_Windows/SpellBook.lua")
    Check(bookSrc:find("state.training = ns.TrainingList ~= nil and ns.TrainingList(book) ~= nil", 1, true) ~= nil,
        "the list's page is turned to only with its list carried in")
    Check(bookSrc:find("if state.training and ns.TrainingAttached and not ns.TrainingAttached() then state.training = false end",
        1, true) ~= nil, "and never kept with no list in the book")
end

if failed > 0 then
    print(string.format("list book frame: %d failed", failed))
    os.exit(1)
end
print("list book frame: ok")
