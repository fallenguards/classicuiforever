-- Offline test under Lua 5.4: the quest page's room under its last reward row (Quest/QuestLogDetail.lua Fit).
-- Run from the addon root: lua tools/tests/quest_reward_room_test.lua (CI runs every tools/tests/*_test.lua).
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

local handle = assert(io.open(ROOT .. "/Quest/QuestLogDetail.lua", "r"))
local source = handle:read("a")
handle:close()
local first = source:find("local function Fit(", 1, true)
local last = first and source:find("\nlocal function RewardGrid(", first, true)
assert(first and last, "the page's measure is in Quest/QuestLogDetail.lua")

local QL = {}
local env = setmetatable({ QL = QL }, { __index = _G })
local Fit = assert(load(source:sub(first, last) .. "\nreturn Fit", "fit", "t", env))()

-- The game's rule: a region reads its edges in its own effective scale's units.
local UI = 0.71
local PANE_H, TOP = 328, 700
local function Child()
    local child = { height = 0 }
    function child:GetTop() return TOP end
    function child:GetEffectiveScale() return UI end
    function child:SetHeight(h) self.height = h end
    return child
end
local function Bar()
    local bar = { max = -1 }
    function bar:SetRange(max) self.max = max end
    return bar
end
-- A piece whose bottom sits `bottom` units over the screen's foot, in the page's units.
local function Button(bottom, scale)
    local button = {}
    function button:GetBottom() return bottom / scale end
    function button:GetEffectiveScale() return UI * scale end
    return button
end
local function Line(bottom, scaled)
    local line = {}
    function line:GetBottom() return bottom end
    if scaled then function line:GetEffectiveScale() return UI end end
    return line
end
-- What the page shows under its last piece, scrolled to the end.
local function Room(child, bottom) return child.height - (TOP - bottom) end
local function Near(a, b) return math.abs(a - b) < 0.01 end

-- Max level: no experience line, so the last piece is a reward button at the log's scale.
local REWARD_SCALE = (285 - 3) / 2 / 147
local child, bar = Child(), Bar()
Fit(child, Button(280, REWARD_SCALE), bar, PANE_H)
Check(Near(Room(child, 280), 12), string.format("the last reward row keeps 12 under it at max level (%.2f)", Room(child, 280)))
Check(Near(bar.max, TOP - 280 + 12 - PANE_H), "the bar scrolls to that room")

-- A wider page's buttons scale up: the same room.
child, bar = Child(), Bar()
Fit(child, Button(150, 1.3), bar, PANE_H)
Check(Near(Room(child, 150), 12), string.format("a scaled-up reward row keeps 12 under it (%.2f)", Room(child, 150)))

-- An experience line, or any text, last: unchanged.
child, bar = Child(), Bar()
Fit(child, Line(300, true), bar, PANE_H)
Check(Near(Room(child, 300), 12), "a text line last keeps 12 under it")
child, bar = Child(), Bar()
Fit(child, Line(300, false), bar, PANE_H)
Check(Near(Room(child, 300), 12), "a text line with no scale reading keeps 12 under it")

-- A short page fills the pane and does not scroll.
child, bar = Child(), Bar()
Fit(child, Button(600, REWARD_SCALE), bar, PANE_H)
Check(child.height == PANE_H and bar.max == 0, "a short page fills the pane with no scroll")
child, bar = Child(), Bar()
Fit(child, nil, bar, PANE_H)
Check(child.height == PANE_H and bar.max == 0, "an empty page fills the pane with no scroll")

Check(QL.FitPage == Fit, "the measure is reachable as QL.FitPage")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("quest_reward_room_test: all checks passed")
