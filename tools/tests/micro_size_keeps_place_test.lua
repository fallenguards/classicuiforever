-- Offline test under Lua 5.4 for the micro menu's Size in edit mode (Modules/ClassicUIForever_ActionBars/BandMicroDialog.lua).
-- The author: dragging Size "does not smoothly change? tweaks out and moves all over". A moved group keeps its place
-- in its own scale (Lay sets home:SetScale(size / band) on the band's art and SetPoint offsets in its own units, so it
-- stands at offset x size on the screen): each new size carried it across the screen. Its settings dialog hung on the
-- group, so the slider moved out from under the cursor and read yet another size.
-- The file's own code for the size and the dialog's place is run, with Core/Setters.lua's ValidPlace and
-- BandShape.lua's MicroUserScale.
-- Run from the addon root: lua tools/tests/micro_size_keeps_place_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end
local function Near(a, b) return a ~= nil and b ~= nil and math.abs(a - b) < 1e-6 end

local function Cut(path, from, to)
    local handle = assert(io.open(ROOT .. path, "r"))
    local source = handle:read("a")
    handle:close()
    local first = source:find(from, 1, true)
    local last = first and source:find(to, first, true)
    assert(first and last, path .. ": the code to test is in the file")
    return source:sub(first, last + #to - 1)
end

------------------------------------------------------------------ the addon's pieces

local queued, touched = 0, 0
local ns = { db = {} }
ns.MicroTouched = function() touched = touched + 1 end
ns.QueueChanged = function() queued = queued + 1 end
ns.AnySecret = function() return false end
ns.SetPointOnce = function(region, ...)
    region.points = { { ... } }
end
local B = {}

assert(load("local ns = ...\n" .. Cut("/Core/Setters.lua", "function ns.ValidPlace(pos)", "\nend"), "@Core/Setters.lua"))(ns)
assert(load("local ns, B = ...\n" .. Cut("/Modules/ClassicUIForever_ActionBars/BandShape.lua", "local function MicroUserScale()",
    "B.MicroUserScale = MicroUserScale"), "@BandShape.lua"))(ns, B)

UIParent = { scale = 0.9 }
function UIParent:GetEffectiveScale() return self.scale end

local env = setmetatable({ UIParent = UIParent }, { __index = _G })
local chunk = "local ns, B = ...\nlocal MicroUserScale = B.MicroUserScale\nlocal function RefreshMicroButtons() end\n"
    .. Cut("/Modules/ClassicUIForever_ActionBars/BandMicroDialog.lua", "local function SetMicroScale(value)", "    ns.QueueChanged()\nend")
    .. "\n" .. Cut("/Modules/ClassicUIForever_ActionBars/BandMicroDialog.lua", "local DIALOG_GAP = ", "top * k + DIALOG_GAP)\nend")
    .. "\nreturn SetMicroScale, OnMicroSize, PlaceDialog"
local SetMicroScale, OnMicroSize, PlaceDialog = assert(load(chunk, "@BandMicroDialog.lua", "t", env))(ns, B)

-- Where a moved group stands on the screen, as Lay places it.
local function Screen()
    local pos = ns.db.microPos
    local size = B.MicroUserScale()
    return pos.x * size, pos.y * size
end

------------------------------------------------------------------ a moved group, sized by the slider

ns.db.microPos = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 516, y = 4 }
local x0, y0 = Screen()
local still = true
for value = 105, 200, 5 do
    OnMicroSize(value)
    local x, y = Screen()
    if not (Near(x, x0) and Near(y, y0)) then still = false end
end
Check(still and Near(B.MicroUserScale(), 2), "Size dragged up to 200%: the group's corner stays where it stood on the screen")
for value = 195, 50, -5 do OnMicroSize(value) end
local x, y = Screen()
Check(Near(x, x0) and Near(y, y0) and Near(B.MicroUserScale(), 0.5), "and down to 50%: still there")
Check(queued == 50 and touched == 50, "each of the 50 steps is noted for Revert All and laid again")

------------------------------------------------------------------ the wheel and the size reset

ns.db.microScale = 1
ns.db.microPos = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 516, y = 4 }
SetMicroScale(B.MicroUserScale() + 0.05 * 3)
x, y = Screen()
Check(Near(x, 516) and Near(y, 4), "the wheel's steps keep it too")
SetMicroScale(nil)
x, y = Screen()
Check(ns.db.microScale == nil and Near(x, 516) and Near(y, 4), "Reset To Default Size: back to 100%, in the same spot")

------------------------------------------------------------------ on the band: no place made

ns.db.microPos = nil
OnMicroSize(150)
Check(ns.db.microPos == nil and Near(B.MicroUserScale(), 1.5), "on the band a size makes no place of its own")

------------------------------------------------------------------ the dialog holds to the screen

local home = { left = 516, right = 818, top = 51.7, scale = 0.9 }
function home:GetLeft() return self.left end
function home:GetRight() return self.right end
function home:GetTop() return self.top end
function home:GetEffectiveScale() return self.scale end
local dialog = {}
PlaceDialog(dialog, home)
local p = dialog.points and dialog.points[1]
Check(p and p[1] == "BOTTOM" and p[2] == UIParent and Near(p[4], 667) and Near(p[5], 91.7),
    "opened: the dialog stands 40 over the group's middle, held to the screen")
Check(p and p[2] ~= home, "never hung on the group: a size change cannot carry it (or its slider) away")
-- A group at 150% on the screen: its own units are a third smaller.
home.scale, home.left, home.right, home.top = 1.35, 344, 545.33, 34.47
PlaceDialog(dialog, home)
p = dialog.points[1]
Check(Near(p[4], (344 + 545.33) / 2 * 1.5) and Near(p[5], 34.47 * 1.5 + 40), "a group drawn at another scale is read in the screen's units")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("micro_size_keeps_place_test: ok")
