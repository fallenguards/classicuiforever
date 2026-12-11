-- Offline test under Lua 5.4 for a placed bags piece the game sizes again in a fight (Modules/ClassicUIForever_ActionBars/
-- BandBags.lua GameCorner and FromCorner, BandHangers.lua B.FreePiece). The author's run of 2026-12-10 16:18 (a UI loaded
-- in a fight): the game laid its bags bar again at its own size (247 x 45 for our 205 x 39) from the corner it holds it
-- by, the screen clamp shoved the wider box back 40, and the row, hung from the box's own right middle, was drawn 2 right
-- and 3 down till the fight's end. The row now hangs from the corner the game holds the piece by, and the piece is off
-- the clamp while it stands on the screen. Numbers from that run; the code is cut out and run.
-- Run from the addon root: lua tools/tests/bags_game_corner_test.lua (CI runs every tools/tests/*_test.lua).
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
local function Read(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end
local function Near(a, b) return math.abs(a - b) < 0.01 end

local bags = Read("Modules/ClassicUIForever_ActionBars/BandBags.lua")
local a = assert(bags:find("-- Where a point stands in a box", 1, true), "the corner helpers are in BandBags.lua")
local b = assert(bags:find("local function HoldBackpackEnd", a, true))
local GameCorner, FromCorner = assert(load(bags:sub(a, b - 1) .. "return GameCorner, FromCorner", "@BandBags.lua", "t", {}))()

------------------------------------------------------------------ the row's place under the game's larger box

-- A box from its corner: where a point of it stands on the screen (bottom-left origin).
local FX = { TOPLEFT = 0, LEFT = 0, BOTTOMLEFT = 0, TOP = 0.5, CENTER = 0.5, BOTTOM = 0.5, TOPRIGHT = 1, RIGHT = 1, BOTTOMRIGHT = 1 }
local FY = { BOTTOMLEFT = 0, BOTTOM = 0, BOTTOMRIGHT = 0, LEFT = 0.5, CENTER = 0.5, RIGHT = 0.5, TOPLEFT = 1, TOP = 1, TOPRIGHT = 1 }
local SCREEN_W = 1517
local function Box(corner, x, y, w, h, clamped)
    local left, bottom = x - FX[corner] * w, y - FY[corner] * h
    if clamped and left + w > SCREEN_W then left = SCREEN_W - w end
    return function(point) return left + FX[point] * w, bottom + FY[point] * h end
end

local OUR_W, OUR_H, GAME_W, GAME_H = 205, 39, 247, 45
local ours = Box("TOPLEFT", 1310, 84, OUR_W, OUR_H, true)
local dx, dy = FromCorner("TOPLEFT", "RIGHT", OUR_W, OUR_H)
local cornerX, cornerY = ours("TOPLEFT")
local restX, restY = ours("RIGHT")
Check(Near(cornerX + dx, restX) and Near(cornerY + dy, restY), "at our size the row hangs where it hung before")

-- The game's size from the same corner, on the clamp: the old hang (the box's own right middle) moves as in his run.
local shoved = Box("TOPLEFT", 1310, 84, GAME_W, GAME_H, true)
local oldX, oldY = shoved("RIGHT")
Check(Near(oldX - restX, 2) and Near(oldY - restY, -3), "the run's shift is this one: the old hang went 2 right and 3 down ("
    .. (oldX - restX) .. ", " .. (oldY - restY) .. ")")
-- Off the clamp and hung from the corner: the row stays.
local free = Box("TOPLEFT", 1310, 84, GAME_W, GAME_H, false)
local fx, fy = free("TOPLEFT")
Check(Near(fx + dx, restX) and Near(fy + dy, restY), "hung from the game's corner, off the clamp: the row does not move")
-- Any corner and any way the row grows: the hang is the row's own point of a box our size.
for corner in pairs(FX) do
    for _, point in ipairs({ "RIGHT", "LEFT", "BOTTOM", "TOP" }) do
        local box = Box(corner, 700, 300, OUR_W, OUR_H, false)
        local cx, cy = box(corner)
        local ox, oy = FromCorner(corner, point, OUR_W, OUR_H)
        local px, py = box(point)
        Check(Near(cx + ox, px) and Near(cy + oy, py), "from " .. corner .. " to " .. point)
    end
end

------------------------------------------------------------------ only on the game's own anchor

local function Piece(points, gamePoint)
    return { systemInfo = gamePoint and { anchorInfo = { point = gamePoint } } or nil,
        GetNumPoints = function() return #points end, GetPoint = function(_, i) return points[i] end }
end
Check(GameCorner(Piece({ "TOPLEFT" }, "TOPLEFT")) == "TOPLEFT", "a piece on the game's own anchor: that corner")
Check(GameCorner(Piece({ "BOTTOMRIGHT" }, "TOPLEFT")) == nil, "a piece we hold by another corner (folded bags): as before")
Check(GameCorner(Piece({ "TOPLEFT", "BOTTOMRIGHT" }, "TOPLEFT")) == nil, "a piece on two points: as before")
Check(GameCorner(Piece({ "TOPLEFT" }, nil)) == nil, "no edit mode anchor to read: as before")
-- The row's first button, the code run: from the corner when there is one, by its own point otherwise.
do
    local ha = assert(bags:find("local function HangFirst", 1, true), "HangFirst is in BandBags.lua")
    local hb = assert(bags:find("\nend\n", ha, true))
    local HangFirst = assert(load(bags:sub(a, b - 1) .. bags:sub(ha, hb + 4) .. "return HangFirst", "@BandBags.lua", "t", {}))()
    local set
    local button = { SetPoint = function(_, ...) set = { ... } end }
    local piece, band = {}, {}
    HangFirst(button, { "RIGHT" }, piece, piece, "TOPLEFT", false, "BOTTOMRIGHT", 0, 0, OUR_W, OUR_H)
    Check(set[1] == "RIGHT" and set[2] == piece and set[3] == "TOPLEFT" and Near(set[4], OUR_W) and Near(set[5], -OUR_H / 2),
        "a placed piece on the game's anchor: the row from that corner")
    HangFirst(button, { "RIGHT" }, piece, piece, nil, false, "BOTTOMRIGHT", 0, 0, OUR_W, OUR_H)
    Check(set[2] == piece and set[3] == "RIGHT" and set[4] == 0 and set[5] == 0, "no such corner: by its own point, as before")
    HangFirst(button, { "RIGHT" }, band, piece, nil, false, "BOTTOMLEFT", 11, 7, OUR_W, OUR_H)
    Check(set[1] == "BOTTOMRIGHT" and set[2] == band and set[3] == "BOTTOMLEFT" and set[4] == 11 and set[5] == 7,
        "on the band: as before")
    Check(bags:find("HangFirst(button, grow, home, piece, corner, onBand, homePoint, homeX / buttonScale, homeY / buttonScale, boxW, boxH)",
        1, true) ~= nil, "the pass hangs the row through it")
    -- #141 (the row follows edit mode's orientation and direction): each way the row grows, its first bag still hangs by
    -- that way's own end of the piece, with the game's corner or without, at the same place.
    local ga = assert(bags:find("local GROW = {", 1, true))
    local gb = assert(bags:find("\n}\n", ga, true))
    local GROW = assert(load(bags:sub(ga, gb + 2) .. "return GROW", "@BandBags.lua", "t", {}))()
    local ENDS = { left = "RIGHT", right = "LEFT", up = "BOTTOM", down = "TOP" }
    for way, own in pairs(ENDS) do
        local grow = GROW[way]
        Check(grow[1] == own, "#141 " .. way .. ": the row starts from the piece's " .. own)
        HangFirst(button, grow, piece, piece, nil, false, "BOTTOMRIGHT", 0, 0, OUR_W, OUR_H)
        Check(set[1] == own and set[2] == piece and set[3] == own and set[4] == 0 and set[5] == 0,
            "#141 " .. way .. ": no game corner, the first bag by that end of the piece")
        local box = Box("TOPLEFT", 1310, 84, OUR_W, OUR_H, false)
        HangFirst(button, grow, piece, piece, "TOPLEFT", false, "BOTTOMRIGHT", 0, 0, OUR_W, OUR_H)
        local cx, cy = box("TOPLEFT")
        local px, py = box(own)
        Check(set[1] == own and set[3] == "TOPLEFT" and Near(cx + set[4], px) and Near(cy + set[5], py),
            "#141 " .. way .. ": from the game's corner, the first bag at that same end")
    end
end

------------------------------------------------------------------ the piece off the clamp, and back on it

local hangers = Read("Modules/ClassicUIForever_ActionBars/BandHangers.lua")
local fa = assert(hangers:find("local freed = setmetatable", 1, true))
local fb = assert(hangers:find("-- End of a band pass, outside edit mode", fa, true))
local fight, editing = false, false
local B = { rowOf = {} }
local screen = { GetEffectiveScale = function() return 1 end, GetRight = function() return SCREEN_W end, GetTop = function() return 853 end }
local env = setmetatable({ B = B, ns = { Safe = function(v) return v end }, UIParent = screen,
    InCombatLockdown = function() return fight end, EditModeLive = function() return editing end }, { __index = _G })
local FreeClamps = assert(load(hangers:sub(fa, fb - 1) .. "return FreeClamps", "@BandHangers.lua", "t", env))()
local hasFree = type(B.FreePiece) == "function"
Check(hasFree, "B.FreePiece exists")
if hasFree then
    local function Frame(left, w)
        local f = { clamped = true, left = left, w = w }
        function f:IsClampedToScreen() return self.clamped end
        function f:SetClampedToScreen(on) self.clamped = on end
        function f:GetEffectiveScale() return 1 end
        function f:GetLeft() return self.left end
        function f:GetRight() return self.left + self.w end
        function f:GetTop() return 84 end
        function f:GetBottom() return 45 end
        return f
    end
    local piece = Frame(1310, OUR_W)
    B.FreePiece(piece, true)
    Check(piece.clamped == false, "on the screen at our size: off the clamp")
    FreeClamps()
    Check(piece.clamped == false, "a pass's end leaves it off (it is no bar of the band's rows)")
    B.FreePiece(piece, false)
    Check(piece.clamped == true, "no longer hung by the corner: back on the clamp")
    local wide = Frame(1310, GAME_W)
    B.FreePiece(wide, true)
    Check(wide.clamped == true, "past the screen's edge already: the clamp stays")
    fight = true
    piece.clamped = true
    B.FreePiece(piece, true)
    Check(piece.clamped == true, "in a fight nothing is touched")
    fight, editing = false, true
    B.FreePiece(piece, true)
    Check(piece.clamped == true, "edit mode open: on its clamp, so drags work as the game's")
end
Check(bags:find("    if piece and out and not locked then piece:SetSize(boxW, boxH) end\n    -- Hung by the game's corner", 1, true) ~= nil
    and bags:find("B.FreePiece(piece, corner ~= nil)", 1, true) ~= nil, "let off once the piece wears our size")

if failed > 0 then
    print(string.format("bags game corner: %d failed", failed))
    os.exit(1)
end
print("bags game corner: ok")
