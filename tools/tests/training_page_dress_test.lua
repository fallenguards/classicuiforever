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

-- Its Filter as its addon makes it (Forever.createDropdown with filter): 108 x 18, a gold GameFontNormal label.
local filter = { height = 18, Text = { font = "GameFontNormal", color = { 1, 0.82, 0 } } }
function filter:GetHeight() return self.height end
function filter:SetHeight(h) self.height = h end
function filter.Text:GetFontObject() return self.font end
function filter.Text:SetFontObject(font) self.font = font end
function filter.Text:SetTextColor(r, g, b) self.color = { r, g, b } end
-- Its page's portrait: the professions book's icon, as its addon set it.
local portraitIcon = { file = "Interface\\Icons\\INV_SideTab_Professions_c60" }
function portraitIcon:GetTexture() return self.file end
function portraitIcon:SetTexture(file) self.file = file end

-- Read through _G by the code.
_G.WhatsTrainingCraftingPortrait = { Icon = portraitIcon }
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
_G.WhatsTrainingCraftingRecipeList = view
local page = Any()
rawset(page, "IsShown", function() return true end)

ns.TrainingPageLook(page, true)
Check(filter.height == 24, "the Filter is Era's 24 high (" .. tostring(filter.height) .. ")")
Check(filter.Text.font == "GameFontHighlightSmall" and filter.Text.color[1] == 1 and filter.Text.color[3] == 1,
    "its label the small white font")
Check(#dressed == 1 and dressed[1] == filter, "and the Era drop down helper dresses it (box, arrow, label spot)")
Check(portraitIcon.file == "Interface\\Icons\\INV_Misc_QuestionMark", "its page's portrait wears the training tab's icon ("
    .. tostring(portraitIcon.file) .. ")")

ns.TrainingPageLook(page, false)
Check(filter.height == 18 and filter.Text.font == "GameFontNormal" and filter.Text.color[3] == 0,
    "our look off: its Filter as its addon made it")
Check(portraitIcon.file == "Interface\\Icons\\INV_SideTab_Professions_c60", "and its portrait's own icon back")

if failed > 0 then
    print(string.format("training page dress: %d failed", failed))
    os.exit(1)
end
print("training page dress: ok")
