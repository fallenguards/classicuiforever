-- Offline test under Lua 5.4 for the gryphons' edit mode box while the game's Hide Bar Art on Action Bar 1 hides them
-- (the author, 2026-11-30, on a layout of his own with that setting on: "says gryphon showing when clearly not").
-- A gryphon goes with bar 1's art (Modules/ClassicUIForever_ActionBars/BandBare.lua B.BarBare, Modules/ClassicUIForever_ActionBars/BandArt.lua GryphonShown), but its box in our edit
-- mode read only its own option, "Shown". The box now says in red what overrules it (the entry's note, UI/WindowList.lua).
-- The real BandBare.lua and WindowList.lua are loaded whole; the dialog's row is the real one from WindowHandles.lua.
-- Run from the addon root: lua tools/tests/gryphon_bare_note_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local function Source(path)
    local handle = assert(io.open(ROOT .. path, "r"))
    local source = handle:read("a")
    handle:close()
    return source
end

---------------------------------------------------------------- the game and our settings

local mainBar = { hideBarArt = false }
local ourLayout = false
local L = setmetatable({}, { __index = function(_, key) return key end })
local ns = {
    L = L, band = {}, db = {},
    GetMainBar = function() return mainBar end,
    ClassicLayoutActive = function() return ourLayout end,
    ActiveLayoutInfo = function() return nil end,
    OnForever = function() return true end,
}
local env = setmetatable({ Enum = {} }, { __index = _G })
rawset(env, "_G", env)
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandBare.lua", "t", env))("ClassicUIForever", ns)
assert(loadfile(ROOT .. "/UI/WindowList.lua", "t", env))("ClassicUIForever", ns)

local gryphons = {}
for _, entry in ipairs(ns.WINDOW_LIST) do
    if entry.key == "gryphonLeft" or entry.key == "gryphonRight" then gryphons[#gryphons + 1] = entry end
end
Check(#gryphons == 2 and type(gryphons[1].note) == "function" and type(gryphons[2].note) == "function",
    "both gryphons' boxes carry a note of what overrules their Show")

---------------------------------------------------------------- the note

local left = gryphons[1]
Check(left.note() == nil, "bar 1's art showing: no note, the Show pick is the whole truth")
mainBar.hideBarArt = true
Check(left.note() == "UI_GRYPHON_BARE" and gryphons[2].note() == "UI_GRYPHON_BARE",
    "the game's Hide Bar Art on, on a layout of the player's own: both boxes say what hides the gryphon")
ourLayout = true
Check(left.note() == nil, "on our own layout the flag alone hides nothing (no tick of the player's behind it): no note")
ns.db.barArtHidden = true
Check(left.note() == "UI_GRYPHON_BARE", "on our layout with the player's own tick: the note is back")
ns.db.barArtHidden, ourLayout, mainBar.hideBarArt = nil, false, false
Check(left.note() == nil, "the box unticked again: no note")
local keep = ns.band.BarBare
ns.band.BarBare = nil
Check(left.note() == nil, "without the classic bar's code (a piece that leaves it out): no note and no error")
ns.band.BarBare = keep

---------------------------------------------------------------- the pick's rows, as before

ns.TOGGLES = {
    { "showGryphonLeft", "Left gryphon: shown", "tip", radio = "gryphonLeftShow" },
    { "hideGryphonLeft", "Left gryphon: hidden", "tip", radio = "gryphonLeftShow" },
    { "showGryphonRight", "Right gryphon: shown", "tip", radio = "gryphonRightShow" },
    { "other", "Something else" },
}
local rows = ns.WindowChoiceRows("gryphonLeftShow")
Check(#rows == 2 and rows[1].key == "showGryphonLeft" and rows[1].text == "Shown" and rows[2].text == "Hidden",
    "the Show drop down's rows are its radio group's, in the item's own words, as before")

---------------------------------------------------------------- the dialog's row (UI/WindowHandles.lua)

local handles = Source("/UI/WindowHandles.lua")
local first = assert(handles:find("local function ChoiceRow(dialog)", 1, true), "ChoiceRow is in the file")
local last = assert(handles:find("\nend\n", first, true))
local made = {}
local function Region(kind, font)
    local r = { kind = kind, font = font, points = {} }
    function r:SetSize() end
    function r:SetJustifyH() end
    function r:SetWidth() end
    function r:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function r:SetText(text) self.text = text end
    function r:SetupMenu(fn) self.menu = fn end
    function r:CreateFontString(_, _, fontObject)
        local s = Region("FontString", fontObject)
        made[#made + 1] = s
        return s
    end
    return r
end
local rowNs = { NewFrame = function(kind) return Region(kind) end, SkinDropdown = function() end,
    SetupMenu = function(drop, fn) drop:SetupMenu(fn) end }
local ChoiceRow = assert(load("local ns, CONTROL_W, ChoiceRows, PickChoice, selected = ...\n" .. handles:sub(first, last + 4)
    .. "\nreturn ChoiceRow", "@UI/WindowHandles.lua", "t", env))(rowNs, 200, ns.WindowChoiceRows, function() end, nil)
local row = ChoiceRow(Region("Frame"))
Check(row.note ~= nil and row.note.font == "GameFontRedSmall", "the choice row has a red line for the note")
Check(row.note.points[1] and row.note.points[1][2] == row.dropdown and row.note.points[1][3] == "BOTTOMLEFT",
    "it stands under the drop down")
Check(handles:find('dialog.choice.note:SetText(selected.note and selected.note() or "")', 1, true) ~= nil,
    "the dialog fills it from the picked item's note each time it is drawn, empty with none")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("gryphon_bare_note_test: ok")
