-- Offline test under Lua 5.4 for the band while the game's override bar is up (a vehicle's or a quest's own bar)
-- (Modules/ClassicUIForever_ActionBars/BandBottom.lua): the game hides bar 1 there and the band, its stand-in, stayed
-- behind the game's bar with its gryphons, bags and micro buttons. The whole real file is loaded on a stub client.
-- Run from the addon root: lua tools/tests/band_override_veil_test.lua (CI runs every tools/tests/*_test.lua).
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

------------------------------------------------------------------ the stub client and addon

local frames = {}
function CreateFrame()
    local f = { events = {} }
    function f:SetScript(_, fn) self.onEvent = fn end
    frames[#frames + 1] = f
    return f
end
function wipe(t) for k in pairs(t) do t[k] = nil end end

-- A button on the band: mouse on or off, protected or not, its mouse changes counted.
local function Child(mouse, protected, parent)
    local c = { mouse = mouse, protected = protected, parent = parent, sets = 0 }
    function c:IsMouseEnabled() return self.mouse end
    function c:EnableMouse(on) self.mouse = on and true or false self.sets = self.sets + 1 end
    function c:IsProtected() return self.protected end
    function c:GetParent() return self.parent end
    return c
end

local art = { alpha = 1 }
function art:GetAlpha() return self.alpha end
function art:SetAlpha(a) self.alpha = a end
local bag, micro, secure, deaf = Child(true, false, art), Child(true, false, art), Child(true, true, art), Child(false, false, art)
local children = { bag, micro, secure, deaf }
local elsewhere = Child(true, false, {})

-- Two bars' holders: one at full alpha, one faded to 0.4 with its bar at 0.5; and the two status bar holders.
local function Alpha(a)
    local f = { alpha = a }
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(v) self.alpha = v end
    return f
end
local plainBar, fadedBar = Alpha(1), Alpha(0.5)
local plainHolder, fadedHolder = Alpha(1), Alpha(0.2)
local holders = { [plainBar] = plainHolder, [fadedBar] = fadedHolder }
MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer = { name = "main" }, { name = "second" }
local statusAsked, microAsked = {}, 0

local override, pads, later = false, 0, {}
local B = { active = true, art = art, OverrideUp = function() return override end,
    EachHolder = function(fn) for bar, holder in pairs(holders) do fn(holder, bar) end end,
    FadeNow = function(bar) return bar == fadedBar and 0.4 or 1 end,
    ShowHolderBars = function(container) statusAsked[#statusAsked + 1] = container.name end,
    MicroFollow = function() microAsked = microAsked + 1 end }
local ns = {
    band = B,
    IsSecret = function() return false end,
    RegisterEvents = function(frame, list) for _, e in ipairs(list) do frame.events[e] = true end end,
    EventFrame = function(list, fn)
        local frame = CreateFrame()
        for _, e in ipairs(list) do frame.events[e] = true end
        frame.onEvent = fn
        return frame
    end,
    SetAlphaIf = function(region, alpha) if region.alpha ~= alpha then region:SetAlpha(alpha) end end,
    EachChild = function(frame, fn) if frame == art then for _, c in ipairs(children) do fn(c) end end end,
    PlacePads = function() pads = pads + 1 end,
    Sched = { NextFrame = function(_, fn) later[#later + 1] = fn end },
}
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandBottom.lua"))("ClassicUIForever_ActionBars", ns)

-- The game's event, heard by whichever of the file's frames registered it; then the next frame.
local function Fire(event)
    for _, f in ipairs(frames) do
        if f.events[event] and f.onEvent then f.onEvent(f, event) end
    end
    local run = later
    later = {}
    for _, fn in ipairs(run) do fn() end
end

------------------------------------------------------------------ the override bar comes up

Check(B.veiled ~= true and art.alpha == 1, "at rest: the band is seen")
override = true
Fire("UPDATE_OVERRIDE_ACTIONBAR")
Check(art.alpha == 0, "the game's override bar up: the band is unseen")
Check(B.veiled == true, "and marked so")
Check(bag.mouse == false and micro.mouse == false, "its buttons take no mouse")
Check(secure.mouse == true and secure.sets == 0, "a protected one is left alone")
Check(deaf.sets == 0, "one that took no mouse is not touched")
Check(pads > 0, "the pads are asked to stand again")
Check(plainHolder.alpha == 0 and fadedHolder.alpha == 0, "every bar's holder is unseen, whatever its show rule says")
Check(#statusAsked == 2 and statusAsked[1] == "main" and statusAsked[2] == "second", "both status bar holders are told")
Check(microAsked == 1, "the micro row is asked to follow onto the game's bar")
Check(ns.PadVeiled(bag) == true, "a pad over a band button presses nothing")
Check(ns.PadVeiled(elsewhere) == false, "a pad over a button elsewhere is left")

local sets = bag.sets
Fire("UPDATE_VEHICLE_ACTIONBAR")
Check(bag.sets == sets and art.alpha == 0, "heard again in the same state: nothing written twice")

------------------------------------------------------------------ and goes

override = false
Fire("UPDATE_OVERRIDE_ACTIONBAR")
Check(art.alpha == 1 and B.veiled == false, "the override bar gone: the band is back")
Check(bag.mouse == true and micro.mouse == true, "its buttons take the mouse again")
Check(plainHolder.alpha == 1, "a bar's holder is back at the bar's alpha")
Check(math.abs(fadedHolder.alpha - 0.2) < 1e-9, "a faded bar's holder is back at its alpha times its fade")
Check(#statusAsked == 4, "both status bar holders are told again")
Check(microAsked == 2, "the micro row is asked to come back")
Check(deaf.mouse == false and deaf.sets == 0, "one that took none before still takes none")
Check(ns.PadVeiled(bag) == false, "the pads press again")

------------------------------------------------------------------ the state set a frame after the event

override = false
for _, f in ipairs(frames) do
    if f.events["UPDATE_OVERRIDE_ACTIONBAR"] and f.onEvent then f.onEvent(f, "UPDATE_OVERRIDE_ACTIONBAR") end
end
override = true
local run = later
later = {}
for _, fn in ipairs(run) do fn() end
Check(art.alpha == 0, "the game set its state after our handler: caught on the next frame")

------------------------------------------------------------------ a pet battle (Retail)

override = false
Fire("UPDATE_OVERRIDE_ACTIONBAR")
Check(art.alpha == 1 and B.veiled == false, "before the pet battle: the band is seen")
local battle = false
C_PetBattles = { IsInBattle = function() return battle end }
battle = true
Fire("PET_BATTLE_OPENING_START")
Check(art.alpha == 0 and B.veiled == true, "a pet battle opens: the band is unseen")
Check(bag.mouse == false and micro.mouse == false, "and its buttons take no mouse over the battle's bar")
Check(plainHolder.alpha == 0 and fadedHolder.alpha == 0, "every bar's holder is unseen in the battle")
Check(secure.mouse == true, "a protected button is left alone in the battle")
battle = false
Fire("PET_BATTLE_CLOSE")
Check(art.alpha == 1 and B.veiled == false, "the pet battle over: the band is back")
Check(bag.mouse == true and micro.mouse == true, "and its buttons take the mouse again")
Check(plainHolder.alpha == 1, "a bar's holder is back after the battle")
C_PetBattles = nil
Fire("PLAYER_ENTERING_WORLD")
Check(art.alpha == 1, "a client with no pet battles: the band is seen and nothing errors")

------------------------------------------------------------------ the band turned off while unseen

B.active = false
Fire("PLAYER_ENTERING_WORLD")
Check(art.alpha == 1 and bag.mouse == true, "the band off: nothing of it stays faded or deaf")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("band_override_veil_test: all checks passed")
