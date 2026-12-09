-- Offline test under Lua 5.4 for What's Training's page on the professions window (Modules/ClassicUIForever_Windows/
-- ProfessionsTraining.lua), the author's asks 2026-12-09: "the what can i train one should similarly be the "?" to match
-- ITS tab design" (its page's portrait showed the professions book's icon) and "fix the what can i train filter button
-- via our skill" (skill era-dropdown: its own 108 x 18 button on the game's newer art, a gold centered label). With our
-- look on: the portrait wears the training tab's icon, the Filter is Era's 24 high drop down with the small white label
-- at the helper's spot; with the look off, both are as its addon made them.
-- Run from the addon root: lua tools/tests/training_page_dress_test.lua (CI runs every tools/tests/*_test.lua).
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

local ns = Any()
local T = Any()
rawset(ns, "prof", T)
local dressed = {}
rawset(ns, "EraDropdownArt", function(button) dressed[#dressed + 1] = button end)
rawset(ns, "TrainingTabIcon", function(crafting) return crafting and "Interface\\Icons\\INV_Misc_QuestionMark" or "book" end)
-- The spellbook list page's spots (Skills/BookTraining.lua) and the spellbook frame's holder on the window.
rawset(ns, "LIST_SPOTS", { left = 26, top = -86, right = -65, foot = 81, searchLeft = 81, searchTop = -47, searchW = 124,
    rowEnd = -42 })
local holder = { name = "book holder" }
rawset(T, "EraHolder", function(kind) return kind == "book" and holder or nil end)
local function Copy(points)
    local c = {}
    for i, p in ipairs(points or {}) do c[i] = { table.unpack(p) } end
    return c
end
rawset(ns, "SetTwoPointsIf", function(f, p1, r1, rp1, x1, y1, p2, r2, rp2, x2, y2)
    rawset(f, "points", { { p1, r1, rp1, x1, y1 }, { p2, r2, rp2, x2, y2 } })
    return true
end)
rawset(ns, "SetPointOnce", function(f, ...) rawset(f, "points", { { ... } }) end)
rawset(ns, "PointsOf", function(f) return Copy(rawget(f, "points")) end)
rawset(ns, "PutPoints", function(f, points) rawset(f, "points", Copy(points)) end)

-- Its Filter as its addon makes it (Forever.createDropdown with filter): 108 x 18, a gold GameFontNormal label.
local filter = { height = 18, Text = { font = "GameFontNormal", color = { 1, 0.82, 0 } } }
function filter:GetHeight() return self.height end
function filter:SetHeight(h) self.height = h end
function filter.Text:GetFontObject() return self.font end
function filter.Text:SetFontObject(font) self.font = font end
function filter.Text:SetTextColor(r, g, b) self.color = { r, g, b } end
function filter:GetWidth() return 108 end
function filter:SetWidth() end
-- Its search: 440 wide on its row frame (which its own code anchors it to again), the Filter right of it.
local row = { points = { { "TOP", "view", "TOP", 0, -16 } } }
function row:GetWidth() return 552 end
function row:SetWidth() end
local search = { width = 440, points = { { "TOPLEFT", row, "TOPLEFT", 0, 0 } } }
function search:GetWidth() return self.width end
function search:SetWidth(w) self.width = w end
function search:GetPoint(i) return table.unpack(self.points[i] or {}) end
function search:SetPoint(point, rel, relPoint, x, y)
    for _, p in ipairs(self.points) do
        if p[1] == point then p[2], p[3], p[4], p[5] = rel, relPoint, x, y return end
    end
    self.points[#self.points + 1] = { point, rel, relPoint, x, y }
end
filter.points = { { "LEFT", search, "RIGHT", 4, 0 } }
-- Its page's own portrait frame (an uncropped icon over the window's portrait).
local portraitFrame = { shown = true }
function portraitFrame:IsShown() return self.shown end
function portraitFrame:Hide() self.shown = false end
function portraitFrame:Show() self.shown = true end

-- Read through _G by the code.
_G.WhatsTrainingCraftingPortrait = portraitFrame
local env = setmetatable({
    HIGHLIGHT_FONT_COLOR = { GetRGB = function() return 1, 1, 1 end },
    NORMAL_FONT_COLOR = { GetRGB = function() return 1, 0.82, 0 end },
}, { __index = function(_, k)
    local real = _G[k]
    if real ~= nil then return real end
    return Any()
end })
local function Load(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local source = handle:read("a")
    handle:close()
    assert(load(source, "@" .. path, "t", env))("ClassicUIForever", ns)
end
Load("Modules/ClassicUIForever_Windows/ProfessionsTraining.lua")

local view = Any()
rawset(view, "filterDropdown", filter)
rawset(view, "searchBox", search)
local box = Any()
rawset(view, "scrollBox", box)
_G.WhatsTrainingCraftingRecipeList = view
local page = Any()
rawset(page, "IsShown", function() return true end)

ns.TrainingPageLook(page, true)
Check(filter.height == 24, "the Filter is Era's 24 high (" .. tostring(filter.height) .. ")")
Check(filter.Text.font == "GameFontHighlightSmall" and filter.Text.color[1] == 1 and filter.Text.color[3] == 1,
    "its label the small white font")
Check(#dressed == 1 and dressed[1] == filter, "and the Era drop down helper dresses it (box, arrow, label spot)")
Check(not portraitFrame.shown, "its own portrait frame goes: the window's portrait wears the training tab's icon, cropped")
-- His snip 2026-12-08: the list pages wear the spellbook's frame, the list in place of its parchment.
local bp = rawget(box, "points")
Check(bp ~= nil and bp[1][1] == "TOPLEFT" and bp[1][2] == holder and bp[1][4] == 26 and bp[1][5] == -86
    and bp[2][1] == "BOTTOMRIGHT" and bp[2][2] == holder and bp[2][4] == -65 and bp[2][5] == 81,
    "its rows on the spellbook list page's box, on the spellbook frame")
-- Its search row has one placer, FitTraining (Skills/ProfessionsFootTabs.lua, list_book_frame_test.lua): two fought.
Check(#search.points == 1 and search.points[1][2] == row and row.points[1][2] == "view" and #filter.points == 1,
    "its search row is left to FitTraining")

ns.TrainingPageLook(page, false)
Check(filter.height == 18 and filter.Text.font == "GameFontNormal" and filter.Text.color[3] == 0,
    "our look off: its Filter as its addon made it")
Check(portraitFrame.shown, "and its own portrait frame back")
Check(#search.points == 1 and search.points[1][2] == row and row.points[1][2] == "view" and filter.points[1][1] == "LEFT"
    and filter.points[1][2] == search, "its search and Filter back on its own row")
bp = rawget(box, "points")
Check(bp ~= nil and bp[1][2] == view, "its rows back in its own box")

if failed > 0 then
    print(string.format("training page dress: %d failed", failed))
    os.exit(1)
end
print("training page dress: ok")
