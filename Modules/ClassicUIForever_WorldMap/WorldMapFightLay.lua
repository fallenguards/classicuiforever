local _, ns = ...

-- The classic map's lay in a fight, from our code (Map/WorldMapClassic.lua LAY, the snippet, out of one): the map is no
-- protected frame, so its size and anchors take; its refit then runs as ours until the game's own next. t: Target().
-- And the fade of what lies outside the header style's art while a lay waits for the fight's end.

function ns.LayMapInFight(t)
    local map = WorldMapFrame
    local canvas, pane = map.ScrollContainer, map.QuestLog
    if t.w then map:SetSize(t.w, t.h) end
    if not t.boxHeld then
        canvas:SetScale(t.k or 1)
        canvas:ClearAllPoints()
        canvas:SetPoint("TOPLEFT", map, "TOPLEFT", t.l, t.t)
        canvas:SetPoint("BOTTOMRIGHT", map, t.rp, t.r, t.b)
    end
    if pane then
        pane:ClearAllPoints()
        pane:SetPoint(t.qp, map, t.qp, t.qx1, t.qy1)
        pane:SetPoint("BOTTOMRIGHT", map, t.qr, t.qx2, t.qy2)
    end
    -- On their one anchor (the game's own), or a second one sets their height in place of ours.
    local details = pane and pane.DetailsFrame
    if details then
        ns.SetPointOnce(details, "TOPRIGHT", details:GetParent(), "TOPRIGHT", 0, t.dy)
        details:SetHeight(t.dh)
    end
    local text = details and details.ScrollFrame
    if text then
        ns.SetPointOnce(text, "TOPLEFT", details, "TOPLEFT", t.dtx, t.dty)
        text:SetHeight(t.dth)
    end
end

-- The map picture has a place on screen. Another map addon that moves the window as it is sized leaves it with none, its
-- box, scale and scroll all right: the map is blank. A read of it in that same size change keeps it; one after does not.
function ns.MapPicturePlaced()
    local picture = WorldMapFrame.ScrollContainer.Child
    return not picture or picture:GetLeft() ~= nil
end

-- Hooked at the first world entry, so that it runs after the other addon's own hook on the size.
local sizeHooked
ns.EventFrame({ "PLAYER_ENTERING_WORLD" }, function()
    if sizeHooked or not (WorldMapFrame and WorldMapFrame.ScrollContainer) then return end
    sizeHooked = true
    WorldMapFrame:HookScript("OnSizeChanged", function() ns.MapPicturePlaced() end)
end)

-- Opened in a fight, the game sizes the frame its own way (702 x 534) and Era's size waits for the fight's end: what
-- of the frame's own lies outside Era's art (its border, portrait ring, buttons placed for its size) fades till then.
local SLACK = 2
local faded = {}     -- client piece -> its alpha before
local fadedFor       -- the frame and art sizes the fade was worked out for
local keep = setmetatable({}, { __mode = "k" })   -- whole trees that stay: ours, the picture, the pane, the X
local rect = {}

local function Bounds(region)
    local l, t, r, b = region:GetLeft(), region:GetTop(), region:GetRight(), region:GetBottom()
    if not l or ns.AnySecret(l, t, r, b) then return nil end
    return l, t, r, b
end

local function Inside(region)
    local l, t, r, b = Bounds(region)
    return not l or (l >= rect[1] - SLACK and r <= rect[3] + SLACK and t <= rect[2] + SLACK and b >= rect[4] - SLACK)
end

local function Overlaps(region)
    local l, t, r, b = Bounds(region)
    return not l or (l < rect[3] and r > rect[1] and t > rect[4] and b < rect[2])
end

local function FadeOut(piece)
    if faded[piece] == nil then faded[piece] = piece:GetAlpha() end
    piece:SetAlpha(0)
end

-- Faded is not gone: the frame's own body past the art, and its pieces there, still took the clicks meant for the world.
-- Each mouse area is cut to the art (a child's does not follow its parent's); not a resize, so no refit runs as ours.
local clipped = {}   -- frame -> its hit insets before
local function ClipMouse(frame)
    if clipped[frame] or not frame:IsMouseEnabled() or frame:IsProtected() then return end
    local l, t, r, b = Bounds(frame)
    if not l then return end
    clipped[frame] = { frame:GetHitRectInsets() }
    frame:SetHitRectInsets(math.max(0, rect[1] - l), math.max(0, r - rect[3]), math.max(0, t - rect[2]),
        math.max(0, rect[4] - b))
end

local FadeTree
local function FadeRegion(region)
    if region:IsShown() and not Inside(region) then FadeOut(region) end
end
local function FadeChild(child, depth)
    if keep[child] or not child:IsShown() or Inside(child) then return end
    ClipMouse(child)
    if Overlaps(child) then FadeTree(child, depth) else FadeOut(child) end
end
FadeTree = function(frame, depth)
    ns.EachRegion(frame, FadeRegion)
    if depth < 4 then ns.EachChild(frame, FadeChild, depth + 1) end
end

function ns.MapFadeOutside(map, a)
    local key = string.format("%.0fx%.0f/%.0f", map:GetWidth(), map:GetHeight(), a:GetWidth())
    if fadedFor == key then return end
    fadedFor = key
    rect[1], rect[2], rect[3], rect[4] = Bounds(a)
    if not rect[1] then return end
    local border = map.BorderFrame
    for _, piece in ipairs({ a, a.titleHost, map.ScrollContainer, map.QuestLog, border.CloseButton,
        border.MaximizeMinimizeFrame, map.BlackoutFrame }) do
        if piece then keep[piece] = true end
    end
    ns.MapLarge.Keep(keep)
    ns.MapOptions.Keep(keep, map)
    ns.MapCombined.Keep(keep)
    ClipMouse(map)
    FadeTree(map, 0)
end

function ns.MapUnfade()
    fadedFor = nil
    for piece, alpha in pairs(faded) do piece:SetAlpha(alpha) end
    wipe(faded)
    for frame, insets in pairs(clipped) do
        if not frame:IsProtected() then frame:SetHitRectInsets(insets[1], insets[2], insets[3], insets[4]) end
    end
    wipe(clipped)
end
