-- Offline test under Lua 5.4: the reset beside Max camera distance (Options/CameraRow.lua). It wrote the game's built-in
-- default, which on Forever is the closest view (1.0): the camera came all the way forward. Where the default is the
-- closest view the reset goes to the top of the game's own slider (2.0); a default further out (retail's) is kept.
-- Run from the addon root: lua tools/tests/camera_reset_test.lua (CI runs every tools/tests/*_test.lua).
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

local Stub
local function Method() return function() return Stub() end end
function Stub(fields) return setmetatable(fields or {}, { __index = Method }) end

local default, wrote, click
local resetButton = Stub({ SetScript = function(_, kind, fn) if kind == "OnClick" then click = fn end end })
local O = Stub({
    SliderHead = function() return Stub({ keyLow = "" }) end,
    SliderRow = function() return Stub(), resetButton end,
})
local ns = Stub({
    L = setmetatable({}, { __index = function(_, key) return key end }),
    options = O,
    -- No slider on the stub client: the reset is the button's alone.
    band = { StepperSlider = function() return nil end },
    Sched = { NextFrame = function(_, fn) fn() end },
    GetCVar = function() return "4.0" end,
    GetCVarDefault = function() return default end,
    SetCVarOrHold = function(name, value) wrote = { name, value } end,
})
assert(loadfile(ROOT .. "/Options/CameraRow.lua"))("ClassicUIForever", ns)
local head, row = O.CameraRow(Stub(), 300)
Check(type(click) == "function", "the row's reset button has its click")
Check(wrote == nil, "building the row writes no game setting")
-- Default toggles and a page's Reset toggles (Options/OptionsWindow.lua NumberRows) put back the rows that carry a reset
-- field. Neither the slider's row nor its name's carries one, so those buttons never change the camera distance: the
-- row's own button is the one reset that does.
Check(rawget(row, "reset") == nil and rawget(head, "reset") == nil,
    "Default toggles cannot reach the camera distance: its rows carry no reset of their own")
-- The window's refresh after such a press (every row told its state again) writes nothing either.
row:SetChecked()
row:SetEnabled()
Check(wrote == nil, "a refresh of the options window writes no camera distance")

local function Reset(builtIn)
    default, wrote = builtIn, nil
    click()
    return wrote and wrote[1] == "cameraDistanceMaxZoomFactor" and wrote[2] or nil
end
if click then
    Check(Reset("1.000000") == "2.0", "Forever's default is the closest view: reset goes to the game's slider top, got " .. tostring(Reset("1.000000")))
    Check(Reset("1") == "2.0", "the closest view written short: the same")
    Check(Reset("1.9") == "1.9", "a default further out (retail's) is given back as it is, got " .. tostring(Reset("1.9")))
    Check(Reset(nil) == "2.0", "a client that names no default: the game's slider top, never nothing")
end

------------------------------------------------------------------ the player's pick is theirs: no hand-back

-- The author, 2026-12-10: "something is resetting my camera zoom max", set with this slider, "back down at 1". The
-- write kept the value before it (1.0) as a copy to hand back, and the addon turned off for a session (his log,
-- 22:36:48 that night: Layout.lua HandBack at logout) wrote every such copy back, the camera with them.
do
    local cvars = { cameraDistanceMaxZoomFactor = "1", mapFade = "1" }
    C_CVar = { GetCVar = function(name) return cvars[name] end, SetCVar = function(name, value) cvars[name] = tostring(value) end }
    InCombatLockdown = function() return false end
    wipe = function(t) for k in pairs(t) do t[k] = nil end end
    local core = { db = {} }
    assert(loadfile(ROOT .. "/Core/Settings.lua"))("ClassicUIForever", core)
    core.SetCVarOrHold("cameraDistanceMaxZoomFactor", "4.0")
    core.SetCVar("mapFade", "0")
    Check(cvars.cameraDistanceMaxZoomFactor == "4.0", "the slider's write goes through")
    Check((core.db.cvarWas or {}).cameraDistanceMaxZoomFactor == nil, "no copy of the camera's earlier value is kept")
    Check((core.db.cvarWas or {}).mapFade == "1", "a setting the addon itself changes still keeps its copy")
    -- The hand-back, the code run, on a save an older build left a camera copy in.
    local layout = io.open(ROOT .. "/Options/Layout.lua", "r"):read("a"):gsub("\r\n", "\n")
    local a = assert(layout:find("function ns.HandBack()", 1, true))
    local b = assert(layout:find("\nend\n", a, true))
    core.db.cvarWas = { cameraDistanceMaxZoomFactor = "1", mapFade = "1" }
    core.OurLayoutActive = function() return false end
    core.ModuleOwnsCVar = function() return false end
    assert(load(layout:sub(a, b + 4), "@Layout.lua", "t", setmetatable({ ns = core }, { __index = _G })))()
    core.HandBack()
    Check(cvars.mapFade == "1", "turned off: a setting the addon changed goes back")
    Check(cvars.cameraDistanceMaxZoomFactor == "4.0", "turned off: the camera stays where the player set it, got "
        .. tostring(cvars.cameraDistanceMaxZoomFactor))
    Check(core.db.cvarWas == nil, "and the copies are let go")
end

if failed > 0 then
    print(string.format("camera reset: %d failed", failed))
    os.exit(1)
end
print("camera reset: ok")
