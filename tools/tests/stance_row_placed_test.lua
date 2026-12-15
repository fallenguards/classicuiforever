-- Offline test under Lua 5.4 for the stance and pet row over a bar 2 or 3 the player placed (#324,
-- Modules/ClassicUIForever_ActionBars/ClassicBar.lua OverOwnBars): a bar laid on its own frame where the row would stand
-- lifts the row 7 over its buttons and takes the backing off; one placed away from the row, hidden, or on the band leaves
-- the row where it was. Boxes in band px from the buttons as drawn.
-- Run from the addon root: lua tools/tests/stance_row_placed_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

local function Source(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a")
    handle:close()
    return text
end

local classic = Source("Modules/ClassicUIForever_ActionBars/ClassicBar.lua")
local bars = Source("Modules/ClassicUIForever_ActionBars/BandBars.lua")
local body = classic:match("local function OverOwnBars%(rowY, free, rowLeft, rowRight, tall%)\n(.-)\nend\n")
Check(body ~= nil, "OverOwnBars is found")
Check(classic:find("rowY, free = OverOwnBars(rowY, free, rowLeft, rowRight, B.SMALL_BUTTON * grown)", 1, true)
    ~= nil, "the pass sets the row's foot over a placed bar, after bars 2 and 3 on the band")
Check(classic:find("local rowLeft, rowRight = RowSpan()", 1, true) ~= nil, "across the row's whole span, totem bar too")
Check(classic:find("OverOwnBars%(.-LayoutPetRow%(rowY, high, free%)") ~= nil, "before the row is laid")
Check(bars:find("B.STANCE_X, B.SMALL_BUTTON = STANCE_X, SMALL_BUTTON", 1, true) ~= nil, "the row's left and size shared")

-- The band's art at screen 100, 20 at scale 1; a bar's buttons 36 px, 42 apart, from x along at y.
local art = { left = 100, bottom = 20, scale = 1 }
function art.GetLeft(self) return self.left end
function art.GetBottom(self) return self.bottom end
function art.GetEffectiveScale(self) return self.scale end

local function Bar(x, y, count, scale)
    local bar = { shown = true, actionButtons = {} }
    function bar.IsShown(self) return self.shown end
    scale = scale or 1
    for i = 1, count or 12 do
        local button = { l = (art.left + x + (i - 1) * 42) / scale, b = (art.bottom + y) / scale, s = 36 / scale }
        function button.GetRect(self) return self.l, self.b, self.s, self.s end
        function button.GetEffectiveScale() return scale end
        bar.actionButtons[i] = button
    end
    return bar
end

local env = setmetatable({ SMALL_GAP = 7, RowSlots = function(bar) return #bar.actionButtons end }, { __index = _G })
env._G = env
local OverOwnBars = assert(load("local rowY, free, rowLeft, rowRight, tall = ...\n" .. (body or ""), "OverOwnBars", "t", env))

-- The free spot: foot 56, 30 tall, from 41.5 to the row's end at 263.5 (six forms).
local function Run(lower, upper, onBar)
    env.MultiBarBottomLeft, env.MultiBarBottomRight = lower, upper
    env.B = { art = art, rowOf = {} }
    if lower then env.B.rowOf[lower] = { onBar = onBar ~= false } end
    if upper then env.B.rowOf[upper] = { onBar = true } end
    return OverOwnBars(56, true, 41.5, 263.5, 30)
end

-- #324: bar 2 lined up with the band in Edit Mode, its buttons 55 up from x 8.
local y, free = Run(Bar(8, 55))
Check(y == 55 + 36 + 7 and free == false, "bar 2 placed on the band's row: the row 7 over it, no backing (got " .. tostring(y) .. ")")
y, free = Run(Bar(8, 55), nil, false)
Check(y == 56 and free == true, "bar 2 on the band itself: left to the band's own stacking")
y, free = Run(Bar(8, 400))
Check(y == 56 and free == true, "bar 2 placed high up the screen: the row keeps its spot on the band")
y, free = Run(Bar(600, 55))
Check(y == 56 and free == true, "bar 2 placed right of the row's end: the row keeps its spot")
local hidden = Bar(8, 55)
hidden.shown = false
y, free = Run(hidden)
Check(y == 56 and free == true, "bar 2 placed but turned off: the row keeps its spot")
y, free = Run(Bar(8, 20, 12))
Check(y == 56 and free == true, "bar 2 placed just under the row's foot: nothing to lift over")
y = Run(Bar(8, 60, 12, 0.8))
Check(math.abs(y - (60 + 36 + 7)) < 0.001, "a bar at another scale: its box in band px (got " .. tostring(y) .. ")")
-- Bar 3 placed under the row and bar 2 placed on top of it: over bar 3 first, then over bar 2, whichever comes first.
y, free = Run(Bar(8, 98), Bar(8, 55))
Check(y == 98 + 36 + 7 and free == false, "bar 3 under bar 2, both placed: the row over the higher (got " .. tostring(y) .. ")")
y = Run(Bar(8, 55), Bar(8, 98))
Check(y == 98 + 36 + 7, "bar 2 under bar 3, both placed: the row over the higher (got " .. tostring(y) .. ")")
y, free = Run(nil, Bar(8, 55))
Check(y == 55 + 36 + 7 and free == false, "a client without bar 2: bar 3 placed under the row still counts")
local early = Bar(8, 55)
art.left = nil
y, free = Run(early)
Check(y == 56 and free == true, "the band not laid out yet: the row left as it was")

------------------------------------------------------------------ the row's span: the totem bar too (#324)

-- His shaman (/fcuidev shamfight v5): the totem bar on the row from band x 35.5, four buttons; bar 2 placed 60 px right
-- of its spot began past the row's first spot and the totem bar's two last buttons lay on it.
local spanBody = classic:match("local function RowSpan%(%)\n(.-)\nend\n")
Check(spanBody ~= nil, "RowSpan is found")
art.left = 100
local totemFrame = { shown = true }
function totemFrame.IsShown(self) return self.shown end
local placedTotem = false
local spanEnv = setmetatable({ TOTEM_BUTTONS = { "MultiCastSlotButton1", "MultiCastSlotButton2", "MultiCastSlotButton3",
    "MultiCastSlotButton4", "MultiCastRecallSpellButton" }, SystemMoved = function() return placedTotem end },
    { __index = _G })
spanEnv._G = spanEnv
spanEnv.MultiCastActionBarFrame = totemFrame
spanEnv.B = { STANCE_X = 41.5, PetRowEnd = function() return 41.5 end, art = art }
for i = 1, 4 do
    local left = art.left + 35.5 + (i - 1) * 17
    local button = { shown = true }
    function button.IsShown(self) return self.shown end
    function button.GetLeft() return left end
    function button.GetRight() return left + 16 end
    function button.GetEffectiveScale() return 1 end
    spanEnv["MultiCastSlotButton" .. i] = button
end
spanEnv.MultiCastRecallSpellButton = { IsShown = function() return false end, GetLeft = function() return 9999 end,
    GetRight = function() return 9999 end, GetEffectiveScale = function() return 1 end }
local RowSpan = assert(load(spanBody or "", "RowSpan", "t", spanEnv))
local rowLeft, rowRight = RowSpan()
Check(rowLeft == 35.5 and rowRight == 35.5 + 3 * 17 + 16, "the totem bar's shown buttons widen the row (got "
    .. tostring(rowLeft) .. ", " .. tostring(rowRight) .. ")")
env.MultiBarBottomLeft, env.B = Bar(68, 55), { art = art, rowOf = {} }
env.B.rowOf[env.MultiBarBottomLeft] = { onBar = true }
y = OverOwnBars(56, true, 41.5, 41.5, 30)
Check(y == 56, "a shaman's old span, the stance row's first spot alone: bar 2 from 68 left under the totem bar")
y, free = OverOwnBars(56, true, rowLeft, rowRight, 30)
Check(y == 55 + 36 + 7 and free == false, "with the totem bar's span: the row 7 over a bar 2 placed under its far end")
placedTotem = true
rowLeft, rowRight = RowSpan()
Check(rowLeft == 41.5 and rowRight == 41.5, "a totem bar placed by the player is not on the row")
placedTotem, totemFrame.shown = false, false
rowLeft, rowRight = RowSpan()
Check(rowLeft == 41.5 and rowRight == 41.5, "no totem bar shown: the stance and pet span alone")

if failed > 0 then
    print(string.format("stance row placed: %d failed", failed))
    os.exit(1)
end
print("stance row placed: ok")
