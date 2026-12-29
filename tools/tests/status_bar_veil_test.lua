-- Offline test under Lua 5.4 for the status bars (XP, reputation) while the band is unseen under the game's override bar
-- (Modules/ClassicUIForever_ActionBars/BandStatusHide.lua ShowHolderBars): ours run the band's whole width, so their
-- ends stood out on both sides of the game's vehicle bar (2026-12-06). The whole real file is loaded on a stub client.
-- Run from the addon root: lua tools/tests/status_bar_veil_test.lua (CI runs every tools/tests/*_test.lua).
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

function wipe(t) for k in pairs(t) do t[k] = nil end end

local function Bar()
    local bar = { alpha = 1, mouse = true, writes = 0 }
    function bar:GetAlpha() return self.alpha end
    function bar:SetAlpha(a) self.alpha = a self.writes = self.writes + 1 end
    function bar:IsMouseEnabled() return self.mouse end
    function bar:EnableMouse(on) self.mouse = on and true or false end
    return bar
end
local function Holder() return { bars = { Bar(), Bar() } } end

MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer = Holder(), Holder()
local main, second = MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer

local moved = {}
local B = { OnBand = function(frame) return not moved[frame] end }
local ns = {
    band = B, L = setmetatable({}, { __index = function(_, k) return k end }), db = {},
    OnForever = function() return false end, EventFrame = function() end,
    SetAlphaIf = function(region, alpha) if region.alpha ~= alpha then region:SetAlpha(alpha) end end,
}
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandStatusHide.lua"))("ClassicUIForever_ActionBars", ns)

local function Seen(holder)
    for _, bar in ipairs(holder.bars) do
        if bar.alpha ~= 1 or not bar.mouse then return false end
    end
    return true
end
local function Unseen(holder)
    for _, bar in ipairs(holder.bars) do
        if bar.alpha ~= 0 or bar.mouse then return false end
    end
    return true
end

------------------------------------------------------------------ the band unseen

B.ShowHolderBars(main)
Check(Seen(main) and main.bars[1].writes == 0, "at rest: the bars are seen and nothing is written")

B.veiled = true
B.ShowHolderBars(main)
B.ShowHolderBars(second)
Check(Unseen(main) and Unseen(second), "the band unseen: both holders' bars are unseen and take no mouse")

local writes = main.bars[1].writes
B.ShowHolderBars(main)
Check(main.bars[1].writes == writes, "asked again in the same state: nothing written twice")

B.veiled = false
B.ShowHolderBars(main)
B.ShowHolderBars(second)
Check(Seen(main) and Seen(second), "the band back: the bars are seen and take the mouse")

------------------------------------------------------------------ a bar the player moved off the band

moved[second] = true
B.veiled = true
B.ShowHolderBars(main)
B.ShowHolderBars(second)
Check(Unseen(main), "the one on the band goes")
Check(Seen(second), "one moved off the band in edit mode stays, as the game leaves its own")
B.veiled = false
B.ShowHolderBars(main)
B.ShowHolderBars(second)
moved[second] = nil

------------------------------------------------------------------ Hide This Bar still holds

ns.db.hideStatusMain = true
B.ShowHolderBars(main)
Check(Unseen(main), "Hide This Bar: unseen")
B.veiled = true
B.ShowHolderBars(main)
B.veiled = false
B.ShowHolderBars(main)
Check(Unseen(main), "and still unseen after the band came back")
ns.db.hideStatusMain = false
B.ShowHolderBars(main)
Check(Seen(main), "the option off: seen again")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("status_bar_veil_test: all checks passed")
