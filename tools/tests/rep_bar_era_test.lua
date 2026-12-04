-- Offline test under Lua 5.4: a second bar over the XP bar (reputation, honor) stands where Era's does
-- (Modules/ClassicUIForever_ActionBars/BandStatus.lua PlaceHolder, DrawBandStrips). Era's numbers are its own layout's
-- (FrameXML/MainMenuBar.xml of 1.13.2, MainMenuBarWatchBarTemplate, and MainMenuTrackingBar_Configure with isOnTop):
--   the bar's frame 11 tall, its foot 3 under the band's top; the fill 8 tall at that frame's top;
--   the art (UI-ReputationWatchBar, 11 rows a piece) hung 2 over the fill's top.
-- So the fill runs from the band's top to 8 over it and the art from 1 under the band's top to 10 over it. Ours was 7
-- tall with the art 2 over it: every row of the art one lower than Era's, its foot line gone under the XP rail (the
-- author, 2026-12-03: the reputation bar's place and size look off beside the XP bar's).
-- Run from the addon root: lua tools/tests/rep_bar_era_test.lua (CI runs every tools/tests/*_test.lua).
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
    local handle = assert(io.open(ROOT .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end

-- Era's layout, from the band's top (up is positive).
local ERA_FRAME_H, ERA_FRAME_FOOT, ERA_FILL_H, ERA_ART_OVER, ERA_ART_H = 11, -3, 8, 2, 11
local eraFillTop = ERA_FRAME_FOOT + ERA_FRAME_H
local eraFillFoot = eraFillTop - ERA_FILL_H
local eraArtTop = eraFillTop + ERA_ART_OVER
local eraArtFoot = eraArtTop - ERA_ART_H
-- Era's XP rail: the bar 13 tall at the band's top, its art 10 tall from 3 over the bar's foot.
local eraRailTop, eraRailFoot = -13 + 3 + 10, -13 + 3

-- The file's own code: its head (constants, the strips' drawing) and PlaceHolder, on stand-ins.
local source = Read("/Modules/ClassicUIForever_ActionBars/BandStatus.lua")
local headTo = assert(source:find("\n-- Moved off: Era's standalone art", 1, true), "the band strips' drawing ends before the moved-off art")
local placeFrom = assert(source:find("local function PlaceHolder(container, isTop, own)", 1, true), "PlaceHolder is in BandStatus.lua")
local placeTo = assert(source:find("\nend\n", placeFrom, true))

local hang
local B = {
    PIECES = { { key = "band1", strip = { 0, 0.1 } }, { key = "band2", strip = { 0, 0.1 } }, { key = "band3", strip = { 0, 0.1 } },
        { key = "band4", strip = { 0, 0.1 } } },
    ART_W = 1024,
    ArtWidth = function() return 1024 end,
    BandNow = function() return "the band" end,
    Anchor = function(container, point, relPoint, dx, y, band) hang = { container = container, point = point, relPoint = relPoint, dx = dx, y = y, band = band } end,
    art = { GetWidth = function() return 1024 end },
}
local ns = { L = {}, band = B, EditMode = { Live = function() return false end } }
function ns.Dress(tex, key, spec, rel, x, y, w, h, coords)
    tex.key, tex.rel, tex.point, tex.x, tex.y, tex.w, tex.h = key, rel, spec.point, x, y, w, h
    tex.coords = { coords[1], coords[2], coords[3], coords[4] }
    tex.hidden = false
end
function InCombatLockdown() return false end
local PlaceHolder, DrawBandStrips = assert(load(source:sub(1, headTo)
    .. "\nlocal Protected, PlaceOwn, HolderPct, RelayStatus, OWN_H = function() return false end, function() end, function() return 1 end, function() end, 13\n"
    .. source:sub(placeFrom, placeTo + 4) .. "\nreturn PlaceHolder, DrawBandStrips",
    "@Modules/ClassicUIForever_ActionBars/BandStatus.lua"))("ClassicUIForever", ns)

local function Holder()
    return { SetSize = function(self, w, h) self.w, self.h = w, h end }
end
local function Status()
    return { CreateTexture = function() return { Hide = function(self) self.hidden = true end } end }
end

-- A second bar over the XP bar.
local second = Holder()
local isTop, w, h = PlaceHolder(second, true, false)
Check(isTop == true and hang and hang.container == second and hang.point == "BOTTOM" and hang.relPoint == "TOP" and hang.band == "the band",
    "the second bar hangs by its foot from the band's top")
local fillFoot = hang.y
local fillTop = fillFoot + h
Check(second.h == h and second.w == w, "the holder is given the size returned")
Check(fillFoot == eraFillFoot, "its fill's foot is on Era's row (" .. fillFoot .. ", Era " .. eraFillFoot .. ")")
Check(fillTop == eraFillTop, "its fill's top is on Era's row (" .. fillTop .. ", Era " .. eraFillTop .. ")")
Check(h == ERA_FILL_H, "the fill is Era's height (" .. h .. ", Era " .. ERA_FILL_H .. ")")

local status = Status()
DrawBandStrips(status, w, true)
local strips = status.fcuiStrips
Check(strips and #strips == 4, "four pieces of the reputation art")
for i = 1, 4 do
    local piece = strips[i]
    local artTop = fillTop + piece.y
    local artFoot = artTop - piece.h
    Check(piece.key == "repBar" and piece.rel == status and piece.point == "TOPLEFT", "piece " .. i .. " is the reputation art, hung on the fill")
    Check(artTop == eraArtTop, "piece " .. i .. ": the art's top is on Era's row (" .. artTop .. ", Era " .. eraArtTop .. ")")
    Check(artFoot == eraArtFoot, "piece " .. i .. ": the art's foot is on Era's row (" .. artFoot .. ", Era " .. eraArtFoot .. ")")
    Check(math.abs((piece.coords[4] - piece.coords[3]) * 64 - ERA_ART_H) < 1e-9, "piece " .. i .. " is cut " .. ERA_ART_H .. " rows tall")
end
Check(strips[1].x == 0 and math.abs(strips[4].x + strips[4].w - w) < 1e-9, "the four run the fill's whole width")
-- One row of the art, its last, lies in the XP rail's rows; the rest stands clear over it.
Check(eraRailTop - (fillTop + strips[1].y - strips[1].h) == 1, "one row of the art lies under the XP rail's top")

-- The XP bar itself, alone or under a second bar: Era's rail, the band's top 10.
local main = Holder()
local _, _, railH = PlaceHolder(main, false, false)
Check(hang.container == main and hang.point == "TOP" and hang.relPoint == "TOP", "the XP bar hangs by its top from the band's top")
Check(hang.y == eraRailTop and hang.y - railH == eraRailFoot, "the XP rail is on Era's rows (" .. hang.y .. " to " .. (hang.y - railH)
    .. ", Era " .. eraRailTop .. " to " .. eraRailFoot .. ")")

if failed > 0 then
    print(string.format("rep bar on Era's rows: %d failed", failed))
    os.exit(1)
end
print("rep bar on Era's rows: ok")
