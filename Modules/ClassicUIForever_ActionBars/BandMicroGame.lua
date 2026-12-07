local _, ns = ...
local B = ns.band

-- The micro row on the game's override bar (a vehicle's or a quest's own bar) while that stands in for bar 1. The game
-- stands its own micro menu in that bar's box, two rows of half the buttons each (OverrideActionBarMixin:UpdateMicroButtons,
-- MicroMenuMixin:OverrideMicroMenuPosition); the band holds the buttons, so the box stood empty (2026-12-06).

-- As on the band (BandMicro.lua): Era's 29x37 buttons, 3 px overlapped.
local MICRO_W, MICRO_H, MICRO_STEP = 29, 37, -3
-- The room the game's own two rows take in the box (32x40 buttons at 0.85, six a row), in the bar's units; and how far
-- over the box's middle they stand.
local BOX_W, BOX_H, BOX_UP = 160, 68, 3
local LEVEL_OVER = 5
local EVENTS = { "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }

-- Whether the row should stand on the game's bar now, and that bar.
local function Wanted()
    local bar = _G.OverrideActionBar
    local on = B.veiled == true and bar ~= nil and bar._MicroBGMid ~= nil and bar:IsShown()
    -- Onto it only out of a fight: the pads (UI/SecurePad.lua) cannot follow in one, and one left on a band seat would
    -- press for whichever button came to stand over it. Off it at any time.
    if on and not B.microOnGameBar and InCombatLockdown() then on = false end
    return on, bar
end

-- The frame the row hangs on in this pass (B.LayoutMicroButtons): the game's bar, else the band's art.
function B.MicroHost()
    local on, bar = Wanted()
    if on ~= (B.microOnGameBar == true) then
        B.microOnGameBar = on
        if B.FadeWake then B.FadeWake() end
    end
    return on and bar or B.art
end

-- The seen buttons in two rows, the first the longer, centered in the bar's micro box at a size that fits it. A hidden
-- seat (Keep the menu's width) gets no place, as on the band.
function B.LayMicroOnGameBar(bar, wanted)
    local seen = {}
    for _, button in ipairs(wanted) do
        if ns.MicroSeatHidden(button) then
            button:ClearAllPoints()
        else
            seen[#seen + 1] = button
        end
    end
    local perRow = math.ceil(#seen / 2)
    if perRow == 0 then return end
    local pitch = MICRO_W + MICRO_STEP
    local rowW = perRow * pitch - MICRO_STEP
    local scale = math.min(1, BOX_W / rowW, BOX_H / (2 * MICRO_H))
    local box, level = bar._MicroBGMid, bar:GetFrameLevel() + LEVEL_OVER
    for i, button in ipairs(seen) do
        local row, col = math.floor((i - 1) / perRow), (i - 1) % perRow
        button:SetScale(scale)
        button:SetSize(MICRO_W, MICRO_H)
        button:SetFrameLevel(level)
        ns.SetPointOnce(button, "BOTTOMLEFT", box, "CENTER", col * pitch - rowW / 2, BOX_UP / scale - row * MICRO_H)
        -- The band took its mouse as it went unseen (BandBottom.lua).
        if not button:IsMouseEnabled() then button:EnableMouse(true) end
        ns.SkinMicroButton(button)
    end
    ns.PlacePads()
end

-- The rows laid again when the row's host should change: by the band's own row pass, in a fight only where that may run.
local function Follow()
    if not (B.active and B.art) or Wanted() == (B.microOnGameBar == true) then return end
    if InCombatLockdown() then B.hot.RowsFix() else B.RowsBack() end
end
B.MicroFollow = Follow

local function FollowSoon() ns.Sched.NextFrame("band.microHost", Follow) end

-- The band going unseen and back calls Follow itself (BandBottom.lua). The bar shown or hidden after that (its slide
-- waited out another), and a fight's end for a row that waited: looked at again.
ns.EventFrame(EVENTS, function()
    local bar = _G.OverrideActionBar
    if bar then
        ns.HookScriptOnce(bar, "OnShow", FollowSoon, "microHost")
        ns.HookScriptOnce(bar, "OnHide", FollowSoon, "microHost")
    end
    FollowSoon()
end)
