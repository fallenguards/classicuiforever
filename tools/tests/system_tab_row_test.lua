-- Offline test under Lua 5.4 for a tab system's foot row (Windows/Tabs.lua ns.SystemTabRow), retail's crafting window
-- (#233): the game lays Recipes, Specializations and Crafting Orders as 100 wide tabs 1 apart, 22 in, for its 942 wide
-- page; dressed narrower they stood apart, the last one past our 338 wide window (the author, 2026-12-08: "our prof
-- window tab positions, spacing, etc are all fucked up"). A first fix laid them 1 apart from the game's start, and the
-- author again: "why prof window bottom tabs don't follow the era spacing btwn them, etc? and the first tab seems to
-- start way further to the right than era ones typically do?". Now Classic Era's row (its character window's
-- CharacterFrame.xml): label plus caps (40), each tab 16 over the one before, the first centered on Era's spot, the
-- picked tab over the others; laid again after every layout of the game's, the caps tightened only where the window
-- is too narrow for the words.
-- Run from the addon root: lua tools/tests/system_tab_row_test.lua (CI runs every tools/tests/*_test.lua).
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

------------------------------------------------------------------ the stub client and addon

local fight = false
InCombatLockdown = function() return fight end
wipe = function(t)
    for k in pairs(t) do t[k] = nil end
    return t
end

local Region = {}
-- A method nobody stubbed does nothing; a field nobody set is nil.
Region.__index = function(_, key)
    if Region[key] then return Region[key] end
    if type(key) == "string" and key:match("^%u") then return function() end end
end
local function New(name) return setmetatable({ name = name, points = {}, shown = true, level = 5 }, Region) end
function Region:SetPoint(point, rel, relPoint, x, y)
    for _, p in ipairs(self.points) do
        if p[1] == point then
            p[2], p[3], p[4], p[5] = rel, relPoint, x, y
            return
        end
    end
    self.points[#self.points + 1] = { point, rel, relPoint, x, y }
end
function Region:ClearAllPoints() self.points = {} end
function Region:GetPoint(i)
    local p = self.points[i]
    if p then return p[1], p[2], p[3], p[4], p[5] end
end
function Region:SetWidth(w) self.width = w end
function Region:GetWidth() return self.width end
function Region:IsShown() return self.shown end
function Region:GetStringWidth() return self.label end
function Region:GetParent() return self.parent end
function Region:IsProtected() return self.protected == true end
function Region:GetFrameLevel() return self.level end
function Region:GetChildren() return table.unpack(self.children or {}) end

local quiet = { __index = function() return function() end end }
local ns = setmetatable({ panels = setmetatable({ BOTTOM_LIFT = 5 }, quiet), KEYS = { TAB_GLOW = {} }, EMPTY = {} }, quiet)
ns.HookGlobal = function() end
ns.Safe = function(v, fallback)
    if v == nil then return fallback end
    return v
end
ns.Near = function(a, b, slack) return a ~= nil and b ~= nil and math.abs(a - b) <= (slack or 0) end
ns.SetPointOnce = function(region, ...)
    region:ClearAllPoints()
    region:SetPoint(...)
end
ns.SetLevelIf = function(frame, level) frame.level = level end
ns.EachChild = function(frame, fn, ...)
    for _, child in ipairs(frame.children or {}) do fn(child, ...) end
end
-- The addon's own hook: the game's method first, then ours.
local hooked = {}
ns.HookMethod = function(frame, method, fn)
    local game = frame[method]
    hooked[method] = (hooked[method] or 0) + 1
    frame[method] = function(self, ...)
        game(self, ...)
        fn(self, ...)
    end
    return true
end

assert(loadfile(ROOT .. "/Windows/Tabs.lua"))("ClassicUIForever", ns)

------------------------------------------------------------------ the game's window and its row

local SYSTEM_X = 22      -- the game hangs its row 22 in from the window's left
local ERA_FIRST = 50     -- Era's first tab center on the crafting window (TradeSkillRetail.lua ERA_FIRST_TAB)
local ERA_PAD, ERA_OVERLAP = 40, 16

-- The game's own width for a tab: its label and wide caps, 100 at least.
local function GameWidth(label) return math.max(100, label + 70) end
-- window: its width; labels: each tab's label width, in order; the first tab picked. Its Layout stands each shown tab at
-- the game's own width, 1 apart, as its HorizontalLayoutFrame does.
local function Window(width, labels, dressed)
    local window = New("ProfessionsFrame")
    window.width, window.NineSlice = width, New("NineSlice")
    window.NineSlice.level = 10
    local system = New("TabSystem")
    system.parent, system.spacing, system.children = window, 1, {}
    system:SetPoint("TOPLEFT", window, "BOTTOMLEFT", SYSTEM_X, 2)
    for i, label in ipairs(labels) do
        local tab = New("Tab" .. i)
        for _, field in ipairs({ "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive" }) do tab[field] = New(field) end
        tab.LeftActive.shown = i == 1
        tab.Text = New("Text" .. i)
        tab.Text.label = label
        tab.parent, tab.layoutIndex = system, i
        -- The game's pick (TabSystemButtonArtMixin:SetTabSelected): the picked face shows.
        function tab:SetTabSelected(on) self.LeftActive.shown = on end
        -- As the window skin leaves a system tab (Windows/WindowChrome.lua SkinSystemTab): dressed, no lift.
        if dressed ~= false then tab.fcuiTab, tab.fcuiLift = true, 0 end
        system.children[i] = tab
    end
    function system:Layout()
        local x = 0
        for _, tab in ipairs(self.children) do
            if tab.shown then
                tab.width = GameWidth(tab.Text.label)
                tab:ClearAllPoints()
                tab:SetPoint("TOPLEFT", self, "TOPLEFT", x, 0)
                x = x + tab.width + self.spacing
            end
        end
    end
    system:Layout()
    return window, system, system.children
end

-- From the window's left.
local function Left(tab) return SYSTEM_X + tab.points[1][4] end
local function Right(tab) return Left(tab) + tab.width end
local function Center(tab) return Left(tab) + tab.width / 2 end
-- Each shown tab starts 16 inside the one before it, as Era's.
local function EraRow(tabs)
    local prev
    for _, tab in ipairs(tabs) do
        if tab.shown then
            if prev and math.abs(Left(tab) - (Right(prev) - ERA_OVERLAP)) > 0.01 then
                return false, string.format("%s at %.1f, not %.1f", tab.name, Left(tab), Right(prev) - ERA_OVERLAP)
            end
            prev = tab
        end
    end
    return true, ""
end

------------------------------------------------------------------ the checks

-- Our narrow window, English labels.
do
    local window, system, tabs = Window(338, { 39, 61, 60 })
    Check(SYSTEM_X + tabs[3].points[1][4] + tabs[3].width > window.width, "the game's own row runs past our window (the first fault)")
    ns.SystemTabRow(system, ERA_FIRST)
    local ok, why = EraRow(tabs)
    Check(ok, "Era's row: each tab 16 over the one before: " .. why)
    Check(tabs[1].width == 39 + ERA_PAD and tabs[2].width == 61 + ERA_PAD and tabs[3].width == 60 + ERA_PAD,
        "each is its label plus Era's caps, 40 (" .. tabs[1].width .. ", " .. tabs[2].width .. ", " .. tabs[3].width .. ")")
    Check(math.abs(Center(tabs[1]) - ERA_FIRST) < 0.01, "the first is centered on Era's spot, 50 in (" .. Center(tabs[1]) .. ")")
    Check(Left(tabs[1]) < SYSTEM_X, "so it starts left of where the game's row starts (" .. Left(tabs[1]) .. ")")
    Check(Right(tabs[3]) <= window.width, "the last tab ends inside the window (" .. Right(tabs[3]) .. " of 338)")
    Check(#tabs[2].points == 1 and tabs[2].points[1][1] == "TOPLEFT" and tabs[2].points[1][2] == system and tabs[2].points[1][5] == 0,
        "each hangs on the system by one point, at the game's height")
    Check(hooked.Layout == 1 and hooked.SetTabSelected == 3, "the game's layout and each tab's pick are hooked once")
    Check(tabs[1].level == 12 and tabs[2].level == 11 and tabs[3].level == 11, "the picked tab stands over the others, all over the border frame")

    -- The player picks Specializations: it stands over its neighbours now.
    tabs[1]:SetTabSelected(false)
    tabs[2]:SetTabSelected(true)
    Check(tabs[1].level == 11 and tabs[2].level == 12 and tabs[3].level == 11, "a new pick: that tab over the others")

    -- The game lays the row again (a profession opened, a tab enabled): ours follows in the same call.
    system:Layout()
    ok, why = EraRow(tabs)
    Check(ok and tabs[1].width == 79 and math.abs(Center(tabs[1]) - ERA_FIRST) < 0.01, "after the game lays the row again, Era's row again: " .. why)
    ns.SystemTabRow(system)
    Check(hooked.Layout == 1 and hooked.SetTabSelected == 3, "a second ask hooks nothing more")
    Check(math.abs(Center(tabs[1]) - ERA_FIRST) < 0.01, "a later ask without the spot keeps Era's spot")

    -- Specializations not offered: Crafting Orders follows Recipes, 16 over it.
    tabs[2].shown = false
    system:Layout()
    Check(math.abs(Left(tabs[3]) - (Right(tabs[1]) - ERA_OVERLAP)) < 0.01, "a tab the game hid takes no room")
    tabs[2].shown = true
    system:Layout()

    -- The game's own page takes the window back at its width: the row stands the same.
    window.width = 942
    ns.SystemTabRow(system)
    ok, why = EraRow(tabs)
    Check(ok and tabs[3].width == 100, "on the game's wide page the row stands the same: " .. why)

    -- A protected system in a fight is left as the game laid it.
    system.protected, fight = true, true
    system:Layout()
    Check(tabs[1].width == GameWidth(39) and tabs[2].points[1][4] == GameWidth(39) + 1, "in a fight a protected row is left alone")
    fight = false
    system:Layout()
    Check(tabs[1].width == 79, "and laid again by the next layout out of the fight")
end

-- Longer words (another language): Era's caps while they fit; tightened alike only past the window, never under 15 a side.
do
    local window, system, tabs = Window(338, { 45, 85, 88 })
    ns.SystemTabRow(system, ERA_FIRST)
    local ok, why = EraRow(tabs)
    Check(ok and tabs[1].width == 45 + ERA_PAD, "longer labels that still fit keep Era's caps: " .. why)
    Check(Right(tabs[3]) <= window.width, "and end inside the window (" .. Right(tabs[3]) .. ")")
    local wideWindow, wide, wideTabs = Window(338, { 70, 95, 110 })
    ns.SystemTabRow(wide, ERA_FIRST)
    ok, why = EraRow(wideTabs)
    local pad = wideTabs[1].width - 70
    Check(ok and pad < ERA_PAD and pad >= 30 and wideTabs[2].width - 95 == pad, "words past the window: the caps tighten alike (" .. pad .. "): " .. why)
    Check(Left(wideTabs[1]) >= 0, "a long first word never starts the row left of the window (" .. Left(wideTabs[1]) .. ")")
    Check(Right(wideTabs[3]) <= wideWindow.width, "and the row ends inside the window (" .. Right(wideTabs[3]) .. ")")
    local _, huge, hugeTabs = Window(338, { 150, 150, 150 })
    ns.SystemTabRow(huge, ERA_FIRST)
    Check(hugeTabs[1].width == 150 + 30, "words no window holds: the caps stop at 15 a side (" .. hugeTabs[1].width .. ")")
end

-- No spot given: the row starts where the game's does.
do
    local _, system, tabs = Window(338, { 39, 61, 60 })
    ns.SystemTabRow(system)
    local ok, why = EraRow(tabs)
    Check(ok and tabs[1].points[1][4] == 0, "no spot given: Era's row from the game's own start: " .. why)
end

-- Tabs the skin has not dressed (the window skin off): the game's row stays the game's.
do
    local _, system, tabs = Window(338, { 39, 61, 60 }, false)
    ns.SystemTabRow(system, ERA_FIRST)
    Check(tabs[1].width == GameWidth(39) and tabs[2].points[1][4] == GameWidth(39) + 1, "undressed tabs keep the game's widths and spots")
    -- The skin dresses them later: the row takes their widths then (Windows/WindowChrome.lua calls this after a skin).
    for _, tab in ipairs(tabs) do tab.fcuiTab, tab.fcuiLift = true, 0 end
    ns.SystemTabsDressed(system)
    local ok, why = EraRow(tabs)
    Check(ok and tabs[1].width == 79 and math.abs(Center(tabs[1]) - ERA_FIRST) < 0.01, "once the skin dresses them Era's row is laid: " .. why)
    -- A row nobody asked us to lay (the talents window's) is never touched by a skin.
    local _, other, otherTabs = Window(942, { 39, 61, 60 })
    ns.SystemTabsDressed(other)
    Check(otherTabs[1].width == GameWidth(39), "a row we do not lay stays the game's after a skin")
end

-- The wiring: retail's crafting window asks for the row on Era's spot, again whenever its width changes; the skin tells it.
do
    local function Read(path)
        local handle = assert(io.open(ROOT .. "/" .. path, "r"))
        local text = handle:read("a"):gsub("\r\n", "\n")
        handle:close()
        return text
    end
    local retail = Read("Modules/ClassicUIForever_Windows/TradeSkillRetail.lua")
    Check(retail:find("local ERA_FIRST_TAB = 50\n", 1, true) ~= nil, "the crafting window's Era spot is 50 in (Era's 60 less its frame's 10)")
    Check(retail:find("ns.SystemTabRow(ProfessionsFrame.TabSystem, ERA_FIRST_TAB)", 1, true) ~= nil, "its row is ours from its load, on that spot")
    Check(retail:find("if resized then ns.SystemTabRow(frame.TabSystem) end", 1, true) ~= nil,
        "and laid again when the window changes width under it")
    Check(Read("Windows/WindowChrome.lua"):find("ns.SystemTabsDressed(frame.TabSystem)", 1, true) ~= nil, "the skin tells the row its tabs are dressed")
end

if failed > 0 then
    print(string.format("system tab row: %d failed", failed))
    os.exit(1)
end
print("system tab row: ok")
