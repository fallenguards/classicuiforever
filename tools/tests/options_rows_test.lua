-- Offline test under Lua 5.4 for the options rows (Options/Toggles.lua, Options/OptionsRows.lua BuildRows) over stub
-- frames: All windows lists every window once in its sections; a window whose box is on a page of its own keeps that
-- row there and shows here as the same setting; no row key repeats.
-- Run from the addon root: lua tools/tests/options_rows_test.lua (CI runs every tools/tests/*_test.lua).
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

-- Any frame or region: every method answers another stub, sizes answer numbers.
local NUMBERS = { GetStringWidth = 60, GetStringHeight = 12, GetWidth = 100, GetHeight = 24 }
local Stub
local function Method(_, name)
    if NUMBERS[name] then return function() return NUMBERS[name] end end
    return function() return Stub() end
end
function Stub() return setmetatable({}, { __index = Method }) end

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
local built = O.BuildRows(Stub(), 300)

local windows
for _, entry in ipairs(ns.TOGGLES) do
    if entry.windows then windows = entry.windows end
end
Check(windows ~= nil, "a toggle holds All windows' list")

local onPage, seen, pageOf = {}, {}, {}
local page
for _, entry in ipairs(ns.TOGGLES) do
    page = entry.group or page
    pageOf[entry[1]] = page
end
for _, row in ipairs(built.rows) do
    Check(not seen[row.key], "row key " .. tostring(row.key) .. " is used once")
    seen[row.key] = true
    -- Fields read raw: a stub answers any other with a function.
    if rawget(row, "page") == O.MASTER_PAGE and rawget(row, "toggle") and not rawget(row, "parent") then
        local key = rawget(row, "setting") or row.key
        onPage[key] = (onPage[key] or 0) + 1
    end
end
-- An option set in its piece's edit mode box (layout) has no row on any page: it goes with the layout, the page with
-- the profile. What hung on such a row keeps its own.
local layoutKeys = 0
for _, entry in ipairs(ns.TOGGLES) do
    if entry.layout then
        layoutKeys = layoutKeys + 1
        Check(not seen[entry[1]] and not seen["also:" .. entry[1]], entry[1] .. " has no row: its edit mode box sets it")
        Check(not (entry.radio and seen[entry.radio]), entry[1] .. " has no drop down row")
    end
end
Check(layoutKeys >= 9, "the bar pieces' Hide and Hide Bar Art options are marked (" .. layoutKeys .. ")")
Check(seen.bagsTight and seen["also:bagsTight"], "Bags close together keeps its rows")
-- The key ring's Show (shown, with the bags, hidden) is its edit mode box's, as the gryphons': no row here or under One bar.
Check(not seen.keyRingWithBags and not seen["also:keyRingWithBags"] and not seen.keyRingShow,
    "Key ring with the bags has no row: its pick is in the key ring's edit mode box")

for _, key in ipairs(windows or {}) do
    if pageOf[key] then
        Check(onPage[key] == 1, key .. " shows once on All windows (" .. tostring(onPage[key]) .. ")")
        if pageOf[key] ~= O.MASTER_PAGE then
            Check(seen[key] and seen["also:" .. key], key .. " keeps its own page's row and shows on All windows")
        end
    end
end
for key in pairs(onPage) do
    local listed = false
    for _, other in ipairs(windows or {}) do listed = listed or other == key end
    Check(listed, key .. " on All windows is in its list")
end

-- The Nameplates module addon not loaded: no row of the core calls into it (its name size setter lives there), so a
-- page or full reset never reaches an absent setter.
local function HasRow(rows, key)
    for _, row in ipairs(rows) do if row.key == key then return row end end
end
local sizeRow = HasRow(built.rows, "plateNameSize")
Check(sizeRow ~= nil, "the module loaded: the plate name size row is there")
ns.SetPlateNameSize, ns.DB_DEFAULTS = false, {}
local off = O.BuildRows(Stub(), 300)
Check(HasRow(off.rows, "plateNameSize") == nil, "the module not loaded: no plate name size row (its setter is absent)")
for _, row in ipairs(off.rows) do
    if row.reset then Check(pcall(row.reset), "reset of " .. tostring(row.key) .. " runs with the module not loaded") end
end

-- A listed window's own option sits under that window's row in the list, as its child (grayed with it, found with it).
local at = {}
for i, row in ipairs(built.rows) do at[row.key] = i end
local junkRow = HasRow(built.rows, "hideSellJunk")
Check(junkRow ~= nil and at.panelMerchant ~= nil and at.hideSellJunk == at.panelMerchant + 1,
    "Hide Sell Junk button follows Vendor's row on All windows")
Check(junkRow ~= nil and rawget(junkRow, "parent") == "panelMerchant" and rawget(junkRow, "depth") == 1
    and rawget(junkRow, "page") == O.MASTER_PAGE, "it is Vendor's child there, one step in")
Check(built.parentOf.hideSellJunk == "panelMerchant" and (built.kids.panelMerchant or {})[1] == junkRow,
    "Vendor's row holds it as its first child")
local arrowRow = HasRow(built.rows, "hideBuybackArrow")
Check(arrowRow ~= nil and at.hideBuybackArrow == at.panelMerchant + 2 and rawget(arrowRow, "parent") == "panelMerchant"
    and (built.kids.panelMerchant or {})[2] == arrowRow, "Hide buyback arrow is Vendor's second child, right after it")

if failed > 0 then
    print("options rows: " .. failed .. " failures")
    os.exit(1)
end
print("options rows: ok")
