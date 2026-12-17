local _, ns = ...

-- The bag windows as one window of ClassicUI Forever Windows: its frame is the bag window in use (the one bag, else the
-- backpack), so the box, lock, drag strip and grip are the window module's own on it. Placed, sized or dragged, the other
-- open bags stand from it at its size, away from the nearest screen corner; else the stack is the game's (BandWatch).

local B = ns.bags
local KEY = "bags"
-- The game's stack (UpdateContainerFrameAnchors): 8 up one window, 11 across a column, the first 10 in from the right bars.
local SPACING, COLUMN_GAP, FIRST_X = 8, 11, 10
local IDLE_EVERY = 0.1   -- the look while the stack is the game's; every frame while it is ours

-- The window the Bags entry stands for: the game's one bag while it uses one (its option, or a gamepad), else the backpack.
function ns.BagWindowFrame()
    local manager = ContainerFrameSettingsManager
    if manager and manager.IsUsingCombinedBags and manager:IsUsingCombinedBags() then return ContainerFrameCombinedBags end
    return _G.ContainerFrame1
end

-- Placed, sized or being dragged in ClassicUI Forever Windows, with the classic bags on.
function B.StackOwned()
    if not (ns.ModuleInForce and ns.ModuleInForce("bags")) then return false end
    local frame = ns.BagWindowFrame()
    if frame and ns.WindowMoving and ns.WindowMoving(frame) then return true end
    return ns.WindowPlaced(KEY) == true or (ns.WindowScale(KEY) or 1) ~= 1
end
ns.BagStackOwned = B.StackOwned

-- Each window's corner (UIParent units) from the start corner: up or down a column while it fits on the screen, then a
-- new column beside it; after a combined bag always a new column. sizes[i] = { w, h, combined }.
function B.StackSpots(sizes, x, y, up, left, screenH)
    local spots, colX, edge, colW = {}, x, y, 0
    for i, size in ipairs(sizes) do
        local at = edge
        if i > 1 then
            at = up and edge + SPACING or edge - SPACING
            local fits = up and at + size.h <= screenH or not up and at - size.h >= 0
            if sizes[i - 1].combined or not fits then
                colX = left and colX - colW - COLUMN_GAP or colX + colW + COLUMN_GAP
                at, colW = y, 0
            end
        end
        spots[i] = { colX, at }
        edge = up and at + size.h or at - size.h
        colW = math.max(colW, size.w)
    end
    return spots
end

local function Combined(frame) return frame.IsCombinedBagContainer ~= nil and frame:IsCombinedBagContainer() end

-- The game's open bag windows in its own order, read from its frames.
local function GameWindows()
    local list = {}
    for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
        if frame:IsShown() and not (ns.BagIsParked and ns.BagIsParked(frame)) then list[#list + 1] = frame end
    end
    return list
end

-- Every open window in stack order: the game's, then the bank bags'.
local function Windows()
    local list = GameWindows()
    for _, win in ipairs(B.BankBagOrder and B.BankBagOrder() or ns.EMPTY) do
        if win:IsShown() then list[#list + 1] = win end
    end
    return list
end

-- A window's edges on the screen (UIParent units): left, right, top, bottom.
local function Edges(frame)
    local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local l, r, t, b = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
    if not (l and r and t and b) then return nil end
    return l * k, r * k, t * k, b * k
end

local laid = false

-- The open bags from the first one at one size. The entry's window is the window module's to place and size; with it
-- shut, the first open one stands on the saved place at the saved size. The rest grow from its corner nearest the
-- screen's; set only on change.
function B.LayStack()
    local list = Windows()
    if #list == 0 then return false end
    local ui, first = UIParent:GetEffectiveScale(), list[1]
    local held = first == ns.BagWindowFrame()
    local scale = held and first:GetScale() or ns.WindowScale(KEY) or 1
    for i = held and 2 or 1, #list do ns.SetScaleIf(list[i], scale, 0.001) end
    local placed, px, py = ns.WindowPlaced(KEY)
    if placed and not held then
        local k = first:GetEffectiveScale() / ui
        if not ns.IsAt(first, "TOPLEFT", UIParent, "BOTTOMLEFT", px / k, py / k) then
            ns.SetPointOnce(first, "TOPLEFT", UIParent, "BOTTOMLEFT", px / k, py / k)
        end
    end
    laid = true
    local l, r, t, b = Edges(first)
    if not l or #list == 1 then return true end
    local w, h = UIParent:GetSize()
    local left, up = (l + r) / 2 > w / 2, (t + b) / 2 < h / 2
    local sizes = {}
    for i, frame in ipairs(list) do
        local k = frame:GetEffectiveScale() / ui
        sizes[i] = { w = frame:GetWidth() * k, h = frame:GetHeight() * k, combined = Combined(frame) }
    end
    local spots = B.StackSpots(sizes, left and r or l, up and b or t, up, left, h)
    local point = (up and "BOTTOM" or "TOP") .. (left and "RIGHT" or "LEFT")
    for i = 2, #list do
        local frame = list[i]
        local k = frame:GetEffectiveScale() / ui
        local x, y = spots[i][1] / k, spots[i][2] / k
        if not ns.IsAt(frame, point, UIParent, "BOTTOMLEFT", x, y) then
            ns.SetPointOnce(frame, point, UIParent, "BOTTOMLEFT", x, y)
        end
    end
    return true
end

-- The game's first bag spot from the screen's bottom right (its GetInitialContainerFrameOffsetX): in from the right bars,
-- further with its gamepad hints, and up.
local function FirstSpot()
    local bars = EditModeUtil and EditModeUtil.GetRightActionBarWidth and EditModeUtil:GetRightActionBarWidth() or 0
    local pad = InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled()
    return bars + (pad and 2 * FIRST_X or FIRST_X), CONTAINER_OFFSET_Y or 85
end

-- A bag window on the game's first spot at its own size, by the game's own anchor.
local function Home(frame)
    local x, y = FirstSpot()
    local s = frame:GetScale()
    ns.SetPointOnce(frame, "BOTTOMRIGHT", frame:GetParent(), "BOTTOMRIGHT", -x / s, y / s)
end

-- The game's stack again, by its own rule and anchors (UpdateContainerFrameAnchors), so its next pass and the band's
-- find what they left; the bank bags follow.
local function HandBack()
    laid = false
    local _, y = FirstSpot()
    local screenH = UIParent:GetHeight()
    local free, prev, head = screenH - y, nil, nil
    for i, frame in ipairs(GameWindows()) do
        ns.SetScaleIf(frame, 1, 0.001)
        if i == 1 then
            Home(frame)
            head = frame
        elseif free < frame:GetHeight() or Combined(prev) then
            free = screenH - y
            ns.SetPointOnce(frame, "BOTTOMRIGHT", head, "BOTTOMLEFT", -COLUMN_GAP, 0)
            head = frame
        else
            ns.SetPointOnce(frame, "BOTTOMRIGHT", prev, "TOPRIGHT", 0, SPACING)
        end
        prev, free = frame, free - frame:GetHeight()
    end
    if B.RestackBankBags then B.RestackBankBags() end
end

local function AnyOpen()
    for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
        if frame:IsShown() then return true end
    end
    for _, win in ipairs(B.BankBagOrder and B.BankBagOrder() or ns.EMPTY) do
        if win:IsShown() then return true end
    end
    return false
end

-- While a bag window is open: ours (placed, sized or dragged), the stack laid every frame; no longer ours, handed back at
-- once (a reset's click or the grip's asks no one); the game's, a look now and then for a drag starting.
local every
local job = ns.Sched.Job({ name = "bags.stack", every = 0, awake = false, fn = function(self)
    local ours = B.StackOwned()
    local open
    if ours then
        open = B.LayStack()
    else
        if laid then HandBack() end
        open = AnyOpen()
    end
    if not open then
        self:Sleep()
        return
    end
    local want = ours and 0 or IDLE_EVERY
    if every ~= want then
        every = want
        self:SetEvery(want)
    end
end })

-- A bag window opened or shut (the Bags module's one hook on the game's bag lay, BankBags.lua: ns.HookGlobal keeps one
-- hook a name), or edit mode's reset and size steps. The window in use may have changed: its lock and grip are made.
local madeFor
function B.WakeStack()
    local frame = ns.BagWindowFrame()
    if frame ~= madeFor then
        madeFor = frame
        ns.Sched.NextFrame("bags.windowParts", ns.PlaceSavedWindows)
    end
    job:Wake()
    job:Kick()
end

-- The box's top left while its bag window is shut and unplaced: where it last stood, else the game's first spot.
function ns.BagStackSpot(w, h)
    local frame = ns.BagWindowFrame()
    local l, t
    if frame then l, _, t = Edges(frame) end
    if l then return l, t end
    local x, y = FirstSpot()
    return UIParent:GetWidth() - x - w, y + h
end

-- A reset or a size step (ns.LayPiece). Unplaced, the bags stand on the game's spot again at once: all of them by its
-- rule with no size of ours, else the first at its size and the rest from it on the next pass.
function ns.LayBagStack(key)
    if key ~= KEY then return end
    if not ns.WindowPlaced(KEY) then
        local first = GameWindows()[1]
        if not B.StackOwned() then HandBack() elseif first then Home(first) end
    end
    B.WakeStack()
end

ns.EventFrame({ "PLAYER_ENTERING_WORLD" }, function() B.WakeStack() end)
