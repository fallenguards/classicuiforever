-- Offline test under Lua 5.4 for where our two side tabs stand on the professions window while a list's page is up over
-- a trade skill (Modules/ClassicUIForever_Windows/ProfessionsFootTabs.lua PlaceSideTabs). With the game's side tabs
-- hidden, the face tab stands one past the face's width: the trade skill window's on its page, the book's on the book.
-- A list's page (What's Training's) stands the window at the book's width over either face, so the tabs go there too:
-- in the double pane they stayed at the wide edge, far from the window (#369).
-- Run from the addon root: lua tools/tests/prof_list_tab_width_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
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

local function Tab(name)
    local t = { name = name, shown = true, alpha = 1, scale = 1, points = nil, mouse = true, hooks = {} }
    function t:IsShown() return self.shown end
    function t:IsVisible() return self.shown end
    function t:IsMouseOver() return false end
    function t:IsMouseEnabled() return self.mouse end
    function t:EnableMouse(on) self.mouse = on end
    function t:SetChecked(on) self.checked = on end
    function t:SetScript(k, fn) self.hooks[k] = fn end
    function t:HookScript(k, fn) self.hooks[k] = fn end
    function t:GetFrameLevel() return 5 end
    function t:GetWidth() return self.width or 0 end
    function t:Hide() self.shown = false end
    function t:Show() self.shown = true end
    setmetatable(t, { __index = function() return function() return Any() end end })
    return t
end

local BOOK_W, SINGLE_W, DOUBLE_W = 339, 339, 682
local tradeW = DOUBLE_W
local window = Tab("ProfessionsFrame")
window.width = DOUBLE_W
window.ProfessionsOverviewTab = Tab("overview")
window.rightProfessionTabs = { Tab("cooking"), Tab("firstAid") }
window.CraftingPage = Tab("crafting")
-- The book's page is down: a profession's crafting page is the face.
local page = Tab("page")
page.shown = false
local list = Tab("WhatsTrainingCraftingPage")
list.shown = false

-- The game's side tabs hidden, as the addon ships.
local db = { professionTabs = false, professionTabsHidden = true }
local ns = Any()
local T = Any()
rawset(ns, "prof", T)
rawset(ns, "db", db)
rawset(ns, "EMPTY", {})
rawset(ns, "L", setmetatable({}, { __index = function(_, k) return k end }))
rawset(T, "Page", function() return page end)
rawset(T, "Gap", function() return 0 end)
rawset(T, "Host", function() return window end)
rawset(T, "BookW", function() return BOOK_W end)
-- No AllTheThings here (tools/tests/att_prof_tab_test.lua has it).
for _, key in ipairs({ "AttOurs", "AttSideTab", "AttTab" }) do rawset(T, key, false) end
rawset(T, "AttPageUp", function() return false end)
rawset(T, "CloseAttPage", function() end)
rawset(ns, "OnForever", function() return true end)
rawset(ns, "ModuleInForce", function() return true end)
rawset(ns, "SpellBookActive", function() return true end)
rawset(ns, "TradeSkillActive", function() return true end)
rawset(ns, "TradeSkillWindowSize", function() return tradeW, 425 end)
rawset(ns, "SetShownIf", function(f, on) f.shown = on and true or false end)
rawset(ns, "SetPointOnce", function(f, point, rel, relPoint, x, y) f.points = { point, rel, relPoint, x, y } end)
rawset(ns, "SetAlphaIf", function(f, a) f.alpha = a end)
rawset(ns, "SetScaleIf", function(f, s) f.scale = s end)
rawset(ns, "SetLevelIf", function() end)
rawset(ns, "HookScriptOnce", function(f, k, fn) f.hooks[k] = fn end)
rawset(ns, "KeepDrained", function() end)
rawset(ns, "NewSideTab", function(_, i) return Tab(i == 1 and "face" or "train") end)
rawset(ns, "AdoptSideTabs", function() end)
rawset(ns, "AdoptedSideTabs", function() return {} end)
rawset(ns, "Sched", {
    Job = function(spec) local job = { fn = spec.fn }
        function job:Wake() end
        function job:Sleep() end
        return job
    end,
    NextFrame = function() end,
})

local env = setmetatable({
    ProfessionsFrame = window,
    WhatsTrainingCraftingTab = Tab("WhatsTrainingCraftingTab"),
    WhatsTrainingCraftingReturnTab = Tab("WhatsTrainingCraftingReturnTab"),
    WhatsTrainingCraftingPage = list,
    InCombatLockdown = function() return false end,
    GetTime = function() return 100 end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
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
Load("Modules/ClassicUIForever_Windows/ProfessionsFootTabs.lua")
Load("Modules/ClassicUIForever_Windows/ProfessionsSideTabs.lua")
-- What's Training's frames, read through _G by the code.
_G.WhatsTrainingCraftingTab = env.WhatsTrainingCraftingTab
_G.WhatsTrainingCraftingReturnTab = env.WhatsTrainingCraftingReturnTab
_G.WhatsTrainingCraftingPage = list

-- The window's pass, as its watch runs it.
local function Pass()
    pcall(T.BookTabs)
end
local function FaceX()
    local face = T.TrainingSideTabs and T.TrainingSideTabs()
    local p = face and face.points
    return p and p[2] == window and p[1] == "TOPLEFT" and p[3] == "TOPLEFT" and p[4] or nil, face
end

-- The double pane, no list: the tabs stand past the wide window.
Pass()
local x, face = FaceX()
local _, train = T.TrainingSideTabs()
Check(face ~= nil and face.shown and train ~= nil and train.shown, "the game's side tabs hidden: the face tab and What's Training's are up")
Check(x == DOUBLE_W + 1, "the double pane: the face tab stands one past the wide window (" .. tostring(x) .. ")")
Check(train ~= nil and train.points and train.points[2] == face, "What's Training's tab hangs under the face tab")

-- What's Training's list up over it: the window is the book's width, and the tabs with it.
list.shown = true
Pass()
x = FaceX()
Check(T.ListPageUp() == true, "What's Training's list is up over the trade skill")
Check(x == BOOK_W + 1, "the list up over the double pane: the face tab stands one past the book's width (" .. tostring(x) .. ")")

-- The list down again: back past the wide window.
list.shown = false
Pass()
x = FaceX()
Check(x == DOUBLE_W + 1, "the list down: the face tab is back past the wide window (" .. tostring(x) .. ")")

-- The single pane is the book's width either way.
tradeW = SINGLE_W
Pass()
Check(FaceX() == SINGLE_W + 1, "the single pane: one past its width")
list.shown = true
Pass()
Check(FaceX() == BOOK_W + 1, "the list up over the single pane: one past the book's width")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("prof_list_tab_width_test: ok")
