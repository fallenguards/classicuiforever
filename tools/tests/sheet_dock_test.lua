-- Offline test for a docked doll copy in the character sheet (Modules/ClassicUIForever_Windows/CharacterCore.lua):
-- the window is drawn one doll page wider, the new page the doll's own columns moved DOCK_SHIFT right.
-- Run from the addon root: lua tools/tests/sheet_dock_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

------------------------------------------------------------------ the stub client and addon

local Region = {}
Region.__index = function(_, key) return Region[key] or function() end end
local function New(kind) return setmetatable({ kind = kind, points = {}, shown = true }, Region) end
function Region:SetPoint(point, rel, relPoint, x, y)
    self.points[#self.points + 1] = { point = point, rel = rel, relPoint = relPoint, x = x, y = y }
end
function Region:SetSize(w, h) self.w, self.h = w, h end
function Region:GetFrameLevel() return 5 end
function Region:Show() self.shown = true end
function Region:Hide() self.shown = false end
function Region:IsShown() return self.shown end

PaperDollFrame = New("frame")
CreateFrame = function() return New("frame") end
UIParent = New("frame")

local onForever = true
local relays = 0
local sideOpen = 0
local T = {}
local ns = setmetatable({ sheet = T, EMPTY = {}, KEYS = { STATES = {} } },
    { __index = function() return function() end end })
ns.OnForever = function() return onForever end
ns.NewFrame = function() return New("frame") end
ns.SetShownIf = function(r, on) r.shown = on and true or false end
ns.EquipmentPaneExtent = function() return sideOpen end
ns.DressPieces = function(_, pieces, rel, _)
    local out = {}
    for i, spec in ipairs(pieces) do out[i] = { spec = spec, rel = rel, shown = true } end
    return out
end

assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/CharacterCore.lua"))("ClassicUIForever", ns)
T.Relayout = function() relays = relays + 1 end

------------------------------------------------------------------ the checks

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

-- Where a piece list draws page column x, row y: the piece and its texture u, v there (nil when none).
local function At(pieces, x, y)
    local hit, u, v, n = nil, nil, nil, 0
    for _, p in ipairs(pieces) do
        local top = -p.y
        if x >= p.x and x < p.x + p.w and y >= top and y < top + p.h then
            local c = p.coords or { 0, 1, 0, 1 }
            hit, n = p, n + 1
            u = c[1] + (x - p.x + 0.5) / p.w * (c[2] - c[1])
            v = c[3] + (y - top + 0.5) / p.h * (c[4] - c[3])
        end
    end
    return hit, u, v, n
end

local SHIFT = T.DOCK_SHIFT

for _, forever in ipairs({ true, false }) do
    onForever = forever
    local client = forever and "Forever" or "retail"
    local body, edge = T.DockPieces()
    local page = T.PagePieces()
    -- The new page: the doll's columns 18..347 under its title band, each drawn SHIFT right.
    for x = 18, 347, 3 do
        for y = 74, 437, 7 do
            local want, wu, wv = At(page, x, y)
            local got, gu, gv, n = At(body, x + SHIFT, y)
            if want then
                Check(n == 1, string.format("%s: page column %d row %d drawn once on the new page, %d times", client, x, y, n))
                Check(got and got.key == want.key and math.abs(gu - wu) < 1e-6 and math.abs(gv - wv) < 1e-6,
                    string.format("%s: page column %d row %d drawn at %d", client, x, y, x + SHIFT))
            end
        end
    end
    -- The title band: its plain middle repeated from 320 to the moved right edge, nothing else.
    for x = 320, 320 + SHIFT - 1, 5 do
        for y = 0, 73, 6 do
            local got, gu, _, n = At(body, x, y)
            if got then
                local column = gu * (got.key == "charTabTopLeft" and 256 or 128) + (got.key == "charTabTopLeft" and 0 or 256)
                Check(n == 1 and column >= 116 and column <= 320,
                    string.format("%s: title band at %d row %d from the plain middle, got column %.1f (%d pieces)", client, x, y, column, n))
            end
        end
    end
    -- The right edge (border, close box) moves with the page, apart from the body.
    for _, spot in ipairs({ { 349 + SHIFT, 200 }, { 340 + SHIFT, 20 }, { 330 + SHIFT, 25 } }) do
        local x, y = spot[1], spot[2]
        local want, wu = At(page, x - SHIFT, y)
        local got, gu = At(edge, x, y)
        Check(want == nil or (got and got.key == want.key and math.abs(gu - wu) < 1e-6),
            string.format("%s: the right edge's column %d row %d at %d", client, x - SHIFT, y, x))
        Check(select(4, At(body, x, y)) == 0, string.format("%s: the body leaves %d row %d to the edge", client, x, y))
    end
end

-- The dock: up only while docked on the active sheet; its edge only while no side panel covers it.
onForever = true
local dock = T.BuildDock(PaperDollFrame)
Check(dock.points[1].x == 18 + SHIFT and dock.w == SHIFT, "the dock takes the mouse over the new page only")
local function EdgeShown()
    for _, tex in ipairs(dock.edge) do
        if not tex.shown then return false end
    end
    return true
end
T.active, T.built = true, true
T.rotateLeft, T.rotateRight = New("button"), New("button")
PaperDollFrame.shown = true
T.SyncDock()
Check(T.rotateLeft.shown and T.rotateRight.shown, "undocked: the rotate arrows turn our model")
Check(ForeverClassicUI_DockCharacterSheet(true) == SHIFT, "docking answers the new page's shift")
Check(not T.rotateLeft.shown and not T.rotateRight.shown, "docked: the rotate arrows stand down for the docked model")
Check(relays == 1, "docking lays the sheet out once, got " .. relays)
Check(dock.shown and EdgeShown(), "docked: the new page and its right edge up")
Check(ForeverClassicUI_DockCharacterSheet(true) == SHIFT and relays == 1, "docking again lays nothing out")
local _, _, right = ForeverClassicUI_CharacterSheetSize()
Check(right == T.ART_RIGHT_EDGE + SHIFT, "the art's right edge past the new page, got " .. tostring(right))
sideOpen = 204
T.SyncDock()
Check(not EdgeShown(), "the side panel covers the moved right edge")
Check(ns.SheetExtent() == SHIFT + 204, "the window reaches past the page and the side panel")
sideOpen = 0
PaperDollFrame.shown = false
Check(ns.SheetDockShift() == 0, "off the doll page nothing is docked")
PaperDollFrame.shown = true
Check(ForeverClassicUI_DockCharacterSheet(false) == 0 and relays == 2, "undocking narrows the window again")
Check(not dock.shown, "undocked: the page goes")
Check(T.rotateLeft.shown and T.rotateRight.shown, "undocked again: the rotate arrows back")
T.active = false
Check(ForeverClassicUI_DockCharacterSheet(true) == 0, "with the sheet off nothing docks")
T.SyncDock()
Check(not dock.shown, "with the sheet off the page stays away")
Check(not T.rotateLeft.shown, "with the sheet off the rotate arrows stay away")

if failed > 0 then
    print(failed .. " failed")
    os.exit(1)
end
print("sheet_dock_test: ok")
