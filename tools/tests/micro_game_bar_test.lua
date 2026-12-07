-- Offline test under Lua 5.4 for the micro row on the game's override bar (a vehicle's or a quest's own bar)
-- (Modules/ClassicUIForever_ActionBars/BandMicroGame.lua): the game stands its own micro menu in that bar's box in two
-- rows; the band holds the buttons, so the box stood empty (2026-12-06). The whole real file is loaded on a stub client;
-- the pieces of BandMicro.lua, Band.lua and UI/SecurePad.lua it leans on are read from their source.
-- Run from the addon root: lua tools/tests/micro_game_bar_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end
local function Near(a, b) return a ~= nil and math.abs(a - b) < 1e-6 end
local function Source(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a")
    handle:close()
    return text
end

------------------------------------------------------------------ the stub client and addon

local fight = false
function InCombatLockdown() return fight end

local hooks, frames, later = {}, {}, {}
local function Button(name)
    local b = { name = name, mouse = true, hiddenSeat = false, sets = 0 }
    function b:SetScale(s) self.scale = s end
    function b:SetSize(w, h) self.w, self.h = w, h end
    function b:SetFrameLevel(l) self.level = l end
    function b:ClearAllPoints() self.point = nil end
    function b:SetPoint(point, rel, relPoint, x, y) self.point = { point, rel, relPoint, x, y } self.sets = self.sets + 1 end
    function b:IsMouseEnabled() return self.mouse end
    function b:EnableMouse(on) self.mouse = on and true or false end
    return b
end

local box = { name = "box" }
OverrideActionBar = { shown = false, _MicroBGMid = box }
function OverrideActionBar:IsShown() return self.shown end
function OverrideActionBar:GetFrameLevel() return 2 end
local bar = OverrideActionBar

local art = { name = "art" }
local rowsBack, rowsFix, fadeWakes, pads, skinned = 0, 0, 0, 0, 0
local B = { active = true, art = art, hot = { RowsFix = function() rowsFix = rowsFix + 1 return true end },
    RowsBack = function() rowsBack = rowsBack + 1 end, FadeWake = function() fadeWakes = fadeWakes + 1 end }
local ns = {
    band = B,
    MicroSeatHidden = function(button) return button.hiddenSeat end,
    SkinMicroButton = function() skinned = skinned + 1 end,
    PlacePads = function() pads = pads + 1 end,
    HookScriptOnce = function(frame, script, fn) hooks[script] = fn end,
    SetPointOnce = function(frame, ...)
        frame:ClearAllPoints()
        frame:SetPoint(...)
    end,
    Sched = { NextFrame = function(_, fn) later[#later + 1] = fn end },
    EventFrame = function(events, fn)
        frames[#frames + 1] = { events = events, fn = fn }
    end,
}
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandMicroGame.lua"))("ClassicUIForever_ActionBars", ns)

local function RunLater()
    local run = later
    later = {}
    for _, fn in ipairs(run) do fn() end
end

------------------------------------------------------------------ which frame the row hangs on

Check(B.MicroHost() == art, "the band seen: the row hangs on the band's art")
B.veiled = true
Check(B.MicroHost() == art, "the band unseen but the game's bar not up: still on the art")
bar.shown = true
fight = true
Check(B.MicroHost() == art and B.microOnGameBar ~= true, "the game's bar up in a fight: the row waits on the art")
fight = false
Check(B.MicroHost() == bar and B.microOnGameBar == true, "out of a fight: the row hangs on the game's bar")
Check(fadeWakes == 1, "the row's fade is told once")
fight = true
Check(B.MicroHost() == bar, "a fight starting with the row there: it stays")
fight = false
B.veiled = false
Check(B.MicroHost() == art and B.microOnGameBar == false, "the band back: the row is on the art again")
B.veiled = true
bar._MicroBGMid = nil
Check(B.MicroHost() == art, "a bar without the micro box: the row stays on the art")
bar._MicroBGMid = box

------------------------------------------------------------------ two rows in the box

local row = {}
for i = 1, 14 do row[i] = Button("b" .. i) end
row[3].mouse = false
B.LayMicroOnGameBar(bar, row)
-- 14 buttons: 7 a row, 7 * 26 + 3 = 185 wide; the box holds 160: scale 160 / 185.
local scale = 160 / 185
Check(Near(row[1].scale, scale) and Near(row[14].scale, scale), "every button takes the size that fits the box's width")
Check(row[1].w == 29 and row[1].h == 37, "at Era's button size")
Check(row[1].point[1] == "BOTTOMLEFT" and row[1].point[2] == box and row[1].point[3] == "CENTER", "hung from the box's middle")
Check(Near(row[1].point[4], -185 / 2) and Near(row[2].point[4], -185 / 2 + 26), "the top row runs from the left, 26 apart")
Check(Near(row[7].point[4], -185 / 2 + 6 * 26), "seven on the top row")
Check(Near(row[8].point[4], -185 / 2), "the eighth starts the second row")
Check(Near(row[1].point[5], 3 / scale) and Near(row[8].point[5], 3 / scale - 37), "the second row a button's height under the first")
Check(row[1].level == 7, "over the bar's own pieces")
Check(row[3].mouse == true, "a button the band left deaf takes the mouse again")
Check(skinned == 14 and pads == 1, "each is dressed and the pads are asked to follow")

-- Few buttons: never enlarged past their own size, the height the limit.
local few = { Button("a"), Button("b"), Button("c") }
B.LayMicroOnGameBar(bar, few)
Check(Near(few[1].scale, 68 / 74), "three buttons: sized by the box's height, never past it")
Check(Near(few[1].point[4], -(2 * 26 + 3) / 2) and Near(few[3].point[4], -(2 * 26 + 3) / 2), "two on top, the third under the first")

-- A hidden seat takes no place and no room.
local some = { Button("a"), Button("b"), Button("c"), Button("d") }
some[2].hiddenSeat, some[2].point = true, { "old" }
B.LayMicroOnGameBar(bar, some)
Check(some[2].point == nil and some[2].sets == 0, "a hidden seat gets no place")
Check(Near(some[3].point[4], -(2 * 26 + 3) / 2 + 26) and Near(some[4].point[5], 3 / some[4].scale - 37), "the rest close up: two and one")
B.LayMicroOnGameBar(bar, {})
B.LayMicroOnGameBar(bar, { some[2] })

------------------------------------------------------------------ the rows laid again when the host should change

B.veiled, bar.shown, B.microOnGameBar, fight = true, true, false, false
rowsBack, rowsFix = 0, 0
B.MicroFollow()
Check(rowsBack == 1 and rowsFix == 0, "the row due on the game's bar, out of a fight: the band's row pass runs")
B.microOnGameBar = true
B.MicroFollow()
Check(rowsBack == 1, "already there: nothing runs")
B.veiled, fight = false, true
B.MicroFollow()
Check(rowsFix == 1 and rowsBack == 1, "due back in a fight: the fight's row pass is asked")
B.veiled, B.microOnGameBar = true, false
B.MicroFollow()
Check(rowsFix == 1 and rowsBack == 1, "due onto the bar in a fight: it waits, nothing runs")
B.active = false
fight = false
B.MicroFollow()
Check(rowsBack == 1, "the band off: nothing runs")
B.active = true

-- A fight's end and the bar's own show and hide look again.
local heard = {}
for _, f in ipairs(frames) do for _, e in ipairs(f.events) do heard[e] = f.fn end end
Check(heard.PLAYER_REGEN_ENABLED ~= nil and heard.PLAYER_ENTERING_WORLD ~= nil, "a fight's end and a world entry are heard")
heard.PLAYER_REGEN_ENABLED()
Check(hooks.OnShow ~= nil and hooks.OnHide ~= nil, "the game's bar is watched for its show and hide")
RunLater()
Check(rowsBack == 2, "after the fight the waiting row goes onto the bar")
B.microOnGameBar = true
bar.shown = false
hooks.OnHide()
RunLater()
Check(rowsBack == 3, "the bar hidden under the row: the row goes back")

------------------------------------------------------------------ the pieces in other files

local micro = Source("Modules/ClassicUIForever_ActionBars/BandMicro.lua")
Check(micro:find("local art, host = B.art, B.MicroHost and B.MicroHost() or B.art", 1, true) ~= nil, "the row's layout asks for its host")
Check(micro:find("if button:GetParent() ~= host then button:SetParent(host) end", 1, true) ~= nil, "and hangs each button on it")
Check(micro:find("if host ~= art then B.LayMicroOnGameBar(host, wanted) microBusy = false return end", 1, true) ~= nil,
    "on the game's bar the two rows are laid in place of the band's row")

-- A button on the game's bar is not one another addon took (it would be left there for good).
local band = Source("Modules/ClassicUIForever_ActionBars/Band.lua")
local taken = band:match("(function B%.TakenAway%(frame%)\n.-\nend)\n")
Check(taken ~= nil, "Band.lua's TakenAway is found")
if taken then
    local env = { B = { art = art }, saved = {}, _G = { OverrideActionBar = bar } }
    local own, other = { name = "MicroMenu" }, { name = "another addon's bar" }
    local frame = { parent = bar }
    function frame:GetParent() return self.parent end
    env.saved[frame] = { 1, own }
    local TakenAway = assert(load(taken:gsub("^function B%.TakenAway", "return function") , "TakenAway", "t", env))()
    Check(TakenAway(frame) == false, "a button on the game's bar is still ours")
    frame.parent = other
    Check(TakenAway(frame) == true, "one on another addon's bar is left there")
    frame.parent = art
    Check(TakenAway(frame) == false, "one on the band is ours")
end

-- The band turned off with the row on the game's bar: its buttons go back to the game's menu like the rest.
local classic = Source("Modules/ClassicUIForever_ActionBars/ClassicBar.lua")
local put = classic:match("(local function PutBackSaved%(art%)\n.-\nend)\n")
Check(put ~= nil, "ClassicBar.lua's PutBackSaved is found")
if put then
    local function Saved(parent, home)
        local f = { parent = parent }
        function f:GetParent() return self.parent end
        function f:SetParent(p) self.parent = p end
        function f:SetSize() end
        return f, { false, home, 0, 0 }
    end
    local menu = { name = "MicroMenu" }
    local onBar, stateBar = Saved(bar, menu)
    local onArt, stateArt = Saved(art, menu)
    local loose, stateLoose = Saved(nil, menu)
    local saved = { [onBar] = stateBar, [onArt] = stateArt, [loose] = stateLoose }
    local env = { B = { saved = saved, TakenAway = function() return false end }, _G = { OverrideActionBar = bar },
        pairs = pairs, pcall = pcall, wipe = function(t) for k in pairs(t) do t[k] = nil end end,
        BaseSetters = function() return function() end, function() end, function() end end }
    assert(load(put .. "\nPutBackSaved(...)", "PutBackSaved", "t", env))(art)
    Check(onBar.parent == menu, "a button on the game's bar goes back to the game's menu")
    Check(onArt.parent == menu, "one on the band too")
    Check(loose.parent == nil, "a frame with no parent is left alone")
    env._G.OverrideActionBar = nil
    local again, stateAgain = Saved(nil, menu)
    env.B.saved = { [again] = stateAgain }
    assert(load(put .. "\nPutBackSaved(...)", "PutBackSaved", "t", env))(art)
    Check(again.parent == nil, "on a client without that bar a parentless frame is still left alone")
end

-- The pads over the row there go as a fight starts.
local padSource = Source("UI/SecurePad.lua")
local drop = padSource:match("(local function DropBarPads%(%)\n.-\nend)\n")
Check(drop ~= nil, "SecurePad.lua's DropBarPads is found")
Check(padSource:find('ns.EventFrame("PLAYER_REGEN_DISABLED", DropBarPads)', 1, true) ~= nil, "and runs as a fight starts")
if drop then
    local function Pad(shown)
        local pad = { shown = shown }
        function pad:IsShown() return self.shown end
        function pad:Hide() self.shown = false end
        return pad
    end
    local function On(parent)
        local button = {}
        function button:GetParent() return parent end
        return button
    end
    local onBar, onBand = Pad(true), Pad(true)
    local env = { _G = { OverrideActionBar = bar }, pairs = pairs, mapPads = { [On(bar)] = onBar, [On(art)] = onBand } }
    assert(load(drop .. "\nDropBarPads()", "DropBarPads", "t", env))()
    Check(onBar.shown == false, "a pad over a button on the game's bar goes")
    Check(onBand.shown == true, "one over a button on the band stays through the fight")
    env._G.OverrideActionBar = nil
    assert(load(drop .. "\nDropBarPads()", "DropBarPads", "t", env))()
end

-- The row's fade: lit on the game's bar, where its hover box is not.
local fade = Source("Modules/ClassicUIForever_ActionBars/BarFade.lua")
Check(fade:find("if bar == MICRO and B.microOnGameBar then return 1 end", 1, true) ~= nil, "a faded micro row is lit on the game's bar")
Check(fade:find("B.FadeWake = Update", 1, true) ~= nil, "and its fade can be woken")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("micro_game_bar_test: all checks passed")
