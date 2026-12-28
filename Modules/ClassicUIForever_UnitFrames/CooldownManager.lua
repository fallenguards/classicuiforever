local _, ns = ...

-- The game's cooldown manager in the 1.x look: its icons square in the action slot's border, its tracked bars as cast
-- bars (old border, UI-StatusBar fill, the old spark). Never write a field on an item or a viewer: their updates run
-- on secret cooldown values and an addon-set field taints the reads. What we make is kept here, by item.

local Dress, DressNew, IsSecret = ns.Dress, ns.DressNew, ns.IsSecret

-- Each viewer's icon size (CooldownViewer.xml); the tracked bars' icon is BAR_ICON.
local ICON = { EssentialCooldownViewer = 50, UtilityCooldownViewer = 30, BuffIconCooldownViewer = 40 }
local BAR_VIEWER, BAR_ICON = "BuffBarCooldownViewer", 30
local VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", BAR_VIEWER }

local FULL = { 0, 1, 0, 1 }
local OVERLAY_ATLAS = "ui-hud-cooldownmanager-iconoverlay"
-- The slot border is 64 round a 36 button and sits 1 low (ActionButtonTemplate): the same share of any icon.
local RING_OUT, RING_DROP = (64 - 36) / 2 / 36, 1 / 36
-- The client's mask shows its icon in 116 of its box's 128 (its sweep art's cut), which keeps neighbours apart: our
-- square icon stands in that same room, this share of the box in from each side.
local ROOM, ROOM_IN = 116 / 128, (128 - 116) / 2 / 128
-- A square sweep under the client's colours; its own is cut to the round corners.
local SWIPE, CLIENT_SWIPE = "Interface\\Buttons\\WHITE8X8", "Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe"

-- The 1.x cast bar: 195 x 13, its border 256 x 64 hung 28 over the top and 30.5 past each end, gold fill. The border
-- is cut in three so a bar of any width keeps the end pieces at their own size, only the rails between them stretched.
local BAR_H, CLIENT_BAR_H = 13, 19
local BORDER_PAST, BORDER_UP, BORDER_H, BORDER_END = (256 - 195) / 2, 28, 64, 64
local BORDER_LEFT = { coords = { 0, 0.25, 0, 1 }, w = BORDER_END, h = BORDER_H, layer = "OVERLAY", sublevel = -1, point = "TOPLEFT",
    x = -BORDER_PAST, y = BORDER_UP }
local BORDER_RIGHT = { coords = { 0.75, 1, 0, 1 }, w = BORDER_END, h = BORDER_H, layer = "OVERLAY", sublevel = -1, point = "TOPRIGHT",
    x = BORDER_PAST, y = BORDER_UP }
local BORDER_MID = { coords = { 0.25, 0.75, 0, 1 }, h = BORDER_H, layer = "OVERLAY", sublevel = -1 }
local FILL_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"
local GOLD, CLIENT_ORANGE = { 1, 0.7, 0 }, { 1, 0.5, 0.25 }
-- The border's opening stands 3 over the bar's middle (its lower rail lies on the bar's foot): the bar hangs that far
-- under its icon's middle so the frame is level with the icon, and the words and spark ride up into the opening.
local BAR_DROP, TEXT_UP, SPARK_UP = -3, 3, 2
-- The bar starts this far past its icon and ends this far short of the item's right, the end pieces clear of the icon
-- and inside the item (client 2 and 0). The opening starts 7.5 inside the bar: the words 10 in (client 5, 25 and 8).
local BAR_GAP, BAR_END, CLIENT_BAR_GAP = 13, 10, 2
local TEXT_IN, NAME_ROOM = 10, 27
local SPARK = { coords = FULL, w = 32, h = 32, blend = "ADD" }
local TEXT_FONT, CLIENT_FONT = "GameFontHighlightSmall", "NumberFontNormal"

local active = false
local weak = { __mode = "k" }
local rings = setmetatable({}, weak)     -- icon texture -> our border round it
local overlays = setmetatable({}, weak)  -- icon texture -> the client's rounded overlay
local masks = setmetatable({}, weak)     -- icon texture -> the masks taken off it
local boxes = setmetatable({}, weak)     -- icon texture -> the box it filled, and what else fills that box with it
local borders = setmetatable({}, weak)   -- bar -> our cast border's three pieces
local viewerOf = setmetatable({}, weak)  -- tracked bar item -> its viewer

local function NoteOverlay(region, icon)
    if overlays[icon] or not region:IsObjectType("Texture") then return end
    local atlas = region:GetAtlas()
    if type(atlas) == "string" and not IsSecret(atlas) and atlas:lower() == OVERLAY_ATLAS then overlays[icon] = region end
end

-- A piece that fills the icon's box (the cooldown, the out of range shade) follows the icon into its room.
local function Fill(piece, onto)
    if piece and piece.SetAllPoints then piece:SetAllPoints(onto) end
end

-- The use flash hangs a point over its box (CooldownViewer.xml): the same over whatever it is hung on.
local function HangFlash(flash, onto)
    if not flash then return end
    flash:ClearAllPoints()
    flash:SetPoint("TOPLEFT", onto, "TOPLEFT", 0, 1)
    flash:SetPoint("BOTTOMRIGHT", onto, "BOTTOMRIGHT", 0, 1)
end

-- owner: the frame the icon texture and its overlay are regions of; size: the box's, as its template lays it;
-- item: the cooldown item whose cooldown, range shade and flash fill that box (none on a bar's icon).
local function DressIcon(owner, icon, size, item)
    if not (owner and icon) then return end
    if not masks[icon] then
        local taken = {}
        for i = icon:GetNumMaskTextures(), 1, -1 do
            local mask = icon:GetMaskTexture(i)
            taken[#taken + 1] = mask
            ns.WearMask(icon, mask, false)
        end
        masks[icon] = taken
    end
    if not overlays[icon] then ns.EachRegion(owner, NoteOverlay, icon) end
    if overlays[icon] then ns.SetAlphaIf(overlays[icon], 0) end
    local room = size * ROOM_IN
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", owner, "TOPLEFT", room, -room)
    icon:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -room, room)
    boxes[icon] = { owner = owner, item = item }
    local ring = rings[icon]
    if not ring then
        local out, drop = size * ROOM * RING_OUT, size * ROOM * RING_DROP
        ring = DressNew(owner, "slotNormal", { coords = FULL, layer = "OVERLAY", sublevel = 1, point = "TOPLEFT", x = -out,
            y = out - drop, point2 = "BOTTOMRIGHT", x2 = out, y2 = -out - drop }, icon)
        rings[icon] = ring
    end
    ring:Show()
    if item then
        local cooldown = item.Cooldown
        if cooldown and cooldown.SetSwipeTexture then cooldown:SetSwipeTexture(SWIPE) end
        Fill(cooldown, icon)
        Fill(item.OutOfRange, icon)
        HangFlash(item.CooldownFlash, icon)
    end
end

-- Whether the bar shows its icon: all but the client's name alone.
local function IconShown(viewer, content)
    if content == nil then content = viewer.barContent end
    local nameOnly = Enum.CooldownViewerBarContent and Enum.CooldownViewerBarContent.NameOnly
    return IsSecret(content) or content ~= nameOnly
end

-- The client re-anchors the bar's left to its icon on every bar content change, 2 past it and level with it.
local function PlaceBar(item, content)
    local viewer, bar, iconFrame = viewerOf[item], item.Bar, item.Icon
    if not (active and viewer and bar and iconFrame) then return end
    if IconShown(viewer, content) then
        bar:SetPoint("LEFT", iconFrame, "RIGHT", BAR_GAP, BAR_DROP)
    else
        bar:SetPoint("LEFT", iconFrame, "LEFT", BAR_END, BAR_DROP)
    end
    bar:SetPoint("RIGHT", item, "RIGHT", -BAR_END, BAR_DROP)
end

local function Border(bar)
    local left, right = DressNew(bar, "castBorder", BORDER_LEFT, bar), DressNew(bar, "castBorder", BORDER_RIGHT, bar)
    local mid = DressNew(bar, "castBorder", BORDER_MID, bar)
    mid:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
    mid:SetPoint("TOPRIGHT", right, "TOPLEFT", 0, 0)
    return { left, mid, right }
end

local function ShowBorder(bar, shown)
    for _, piece in ipairs(borders[bar] or ns.EMPTY) do piece:SetShown(shown) end
end

-- Name from the opening's left, the time at its right, both up in the opening (up 0: as the client hangs them).
local function PlaceWords(bar, left, nameRoom, right, up)
    local name, duration = bar.Name, bar.Duration
    if name then
        name:ClearAllPoints()
        name:SetPoint("TOPLEFT", bar, "TOPLEFT", left, up)
        name:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -nameRoom, up)
    end
    if duration then ns.SetPointOnce(duration, "RIGHT", bar, "RIGHT", -right, up) end
end

local function DressBarItem(item, viewer)
    local bar, iconFrame = item.Bar, item.Icon
    if not (bar and iconFrame) then return end
    viewerOf[item] = viewer
    DressIcon(iconFrame, iconFrame.Icon, BAR_ICON)
    bar:SetHeight(BAR_H)
    bar:SetStatusBarTexture(FILL_TEXTURE)
    bar:SetStatusBarColor(GOLD[1], GOLD[2], GOLD[3])
    local ground = bar.BarBG
    if ground then
        ground:SetAtlas(nil)
        ground:SetColorTexture(0, 0, 0, 0.5)
        ground:ClearAllPoints()
        ground:SetAllPoints(bar)
    end
    local pip, fill = bar.Pip, bar:GetStatusBarTexture()
    if pip then
        Dress(pip, "castSpark", SPARK)
        if fill then ns.SetPointOnce(pip, "CENTER", fill, "RIGHT", 0, SPARK_UP) end
    end
    if not borders[bar] then borders[bar] = Border(bar) end
    ShowBorder(bar, true)
    if bar.Name then bar.Name:SetFontObject(TEXT_FONT) end
    if bar.Duration then bar.Duration:SetFontObject(TEXT_FONT) end
    PlaceWords(bar, TEXT_IN, NAME_ROOM, TEXT_IN, TEXT_UP)
    ns.HookMethod(item, "SetBarContent", PlaceBar)
    PlaceBar(item)
end

local function DressItem(viewer, item)
    if not (active and item) then return end
    local name = viewer:GetName()
    if name == BAR_VIEWER then
        DressBarItem(item, viewer)
    elseif ICON[name] then
        DressIcon(item, item.Icon, ICON[name], item)
    end
end

local function EachActive(viewer, fn)
    local pool = viewer.itemFramePool
    if type(pool) ~= "table" or not pool.EnumerateActive then return end
    for item in pool:EnumerateActive() do fn(viewer, item) end
end

local function Apply()
    active = true
    for _, name in ipairs(VIEWERS) do
        local viewer = _G[name]
        if viewer and viewer.OnAcquireItemFrame then
            -- Every item passes here as its viewer hands it out, new or from the pool.
            ns.HookMethod(viewer, "OnAcquireItemFrame", DressItem)
            EachActive(viewer, DressItem)
        end
    end
end

local function BareIcon(icon)
    if not icon then return end
    if rings[icon] then rings[icon]:Hide() end
    if overlays[icon] then overlays[icon]:SetAlpha(1) end
    for _, mask in ipairs(masks[icon] or ns.EMPTY) do ns.WearMask(icon, mask, true) end
    masks[icon] = nil
    local box = boxes[icon]
    if not box then return end
    boxes[icon] = nil
    icon:SetAllPoints(box.owner)
    local item = box.item
    if not item then return end
    local cooldown = item.Cooldown
    if cooldown and cooldown.SetSwipeTexture then cooldown:SetSwipeTexture(CLIENT_SWIPE) end
    Fill(cooldown, item)
    Fill(item.OutOfRange, item)
    HangFlash(item.CooldownFlash, item)
end

local function BareItem(viewer, item)
    local bar, iconFrame = item.Bar, item.Icon
    if viewer:GetName() ~= BAR_VIEWER then return BareIcon(iconFrame) end
    if not (bar and iconFrame) then return end
    BareIcon(iconFrame.Icon)
    bar:SetHeight(CLIENT_BAR_H)
    bar:SetStatusBarTexture("UI-HUD-CoolDownManager-Bar")
    bar:SetStatusBarColor(CLIENT_ORANGE[1], CLIENT_ORANGE[2], CLIENT_ORANGE[3])
    ShowBorder(bar, false)
    if bar.Name then bar.Name:SetFontObject(CLIENT_FONT) end
    if bar.Duration then bar.Duration:SetFontObject(CLIENT_FONT) end
    PlaceWords(bar, 5, 25, 8, 0)
    if IconShown(viewer) then
        bar:SetPoint("LEFT", iconFrame, "RIGHT", CLIENT_BAR_GAP, 0)
    else
        bar:SetPoint("LEFT", iconFrame, "LEFT", 0, 0)
    end
    bar:SetPoint("RIGHT", item, "RIGHT", 0, 0)
end

-- The bars' ground and spark keep ours till the reload (Core/Defaults.lua RELOAD_KEYS).
local function Restore()
    active = false
    for _, name in ipairs(VIEWERS) do
        local viewer = _G[name]
        if viewer then EachActive(viewer, BareItem) end
    end
    ns.needsReload = true
end

ns.RegisterModule("cooldownManager", { apply = Apply, restore = Restore })
