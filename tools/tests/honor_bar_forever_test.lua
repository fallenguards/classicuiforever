-- Offline test under Lua 5.4 for the game's honor bar on Forever (Modules/ClassicUIForever_ActionBars/BandStatusHide.lua
-- StatusHidden, #370). The client puts its honor bar up in every battleground; Era has none, and on Forever its number
-- is 0 at honor level 1. While the game reports that, a holder showing it counts as hidden (no room made on the band)
-- and that bar alone goes unseen: the client swaps the XP bar into the same holder with no event as a battleground
-- ends, and it must show. The honor bar coming or going lays the status bars afresh. A character the game gives honor
-- progress keeps the bar, and so does Retail. The whole real file is loaded on a stub client.
-- Run from the addon root: lua tools/tests/honor_bar_forever_test.lua (CI runs every tools/tests/*_test.lua).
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

function wipe(t) for k in pairs(t) do t[k] = nil end end
-- The client's own list of status bars (StatusTrackingBarConstants.lua).
StatusTrackingBarInfo = { BarsEnum = { Reputation = 1, Honor = 2, Artifact = 3, Experience = 4 } }

local function Bar(shown)
    local bar = { alpha = 1, mouse = true, shown = shown }
    function bar:GetAlpha() return self.alpha end
    function bar:SetAlpha(a) self.alpha = a end
    function bar:IsMouseEnabled() return self.mouse end
    function bar:EnableMouse(on) self.mouse = on and true or false end
    function bar:IsShown() return self.shown end
    bar.scripts = {}
    return bar
end
-- A holder as the client makes it: every kind of bar, the manager showing one of them.
local function Holder(showing)
    local bars = {}
    for kind, index in pairs(StatusTrackingBarInfo.BarsEnum) do bars[index] = Bar(kind == showing) end
    return { bars = bars }
end
local function Show(holder, showing)
    for kind, index in pairs(StatusTrackingBarInfo.BarsEnum) do holder.bars[index].shown = kind == showing end
end

MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer = Holder("Honor"), Holder("Experience")
local main, second = MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer

local forever, honor, honorLevel = true, 0, 1
function UnitHonor() return honor end
function UnitHonorLevel() return honorLevel end
local later, relays = {}, {}
local B = { OnBand = function() return true end, active = true }
function B.StatusPair() return { MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer } end
function B.StatusBack() relays[#relays + 1] = B.statusStale == true end
local onEvent
local ns = {
    band = B, L = setmetatable({}, { __index = function(_, k) return k end }), db = {},
    OnForever = function() return forever end, AnySecret = function() return false end,
    EventFrame = function(_, fn) onEvent = fn end,
    HookScriptOnce = function(frame, script, fn) frame.scripts[script] = fn end,
    Sched = { NextFrame = function(_, fn) later[#later + 1] = fn end },
    SetAlphaIf = function(region, alpha) if region.alpha ~= alpha then region:SetAlpha(alpha) end end,
}
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandStatusHide.lua"))("ClassicUIForever_ActionBars", ns)

local HONOR, XP = StatusTrackingBarInfo.BarsEnum.Honor, StatusTrackingBarInfo.BarsEnum.Experience
local function Off(bar) return bar.alpha == 0 and not bar.mouse end
local function On(bar) return bar.alpha == 1 and bar.mouse end
-- The next frame: what was put off till then runs.
local function NextFrame()
    local run = later
    later = {}
    for _, fn in ipairs(run) do fn() end
end
-- The client shows or hides a bar: the frame's own scripts hear it.
local function ClientShow(bar, shown)
    bar.shown = shown
    local fn = bar.scripts[shown and "OnShow" or "OnHide"]
    if fn then fn(bar) end
end
local function Seen(holder)
    for _, bar in pairs(holder.bars) do
        if bar.alpha ~= 1 or not bar.mouse then return false end
    end
    return true
end

-- In a battleground on Forever: the game's honor bar in the first holder, the XP bar in the second.
Check(B.StatusHidden(main) == true, "Forever: a holder showing the honor bar counts as hidden")
Check(B.StatusHidden(second) == false, "the holder with the XP bar is not hidden")
onEvent(nil, "PLAYER_LOGIN")
Check(type(main.bars[HONOR].scripts.OnShow) == "function" and type(main.bars[HONOR].scripts.OnHide) == "function",
    "the honor bar's coming and going are heard")
B.ShowHolderBars(main)
B.ShowHolderBars(second)
Check(Off(main.bars[HONOR]), "the honor bar is unseen and takes no mouse")
Check(On(main.bars[XP]), "the other bars of its holder are left alone")
Check(Seen(second), "the XP bar's holder is left as it was")

-- The battleground over. The client hides the honor bar and shows the XP bar in the same holder, with no event and
-- before any pass of ours: the XP bar shows at once.
ClientShow(main.bars[HONOR], false)
ClientShow(main.bars[XP], true)
Check(On(main.bars[XP]), "the XP bar swapped into the honor bar's holder is seen at once")
Check(B.StatusHidden(main) == false, "and its holder counts again")
Check(#relays == 0 and #later > 0, "the status bars' fresh lay waits for the next frame")
NextFrame()
Check(#relays == 1 and relays[1] == true, "then they are laid afresh, not merely put back")
Check(B.statusStale == nil, "and the mark for that is taken off again")
B.ShowHolderBars(main)
Check(Seen(main), "after that pass every bar of the holder is as the client left it")
-- Into the next battleground: the honor bar shows again, and the bars are laid again.
ClientShow(main.bars[XP], false)
ClientShow(main.bars[HONOR], true)
Check(Off(main.bars[HONOR]), "the honor bar is unseen inside the client's own show call, never drawn")
NextFrame()
Check(#relays == 2, "the honor bar coming lays the status bars again")
B.ShowHolderBars(main)
Check(Off(main.bars[HONOR]) and On(main.bars[XP]), "and it alone goes unseen again")
-- Honor moving off 0 is heard too.
local before = #relays
onEvent(nil, "HONOR_XP_UPDATE")
NextFrame()
Check(#relays == before + 1, "an honor update lays the status bars again")
-- A character with honor progress: the bar shown by the client stays seen.
ClientShow(main.bars[HONOR], false)
NextFrame()
B.ShowHolderBars(main)
honor = 120
ClientShow(main.bars[HONOR], true)
Check(On(main.bars[HONOR]), "with honor progress the honor bar is seen as the client shows it")
NextFrame()
B.ShowHolderBars(main)
Check(On(main.bars[HONOR]), "and stays seen after the pass")
honor = 0
ClientShow(main.bars[HONOR], false)
NextFrame()
B.ShowHolderBars(main)
ClientShow(main.bars[HONOR], true)
NextFrame()
B.ShowHolderBars(main)
local laid = #relays
B.active = false
onEvent(nil, "HONOR_XP_UPDATE")
NextFrame()
Check(#relays == laid, "with the band off nothing is laid")
B.active = true

-- Another bar put there by the game: the reputation bar.
Show(main, "Reputation")
Check(B.StatusHidden(main) == false, "the honor bar gone: the holder counts again")
B.ShowHolderBars(main)
Check(Seen(main), "and its bars are seen and take the mouse again")

-- A holder showing nothing, and one hidden by Hide This Bar.
Show(main, nil)
Check(B.StatusHidden(main) == false, "a holder showing no bar is not called hidden by this rule")
ns.db.hideStatusSecond = true
Check(B.StatusHidden(second) == true, "Hide This Bar still hides a holder")
ns.db.hideStatusSecond = nil

-- A character the game gives honor progress: the bar is real there and stays.
Show(main, "Honor")
honor = 120
Check(B.StatusHidden(main) == false, "honor above 0: the honor bar's holder is not hidden")
B.ShowHolderBars(main)
Check(Seen(main), "and the bar is seen")
honor, honorLevel = 0, 3
Check(B.StatusHidden(main) == false, "an honor level above 1: the holder is not hidden")
honor, honorLevel = 0, 1
Check(B.StatusHidden(main) == true, "honor 0 at level 1 again: hidden")

-- Retail keeps its honor bar; a frame that is no status holder is never hidden.
forever = false
Check(B.StatusHidden(main) == false, "Retail: the honor bar's holder is not hidden")
forever = true
Check(B.StatusHidden({ bars = main.bars }) == false, "a frame that is neither holder is not hidden")

-- A client whose list has no honor bar.
StatusTrackingBarInfo = nil
Check(B.StatusHidden(main) == false, "no bar list on the client: nothing hidden, no error")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("honor_bar_forever_test: all checks passed")
