local _, ns = ...
local B = ns.band

-- Pieces the player snapped to a band bar the layout holds at the game's spot (the XP bar on bar 2). The game re-stacks
-- such bars on its own passes, fights included, and the band puts them back, so a piece hanging on one rode every move.
-- Outside edit mode it hangs on the screen where its snap puts it on the band; in edit mode on the snap again, as the game's.

local OWNED_SYSTEMS = B.OWNED_SYSTEMS
local EditModeLive = ns.EditMode.Live
local NONE = {}
local unhooked = setmetatable({}, { __mode = "k" })   -- piece -> true while it hangs on the screen
local bars = {}                                       -- band frame -> true while the band places it, refilled per pass

local function BandPlacedBars()
    wipe(bars)
    for _, name in ipairs(OWNED_SYSTEMS) do
        local frame = _G[name]
        if frame and not B.SystemMoved(frame) then bars[frame] = true end
    end
end

-- A bar the player placed, its frame at our size: a snap's target too. The client sizes it its own way whenever it re-lays
-- it in a fight (the interface hidden and shown), and its edges, with a bar dropped beside it, moved till the fight's end.
local function Placed(target)
    local hung = B.rowOf[target]
    return hung ~= nil and hung.wide ~= nil and B.SystemMoved(target)
end

-- The layout's snap for a piece whose target is such a bar; one-point anchors only (two set a size too).
local function SnapOnBar(piece)
    if bars[piece] or not piece.systemInfo or ns.InDefaultPosition(piece) then return nil end
    local info = piece.systemInfo.anchorInfo
    if not info or piece.systemInfo.anchorInfo2 or type(info.relativeTo) ~= "string" then return nil end
    local target = _G[info.relativeTo]
    if target and (bars[target] or Placed(target)) then return info, target end
end

-- As the client applies it: offsets saved at scale 1.
local function Hook(piece, info, target)
    local scale = piece:GetScale()
    ns.SetPointOnce(piece, info.point, target, info.relativePoint, info.offsetX / scale, info.offsetY / scale)
end

-- A bar as the band draws it (its slots' box, B.ColumnBox) on a frame of ours, for the client's own point math: outside
-- edit mode the game holds the bar's frame at its spot (B.GameHolds), and a snap measured there sat a bar's width off (#263).
local measure
local function Drawn(target)
    if not (target.actionButtons and B.ColumnBox) then return target end
    local left, right, top, bottom = B.ColumnBox(target)
    if not left then return target end
    measure = measure or ns.NewFrame("Frame", nil, UIParent)
    ns.SetSizeIf(measure, right - left, top - bottom)
    ns.SetPointIf(measure, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
    return measure
end

-- One piece onto the screen at the spot its snap gives. Its target first, where that is snapped somewhere itself (bar 5
-- on bar 4 on bar 3): the piece is measured on a target already at its own spot. A placed bar is measured on its frame,
-- which is its buttons; a band bar on its drawn box. The piece's row and art are hung again by its new point.
local seen = {}
local function Unhook(piece)
    if seen[piece] then return end
    seen[piece] = true
    local info, target = SnapOnBar(piece)
    if not info then
        unhooked[piece] = nil
        return
    end
    Unhook(target)
    Hook(piece, info, bars[target] and Drawn(target) or target)
    local left, bottom = ns.Safe(piece:GetLeft()), ns.Safe(piece:GetBottom())
    if left and bottom then
        ns.SetPointOnce(piece, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
        unhooked[piece] = true
        B.HangAgain(piece)
    end
end

-- The game keeps every edit mode frame on the screen (clampedToScreen) and re-sizes a bar we sized whenever it re-lays
-- it in a fight (45 px buttons for our 36). One that then poked past the screen's edge was shoved back, its buttons
-- with it, till the fight's end. A bar laid on its own frame is let off that clamp while it stands on the screen.
local freed = setmetatable({}, { __mode = "k" })   -- bar -> true while we hold its clamp off

local function SetClamp(bar, on)
    if bar:IsClampedToScreen() ~= on then bar:SetClampedToScreen(on) end
end

-- The bar's whole box on the screen; false when a reading is held back.
local function OnScreen(bar)
    local own, screen = ns.Safe(bar:GetEffectiveScale()), ns.Safe(UIParent:GetEffectiveScale())
    local left, right, top, bottom = ns.Safe(bar:GetLeft()), ns.Safe(bar:GetRight()), ns.Safe(bar:GetTop()), ns.Safe(bar:GetBottom())
    local wide, high = ns.Safe(UIParent:GetRight()), ns.Safe(UIParent:GetTop())
    if not (own and screen and screen > 0 and left and right and top and bottom and wide and high) then return false end
    local k = own / screen
    return left * k >= -0.5 and bottom * k >= -0.5 and right * k <= wide + 0.5 and top * k <= high + 0.5
end

-- Bars laid on their own frame in this pass (rowOf's own) off the clamp, any other of ours back on it. Off the screen
-- without it (a layout made for a larger screen), the clamp does real work and stays.
local function FreeClamps()
    for bar, how in pairs(freed) do
        local hung = B.rowOf[bar]
        -- A piece let off by B.FreePiece is that call's to put back.
        if how ~= "piece" and not (hung and hung.own) then
            SetClamp(bar, true)
            freed[bar] = nil
        end
    end
    for bar, hung in pairs(B.rowOf) do
        if hung.own and bar.SetClampedToScreen and bar.IsClampedToScreen then
            SetClamp(bar, false)
            local stands = OnScreen(bar)
            if not stands then SetClamp(bar, true) end
            freed[bar] = stands or nil
        end
    end
end

-- A placed piece whose row hangs from the game's own corner (the bags, BandBags.lua): off the clamp while it stands on
-- the screen, back on it when no longer wanted; edit mode's open puts every freed frame back (B.RehookPieces).
function B.FreePiece(piece, want)
    if InCombatLockdown() or not (piece.SetClampedToScreen and piece.IsClampedToScreen) then return end
    if want and not EditModeLive() then
        SetClamp(piece, false)
        local stands = OnScreen(piece)
        if not stands then SetClamp(piece, true) end
        freed[piece] = stands and "piece" or nil
    elseif freed[piece] then
        SetClamp(piece, true)
        freed[piece] = nil
    end
end

-- End of a band pass, outside edit mode: each such piece onto the screen. With the bars taken by another addon the pass
-- laid nothing and moves nothing: the band's stand-down puts every snap back (B.RehookPieces).
function B.UnhookPieces()
    if InCombatLockdown() or EditModeLive() or ns.BarsTaken() then return end
    local mgr = EditModeManagerFrame
    BandPlacedBars()
    wipe(seen)
    for _, piece in ipairs(mgr and mgr.registeredSystemFrames or NONE) do Unhook(piece) end
    FreeClamps()
end

-- Edit mode open and the band off: back on their snaps, so drags and snaps work as the game's, each bar on its clamp.
function B.RehookPieces()
    if InCombatLockdown() then return end
    for bar in pairs(freed) do
        SetClamp(bar, true)
        freed[bar] = nil
    end
    for piece in pairs(unhooked) do
        local info = piece.systemInfo and piece.systemInfo.anchorInfo
        local target = info and type(info.relativeTo) == "string" and _G[info.relativeTo]
        if target then Hook(piece, info, target) end
        unhooked[piece] = nil
    end
end
