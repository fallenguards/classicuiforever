-- Offline test: the character sheet's side panel (Modules/ClassicUIForever_Windows/EquipmentPane.lua) stands past a
-- docked doll page, and back at the sheet's edge without one.
-- Run from the addon root: lua tools/tests/side_pane_dock_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local Region = {}
Region.__index = function(_, key) return Region[key] or function() end end
local function New(kind) return setmetatable({ kind = kind, points = {}, scripts = {} }, Region) end
function Region:SetPoint(point, rel, relPoint, x, y)
    self.points[#self.points + 1] = { point = point, rel = rel, relPoint = relPoint, x = x, y = y }
end
function Region:ClearAllPoints() self.points = {} end
function Region:GetFrameLevel() return 5 end
function Region:CreateTexture() return New("texture") end
function Region:CreateFontString() return New("fontstring") end

PaperDollFrame = New("frame")
PaperDollFrame.EquipmentManagerPane, PaperDollFrame.TitleManagerPane = false, false
CharacterFrame = New("frame")
CreateFrame = function() return New("frame") end
UIParent = New("frame")
SOUNDKIT = {}
SetPortraitTexture = function() end
unpack = table.unpack

local shift = 0
local made = {}
local ns = setmetatable({ L = setmetatable({}, { __index = function(_, key) return key end }), EMPTY = {},
    Sched = { OnFrame = function() end }, db = {}, sheet = {} }, { __index = function() return function() end end })
ns.NewFrame = function(_, name)
    local frame = New("frame")
    if name then made[name] = frame end
    return frame
end
ns.SetPointOnce = function(region, ...)
    region:ClearAllPoints()
    region:SetPoint(...)
end
ns.SheetDockShift = function() return shift end
ns.StatList = function() return New("frame") end

assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/EquipmentPane.lua"))("ClassicUIForever", ns)

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

ns.EquipmentPaneApply()
local pane = made.ForeverClassicUIEquipmentPane
Check(pane ~= nil, "the side panel is built")
local function At()
    local p = pane and pane.points[1]
    return p and p.rel == PaperDollFrame and p.point == "TOPLEFT" and p.x
end
local base = At()
Check(base == 348, "undocked: the panel stands at the sheet's edge, got " .. tostring(base))
shift = 331
ns.EquipmentPaneSync()
Check(At() == 348 + 331 and #pane.points == 1, "docked: the panel stands past the new page, got " .. tostring(At()))
shift = 0
ns.EquipmentPaneSync()
Check(At() == 348, "undocked again: back at the sheet's edge")

if failed > 0 then
    print(failed .. " failed")
    os.exit(1)
end
print("side_pane_dock_test: ok")
