-- Offline test under Lua 5.4 for the professions book's content frame (Modules/ClassicUIForever_Windows/
-- ProfessionsBook.lua Content). Retail 12.1.7 (2026-12-01) made it a keyed child of ProfessionsBookFrame with no global
-- name; ours read the global alone, found nothing and never built the book there: the game's own book stood at its own
-- size with none of our rows or foot tabs (seen 2026-12-06). The real functions are read from the source and run.
-- Run from the addon root: lua tools/tests/retail_book_content_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 212 311

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Windows/ProfessionsBook.lua", "r"))
local source = handle:read("a")
handle:close()

local page = source:match("(local function Page%(%)\n.-\nend)\n")
local content = source:match("(local function Content%(%)\n.-\nend)\n")
Check(page ~= nil and content ~= nil, "ProfessionsBook.lua's Page and Content are found")

-- The content frame the book would build on, on a client with these globals.
local function Content(forever, globals)
    local env = { FOREVER = forever, _G = globals, T = {} }
    setmetatable(env, { __index = globals })
    return assert(load(page .. "\n" .. content .. "\nreturn Content()", "Content", "t", env))()
end

if page and content then
    local keyed, global = { name = "keyed" }, { name = "global" }

    -- Retail since 12.1.7: a keyed child, no global.
    Check(Content(false, { ProfessionsBookFrame = { ProfessionsContentFrame = keyed } }) == keyed,
        "retail 12.1.7: the keyed child of the book is found with no global of that name")
    -- Retail before it: the global, the book without the key.
    Check(Content(false, { ProfessionsBookFrame = {}, ProfessionsContentFrame = global }) == global,
        "an older retail client: the global still serves")
    Check(Content(false, { ProfessionsBookFrame = { ProfessionsContentFrame = keyed }, ProfessionsContentFrame = global }) == keyed,
        "both there: the book's own child")
    Check(Content(false, {}) == nil, "the book's addon not loaded yet: nothing, no error")
    Check(Content(false, { ProfessionsBookFrame = {} }) == nil, "a book with neither: nothing")

    -- Forever: the page inside the professions window, as before; a stray global is never taken.
    local window = { BookPage = { ProfessionsContentFrame = keyed } }
    Check(Content(true, { ProfessionsFrame = window }) == keyed, "Forever: the book page's child")
    Check(Content(true, { ProfessionsFrame = { BookPage = {} }, ProfessionsContentFrame = global }) == nil, "Forever: no global stands in")
    Check(Content(true, {}) == nil, "Forever, window not loaded: nothing")
end

-- 12.1.7 also left retail's cards and their spell buttons with no name, and gave the buttons Forever's template (no
-- plate of the game's): the two places that built a global's name from theirs.
local fade = source:match("(local function FadeCard%(card%)\n.-\nend)\n")
local dress = source:match("(local function DressSpellButton%(button%)\n.-\nend)\n")
Check(fade ~= nil and dress ~= nil, "FadeCard and DressSpellButton are found")
if fade and dress then
    local function Region()
        local r = { alpha = 1 }
        function r:SetAlpha(a) self.alpha = a end
        function r:EnableMouse() end
        return r
    end
    local function Run(forever, globals, subject, body, call)
        local plated, tinted, plates = {}, {}, {}
        local env = { FOREVER = forever, _G = globals, CARD_ART = {}, plates = plates, pcall = pcall,
            ns = { FadeKeys = function() end, Once = function() return true end, TintGameArt = function(t) tinted[#tinted + 1] = t end },
            SpellPlate = function(b) plated[#plated + 1] = b plates[b] = "ours" end }
        local ok, err = pcall(assert(load(body .. "\n" .. call, "piece", "t", env)), subject)
        return ok, err, plated, tinted, plates
    end

    -- A card with no name (12.1.7) and one with a name and a named ring (before it).
    local bar = Region()
    local unnamed = { StatusBar = bar }
    function unnamed:GetName() return nil end
    local ok, err = Run(false, {}, unnamed, fade, "FadeCard(...)")
    Check(ok, "a card with no name is faded without an error: " .. tostring(err))
    Check(bar.alpha == 0, "its bar goes unseen")
    local ring, named = Region(), {}
    function named:GetName() return "PrimaryProfession1" end
    ok = Run(false, { PrimaryProfession1IconBorder = ring }, named, fade, "FadeCard(...)")
    Check(ok and ring.alpha == 0, "a named card's ring, found by its name, still goes unseen")

    -- A spell button with no name and no plate of the game's: ours, as on Forever.
    local button = {}
    function button:GetName() return nil end
    local plated, tinted
    ok, err, plated, tinted = Run(false, {}, button, dress, "DressSpellButton(...)")
    Check(ok, "a spell button with no name is dressed without an error: " .. tostring(err))
    Check(#plated == 1 and #tinted == 0, "it takes our plate")
    local namedButton = {}
    function namedButton:GetName() return "ProfessionsBookFrameSpellButtonRight" end
    ok, err, plated, tinted = Run(false, {}, namedButton, dress, "DressSpellButton(...)")
    Check(ok and #plated == 1, "a named one with no plate of the game's takes ours too: " .. tostring(err))
    local gamePlate = Region()
    ok, err, plated, tinted = Run(false, { ProfessionsBookFrameSpellButtonRightNameFrame = gamePlate }, namedButton, dress, "DressSpellButton(...)")
    Check(ok and #plated == 0 and tinted[1] == gamePlate, "an older retail button keeps the game's plate, tinted: " .. tostring(err))
    ok, err, plated = Run(true, {}, button, dress, "DressSpellButton(...)")
    Check(ok and #plated == 1, "Forever: ours, as before: " .. tostring(err))
end

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("retail_book_content_test: all checks passed")
