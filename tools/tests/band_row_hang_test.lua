-- Offline test under Lua 5.4: a bar the player placed in edit mode has its buttons on a row hung on the bar's frame
-- (Modules/ClassicUIForever_ActionBars/BandBars.lua LayoutButtons, HangOnBar), and we size that frame to our buttons.
-- The row hung on the frame's bottom left corner. A frame grows and shrinks about the point it hangs by, and the client
-- sizes a bar its own way whenever it re-lays it: with the interface hidden and shown in a fight (a player's report,
-- 2026-12-03: bars moved in edit mode, then Alt+Z twice in a fight) the corner moved and the buttons with it till the
-- fight's end. Hung on the point the bar itself hangs by, the row stays wherever the client's size goes.
-- Run from the addon root: lua tools/tests/band_row_hang_test.lua (CI runs every tools/tests/*_test.lua).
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

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandBars.lua", "r"))
local source = handle:read("a"):gsub("\r\n", "\n")
handle:close()
local function Cut(head)
    local first = assert(source:find(head, 1, true), head .. " is in BandBars.lua")
    local last = assert(source:find("\nend\n", first, true))
    return source:sub(first, last + 4)
end

-- Frames in screen units: a bar hung by one point on a fixed screen spot, sized about that point as the game does.
local function Share(point)
    local x = point:find("LEFT", 1, true) and 0 or point:find("RIGHT", 1, true) and 1 or 0.5
    local y = point:find("BOTTOM", 1, true) and 0 or point:find("TOP", 1, true) and 1 or 0.5
    return x, y
end
local function Bar(by, atX, atY, w, h, scale)
    local bar = { by = by, atX = atX, atY = atY, w = w, h = h, scale = scale or 1, points = 1 }
    function bar:GetNumPoints() return self.points end
    function bar:GetPoint() return self.by, "screen", self.by, 0, 0 end
    function bar:GetEffectiveScale() return self.scale end
    -- Where a named point of the bar stands on the screen.
    function bar:Spot(point)
        local bx, by2 = Share(self.by)
        local px, py = Share(point)
        return self.atX + (px - bx) * self.w * self.scale, self.atY + (py - by2) * self.h * self.scale
    end
    return bar
end
local function Row(scale)
    local row = { scale = scale or 1 }
    function row:GetEffectiveScale() return self.scale end
    -- Where the row's hanging corner stands on the screen, from its one anchor.
    function row:Corner()
        local p = self.point
        local x, y = p[2]:Spot(p[3])
        return x + p[4] * self.scale, y + p[5] * self.scale
    end
    return row
end

local secret = {}
local ns = {
    IsSecret = function(value) return value == secret end,
    SetPointOnce = function(region, ...) region.point = { ... } end,
}
local HangOnBar = assert(load("local ns, B = ...\n" .. Cut("local function Share(point)") .. Cut("local function HangOnBar(row, bar, corner, wide, tall)")
    .. "return HangOnBar", "@Modules/ClassicUIForever_ActionBars/BandBars.lua", "t", setmetatable({}, { __index = _G })))(ns, {})

local function Near(a, b) return math.abs(a - b) < 0.01 end

-- Each way edit mode hangs a bar: our size 498 x 36, then the client's own 562 x 45 in a fight.
for _, by in ipairs({ "BOTTOM", "CENTER", "TOPRIGHT", "BOTTOMRIGHT", "LEFT", "BOTTOMLEFT", "TOP" }) do
    for _, corner in ipairs({ "BOTTOMLEFT", "TOPLEFT" }) do
        local bar, row = Bar(by, 900, 80, 498, 36), Row(0.8)
        HangOnBar(row, bar, corner, 498, 36)
        local wantX, wantY = bar:Spot(corner)
        local x, y = row:Corner()
        Check(Near(x, wantX) and Near(y, wantY), by .. ": the row's " .. corner .. " stands on the bar's, at our size")
        bar.w, bar.h = 562, 45
        local x2, y2 = row:Corner()
        Check(Near(x2, wantX) and Near(y2, wantY), string.format("%s: the client sizes the bar its own way and the row's %s stays (moved %.1f, %.1f)",
            by, corner, x2 - wantX, y2 - wantY))
    end
end

-- The way it was hung before: on the bar's corner itself, which the client's size carries off.
do
    local bar, row = Bar("BOTTOM", 900, 80, 498, 36), Row(1)
    row.point = { "BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0 }
    local wasX = row:Corner()
    bar.w = 562
    Check(Near(wasX - row:Corner(), 32), "hung on the corner (as before), the row went 32 left with the client's 64 wider bar")
end

-- A bar at another scale than its row: the corner's offset is in the row's units.
do
    local bar, row = Bar("BOTTOM", 900, 80, 498, 36, 0.9), Row(0.72)
    HangOnBar(row, bar, "BOTTOMLEFT", 498, 36)
    local wantX, wantY = bar:Spot("BOTTOMLEFT")
    local x, y = row:Corner()
    Check(Near(x, wantX) and Near(y, wantY), "a scaled bar and a scaled row: the corner still meets")
end

-- A bar hung by two points, or one whose point is kept secret: on its corner, as before.
do
    local bar, row = Bar("BOTTOM", 900, 80, 498, 36), Row(1)
    bar.points = 2
    HangOnBar(row, bar, "BOTTOMLEFT", 498, 36)
    Check(row.point[3] == "BOTTOMLEFT" and row.point[4] == 0 and row.point[5] == 0, "two anchors on the bar: the row on its corner")
    bar.points, bar.by = 1, secret
    Check(pcall(HangOnBar, row, bar, "BOTTOMLEFT", 498, 36) and row.point[3] == "BOTTOMLEFT", "a point kept secret: no error, on its corner")
end

-- The layout uses it for a row on its own bar, once the bar's size is known; a bar the game holds keeps its corner.
Check(source:find("local ownBar = relTo == bar and not held", 1, true) ~= nil, "a row on a bar we size is hung by HangOnBar")
Check(source:find("            HangOnBar(row, bar, point, wide, tall)", 1, true) ~= nil, "after the size we give the bar is worked out")
Check(source:find("    if ownBar then ns.SetPointOnce(row, point, relTo, relPoint, x, y) end", 1, true) ~= nil,
    "a bar with no button to size by keeps the corner")

-- The band's art on a bar 1 the player dragged (B.HangArtOnBar): the whole band hung on that bar's bottom left corner
-- and went with it the same way. It hangs on the bar's own point, the corner from the size we last gave the bar.
do
    local rowOf = {}
    local B = {}
    assert(load("local ns, B, rowOf = ...\n" .. Cut("local function Share(point)") .. Cut("function B.HangArtOnBar(art, bar, x, y)"),
        "@Modules/ClassicUIForever_ActionBars/BandBars.lua", "t", setmetatable({}, { __index = _G })))(ns, B, rowOf)
    local function Art(scale)
        local art = Row(scale)
        art.points = 0
        function art:ClearAllPoints() self.points, self.point = 0, nil end
        function art:SetPoint(...) self.points, self.point = self.points + 1, { ... } end
        return art
    end
    for _, by in ipairs({ "BOTTOM", "CENTER", "BOTTOMRIGHT", "TOPLEFT", "BOTTOMLEFT" }) do
        local bar, art = Bar(by, 900, 80, 498, 36), Art(0.9)
        rowOf[bar] = { wide = 498, tall = 36 }
        B.HangArtOnBar(art, bar, -150, -4)
        local cornerX, cornerY = bar:Spot("BOTTOMLEFT")
        local wantX, wantY = cornerX - 150 * 0.9, cornerY - 4 * 0.9
        local x, y = art:Corner()
        Check(Near(x, wantX) and Near(y, wantY), by .. ": the art stands off the bar's bottom left as planned, at our size")
        bar.w, bar.h = 562, 45
        local x2, y2 = art:Corner()
        Check(Near(x2, wantX) and Near(y2, wantY), string.format("%s: the client sizes bar 1 its own way and the band stays (moved %.1f, %.1f)",
            by, x2 - wantX, y2 - wantY))
    end
    local bar, art = Bar("BOTTOM", 900, 80, 562, 45), Art(1)
    B.HangArtOnBar(art, bar, -150, -4)
    Check(art.point[3] == "BOTTOMLEFT" and art.point[4] == -150 and art.point[5] == -4, "no size of ours known yet: on the corner, as before")
    rowOf[bar] = { wide = 498, tall = 36 }
    bar.points = 2
    B.HangArtOnBar(art, bar, -150, -4)
    Check(art.point[3] == "BOTTOMLEFT", "bar 1 hung by two points: on the corner")
    -- A session's first layout: no size of ours yet as the art is hung, then bar 1's buttons are laid (which gives the
    -- bar its size and keeps it) and the art is hung again, in that same pass. The client's size then, with no other
    -- pass before the fight, must not move the band.
    do
        local first, band = Bar("BOTTOM", 900, 80, 562, 45), Art(0.9)
        B.HangArtOnBar(band, first, -150, -4)
        Check(band.point[3] == "BOTTOMLEFT", "the first pass, before bar 1 is sized: on the corner")
        first.w, first.h = 498, 36                  -- LayoutButtons sizes the bar ...
        rowOf[first] = { wide = 498, tall = 36 }    -- ... and keeps the size
        B.HangArtOnBar(band, first, -150, -4)
        Check(band.points == 1 and band.point[3] == "BOTTOM", "hung again in the same pass: one anchor, on the bar's own point")
        local wantX, wantY = first:Spot("BOTTOMLEFT")
        wantX, wantY = wantX - 150 * 0.9, wantY - 4 * 0.9
        first.w, first.h = 562, 45                  -- the client's size in the fight, no pass of ours in between
        local x, y = band:Corner()
        Check(Near(x, wantX) and Near(y, wantY), string.format("the client's size after that one pass: the band stays (moved %.1f, %.1f)",
            x - wantX, y - wantY))
    end
    local classic = assert(io.open(ROOT .. "/Modules/ClassicUIForever_ActionBars/ClassicBar.lua", "r"))
    local text = classic:read("a")
    classic:close()
    local hang = "B.HangArtOnBar(art, bar, -CurrentPlan().bar1X, -ROW_Y)"
    local firstHang = text:find(hang, 1, true)
    local sized = text:find('LayoutButtons(bar, 1, "BOTTOMLEFT", art, "BOTTOMLEFT", CurrentPlan().bar1X, ROW_Y)', 1, true)
    local secondHang = firstHang and text:find(hang, firstHang + 1, true)
    Check(firstHang and sized and secondHang and firstHang < sized and sized < secondHang,
        "the band's layout hangs its art on a dragged bar 1 before bar 1's buttons are laid and again after, with that pass's size")
    Check(source:find("if not held then hung.wide, hung.tall = wide, tall end", 1, true) ~= nil, "and the size we give a bar is kept for it")
end

if failed > 0 then
    print(string.format("band row hang: %d failed", failed))
    os.exit(1)
end
print("band row hang: ok")
