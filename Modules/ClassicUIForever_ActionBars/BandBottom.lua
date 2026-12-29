local _, ns = ...
local B = ns.band

-- The client's bottom stack over the band: its container is put back on our spot (KeepBottomContainer). The loot roll
-- windows stay the client's, never moved or watched. And the band unseen while the game's override bar stands there.

-- Client passes that re-stand the container from these events' handlers; ours hears them after, before the frame is drawn.
local RESTAND_EVENTS = { "UPDATE_SHAPESHIFT_FORM", "UPDATE_SHAPESHIFT_USABLE", "UPDATE_POSSESS_BAR", "ACTIONBAR_PAGE_CHANGED",
    "UPDATE_EXTRA_ACTIONBAR", "PET_BAR_UPDATE_USABLE", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED",
    "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_FARSIGHT_FOCUS_CHANGED", "UPDATE_INVENTORY_ALERTS", "UNIT_TARGETABLE_CHANGED",
    "INSTANCE_ENCOUNTER_ENGAGE_UNIT" }

local restand = CreateFrame("Frame")
ns.RegisterEvents(restand, RESTAND_EVENTS)
restand:SetScript("OnEvent", function()
    if B.active and B.KeepContainer then B.KeepContainer() end
end)

-- The band is bar 1's stand-in: while the game's override bar stands there (a vehicle's or a quest's own, which hides
-- bar 1), the band goes unseen and what stands on it takes no mouse. Faded, never hidden: it carries protected buttons,
-- so a Hide is refused in a fight. The game fades its own bottom frames the same way (ManagedFrameSystem.lua).
local VEIL_EVENTS = { "UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_VEHICLE_ACTIONBAR", "UPDATE_BONUS_ACTIONBAR", "PLAYER_ENTERING_WORLD",
    "PET_BATTLE_OPENING_START", "PET_BATTLE_CLOSE" }
local mouseOff = setmetatable({}, { __mode = "k" })

-- A protected child is left: its mouse could not be given back in a fight.
local function TakeMouse(child)
    if child.IsMouseEnabled and child:IsMouseEnabled() and not (child.IsProtected and child:IsProtected()) then
        child:EnableMouse(false)
        mouseOff[child] = true
    end
end

-- A bar's holder: its own alpha times its fade (BarFade.lua), none while the band is unseen. Not by its show rule alone:
-- a bar's frame stood beside the game's vehicle bar (2026-12-06), and a holder that rule leaves up must not show there.
local function HolderAlpha(holder, bar)
    local own = bar:GetAlpha()
    if ns.IsSecret(own) then own = 1 end
    holder:SetAlpha(B.veiled and 0 or own * (B.FadeNow and B.FadeNow(bar) or 1))
end

-- A pet battle (Retail): the game hides bar 1 and its own bottom frames under the battle's bar; the band goes too.
local function PetBattleUp()
    local api = _G.C_PetBattles
    return api ~= nil and api.IsInBattle ~= nil and api.IsInBattle() == true
end

local function Veil()
    local art = B.art
    if not art then return end
    local up = B.active == true and (B.OverrideUp() or PetBattleUp())
    if up == (B.veiled == true) then return end
    B.veiled = up
    ns.SetAlphaIf(art, up and 0 or 1)
    if up then
        ns.EachChild(art, TakeMouse)
    else
        for child in pairs(mouseOff) do child:EnableMouse(true) end
        wipe(mouseOff)
    end
    B.EachHolder(HolderAlpha)
    -- The status bars on the band run past the game's bar on both sides: their bars go with it (BandStatusHide.lua).
    if MainStatusTrackingBarContainer then B.ShowHolderBars(MainStatusTrackingBarContainer) end
    if SecondaryStatusTrackingBarContainer then B.ShowHolderBars(SecondaryStatusTrackingBarContainer) end
    -- The micro row onto the game's bar, as the game stands its own menu there, and back (BandMicroGame.lua).
    B.MicroFollow()
    -- The pads over the band's buttons go and come with it (ns.PadVeiled), out of a fight.
    ns.PlacePads()
end
B.Veil = Veil

-- A pad over a button of the unseen band presses nothing (UI/SecurePad.lua).
function ns.PadVeiled(button) return B.veiled == true and button:GetParent() == B.art end

-- The game sets its state in its own handlers of these, before or after ours: read now and on the next frame.
ns.EventFrame(VEIL_EVENTS, function()
    Veil()
    ns.Sched.NextFrame("band.veil", Veil)
end)
