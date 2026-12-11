local _, ns = ...
local L = ns.L
local B = ns.band

-- Bag row: on the band's bag part, off it on the client's bags piece, or in one-bar mode's corner;
-- plus our panel under edit mode's Bags dialog.

local BAND_H, CORNER_X = B.BAND_H, B.CORNER_X
local BAG_BUTTONS, PIECES = B.BAG_BUTTONS, B.PIECES
-- Buttons sit centred on the sheet's sockets (B.Bag: size, gap, backpack corner).
local KEYRING_W, KEYRING_H = 18, 39
local TIGHT_GAP = 2   -- bags close together: a hair apart, as the game's own row
B.KEYRING_W, B.KEYRING_H = KEYRING_W, KEYRING_H
-- Round reagent bag (reagentBagSlot off): a small button at the top corner between key ring and last bag. On, it takes a
-- full slot left of the last bag (the band's extra socket) and the key ring moves out past it.
local REAGENT_SIZE = 17
local BandNow, Seat, OneBar, MicroOut = B.BandNow, B.Seat, B.OneBar, B.MicroOut
local CurrentPlan, ButtonLevel = B.CurrentPlan, B.ButtonLevel
local Dress, FadeTextures = ns.Dress, ns.FadeTextures

-- The bag part from its post as a floor (with the reagent slot: head, the extra socket, the rest).
local FLOOR_TEX = { tint = ns.BRONZE_SOFT }

-- The client's bag bar draws art behind the slots that shows round the key ring; fade it except on the bag buttons.
local function KeepsBag(child) return child.GetBagID or child.GetID end
local BAGS_BAR_ART = { children = true, skipChild = KeepsBag }

-- Lay a client edit mode piece over a band rectangle given in band pixels; the piece's own scale reads the offsets.
function ns.OverlayOnBand(frame, point, bandPoint, x, y, w, h, relativeTo)
    local art = B.art
    if not frame or not art then return end
    local fs = frame:GetEffectiveScale() / art:GetEffectiveScale()
    if not fs or fs <= 0 then fs = 1 end
    ns.SetPointOnce(frame, point, relativeTo or art, bandPoint, x / fs, y / fs)
    frame:SetSize(w / fs, h / fs)
end

-- Off the band the row carries a floor of band art from the bags' post (the key ring stays in the section); with the
-- reagent slot: head, extra socket, rest. turn, as edit mode turns the row: "cw" a column up (backpack at its foot),
-- "ccw" down, "mirror" a row growing right, nil as drawn. x runs along the strip from its far end.
local function FloorRun(floor, tex, x, width, u0, u1, turn)
    local sheet = PIECES[B.Bag().sheet]
    Dress(tex, sheet.key, FLOOR_TEX)
    local l, r, t, b = u0 / 256, u1 / 256, sheet.band[1], sheet.band[2]
    if turn == "cw" then
        ns.SetPointOnce(tex, "TOPLEFT", floor, "TOPLEFT", 0, -x)
        tex:SetSize(BAND_H, width)
        tex:SetTexCoord(l, b, r, b, l, t, r, t)
    elseif turn == "ccw" then
        ns.SetPointOnce(tex, "BOTTOMLEFT", floor, "BOTTOMLEFT", 0, x)
        tex:SetSize(BAND_H, width)
        tex:SetTexCoord(r, t, l, t, r, b, l, b)
    elseif turn == "mirror" then
        ns.SetPointOnce(tex, "TOPRIGHT", floor, "TOPRIGHT", -x, 0)
        tex:SetSize(width, BAND_H)
        tex:SetTexCoord(r, l, t, b)
    else
        ns.SetPointOnce(tex, "TOPLEFT", floor, "TOPLEFT", x, 0)
        tex:SetSize(width, BAND_H)
        tex:SetTexCoord(l, r, t, b)
    end
    tex:Show()
end

-- bare (Hide Bar Art): laid, its textures hidden, so what rides its far end stands where it would with the art.
local function LayFloor(art, floating, bare, buttonScale, level, backpack, turn)
    local floor = art.bagFloor
    if not floating then
        if floor then floor:Hide() end
        return
    end
    if not floor then
        floor = CreateFrame("Frame", nil, art)
        floor.tex = floor:CreateTexture(nil, "BACKGROUND")
        floor.units = { floor:CreateTexture(nil, "BACKGROUND"), floor:CreateTexture(nil, "BACKGROUND") }
        floor.rest = floor:CreateTexture(nil, "BACKGROUND")
        art.bagFloor = floor
    end
    local bag = B.Bag()
    local long = B.BagPart() - bag.trim
    if turn == "cw" or turn == "ccw" then floor:SetSize(BAND_H, long) else floor:SetSize(long, BAND_H) end
    local u0, s0, s1 = 256 - bag.part + bag.trim, bag.socketU0, bag.socketU1
    local head, unit = s0 - u0, s1 - s0
    local extra = B.BagExtraCells()
    if B.BagsFolded() then
        -- Backpack only: the head, the reagent bag's cell while it stays, then from four cells on (the backpack's cell
        -- and the end).
        local tail, at, last = s0 + 4 * bag.socket, head, floor.units[1]
        FloorRun(floor, floor.tex, 0, head, u0, s0, turn)
        if extra > 0 then
            FloorRun(floor, floor.units[1], head, unit, s0, s1, turn)
            at, last = head + unit, floor.units[2]
        else
            floor.units[2]:Hide()
        end
        FloorRun(floor, last, at, 256 - tail, tail, 256, turn)
        floor.rest:Hide()
    elseif extra > 0 then
        FloorRun(floor, floor.tex, 0, head, u0, s0, turn)
        for i, tex in ipairs(floor.units) do
            if i <= extra then FloorRun(floor, tex, head + (i - 1) * unit, unit, s0, s1, turn) else tex:Hide() end
        end
        FloorRun(floor, floor.rest, head + extra * unit, 256 - s0, s0, 256, turn)
    else
        FloorRun(floor, floor.tex, 0, 256 - u0, u0, 256, turn)
        for _, tex in ipairs(floor.units) do tex:Hide() end
        floor.rest:Hide()
    end
    floor:SetScale(buttonScale)
    floor:SetFrameLevel(math.max(0, level - 1))
    -- The backpack keeps its spot on the strip: its corner by the strip's backpack end, turned with it.
    if turn == "cw" then
        ns.SetPointOnce(floor, "BOTTOMLEFT", backpack, "BOTTOMLEFT", -bag.y, bag.x)
    elseif turn == "ccw" then
        ns.SetPointOnce(floor, "TOPRIGHT", backpack, "TOPRIGHT", bag.y, -bag.x)
    elseif turn == "mirror" then
        ns.SetPointOnce(floor, "BOTTOMLEFT", backpack, "BOTTOMLEFT", bag.x, -bag.y)
    else
        ns.SetPointOnce(floor, "BOTTOMRIGHT", backpack, "BOTTOMRIGHT", -bag.x, -bag.y)
    end
    if bare then
        floor.tex:Hide()
        floor.units[1]:Hide()
        floor.units[2]:Hide()
        floor.rest:Hide()
    end
    floor:Show()
end

-- The frame's own alpha: the item button's SetAlpha fans out to its icon and ring (and left them at 0 for good, the
-- compare reading the frame); seen, those regions are lit again through it.
local function ReagentSeen(reagent, seen)
    if seen then reagent:SetAlpha(1) end
    ns.FadeTo(reagent, seen and 1 or 0, true, true)
    if reagent:IsMouseEnabled() ~= seen then reagent:EnableMouse(seen) end
end
B.ReagentSeen = ReagentSeen

-- Reagent bag on hover: the round button shows while the mouse is over the row (its own spot included, so its
-- click still works unseen). Enter and leave hooks on the row's buttons, set once; leave is judged a frame later.
local hoverHooked = false
local function RowButtons()
    local list = {}
    for _, name in ipairs(BAG_BUTTONS) do list[#list + 1] = _G[name] end
    list[#list + 1] = KeyRingButton
    list[#list + 1] = CharacterReagentBag0Slot
    return list
end
-- The band's own piece: off the band (classic bar off, or another addon's bars) the row's pick hands it back.
local function HoverWanted()
    return B.active and ns.db ~= nil and ns.db.reagentBagHover == true and KeyRingButton ~= nil and not B.ReagentSlot()
end
-- now: a lay (any option turned) lands at once; only the mouse coming and going fades.
local function HoverCheck(now)
    local reagent = CharacterReagentBag0Slot
    if not reagent or not HoverWanted() then return end
    local over = false
    for _, button in ipairs(RowButtons()) do
        if button and button:IsVisible() and button:IsMouseOver() then over = true break end
    end
    -- Not on a hidden, folded or faded row (BandBagsShow), where it takes no mouse either.
    local may = B.ReagentMayLight()
    local lit = over and may
    if lit then reagent:SetAlpha(1) end
    ns.FadeTo(reagent, lit and 1 or 0, true, now)
    if reagent:IsMouseEnabled() ~= may then reagent:EnableMouse(may) end
end
-- The pick's painter (BandBagsShow) leaves the round reagent bag to this hover while it is wanted.
B.ReagentHoverWanted, B.ReagentHoverCheck = HoverWanted, HoverCheck

local function HookHover()
    if hoverHooked then return end
    hoverHooked = true
    for _, button in ipairs(RowButtons()) do
        if button then
            ns.HookScriptOnce(button, "OnEnter", function() HoverCheck() end)
            ns.HookScriptOnce(button, "OnLeave", function() ns.Sched.NextFrame("bags.hover", HoverCheck) end)
        end
    end
end

-- Edit mode's Orientation and Direction for the bags, as the client's bags bar lays them (BagsBar.lua): the backpack at
-- the end the row grows away from, each bag chained on the one before. { point, relativePoint, x, y } per step.
local GROW = {
    left = { "RIGHT", "LEFT", -1, 0 }, right = { "LEFT", "RIGHT", 1, 0, turn = "mirror" },
    up = { "BOTTOM", "TOP", 0, 1, turn = "cw" }, down = { "TOP", "BOTTOM", 0, -1, turn = "ccw" },
}
local function Grow()
    local bar, dirs = BagsBar, Enum and Enum.BagsDirection
    if not (bar and dirs) then return GROW.left end
    if bar.isHorizontal ~= false then return bar.direction == dirs.Right and GROW.right or GROW.left end
    return bar.direction == dirs.Down and GROW.down or GROW.up
end

-- Turned (any way but the classic row growing left), the row cannot sit in the band's sockets: it stands as a moved row
-- does, its floor turned with it (ClassicBar ReadShape).
function B.BagsTurned() return Grow() ~= GROW.left end

-- A column of bags (edit mode's Vertical): its floor's turn, else nil.
function B.BagsColumn()
    local turn = Grow().turn
    return (turn == "cw" or turn == "ccw") and turn or nil
end

-- The row's far end, for the key ring to ride on (BandSection): the frame, the key ring home's point, the frame's
-- point, the row's scale and an x offset; nil with no row. On a column it lies flat; on a row it stands upright, its
-- own end post under the floor's (as the band draws the section before the bags).
local SECTION_POST = 7
function B.BagsFarEnd()
    local art = B.art
    if not art then return nil end
    local turn = Grow().turn
    local floor, last = art.bagFloor, art.bagsLast
    -- With the bag art hidden the floor is a bare frame as wide as the socket run, wider than a close row: the last bag.
    local onFloor = floor and floor:IsShown() and ns.db.hideBagsArt ~= true
    if not onFloor and not (last and last:IsShown()) then return nil end
    if turn == "cw" or turn == "ccw" then
        local up = turn == "cw"
        if onFloor then
            return floor, up and "BOTTOMLEFT" or "TOPLEFT", up and "TOPLEFT" or "BOTTOMLEFT", floor:GetScale(), 0
        end
        return last, up and "BOTTOM" or "TOP", up and "TOP" or "BOTTOM", last:GetScale(), 0
    end
    local right = turn == "mirror"
    if onFloor then
        return floor, right and "BOTTOMLEFT" or "BOTTOMRIGHT", right and "BOTTOMRIGHT" or "BOTTOMLEFT", floor:GetScale(),
            right and -SECTION_POST or SECTION_POST
    end
    return last, right and "LEFT" or "RIGHT", right and "RIGHT" or "LEFT", last:GetScale(), right and TIGHT_GAP or -TIGHT_GAP
end

-- One more piece on the row, a step on from prev; step is the overlap between sockets (negative: a gap).
local function Chain(button, prev, grow, step)
    button:SetPoint(grow[1], prev, grow[2], -grow[3] * step, -grow[4] * step)
end

-- Button scale: on the band socket size, off it (moved, or one-bar corner) edit mode's Size with the band scale divided
-- out. The player's Size counts on the band too; snapping back resets it: the size worn when last snapped counts as
-- socket size (no layout write), a Size picked later is theirs.
local function ButtonScale(piece, out)
    if not piece then return 1 end
    if out or OneBar() then return (piece:GetScale() or 1) / BandNow() end
    local scale = piece:GetScale() or 1
    local snap = ns.db and ns.db.bagsSnapScale or 0
    if snap > 0 and ns.Near(scale, snap, 0.001) then return 1 end
    return scale
end

-- After the row: the section, the client's own pieces faded, the pick applied (BandBagsShow).
local function AfterRow(level)
    B.LaySection(level)
    if BagBarExpandToggle then BagBarExpandToggle:Hide() end
    if BagsBar then FadeTextures(BagsBar, 0, BAGS_BAR_ART) end
    B.BagDividers(0)
    B.MainBarDividers(0)
    B.ApplyBagsMode()
end

-- A fold changes a moved row's width: the piece is hung again by its backpack end before it is sized, so the bags come
-- and go beside a backpack that stays where it is (edit mode's own anchor is kept for the hand-back).
local END_CORNER = { cw = "BOTTOMLEFT", ccw = "TOPLEFT", mirror = "BOTTOMLEFT" }
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.5 end

-- Bags moved before the update (ns.KeepBagsSpot) are drawn the old way while edit mode's record of their spot in the
-- active layout is the one first seen after it: a drop or an arrow nudge changes the record, a revert brings it back.
local function KeptOldSpot()
    local kept = ns.db.bagsOldSpot
    if type(kept) ~= "table" then return false end
    local layout = ns.ActiveLayoutInfo()
    local want = Enum and Enum.EditModeSystem and Enum.EditModeSystem.Bags
    local info
    for _, sys in ipairs(type(layout) == "table" and type(layout.systems) == "table" and layout.systems or {}) do
        if sys.system == want then info = sys.anchorInfo end
    end
    -- Layouts not loaded yet: drawn as before the update, nothing recorded.
    if type(info) ~= "table" then return true end
    local character = Enum.EditModeLayoutType and layout.layoutType == Enum.EditModeLayoutType.Character
    local key = (character and UnitGUID("player") or "account") .. ":" .. tostring(layout.layoutName)
    local spot = string.format("%s %s %s %.1f %.1f", tostring(info.point), tostring(info.relativeTo),
        tostring(info.relativePoint), tonumber(info.offsetX) or 0, tonumber(info.offsetY) or 0)
    if kept[key] == nil then kept[key] = spot end
    if kept[key] == spot then return true end
    -- Moved, and edit mode shut on the new spot (saved): the fix for this layout for good.
    if kept[key] ~= false and not ns.EditMode.Live() then kept[key] = false end
    return false
end

-- Where a point stands in a box, as shares of its width and height.
local POINT_X = { TOPLEFT = 0, LEFT = 0, BOTTOMLEFT = 0, TOP = 0.5, CENTER = 0.5, BOTTOM = 0.5, TOPRIGHT = 1, RIGHT = 1,
    BOTTOMRIGHT = 1 }
local POINT_Y = { BOTTOMLEFT = 0, BOTTOM = 0, BOTTOMRIGHT = 0, LEFT = 0.5, CENTER = 0.5, RIGHT = 0.5, TOPLEFT = 1, TOP = 1,
    TOPRIGHT = 1 }

-- The point the game itself holds a placed piece by (its edit mode anchor), while the piece hangs by that one point.
local function GameCorner(piece)
    local info = piece.systemInfo and piece.systemInfo.anchorInfo
    if not info or piece:GetNumPoints() ~= 1 then return nil end
    local point = piece:GetPoint(1)
    if point and point == info.point and POINT_X[point] then return point end
end

-- From that corner to the row's own point, in a box of our size: the game's larger box, laid again from the same
-- corner in a fight, leaves the row where it stands (hung by its own point it went 2 right and 3 down till the fight's end).
local function FromCorner(corner, point, boxW, boxH)
    return (POINT_X[point] - POINT_X[corner]) * boxW, (POINT_Y[point] - POINT_Y[corner]) * boxH
end

-- The row's first button: on a placed piece by the game's corner (or its own point), else on the band.
local function HangFirst(button, grow, home, piece, corner, onBand, homePoint, x, y, boxW, boxH)
    if home == piece and corner then
        button:SetPoint(grow[1], piece, corner, FromCorner(corner, grow[1], boxW, boxH))
    elseif home == piece then
        button:SetPoint(grow[1], piece, grow[1], 0, 0)
    elseif onBand then
        button:SetPoint(grow[1], home, homePoint, x, y)
    else
        button:SetPoint("BOTTOMRIGHT", home, homePoint, x, y)
    end
end

local function HoldBackpackEnd(piece, grow, boxW, boxH, fullW, fullH)
    if piece.isDragging then return end
    local w, h = piece:GetSize()
    if Near(w, boxW) and Near(h, boxH) then return end
    -- Edit mode keeps the spot at the unfolded row's size and lays the piece again at the game's own, larger: back to
    -- ours around its anchor first, or the game's size held by its corner put the bags 21 right and 6 down.
    if not KeptOldSpot() then
        if not (Near(w, fullW) and Near(h, fullH)) then piece:SetSize(fullW, fullH) end
        if Near(fullW, boxW) and Near(fullH, boxH) then return end
    end
    local corner = END_CORNER[grow.turn or ""] or "BOTTOMRIGHT"
    local x = corner == "BOTTOMRIGHT" and piece:GetRight() or piece:GetLeft()
    local y = corner == "TOPLEFT" and piece:GetTop() or piece:GetBottom()
    if not (x and y) then return end
    B.Remember(piece, true)
    ns.SetPointIf(piece, corner, UIParent, "BOTTOMLEFT", x, y)
end

-- One bar: on the micro group box while it stands in the corner (flush with no bag art, 6 up with it), else on the floor.
local function CornerHome(art, buttonScale)
    local micro = not MicroOut() and art.microHome
    if not micro then return art.sideAnchor, "BOTTOMRIGHT", CORNER_X - 4 * buttonScale, 6 * buttonScale end
    local bare = ns.db.hideBagsArt == true
    return micro, "TOPRIGHT", bare and 0 or -4 * buttonScale, bare and 0 or 6 * buttonScale
end

function B.LayoutBags()
    local backpack = MainMenuBarBackpackButton
    -- Taken by another addon since our last full pass: its bag buttons stay on its bar.
    if not backpack or ns.BarsTaken() then return end
    local grow = Grow()
    local vertical = grow[4] ~= 0
    local art, shape = B.art, B.shape
    local piece = BagsBar
    local out = piece and not shape.bags
    local bag = B.Bag()
    local size, gap = bag.size, bag.gap
    if (out or OneBar()) and B.BagsTight() then gap = -TIGHT_GAP end
    local lift = (KEYRING_H - size) / 2
    local home, homePoint, homeY = art, "BOTTOMRIGHT", bag.y
    local homeX, onBand
    -- Backpack only (BandBagsShow): the bags fold away, the backpack and the reagent bag left (#195).
    local folded = B.BagsFolded()
    local square = B.ReagentSlot()
    local rowW = folded and size or size + 4 * (size - gap)
    if square then rowW = rowW + size - gap end
    -- The piece's box: a column swaps its sides, as the client's does.
    local boxW, boxH = rowW, KEYRING_H
    if vertical then boxW, boxH = KEYRING_H, rowW end
    -- Edit mode shows the row unfolded (BandBagsShow): the box it keeps a moved piece's spot at.
    local fullRow = size + 4 * (size - gap) + (square and size - gap or 0)
    local fullW, fullH = fullRow, KEYRING_H
    if vertical then fullW, fullH = KEYRING_H, fullRow end
    local buttonScale = ButtonScale(piece, out)
    -- The client's piece is protected in a fight (its buttons are): left as it stands, hung and sized again after.
    local locked = InCombatLockdown()
    if out then
        home, homeX, homeY = piece, 0, lift
        if not locked then HoldBackpackEnd(piece, grow, boxW, boxH, fullW, fullH) end
    else
        local relativeTo
        if OneBar() then
            relativeTo, homePoint, homeX, homeY = CornerHome(art, buttonScale)
        else
            -- By the plan: the bags are not always last on the band.
            homePoint, homeX = "BOTTOMLEFT", (CurrentPlan().bagsEnd or CurrentPlan().width) + bag.x
        end
        -- The row hangs from the client's bags piece, laid over it first, so edit mode's box sits on the bags
        -- and a drag carries them. A piece mid-drag stays in the player's hand.
        if piece and locked and not piece.isDragging and grow == GROW.left then
            -- In a fight the client may lay its piece again (a level-up's edit mode pass puts it by the micro menu) and
            -- only it may move it: the row hangs from the band where the piece's end stands, back on it after the fight.
            home, onBand = relativeTo or art, true
            homeY = homeY - lift * buttonScale + boxH * buttonScale / 2
        elseif piece then
            if not piece.isDragging and not locked then
                -- Its own anchor kept: the hand-back puts it back without running edit mode's anchor pass.
                B.Remember(piece, true)
                ns.OverlayOnBand(piece, "BOTTOMRIGHT", homePoint, homeX, homeY - lift * buttonScale, boxW * buttonScale, boxH * buttonScale, relativeTo)
            end
            home, homePoint, homeX, homeY = piece, "BOTTOMRIGHT", 0, lift
        elseif relativeTo then
            home = relativeTo
        end
    end
    -- A placed piece on the game's own anchor: the row hangs from that corner (GameCorner).
    local corner = out and home == piece and GameCorner(piece) or nil
    local level = ButtonLevel()
    local prev
    local rowShown = B.BagsMode() ~= "hidden"
    -- Backpack at the piece's end the row grows from (the classic row: its right end), four bags a socket apart, then
    -- the key ring hole; folded, the backpack alone.
    for _, name in ipairs(BAG_BUTTONS) do
        local button = _G[name]
        if button and folded and name ~= "MainMenuBarBackpackButton" then
            ns.SetShownIf(button, false)
        elseif button then
            Seat(button, buttonScale, size, size, level)
            if prev then
                Chain(button, prev, grow, gap)
            else
                HangFirst(button, grow, home, piece, corner, onBand, homePoint, homeX / buttonScale, homeY / buttonScale, boxW, boxH)
            end
            ns.SkinBagButton(button, size, name == "MainMenuBarBackpackButton")
            ns.SetShownIf(button, rowShown)
            prev = button
        end
    end
    local lastBag = prev
    if square then
        local reagent = CharacterReagentBag0Slot
        Seat(reagent, buttonScale, size, size, level)
        Chain(reagent, prev, grow, gap)
        ns.UnskinKeyRing(reagent)
        ns.SkinBagButton(reagent, size, false, false)
        ReagentSeen(reagent, true)
        prev = reagent
    end
    if B.ReagentHidden() then ReagentSeen(CharacterReagentBag0Slot, false) end
    if not square and KeyRingButton and CharacterReagentBag0Slot then
        -- Both (Forever): the reagent bag is the small round one, centred level with the bags between key ring and last bag.
        local reagent = CharacterReagentBag0Slot
        Seat(reagent, buttonScale, REAGENT_SIZE, REAGENT_SIZE, level + 2)
        reagent:SetPoint("CENTER", lastBag, grow[2], 2 * grow[3], 2 * grow[4])
        ns.SkinBagButton(reagent, REAGENT_SIZE, false, true)
        if HoverWanted() then
            ReagentSeen(reagent, true)
            HookHover()
            HoverCheck(true)
        else
            ReagentSeen(reagent, true)
        end
    end
    art.bagsLast = prev
    -- Once moved, the piece is only sized to its row.
    if piece and out and not locked then piece:SetSize(boxW, boxH) end
    -- Hung by the game's corner it needs no screen clamp: the game's larger box, clamped, was shoved back with the row.
    if piece and not locked and B.FreePiece then B.FreePiece(piece, corner ~= nil) end
    if piece and locked then
        ns.WhenCalm("band.bagsPiece", function() if B.active and B.RowsBack then B.RowsBack() end end)
    end
    -- The floor: a strip of the band from the backpack, turned with the row.
    LayFloor(art, out or OneBar(), ns.db.hideBagsArt == true, buttonScale, level, backpack, grow.turn)
    AfterRow(level)
end

-- The client's dividers between a bar's buttons (pooled frames on it): faded, 1 gives them back.
local DIVIDER_POOLS = { "HorizontalDividersPool", "VerticalDividersPool" }
local function Dividers(bar, alpha)
    for _, key in ipairs(DIVIDER_POOLS) do
        local pool = bar and bar[key]
        if pool and pool.EnumerateActive then
            for divider in pool:EnumerateActive() do ns.SetAlphaIf(divider, alpha) end
        end
    end
end

-- Beside our bag row.
function B.BagDividers(alpha) Dividers(BagsBar, alpha) end

-- Between the main bar's buttons: a spell drag shows every slot and the client lays them there, lifted over our art
-- (Era has none). Faded every frame of a drag, the new ones included, and at each layout.
function B.MainBarDividers(alpha) Dividers(MainActionBar, alpha) end

local dragDividers = ns.Sched.Job({ name = "bar.dragDividers", every = 0, awake = false, fn = function()
    if B.active then B.MainBarDividers(0) end
end })
local function DragDividersDone()
    if B.active then B.MainBarDividers(0) end
    dragDividers:Sleep()
end
-- The client lays them again whenever bar 1's buttons change their action (a page swap for Stealth or a form, a slot
-- filled or emptied, an override bar), new ones at full alpha (#143). Its handlers run first on the same event: faded
-- at once, before the frame is drawn, then on the next two frames for a swap that lands later.
local function FadeAgain()
    if B.active then B.MainBarDividers(0) end
end
local function FadeAgainAfter()
    FadeAgain()
    ns.Sched.NextFrame("bar.dividersAfter", FadeAgain)
end
-- The mouse entering a bar 1 button forces its action update (ActionButton.lua OnEnter, for the new action glow), which
-- lays them again with no event: faded right after, before the frame draws.
local function HookButtonEnter()
    local buttons = MainActionBar and MainActionBar.actionButtons
    if type(buttons) ~= "table" then return end
    for _, button in pairs(buttons) do ns.HookScriptOnce(button, "OnEnter", FadeAgain, "dividers") end
end
ns.EventFrame({ "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "ACTIONBAR_SLOT_CHANGED", "UPDATE_SHAPESHIFT_FORM",
    "UPDATE_OVERRIDE_ACTIONBAR", "PLAYER_ENTERING_WORLD" }, function()
    HookButtonEnter()
    if not B.active then return end
    B.MainBarDividers(0)
    ns.Sched.NextFrame("bar.dividersNext", FadeAgainAfter)
end)

ns.EventFrame({ "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID" }, function(_, event)
    if not B.active then return end
    B.MainBarDividers(0)
    if event == "ACTIONBAR_SHOWGRID" then
        dragDividers:Wake()
    else
        -- The client lays them once more as the grid goes.
        ns.Sched.NextFrame("bar.dragDividers", DragDividersDone)
    end
end)



local function FollowClick(self)
    ns.db.bagWindowsFollow = self:GetChecked() and true or false
end

-- The addon's own "opened bags above the bag buttons" and "one bag" toggles.
local function AboveClick(self)
    ns.db.bagsAboveRow = self:GetChecked() and true or false
    ns.ToggleChanged("bagsAboveRow")
end

local function WholeNumber(value) return tostring(math.floor(value + 0.5)) end

-- The one bag columns slider: its range, its write, and when it is live.
local function ColumnValues()
    local low, high = ns.ONE_BAG_COLUMNS_MIN or 4, ns.ONE_BAG_COLUMNS_MAX or 16
    return tonumber(ns.db.oneBagColumns) or low, low, high, high - low
end

local function OnColumns(value)
    if ns.SetOneBagColumns then ns.SetOneBagColumns(value) end
end

-- One Bag is the Bags module's: off, and its check and slider gray, while that module does not run.
local function OneBagOn() return ns.ModuleSetting("oneBag") == true end

-- Reset To Default Size (the client's dialog lacks it), beside Revert Changes: written as the interface reloads.
local function ResetBagsSize() ns.AskSizeReset("bagsSize", "bags") end

-- Our bag settings panel, hung under edit mode's Bags dialog while it is up: beside it, not in it
-- (the dialog would count a child into its size).
local function BagsExtra()
    local art = B.art
    local extra = art.bagsExtra
    if extra then return extra end
    extra = CreateFrame("Frame", "ForeverClassicUIBagsExtra", UIParent)
    extra:SetFrameStrata("DIALOG")
    extra:SetFrameLevel(200)
    extra:SetHeight(216)
    extra:Hide()
    art.bagsExtra = extra
    B.PanelBorder(extra)
    local check = B.DialogCheck(extra, extra, "TOPLEFT", 22, -14, L["BAR_OPENED_BAGS_TAKE_THIS_SIZE"], FollowClick)
    extra.check = check
    local above = B.DialogCheck(extra, check, "BOTTOMLEFT", 0, -2, L["BAR_OPENED_BAGS_ABOVE_THE_BAG"], AboveClick)
    extra.above = above
    local hideArt = B.DialogCheck(extra, above, "BOTTOMLEFT", 0, -2, HUD_EDIT_MODE_SETTING_ACTION_BAR_HIDE_BAR_ART or "Hide Bar Art",
        function(self)
            ns.MicroTouched()
            ns.db.hideBagsArt = self:GetChecked() and true or false
            ns.ToggleChanged("hideBagsArt")
        end)
    extra.art = hideArt
    local one = B.DialogCheck(extra, hideArt, "BOTTOMLEFT", 0, -2, L["BAR_ONE_BAG_ALL_BAGS_OPEN"], function(self)
        ns.db.oneBag = self:GetChecked() and true or false
        ns.ToggleChanged("oneBag")
        if extra.InitColumns then extra.InitColumns() end
    end)
    extra.one = one
    -- One bag window's width in slots; only with One bag on.
    local colsLabel = extra:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
    colsLabel:SetPoint("TOPLEFT", one, "BOTTOMLEFT", 6, -10)
    colsLabel:SetText(L["BAR_ONE_BAG_COLUMNS"])
    extra.colsLabel = colsLabel
    local slider, formatters = B.StepperSlider(extra, 180, colsLabel, 10, WholeNumber)
    if slider then
        extra.slider = slider
        extra.InitColumns = B.GuardedSlider(slider, ColumnValues, OnColumns,
            { formatters = formatters, owner = extra, enabled = OneBagOn, label = colsLabel })
    end
    extra.resize = B.DialogFoot(extra, L["BAR_BAG_WINDOW_OPTIONS_APPLY_AND"], L["BAR_RESET_TO_DEFAULT_SIZE"], ResetBagsSize)
    return extra
end

function B.FollowBagsDialog(editing)
    local dialog = EditModeSystemSettingsDialog
    local up = editing and dialog and dialog:IsShown() and dialog.attachedToSystem == BagsBar
    local extra = B.art and B.art.bagsExtra
    if not up then
        if extra and extra:IsShown() then extra:Hide() end
        return
    end
    extra = BagsExtra()
    extra:ClearAllPoints()
    extra:SetPoint("TOPLEFT", dialog, "BOTTOMLEFT", 0, 6)
    extra:SetPoint("TOPRIGHT", dialog, "BOTTOMRIGHT", 0, 6)
    extra.check:SetChecked(ns.db.bagWindowsFollow and true or false)
    if extra.one then
        local live = not ns.ModuleKeyOff("oneBag")
        extra.one:SetChecked(OneBagOn())
        extra.one:SetEnabled(live)
        extra.one.label:SetFontObject(live and "GameFontHighlightMedium" or "GameFontDisableMed3")
    end
    if extra.above then extra.above:SetChecked(ns.db.bagsAboveRow == true) end
    if extra.art then extra.art:SetChecked(ns.db.hideBagsArt == true) end
    if extra.InitColumns then extra.InitColumns() end
    local revert = dialog.Buttons and dialog.Buttons.RevertChangesButton
    if revert and extra.resize then
        extra.resize:ClearAllPoints()
        extra.resize:SetPoint("LEFT", revert, "RIGHT", 6, 0)
        extra.resize:SetPoint("RIGHT", dialog.Buttons, "RIGHT", 0, 0)
        extra.resize:Show()
    elseif extra.resize then
        extra.resize:Hide()
    end
    extra:Show()
end
