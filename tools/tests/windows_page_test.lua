-- Offline test under Lua 5.4 for the options' Windows page (Options/Toggles.lua, Options/OptionsRows.lua BuildRows,
-- Options/OptionsWindow.lua Pages and LayPages, the Locales). The page belongs to the Windows module and is switched
-- with it, so:
--   its list holds that module's windows only: with the module off, a row of another module (bag windows, the world
--   map, the damage meter) stood lit among the grayed ones (the author's snip, 2026-12-04);
--   it is titled Windows, not All windows (the map is a window too, and is not on it);
--   in the page list the module's other pages stand nested under it, a line parting them from the other modules'.
-- Run from the addon root: lua tools/tests/windows_page_test.lua (CI runs every tools/tests/*_test.lua).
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
    local handle = assert(io.open(ROOT .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end

-- Any frame or region: every method answers another stub, sizes answer numbers.
local NUMBERS = { GetStringWidth = 60, GetStringHeight = 12, GetWidth = 100, GetHeight = 24 }
local Stub
local function Method(_, name)
    if NUMBERS[name] then return function() return NUMBERS[name] end end
    return function() return Stub() end
end
function Stub() return setmetatable({}, { __index = Method }) end

-- The real page table and rows; a text is its own key.
local L = setmetatable({}, { __index = function(_, key) return key end })
local ns = setmetatable({ L = L, ART = { CHECK = "check" }, EMPTY = {}, db = {}, ENGLISH_CLIENT = true },
    { __index = function() return function() return Stub() end end })
ns.OnForever = function() return true end
ns.NewFrame = function() return Stub() end
ns.PACKAGE = false
GameTooltip, MenuUtil, SOUNDKIT = Stub(), Stub(), {}
assert(loadfile(ROOT .. "/Options/Toggles.lua"))("ClassicUIForever", ns)
local O = ns.options
local function Row(key)
    local row = Stub()
    row.key, row.keyLow, row.tipLow, row.text = key, "", "", Stub()
    return row
end
O.CameraRow = function() return Row("cameraDistance"), Row("cameraSlider") end
O.ColorRow = function(_, key) return Row(key) end
O.DarknessRow = function() return Row("themeDarkness") end
assert(loadfile(ROOT .. "/Options/OptionsRows.lua"))("ClassicUIForever", ns)

local MASTER = O.MASTER_PAGE
local windows, module, pageOf, moduleOf, order = nil, nil, {}, {}, {}
local page
for _, entry in ipairs(ns.TOGGLES) do
    if entry.group then
        page = entry.group
        moduleOf[page] = entry.module
        order[#order + 1] = page
    end
    pageOf[entry[1]] = page
    if entry.windows then windows, module = entry.windows, entry.module end
end
Check(windows ~= nil and module == "Windows" and pageOf.gameMenu == MASTER, "the Windows page holds the list and is the Windows module's")

-- Its list: the module's own windows only.
for _, key in ipairs(windows or {}) do
    local own = pageOf[key]
    Check(own ~= nil and moduleOf[own] == module, key .. " on the Windows page is the Windows module's (its page " .. tostring(own)
        .. " is " .. tostring(own and moduleOf[own]) .. "'s)")
end
-- The other modules' windows keep their boxes on their own pages.
for key, home in pairs({ bags = "GROUP_BAGS", worldMap = "GROUP_MAP", damageMeter = "GROUP_DAMAGE_METER" }) do
    Check(pageOf[key] == home and moduleOf[home] ~= module, key .. " has its box on its own module's page " .. home)
end

-- As built: no row of another module's on the Windows page, the Windows module's own page copies still there.
local built = O.BuildRows(Stub(), 300)
local onMaster, seen = {}, {}
for _, row in ipairs(built.rows) do
    seen[row.key] = true
    if rawget(row, "page") == MASTER and rawget(row, "toggle") then onMaster[rawget(row, "setting") or row.key] = true end
end
for _, key in ipairs({ "bags", "worldMap", "damageMeter" }) do
    Check(not onMaster[key] and not seen["also:" .. key], key .. " has no row on the Windows page")
    Check(seen[key], key .. " keeps its row on its own page")
end
for _, key in ipairs({ "characterSheet", "questLog", "professionsBook", "gameMenu", "panelMail" }) do
    Check(onMaster[key], key .. " is on the Windows page")
end

-- The page list's order: the Windows page, the module's other pages nested, then the rest as the table has them.
local source = Read("/Options/OptionsWindow.lua")
local function Cut(head)
    local from = assert(source:find(head, 1, true), head .. " is in OptionsWindow.lua")
    local to = assert(source:find("\nend\n", from, true))
    return source:sub(from, to + 4)
end
local laid, lines = {}, {}
local env = {
    NavButton = function(_, _, label, y, _, inset) laid[#laid + 1] = { label = label, y = y, inset = inset or 0 } return {} end,
    Line = function(_, _, _, y) lines[#lines + 1] = y end,
}
local Pages, LayPages = assert(load("local ns, O, NavButton, Line, NAV_ROW, NAV_INSET, SIDE_X, SIDE_W = ...\n"
    .. Cut("local function Pages()") .. (source:find("local function LayPages(", 1, true) and Cut("local function LayPages(") or "local LayPages\n")
    .. "return Pages, LayPages", "@Options/OptionsWindow.lua"))(ns, O, env.NavButton, env.Line, 18, 12, 20, 166)
local pages, nested = Pages()
local want, wantNested = { MASTER }, {}
for _, name in ipairs(order) do
    if name ~= MASTER and moduleOf[name] == module then
        want[#want + 1] = name
        wantNested[name] = true
    end
end
local ownPages = #want
for _, name in ipairs(order) do
    if name ~= MASTER and moduleOf[name] ~= module then want[#want + 1] = name end
end
Check(ownPages == 5, "the Windows module has four pages besides its list (" .. (ownPages - 1) .. ")")
Check(table.concat(pages, " ") == table.concat(want, " "), "the page list runs: " .. table.concat(want, " ") .. " (got "
    .. table.concat(pages, " ") .. ")")
Check(type(nested) == "table", "Pages names the nested pages")
nested = type(nested) == "table" and nested or {}
for _, name in ipairs(pages) do
    Check((nested[name] == true) == (wantNested[name] == true), name .. (wantNested[name] and " is nested under the Windows page" or " is not nested"))
end
Check(pages[1] == MASTER, "the Windows page is first, and the page the window opens on")

-- As laid: the nested pages stand in, one line parts the Windows module's pages from the rest.
Check(LayPages ~= nil, "the page list is laid by LayPages")
if LayPages then
    local frame = { nav = {}, ShowPage = function() end }
    local foot = LayPages({}, frame, pages, nested, 73)
    Check(#laid == #pages, "every page has its name in the list")
    for i, name in ipairs(pages) do
        local row = laid[i] or {}
        Check(row.label == name, "name " .. i .. " is " .. name)
        Check(row.inset == (wantNested[name] and 12 or 0), name .. " stands in by " .. (wantNested[name] and 12 or 0) .. " (" .. tostring(row.inset) .. ")")
        Check(frame.nav[name] ~= nil, name .. " is kept by its name")
    end
    Check(#lines == 1, "one line parts the Windows module's pages from the others (" .. #lines .. ")")
    local lastOwn, firstOther = laid[ownPages], laid[ownPages + 1]
    Check(lines[1] and lastOwn and firstOther and lines[1] > lastOwn.y and lines[1] < firstOther.y,
        "the line is under " .. tostring(lastOwn and lastOwn.label) .. " and over " .. tostring(firstOther and firstOther.label))
    Check(foot == laid[#laid].y + 18, "the list's foot is under its last name")
end

-- Its title in each language is that language's word for Windows, not "All windows".
local TITLES = { enUS = "Windows", deDE = "Fenster", frFR = "Fenêtres", itIT = "Finestre", esES = "Ventanas" }
for code, word in pairs(TITLES) do
    local text = Read("/Locales/" .. code .. ".lua")
    local title = text:match('\nL%["GROUP_ALL_WINDOWS"%] = "([^"]*)"')
    Check(title == word, code .. ": the page is titled " .. word .. " (" .. tostring(title) .. ")")
    local note = text:match('\nL%["OPTWIN_ALL_WINDOWS_NOTE"%] = "([^"]*)"')
    Check(note ~= nil and note:find(word, 1, true) ~= nil, code .. ": its note names the " .. word .. " section its pages are under")
end
Check(not Read("/Locales/enUS.lua"):find("Every window the addon restyles", 1, true), "the note no longer promises every window")

if failed > 0 then
    print(string.format("windows page: %d failed", failed))
    os.exit(1)
end
print("windows page: ok")
