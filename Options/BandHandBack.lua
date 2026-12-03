local _, ns = ...
local L = ns.L

-- The game's bars the band takes, and their hand-back as the band goes: run by the core, so the band's pins go back with
-- the Action Bars module turned off in the game's AddOns list too (its code is not there then).
local B = ns.band

-- Edit mode systems; a field's number is the name's place in its list. owned: nailed in place by 1.x; back: handed back with the band off;
-- pin: moved by the client's two passes, placed by the band; restore: bars whose buttons the client lays out again on restore;
-- cast: what the cast bar stands on, after the art; mark: read in edit mode; extra: bars 6-8 (not 1.x), faded, mouse-off unless released.
local BAND_SYSTEMS = {
    { "MainActionBar",                       owned = 1,  pin = 1,  back = 1,  restore = 1 },
    { "MainMenuBar",                                     pin = 2,  back = 2 },
    { "MultiBarBottomLeft",                  owned = 2,  pin = 3,  back = 3,  restore = 2, cast = 1, mark = 1 },
    { "MultiBarBottomRight",                 owned = 3,  pin = 4,  back = 4,  restore = 3, cast = 2, mark = 2 },
    { "MultiBarRight",                       owned = 4,  pin = 5,  back = 5,  restore = 4,           mark = 3 },
    { "MultiBarLeft",                        owned = 5,  pin = 6,  back = 6,  restore = 5,           mark = 4 },
    { "StanceBar",                           owned = 6,  pin = 7,  back = 7,  restore = 6, cast = 3, mark = 5 },
    { "PetActionBar",                        owned = 7,  pin = 8,  back = 8,  restore = 7, cast = 4, mark = 6 },
    { "PossessActionBar",                    owned = 8,  pin = 9,  back = 9,  restore = 8, cast = 5 },
    { "MicroMenuContainer",                  owned = 9,            back = 13 },
    { "BagsBar",                             owned = 10,           back = 12 },
    { "MainStatusTrackingBarContainer",      owned = 11, pin = 10, back = 10,              cast = 6 },
    { "SecondaryStatusTrackingBarContainer", owned = 12, pin = 11, back = 11,              cast = 7 },
    { "MultiBar5",                                                                                    mark = 7, extra = 1 },
    { "MultiBar6",                                                                                    mark = 8, extra = 2 },
    { "MultiBar7",                                                                                    mark = 9, extra = 3 },
}
local function Derive(field)
    local list = {}
    for _, entry in ipairs(BAND_SYSTEMS) do
        local at = entry[field]
        if at then list[at] = entry[1] end
    end
    return list
end
B.OWNED_SYSTEMS = Derive("owned")
B.PIN_NAMES = Derive("pin")
B.HAND_BACK = Derive("back")
B.RESTORE_BARS = Derive("restore")
B.CAST_STAND = Derive("cast")
B.EDIT_MARK = Derive("mark")
B.EXTRA_BARS = Derive("extra")

B.CAP_KEYS = { "LeftEndCap", "RightEndCap" }

local function LayoutName()
    local info = ns.ActiveLayoutInfo()
    return info and info.layoutName or nil
end

function B.PinnedByUs(frame, info, layoutName)
    local pins = ns.db and ns.db.barPins
    local layout = pins and pins[layoutName or ""]
    local name = frame.GetName and frame:GetName()
    local pin = layout and name and layout[name]
    if not info then return false end
    local relativeTo = info.relativeTo
    if type(relativeTo) == "table" then relativeTo = relativeTo.GetName and relativeTo:GetName() end
    -- By shape too (records made before a layout reset may be gone): no edit mode drop, snap or nudge holds BOTTOMLEFT to
    -- screen BOTTOM, or a right column's TOPRIGHT to the screen's BOTTOMRIGHT.
    if relativeTo == "UIParent" and info.point == "BOTTOMLEFT" and info.relativePoint == "BOTTOM" then return true end
    if relativeTo == "UIParent" and info.point == "TOPRIGHT" and info.relativePoint == "BOTTOMRIGHT" then return true end
    if not pin then return false end
    return info.point == pin.point and info.relativePoint == pin.relativePoint and relativeTo == "UIParent"
        and math.abs((info.offsetX or 0) - (pin.offsetX or 0)) < 0.5
        and math.abs((info.offsetY or 0) - (pin.offsetY or 0)) < 0.5
end

-- Reset to default when edit mode holds it elsewhere and allow (if given) agrees; returns whether it moved.
function B.ResetIfMoved(frame, allow, arg)
    if not (frame and frame.system and type(frame.IsInDefaultPosition) == "function"
        and type(frame.ResetToDefaultPosition) == "function") then
        return false
    end
    local ok, isDefault = pcall(frame.IsInDefaultPosition, frame)
    if not ok or isDefault then return false end
    if allow and not allow(frame, arg) then return false end
    return pcall(frame.ResetToDefaultPosition, frame) and true or false
end

-- On Forever the client's gryphons are edit mode pieces snapped to the main bar; the client turns the snap into a fixed
-- spot whenever the bar moves or hides, and a save keeps it (hidden under the band). Reset to default (the snap) before any save.
function B.ResetEndCaps()
    local bar = ns.GetMainBar()
    local caps = bar and bar.EndCaps
    if not caps then return false end
    local changed = false
    for _, key in ipairs(B.CAP_KEYS) do
        if B.ResetIfMoved(caps[key]) then changed = true end
    end
    return changed
end

local function OursOrPinned(frame, ours)
    return ours or B.PinnedByUs(frame, frame.systemInfo and frame.systemInfo.anchorInfo, LayoutName())
end

-- Turning the band off hands the bar region back whole: on the addon's layout every piece it placed goes to default
-- (spots built around the stone bar); on a player's layout only our pins. Once per turn-off, so later moves are the player's.
function ns.UnpinBandBars()
    if not ns.sessionEnding then return false end
    if InCombatLockdown() then return false end
    if not (ns.LayoutWritable and ns.LayoutWritable()) then return false end
    local mgr = EditModeManagerFrame
    if not mgr or not mgr.SaveLayouts then return false end
    local layoutName = LayoutName()
    local ours = ns.ClassicLayoutActive and ns.ClassicLayoutActive()
    local changed = false
    for _, name in ipairs(B.HAND_BACK) do
        if B.ResetIfMoved(_G[name], OursOrPinned, ours) then changed = true end
    end
    if B.ResetEndCaps() then changed = true end
    if layoutName and ns.db.barPins then ns.db.barPins[layoutName] = nil end
    ns.db.barDragged = false
    ns.db.bandHandedBack = true
    if changed then
        -- Bars held as default again are the client's to stack.
        if mgr.UpdateActionBarPositions then pcall(mgr.UpdateActionBarPositions, mgr) end
        pcall(mgr.SaveLayouts, mgr)
    end
    return changed
end

-- Action Bars off in the game's AddOns list: its pins go back only on a reload press of ours (ns.BandLayoutStep), so the
-- press is offered once, at a login that finds the module not running and pins of ours still saved. Asked again only
-- after the band has been back.
ns.Popup("FCUI_BAND_HANDBACK", {
    text = L["BAND_HANDBACK_ASK"]:format(ns.ModuleName("ActionBars")),
    button1 = L["OPTWIN_RESET_AND_RELOAD"], button2 = L["UI_LATER"],
    OnAccept = function() ns.ReloadForLayout() end,
})
function ns.OfferBandHandBack()
    local db = ns.db
    if not db then return end
    if not ns.ModuleKeyOff("classicBar") then
        db.bandHandBackAsked = nil
        return
    end
    if db.bandHandedBack or db.bandHandBackAsked or type(db.barPins) ~= "table" or next(db.barPins) == nil then return end
    db.bandHandBackAsked = true
    if StaticPopup_Show then StaticPopup_Show("FCUI_BAND_HANDBACK") end
end
