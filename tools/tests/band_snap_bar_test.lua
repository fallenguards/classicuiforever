-- Offline test under Lua 5.4: a bar the player dropped beside another bar in edit mode hangs on that bar's edge (the
-- game's snap). We size a placed bar's frame to our buttons and the client sizes it its own way whenever it re-lays it
-- in a fight (the interface hidden and shown): the edge moved, and the bar snapped to it with its buttons, till the
-- fight's end (a player's report on 0.67.0: the bars at the right still moved). Outside edit mode a piece snapped to a
-- placed bar hangs on the screen (Modules/ClassicUIForever_ActionBars/BandHangers.lua UnhookPieces), and a bar moved
-- there has its row, and the band's art on a placed bar 1, hung again by its new point (BandBars.lua B.HangAgain): the
-- row was hung, earlier in the pass, by the point the bar hung by then.
-- Run from the addon root: lua tools/tests/band_snap_bar_test.lua (CI runs every tools/tests/*_test.lua).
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
local function Near(a, b) return math.abs(a - b) < 0.01 end

local function Share(point)
    local x = point:find("LEFT", 1, true) and 0 or point:find("RIGHT", 1, true) and 1 or 0.5
    local y = point:find("BOTTOM", 1, true) and 0 or point:find("TOP", 1, true) and 1 or 0.5
    return x, y
end

-- Frames in screen units, each hung by one point on another: a frame grows and shrinks about that point, as the game's do.
local function Frame(name, w, h)
    local f = { name = name, w = w, h = h }
    function f:Hang(point, on, onPoint, x, y) self.p = { point, on, onPoint, x or 0, y or 0 } end
    function f:Spot(point)
        local p = self.p
        local onX, onY = p[2]:Spot(p[3])
        local byX, byY = Share(p[1])
        local x, y = Share(point)
        return onX + p[4] + (x - byX) * self.w, onY + p[5] + (y - byY) * self.h
    end
    function f:GetLeft() return (self:Spot("BOTTOMLEFT")) end
    function f:GetBottom() return (select(2, self:Spot("BOTTOMLEFT"))) end
    function f:GetScale() return 1 end
    function f:GetEffectiveScale() return 1 end
    function f:GetNumPoints() return 1 end
    function f:GetPoint() return self.p[1], self.p[2], self.p[3], self.p[4], self.p[5] end
    function f:ClearAllPoints() end
    function f:SetPoint(...) self.p = { ... } end
    return f
end
UIParent = { name = "UIParent" }
function UIParent:Spot(point)
    local x, y = Share(point)
    return x * 1600, y * 900
end
function InCombatLockdown() return false end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end

local rowOf, moved, editing, mainBar, taken, writes = {}, {}, false, nil, false, 0
local ns = {
    db = {},
    BarsTaken = function() return taken end,
    band = { OWNED_SYSTEMS = { "MultiBarBottomLeft" }, rowOf = rowOf, shape = {},
        SystemMoved = function(frame) return moved[frame] == true end,
        ColumnBox = function(bar)
            local left, bottom = bar:Spot("BOTTOMLEFT")
            local right, top = bar:Spot("TOPRIGHT")
            return left, right, top, bottom
        end },
    EditMode = { Live = function() return editing end },
    InDefaultPosition = function(frame) return not moved[frame] end,
    Safe = function(v) return v end,
    IsSecret = function() return false end,
    NewFrame = function() return Frame("measure", 0, 0) end,
    SetSizeIf = function(frame, w, h) frame.w, frame.h = w, h end,
    SetPointOnce = function(region, ...)
        writes = writes + 1
        region.p = { ... }
    end,
    GetMainBar = function() return mainBar end,
    barMoved = false,
}
ns.SetPointIf = ns.SetPointOnce
local B = ns.band

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandBars.lua", "r"))
local source = handle:read("a"):gsub("\r\n", "\n")
handle:close()
local function Cut(head)
    local first = source:find(head, 1, true)
    if not first then return "" end
    local last = assert(source:find("\nend\n", first, true))
    return source:sub(first, last + 4)
end
Check(source:find("function B.HangAgain(bar)", 1, true) ~= nil, "BandBars.lua hangs a bar's row again (B.HangAgain)")
local HangOnBar = assert(load("local ns, B, rowOf, CurrentPlan, ROW_Y = ...\n" .. Cut("local function Share(point)")
    .. Cut("local function HangOnBar(row, bar, corner, wide, tall)") .. Cut("function B.HangArtOnBar(art, bar, x, y)")
    .. Cut("function B.HangAgain(bar)") .. "return HangOnBar", "@Modules/ClassicUIForever_ActionBars/BandBars.lua", "t",
    setmetatable({}, { __index = _G })))(ns, B, rowOf, function() return { bar1X = 150 } end, 4)
B.HangAgain = B.HangAgain or function() end
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandHangers.lua"))("ClassicUIForever", ns)

-- A bar as edit mode holds it: placed by the player, hung where its layout says.
local function Bar(name, point, on, onPoint, x, y)
    local bar = Frame(name, 45, 562)
    bar.systemInfo = { anchorInfo = { point = point, relativeTo = on.name, relativePoint = onPoint, offsetX = x, offsetY = y } }
    bar:Hang(point, on, onPoint, x, y)
    moved[bar] = true
    _G[name] = bar
    return bar
end
-- A pass of ours on a placed bar, as LayoutButtons lays it: our size on the frame, its row hung on it, both kept.
local function Lay(bar, corner, wide, tall)
    bar.w, bar.h = wide, tall
    local hung = rowOf[bar] or {}
    rowOf[bar] = hung
    hung.row = hung.row or Frame(bar.name .. " row", 1, 1)
    hung.wide, hung.tall, hung.own = wide, tall, corner
    HangOnBar(hung.row, bar, corner, wide, tall)
end
local function Corner(bar) return rowOf[bar].row:Spot(rowOf[bar].own) end
-- The client's own size for a twelve button bar, given in a fight.
local function ClientSize(bar, vertical)
    if vertical then bar.w, bar.h = 45, 562 else bar.w, bar.h = 562, 45 end
end
local function Stays(bar, wantX, wantY, what)
    local x, y = Corner(bar)
    Check(Near(x, wantX) and Near(y, wantY), string.format("%s (moved %.1f, %.1f)", what, x - wantX, y - wantY))
end

-- Bars 4 and 5 placed side by side at the right, bar 5 dropped on bar 4's left edge: by the middles, then by the corners.
for _, snap in ipairs({ { "RIGHT", "LEFT" }, { "TOPRIGHT", "TOPLEFT" }, { "BOTTOMRIGHT", "BOTTOMLEFT" } }) do
    for _, by in ipairs({ "RIGHT", "TOPRIGHT", "BOTTOMRIGHT" }) do
        local right = Bar("MultiBarRight", by, UIParent, by, -40, 0)
        local left = Bar("MultiBarLeft", snap[1], right, snap[2], -6, 0)
        EditModeManagerFrame = { registeredSystemFrames = { left, right } }
        Lay(right, "TOPLEFT", 36, 498)
        Lay(left, "TOPLEFT", 36, 498)
        B.UnhookPieces()
        local what = string.format("bar 4 hung by %s, bar 5's %s on its %s: ", by, snap[1], snap[2])
        Check(left.p[2] == UIParent, what .. "bar 5 hangs on the screen outside edit mode")
        Check(right.p[2] == UIParent and right.p[1] == by, what .. "bar 4, on the screen already, keeps its own anchor")
        local rightX, rightY = right:Spot("TOPLEFT")
        local leftX, leftY = left:Spot("TOPLEFT")
        Check(Near(rightX - leftX, 42), what .. "bar 5 stands where its snap put it, 6 left of bar 4")
        Stays(left, leftX, leftY, what .. "bar 5's row stands on its corner")
        ClientSize(right, true)
        ClientSize(left, true)
        Stays(right, rightX, rightY, what .. "the client sizes both in a fight and bar 4's buttons stay")
        Stays(left, leftX, leftY, what .. "the client sizes both in a fight and bar 5's buttons stay")
    end
end

-- The reported layout, read off the player's picture: bars 4 and 5 as columns at the game's button size (45) with Icon
-- Padding 8, bar 5 snapped to bar 4's left (edit mode's snap leaves 4 between two bars). Ours is 45 x 691, the client's
-- 45 x 628: the widths agree, so nothing went sideways, but a corner of bar 4 that it does not hang by moved 31.5 or 63
-- up or down, and bar 5 snapped to that corner went with it. Kept on its snap, as before, bar 5's row moves; off it, not.
for _, by in ipairs({ "RIGHT", "TOPRIGHT", "BOTTOMRIGHT" }) do
    for _, snap in ipairs({ { "TOPRIGHT", "TOPLEFT" }, { "BOTTOMRIGHT", "BOTTOMLEFT" }, { "RIGHT", "LEFT" } }) do
        local right = Bar("MultiBarRight", by, UIParent, by, -14, 0)
        local left = Bar("MultiBarLeft", snap[1], right, snap[2], -4, 0)
        EditModeManagerFrame = { registeredSystemFrames = { left, right } }
        Lay(right, "TOPLEFT", 45, 691)
        Lay(left, "TOPLEFT", 45, 691)
        -- As before: the row on bar 5's own point, bar 5 on bar 4's.
        local _, beforeY = Corner(left)
        right.h, left.h = 628, 628
        local _, afterY = Corner(left)
        local went = afterY - beforeY
        right.h, left.h = 691, 691
        B.UnhookPieces()
        local leftX, leftY = left:Spot("TOPLEFT")
        local rightX, rightY = right:Spot("TOPLEFT")
        Check(Near(rightX - leftX, 49), "the reported pair stands 4 apart")
        right.h, left.h = 628, 628
        local what = string.format("the reported layout, bar 4 hung by %s, bar 5's %s on its %s (kept on its snap it went %.1f %s)", by, snap[1],
            snap[2], math.abs(went), went < 0 and "down" or "up")
        Stays(right, rightX, rightY, what .. ": bar 4's buttons stay")
        Stays(left, leftX, leftY, what .. ": bar 5's buttons stay")
        if by == "RIGHT" and snap[1] == "TOPRIGHT" then Check(Near(went, -31.5), "that case went 31.5 down on its snap, got " .. went) end
        if by == "BOTTOMRIGHT" and snap[1] == "TOPRIGHT" then Check(Near(went, -63), "that case went 63 down on its snap, got " .. went) end
    end
end

-- Three deep, the pieces listed before their targets, and our size for the first changed between two passes (Icon
-- Size): each is measured on a target already at its own new spot.
do
    local a = Bar("MultiBarBottomRight", "BOTTOM", UIParent, "BOTTOM", 0, 200)
    local b = Bar("MultiBar5", "BOTTOM", a, "TOP", 0, 4)
    local c = Bar("MultiBar6", "BOTTOMLEFT", b, "TOPLEFT", 0, 4)
    EditModeManagerFrame = { registeredSystemFrames = { c, b, a } }
    for _, wide in ipairs({ 498, 598 }) do
        Lay(a, "BOTTOMLEFT", wide, wide == 498 and 36 or 43)
        Lay(b, "BOTTOMLEFT", 498, 36)
        Lay(c, "BOTTOMLEFT", 498, 36)
        B.UnhookPieces()
        local aTop = 200 + (wide == 498 and 36 or 43)
        local bx, by = b:Spot("BOTTOMLEFT")
        local cx, cy = c:Spot("BOTTOMLEFT")
        Check(Near(bx, 800 - 249) and Near(by, aTop + 4), "a bar on a bar, first at " .. wide .. " wide: the second over the first's middle")
        Check(Near(cx, 800 - 249) and Near(cy, aTop + 4 + 36 + 4), "and the third on the second's corner, at " .. wide)
        ClientSize(a)
        ClientSize(b)
        ClientSize(c)
        Stays(b, bx, by, "the client sizes all three in a fight and the second's buttons stay")
        Stays(c, cx, cy, "and the third's")
    end
end

-- A placed bar snapped to a bar on the band: its row was hung by the snap's point in the pass, before the pass's end
-- moved the bar onto the screen (by its bottom left). Hung again by that point, the client's size does not reach it.
do
    local band = Frame("MultiBarBottomLeft", 498, 36)
    band:Hang("BOTTOMLEFT", UIParent, "BOTTOM", -249, 56)
    band.actionButtons = {}
    _G.MultiBarBottomLeft = band
    local over = Bar("MultiBar7", "BOTTOM", band, "TOP", 0, 6)
    EditModeManagerFrame = { registeredSystemFrames = { over, band } }
    Lay(over, "BOTTOMLEFT", 498, 36)
    B.UnhookPieces()
    Check(over.p[2] == UIParent and over.p[1] == "BOTTOMLEFT", "a placed bar over a band bar hangs on the screen by its bottom left")
    local x, y = over:Spot("BOTTOMLEFT")
    Stays(over, x, y, "its row stands on its corner")
    ClientSize(over)
    Stays(over, x, y, "the client sizes it in a fight and its buttons stay")
end

-- Bar 1 placed and dropped on a placed bar 2: the band's art hangs on bar 1 and stays with it.
do
    local under = Bar("MultiBarBottomRight", "BOTTOM", UIParent, "BOTTOM", 0, 300)
    local first = Bar("MainActionBar", "BOTTOMLEFT", under, "TOPLEFT", 0, 4)
    mainBar, ns.barMoved = first, true
    B.art = Frame("art", 1024, 53)
    EditModeManagerFrame = { registeredSystemFrames = { first, under } }
    Lay(under, "BOTTOMLEFT", 498, 36)
    first.w, first.h = 498, 36
    rowOf[first] = { wide = 498, tall = 36 }
    B.HangArtOnBar(B.art, first, -150, -4)
    B.UnhookPieces()
    local cornerX, cornerY = first:Spot("BOTTOMLEFT")
    local artX, artY = B.art:Spot("BOTTOMLEFT")
    Check(Near(artX, cornerX - 150) and Near(artY, cornerY - 4), "bar 1 on a placed bar: the band stands off bar 1's corner as planned")
    ClientSize(under)
    ClientSize(first)
    local x, y = B.art:Spot("BOTTOMLEFT")
    Check(Near(x, artX) and Near(y, artY), string.format("the client sizes both in a fight and the band stays (moved %.1f, %.1f)", x - artX, y - artY))
    mainBar, ns.barMoved = nil, false
end

-- A piece that is no bar (the cast bar) on a placed bar comes off too; edit mode gets every snap back.
do
    local right = Bar("MultiBarRight", "RIGHT", UIParent, "RIGHT", -40, 0)
    local left = Bar("MultiBarLeft", "RIGHT", right, "LEFT", -6, 0)
    local cast = Bar("PlayerCastingBarFrame", "BOTTOM", right, "TOP", 0, 8)
    cast.w, cast.h = 208, 18
    EditModeManagerFrame = { registeredSystemFrames = { cast, left, right } }
    Lay(right, "TOPLEFT", 36, 498)
    Lay(left, "TOPLEFT", 36, 498)
    B.UnhookPieces()
    local x, y = cast:Spot("BOTTOMLEFT")
    ClientSize(right, true)
    local x2, y2 = cast:Spot("BOTTOMLEFT")
    Check(Near(x, x2) and Near(y, y2), string.format("a cast bar over a placed bar stays as the client sizes that bar (moved %.1f, %.1f)", x2 - x, y2 - y))
    right.w, right.h = 36, 498
    editing = true
    B.RehookPieces()
    Check(left.p[2] == right and left.p[3] == "LEFT" and cast.p[2] == right, "edit mode puts each snap back on its bar")
    Lay(left, "TOPLEFT", 36, 498)
    B.UnhookPieces()
    Check(left.p[2] == right, "and nothing comes off while edit mode is up")
    editing = false
end

-- A bar we do not size (one the game holds at its own spot: no size of ours kept) is no such target.
do
    local held = Frame("MultiBar5", 45, 562)
    held:Hang("RIGHT", UIParent, "RIGHT", -200, 0)
    _G.MultiBar5 = held
    rowOf[held] = { row = Frame("held row", 1, 1) }
    local beside = Bar("MultiBar6", "RIGHT", held, "LEFT", -6, 0)
    EditModeManagerFrame = { registeredSystemFrames = { beside, held } }
    Lay(beside, "TOPLEFT", 36, 498)
    B.UnhookPieces()
    Check(beside.p[2] == held, "a bar beside one the game holds keeps its snap")
end

-- Another addon takes the bars after a pass of ours: the sizes we gave are still kept and the bars still read as placed,
-- but the band lays nothing more and stands down at its next pass. The real pass (ClassicBar.lua Apply and Layout) then
-- writes no anchor: a snap already off stays where it is, one not yet off stays on its bar, and the stand-down
-- (Restore's B.RehookPieces) puts every snap back, on a placed bar and on a band bar alike.
do
    local classic = assert(io.open(ROOT .. "/Modules/ClassicUIForever_ActionBars/ClassicBar.lua", "r"))
    local text = classic:read("a"):gsub("\r\n", "\n")
    classic:close()
    local function CutClassic(head)
        local first = assert(text:find(head, 1, true), head .. " is in ClassicBar.lua")
        local last = assert(text:find("\nend\n", first, true))
        return text:sub(first, last + 4)
    end
    local Apply = assert(load("local ns, B, SetLane, Snapshot = ...\n" .. CutClassic("local function Layout()") .. CutClassic("local function Apply()")
        .. "return Apply", "@Modules/ClassicUIForever_ActionBars/ClassicBar.lua", "t", setmetatable({}, { __index = _G })))(ns, B,
        function() end, function() end)
    local band = _G.MultiBarBottomLeft
    local right = Bar("MultiBarRight", "RIGHT", UIParent, "RIGHT", -40, 0)
    local left = Bar("MultiBarLeft", "RIGHT", right, "LEFT", -6, 0)
    local over = Bar("MultiBar7", "BOTTOM", band, "TOP", 0, 6)
    local cast = Bar("PlayerCastingBarFrame", "BOTTOM", right, "TOP", 0, 8)
    EditModeManagerFrame = { registeredSystemFrames = { left, over, right, band } }
    Lay(right, "TOPLEFT", 36, 498)
    Lay(left, "TOPLEFT", 36, 498)
    Lay(over, "BOTTOMLEFT", 498, 36)
    B.UnhookPieces()
    Check(left.p[2] == UIParent and over.p[2] == UIParent, "before the takeover: both snapped bars hang on the screen")
    -- The cast bar is snapped to bar 4 only now, so its snap is still on.
    EditModeManagerFrame.registeredSystemFrames = { cast, left, over, right, band }
    mainBar, taken, writes = right, true, 0
    local leftAt, rowAt = left.p, rowOf[left].row.p
    Apply()
    Check(writes == 0, "the bars taken: the pass writes no anchor (" .. writes .. " written)")
    Check(left.p == leftAt and rowOf[left].row.p == rowAt, "a snap already off, and its row, stay as they were")
    Check(cast.p[2] == right, "a snap not yet off stays on its bar")
    B.RehookPieces()
    Check(left.p[2] == right and left.p[3] == "LEFT", "the stand-down puts a snap on a placed bar back")
    Check(over.p[2] == band and over.p[3] == "TOP", "and a snap on a band bar")
    Check(text:find("    B.ShowHiddenBoxes()\n    B.RehookPieces()", 1, true) ~= nil, "the band's stand-down (Restore) puts the snaps back")
    mainBar, taken = nil, false
end

-- The layout keeps the corner a row was hung by, and moves the pieces after every bar is laid.
Check(source:find("hung.row, hung.onBar, hung.vertical, hung.own = row, relTo == bar, vertical and true or false, nil", 1, true) ~= nil,
    "each lay forgets the corner kept from the one before")
Check(source:find("            hung.own, ownBar = point, false", 1, true) ~= nil, "a row hung on its own bar keeps the corner it hangs by")
local classic = assert(io.open(ROOT .. "/Modules/ClassicUIForever_ActionBars/ClassicBar.lua", "r"))
local text = classic:read("a"):gsub("\r\n", "\n")
classic:close()
-- After the last lay of the pass (it lays again when the micro row's measure trims the band: band_width_one_pass_test).
Check(text:find("    B.fullPass = false\n    if ok then ok, err = pcall(B.UnhookPieces) end", 1, true) ~= nil
    and text:find("pcall(B.UnhookPieces)", 1, true) > text:find("        ok, err = pcall(Layout)", 1, true),
    "the pieces come off after the pass has laid every bar")

if failed > 0 then
    print(string.format("band snap bar: %d failed", failed))
    os.exit(1)
end
print("band snap bar: ok")
