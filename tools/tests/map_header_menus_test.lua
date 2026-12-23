-- Offline test under Lua 5.4 for Era's map header (Modules/ClassicUIForever_WorldMap/WorldMapEraLarge.lua, #42): the
-- classic sheets carry Continent and Zone drop downs of ours, set up through ns.SetupMenu; each lists the world's
-- continents and the continent's zones by name, marks the map shown and goes to the one picked, windowed as well.
-- Run from the addon root: lua tools/tests/map_header_menus_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

------------------------------------------------------------------ the stub client

local Stub = {}
Stub.__index = function(_, key)
    if key == "Text" or not key:match("^%u") then return nil end
    return Stub[key] or function() end
end
local function NewStub() return setmetatable({}, Stub) end
function Stub:GetStringWidth() return 50 end
function Stub:GetFrameLevel() return 1 end
function Stub:GetNumPoints() return 0 end
function Stub:CreateTexture() return NewStub() end
function Stub:CreateFontString() return NewStub() end

Enum = { UIMapType = { World = 1, Continent = 2, Zone = 3, Dungeon = 4 } }
local maps = {
    [1] = { mapID = 1, name = "Azeroth", mapType = 1 },
    [2] = { mapID = 2, name = "Kalimdor", mapType = 2, parent = 1 },
    [3] = { mapID = 3, name = "Eastern Kingdoms", mapType = 2, parent = 1 },
    [4] = { mapID = 4, name = "Westfall", mapType = 3, parent = 3 },
    [5] = { mapID = 5, name = "Duskwood", mapType = 3, parent = 3 },
    [6] = { mapID = 6, name = "Deadmines", mapType = 4, parent = 3 },
    [7] = { mapID = 7, name = "Durotar", mapType = 3, parent = 2 },
}
C_Map = { GetMapInfo = function(id) return maps[id] end }
function C_Map.GetMapChildrenInfo(id)
    local out = {}
    for i = 1, #maps do if maps[i].parent == id then out[#out + 1] = maps[i] end end
    return out
end
MapUtil = {}
function MapUtil.GetMapParentInfo(id, kind)
    local info = maps[id]
    while info and info.mapType ~= kind do info = maps[info.parent] end
    return info
end
WORLD_MAP, CONTINENT, ZONE, ZOOM_OUT, ZOOM_OUT_BUTTON_TEXT = "World Map", "Continent", "Zone", "Zoom Out", "Right click"

local shownMap = 4
WorldMapFrame = NewStub()
WorldMapFrame.BorderFrame = NewStub()
function WorldMapFrame:GetMapID() return shownMap end
function WorldMapFrame:SetMapID(id) shownMap = id end

local menus = {}       -- the drop downs in the order built, each with its generator
local ns = { NewFrame = NewStub, EraDropdownArt = NewStub, PanelButton = NewStub, SetFile = function() end,
    SetPointIf = function() end, SetScaleIf = function() end, SetSizeIf = function() end, SetShownIf = function() end,
    SetLevelIf = function() end, WindowGripRoom = function() return 0 end,
    SetupMenu = function(drop, fn) menus[#menus + 1] = { drop = drop, fn = fn } end }
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_WorldMap/WorldMapEraLarge.lua"))("ClassicUIForever", ns)

local function Open(menu)
    local rows, root = {}, {}
    function root:CreateRadio(text, isOn, pick, data)
        rows[#rows + 1] = { text = text, on = isOn(data), pick = function() pick(data) end }
    end
    menu.fn(menu.drop, root)
    return rows
end
local function Read(rows)
    local out = {}
    for i, row in ipairs(rows) do out[i] = row.text .. (row.on and "*" or "") end
    return table.concat(out, ", ")
end

------------------------------------------------------------------ the checks

ns.MapLarge.Art(WorldMapFrame, 5)
Check(#menus == 2, "the header has two drop downs, both through ns.SetupMenu (" .. #menus .. ")")
local continent, zone = menus[1], menus[2]
Check(Read(Open(continent)) == "Kalimdor, Eastern Kingdoms*", "Continent: the world's, the shown one marked")
Check(Read(Open(zone)) == "Duskwood, Westfall*", "Zone: the continent's zones by name, no dungeon")
Open(zone)[1].pick()
Check(shownMap == 5 and Read(Open(zone)) == "Duskwood*, Westfall", "a zone picked is the map shown")
Open(continent)[1].pick()
Check(shownMap == 2 and Read(Open(zone)) == "Durotar", "a continent picked is shown, its own zones listed")
ns.MapLarge.Fit(534 / 768)
Check(Read(Open(continent)) == "Kalimdor*, Eastern Kingdoms", "windowed, the same lists")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("map_header_menus_test: ok")
