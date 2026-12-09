local _, ns = ...

-- Sheet core: take/give-back of client regions, the old window art, the docking API.

local T = ns.sheet
local EMPTY = ns.EMPTY

T.WIDTH, T.HEIGHT = 384, 512
-- Drawn border edges (transparent past the right one); docked copies sit against them.
T.ART_RIGHT_EDGE, T.ART_LEFT_EDGE = 349, 3
-- Under the portrait the border's left edge stands at 11 (the left sheets' first opaque column): what centers on the body.
T.BODY_LEFT_EDGE = 11

---------------------------------------------------------------- give back

-- First-found state of every client region we change, so turning off needs no relog.
-- The pane's collapsed flag is read, never written.
local taken = {}
local READ = {
    alpha = function(r) return r:GetAlpha() end,
    mouse = function(r) return r:IsMouseEnabled() and true or false end,
    points = function(r)
        local points = {}
        for i = 1, r:GetNumPoints() do
            local point, rel, relPoint, x, y = r:GetPoint(i)
            points[i] = { point = point, rel = rel, relPoint = relPoint, x = x, y = y }
        end
        return points
    end,
    size = function(r) return { r:GetWidth(), r:GetHeight() } end,
    width = function(r) return r:GetWidth() end,
    scale = function(r) return r:GetScale() end,
    parent = function(r) return r:GetParent() end,
    level = function(r) return r:GetFrameLevel() end,
    layer = function(r) return { r:GetDrawLayer() } end,
    font = function(r) return r:GetFontObject() end,
    justify = function(r) return r:GetJustifyH() end,
    hit = function(r) return { r:GetHitRectInsets() } end,
    clips = function(r) return r:DoesClipChildren() and true or false end,
    shown = function(r) return r:IsShown() and true or false end,
    masks = function(r)
        local masks = {}
        for i = 1, r:GetNumMaskTextures() do masks[i] = r:GetMaskTexture(i) end
        return masks
    end,
    art = function(r)
        return { atlas = r:GetAtlas(), file = r:GetTexture(), coords = { r:GetTexCoord() },
            color = { r:GetVertexColor() }, blend = r:GetBlendMode() }
    end,
}
local function Take(region, ...)
    if not region then return end
    local kept = taken[region]
    if not kept then
        kept = {}
        taken[region] = kept
    end
    for i = 1, select("#", ...) do
        local aspect = select(i, ...)
        if kept[aspect] == nil then
            local ok, value = pcall(READ[aspect], region)
            if ok and value ~= nil then kept[aspect] = value end
        end
    end
end
T.Take = Take
function T.TakeAlpha(region) Take(region, "alpha") end

-- The gamepad's focus glow round the old art, not the frame's whole 384 x 512 (the art starts in from its top left,
-- stops short of its right and sits its tabs in the bottom 76). Re-placed while shown: the client may lay it again.
local GLOW_LEFT, GLOW_TOP, GLOW_BOTTOM = 11, -13, 76
-- The ring lies this far inside its box (the game's FrameGlowTable, PortraitFrameTemplate): the box reaches out by it.
local RING_LEFT, RING_TOP, RING_RIGHT, RING_BOTTOM = 20, 24, 14, 14

-- The game's gold flash when an enchant takes (Era has none): faded unless picked, else laid on the same border,
-- scaled as Forever lays it on its pane (70862: frame 387 x 420, mask 855 x 670 at 2, -3 off it, glows at -2, -3).
local FX_W, FX_H, FX_MASK_W, FX_MASK_H, FX_GLOW, FX_SPARKLES = 387, 420, 855, 670, 650, 585
local function FlashPiece(piece, frame, x, y, w, h)
    if not piece then return end
    Take(piece, "points", "size")
    ns.SetPointIf(piece, "CENTER", frame, "TOPLEFT", x, y)
    ns.SetSizeIf(piece, w, h)
end

local function LayEnchantFlash(frame, right)
    local flash = CharacterModelScene and CharacterModelScene.GearEnchantAnimation
    if not flash then return end
    Take(flash, "alpha")
    ns.SetAlphaIf(flash, ns.db and ns.db.sheetEnchantGlow == true and 1 or 0)
    local w, h = right - GLOW_LEFT, T.HEIGHT - GLOW_BOTTOM + GLOW_TOP
    local kx, ky = w / FX_W, h / FX_H
    local x, y, k = GLOW_LEFT + w / 2, GLOW_TOP - h / 2, math.max(kx, ky)
    FlashPiece(flash.TopFrame and flash.TopFrame.Frame, frame, x, y, w, h)
    local fx = flash.FrameFX
    if not fx then return end
    FlashPiece(fx.Mask, frame, x + 2 * kx, y - 3 * ky, FX_MASK_W * kx, FX_MASK_H * ky)
    FlashPiece(fx.PurpleGlow, frame, x - 2 * kx, y - 3 * ky, FX_GLOW * k, FX_GLOW * k)
    FlashPiece(fx.BlueGlow, frame, x - 2 * kx, y - 3 * ky, FX_GLOW * k, FX_GLOW * k)
    FlashPiece(fx.Sparkles, frame, x - 2 * kx, y - 3 * ky, FX_SPARKLES * k, FX_SPARKLES * k)
end

-- Answers in a fight too: nothing here is protected.
ns.OnToggle(function(key)
    if key ~= "sheetEnchantGlow" or not (T.active and T.built) then return end
    LayEnchantFlash(CharacterFrame, T.ART_RIGHT_EDGE + ns.SheetExtent())
end)

function T.PlaceGlow(frame, extra)
    LayEnchantFlash(frame, T.ART_RIGHT_EDGE + extra)
    local glow = frame.FrameGlow
    if not glow then return end
    Take(glow, "points")
    ns.SetTwoPointsIf(glow, "TOPLEFT", frame, "TOPLEFT", GLOW_LEFT - RING_LEFT, GLOW_TOP + RING_TOP,
        "BOTTOMRIGHT", frame, "BOTTOMLEFT", T.ART_RIGHT_EDGE + extra + RING_RIGHT, GLOW_BOTTOM - RING_BOTTOM)
end

-- Records which faces existed: the old close art adds faces the client button may lack.
local FACES = ns.KEYS.STATES
function T.TakeFaces(button)
    if not button then return end
    Take(button, "size", "points")
    local kept = taken[button]
    if kept.faces then return end
    kept.faces = {}
    for _, face in ipairs(FACES) do
        local tex = ns.StateTexture(button, face)
        kept.faces[face] = tex or false
        if tex then Take(tex, "art", "points") end
    end
end

local function PutBack(region, kept)
    if kept.parent then region:SetParent(kept.parent) end
    if kept.scale then region:SetScale(kept.scale) end
    if kept.size then region:SetSize(kept.size[1], kept.size[2]) end
    if kept.width then region:SetWidth(kept.width) end
    if kept.points then
        -- Own pcall: a refused point must not skip the rest.
        pcall(function()
            region:ClearAllPoints()
            for _, p in ipairs(kept.points) do region:SetPoint(p.point, p.rel, p.relPoint, p.x, p.y) end
        end)
    end
    if kept.level then region:SetFrameLevel(kept.level) end
    if kept.layer then region:SetDrawLayer(kept.layer[1], kept.layer[2]) end
    if kept.font then region:SetFontObject(kept.font) end
    if kept.justify then region:SetJustifyH(kept.justify) end
    if kept.art then
        local art = kept.art
        if art.atlas then
            region:SetAtlas(art.atlas)
        elseif art.file then
            region:SetTexture(art.file)
            region:SetTexCoord(unpack(art.coords))
        end
        region:SetVertexColor(unpack(art.color))
        if art.blend then region:SetBlendMode(art.blend) end
    end
    if kept.masks then
        for i = region:GetNumMaskTextures(), 1, -1 do region:RemoveMaskTexture(region:GetMaskTexture(i)) end
        for _, mask in ipairs(kept.masks) do region:AddMaskTexture(mask) end
    end
    if kept.faces then
        for face, had in pairs(kept.faces) do
            local clear = region["Clear" .. face .. "Texture"]
            if not had and ns.StateTexture(region, face) and clear then clear(region) end
        end
    end
    if kept.alpha then region:SetAlpha(kept.alpha) end
    if kept.mouse ~= nil then region:EnableMouse(kept.mouse) end
    if kept.hit then region:SetHitRectInsets(unpack(kept.hit)) end
    if kept.clips ~= nil then region:SetClipsChildren(kept.clips) end
end

-- Shown state goes back last. A piece that lays out on show (skill hit table) waits
-- until its parent is hidden, else that layout pass runs tainted.
local showLater = {}
local showWatch
local function ShowBack(region, shown)
    if shown and not region:IsShown() then
        local parent = region:GetParent()
        if parent and parent:IsVisible() then
            showLater[region] = true
            if not showWatch then
                showWatch = CreateFrame("Frame")
                ns.Sched.OnFrame(showWatch, { name = "sheet.showBack", every = 0, fn = function()
                    for piece in pairs(showLater) do
                        local over = piece:GetParent()
                        if not (over and over:IsVisible()) then
                            showLater[piece] = nil
                            pcall(piece.Show, piece)
                        end
                    end
                    if not next(showLater) then showWatch:Hide() end
                end })
            end
            showWatch:Show()
            return
        end
    end
    region:SetShown(shown)
end

-- Pending shows count as client-shown, so the next give-back shows them too.
function T.KeepShownLater()
    for region in pairs(showLater) do
        taken[region] = taken[region] or {}
        taken[region].shown = true
    end
    wipe(showLater)
end

-- Our pieces on client frames (plates, arrows, rims); hidden with the sheet.
local own = setmetatable({}, { __mode = "k" })
local function Own(region)
    if region then own[region] = true end
    return region
end
T.Own = Own

-- Fade, recording alpha for give-back.
function T.Fade(region)
    Take(region, "alpha")
    ns.Fade(region)
end

-- Close faces leave the bronze list before their own art goes back; shown state last.
function T.PutAllBack(close)
    for piece in pairs(own) do piece:Hide() end
    local faces = close and taken[close] and taken[close].faces
    for _, tex in pairs(faces or EMPTY) do
        if tex then pcall(ns.SetTex, tex, "closeHighlight") end
    end
    for region, kept in pairs(taken) do pcall(PutBack, region, kept) end
    for region, kept in pairs(taken) do
        if kept.shown ~= nil then pcall(ShowBack, region, kept.shown) end
    end
    wipe(taken)
end

------------------------------------------------------------------ the art

-- General frame under everything; the paper doll sheet on the character tab only.
local GENERAL = {
    { key = "charGeneralTopLeft", layer = "BACKGROUND", sublevel = -2, w = 256, h = 256, point = "TOPLEFT", x = 0, y = 0 },
    { key = "charGeneralTopRight", layer = "BACKGROUND", sublevel = -2, w = 128, h = 256, point = "TOPLEFT", x = 256, y = 0 },
    { key = "charGeneralBotLeft", layer = "BACKGROUND", sublevel = -2, w = 256, h = 256, point = "TOPLEFT", x = 0, y = -256 },
    { key = "charGeneralBotRight", layer = "BACKGROUND", sublevel = -2, w = 128, h = 256, point = "TOPLEFT", x = 256, y = -256 },
}
local DOLL = {
    { key = "charTabTopLeft", layer = "BACKGROUND", sublevel = -1, w = 256, h = 256, point = "TOPLEFT", x = 0, y = 0 },
    { key = "charTabTopRight", layer = "BACKGROUND", sublevel = -1, w = 128, h = 256, point = "TOPLEFT", x = 256, y = 0 },
    { key = "charTabBotLeft", layer = "BACKGROUND", sublevel = -1, w = 256, h = 256, point = "TOPLEFT", x = 0, y = -256 },
    { key = "charTabBotRight", layer = "BACKGROUND", sublevel = -1, w = 128, h = 256, point = "TOPLEFT", x = 256, y = -256 },
}
local ALL_EIGHT = {}
for i = 1, 4 do ALL_EIGHT[i], ALL_EIGHT[i + 4] = GENERAL[i], DOLL[i] end
-- Retail has no ranged slot: Era's three weapon wells (sheet x 114-248, y 120-170) are laid as two, centered where the
-- three were (the first 92 px moved WELLS_SHIFT right, the plain frame line either side); the slots move with them.
local WELLS_SHIFT = 21
T.WEAPON_SLOTS_X = 122 + (ns.OnForever() and 0 or WELLS_SHIFT)
local function BotLeftPiece(x, y, w, h, sx, sy)
    return { key = "charTabBotLeft", layer = "BACKGROUND", sublevel = -1, w = w, h = h, point = "TOPLEFT", x = x,
        y = -256 - y, coords = { sx / 256, (sx + w) / 256, sy / 256, (sy + h) / 256 } }
end
local RETAIL_DOLL = { DOLL[1], DOLL[2], DOLL[4],
    BotLeftPiece(0, 0, 114, 256, 0, 0), BotLeftPiece(249, 0, 7, 256, 249, 0), BotLeftPiece(114, 0, 135, 120, 114, 0),
    BotLeftPiece(114, 171, 135, 85, 114, 171), BotLeftPiece(114, 120, WELLS_SHIFT, 51, 70, 120),
    BotLeftPiece(114 + WELLS_SHIFT, 120, 92, 51, 114, 120), BotLeftPiece(227, 120, 22, 51, 70, 120) }

-- The portrait frame covers the ring's inner edge: redraw that corner above it from
-- the sheet that is up (the doll's has the head socket), down to the ring's foot.
local RING_W, RING_H = 80, 73
local RING = { layer = "ARTWORK", fill = true, coords = { 0, RING_W / 256, 0, RING_H / 256 } }
local function RingPiece(parent, frame, key, lift)
    local holder = frame.PortraitContainer
    local over = ns.NewFrame("Frame", nil, parent)
    over:SetSize(RING_W, RING_H)
    -- On its sheet's page (the doll page stands off the window, CharacterSheet.lua DOLL_X).
    over:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    over:SetFrameLevel((holder and holder:GetFrameLevel() or frame:GetFrameLevel()) + lift)
    ns.DressNew(over, key, RING)
    return over
end
-- The doll page stands 2 left and 1 up of the window: while its ring shows, the window's own is put away, or it shows
-- along the doll ring's right and bottom edges as a seam.
local function RingOver(frame, doll, only)
    local over = RingPiece(frame, frame, only or "charGeneralTopLeft", 1)
    if doll and not only then
        local ring = RingPiece(doll, frame, "charTabTopLeft", 2)
        over.doll = ring
        ring:SetScript("OnShow", function() over:SetAlpha(0) end)
        ring:SetScript("OnHide", function() over:SetAlpha(1) end)
        over:SetAlpha(ring:IsVisible() and 0 or 1)
    end
    return over
end

-- Era's portrait: the player's face on every tab. Forever shows the spec icon on the doll page (the pet view's too), and
-- the swap jumped as it was fitted: ours lies over the game's, which is faded while the ring overlay shows.
local FACE_SIZE, FACE_X, FACE_Y = 62, 9, -6
local FACE_EVENTS = { "PORTRAITS_UPDATED", "PLAYER_ENTERING_WORLD" }
local function Face(frame, over)
    local holder = frame.PortraitContainer
    local face = ns.NewFrame("Frame", nil, frame)
    face:SetAllPoints(frame)
    face:SetFrameLevel(holder and holder:GetFrameLevel() or frame:GetFrameLevel())
    local tex = face:CreateTexture(nil, "ARTWORK")
    tex:SetSize(FACE_SIZE, FACE_SIZE)
    tex:SetPoint("TOPLEFT", frame, "TOPLEFT", FACE_X, FACE_Y)
    local function Refresh() if face:IsVisible() then SetPortraitTexture(tex, "player") end end
    local events = ns.EventFrame(FACE_EVENTS, Refresh)
    ns.RegisterEvents(events, { "UNIT_PORTRAIT_UPDATE" }, "player")
    local function Shown(on)
        face:SetShown(on)
        local game = holder and holder.portrait
        if game then ns.SetAlphaIf(game, on and 0 or 1) end
        Refresh()
    end
    over:HookScript("OnShow", function() Shown(true) end)
    over:HookScript("OnHide", function() Shown(false) end)
    Shown(over:IsShown())
    return face
end

function T.BuildArt(frame, doll)
    T.general = ns.DressPieces(frame, GENERAL, nil, true)
    T.doll = ns.DressPieces(doll, ns.OnForever() and DOLL or RETAIL_DOLL, nil, true)
    T.ringOver = RingOver(frame, doll)
    T.face = Face(frame, T.ringOver)
end

------------------------------------------------------------------ the dock

-- A docked copy of the doll (another addon's) gets a page of its own: the window drawn DOCK_SHIFT wider.
-- Doll-art px: the page again from its first socket column, the doll's rock strip left between them.
T.DOCK_SHIFT = 331
local DOCK_TOP_H = 74
local DOCK_FILL_FROM, DOCK_FILL_TO = 116, 320   -- the title band's plain middle, repeated across
local DOCK_BODY_AT, DOCK_EDGE_AT = 18, 348
local DOCK_MOUSE_TOP, DOCK_MOUSE_H = 14, 424
local FULL = { 0, 1, 0, 1 }

-- The parts of the pieces inside columns c0..c1 and rows r0..r1 of the page, moved dx right, into out.
local function Cut(pieces, c0, c1, r0, r1, dx, out)
    for _, p in ipairs(pieces) do
        local top = -p.y
        local x0, x1 = math.max(p.x, c0), math.min(p.x + p.w, c1)
        local y0, y1 = math.max(top, r0), math.min(top + p.h, r1)
        if x0 < x1 and y0 < y1 then
            local c = p.coords or FULL
            local u, v = (c[2] - c[1]) / p.w, (c[4] - c[3]) / p.h
            out[#out + 1] = { key = p.key, layer = p.layer, sublevel = p.sublevel, point = "TOPLEFT", x = x0 + dx,
                y = -y0, w = x1 - x0, h = y1 - y0,
                coords = { c[1] + (x0 - p.x) * u, c[1] + (x1 - p.x) * u, c[3] + (y0 - top) * v, c[3] + (y1 - top) * v } }
        end
    end
    return out
end

function T.PagePieces() return ns.OnForever() and DOLL or RETAIL_DOLL end

-- The new page and the title band over it; the right edge (border, close box) apart, a side panel covers it.
local function DockPieces()
    local page = T.PagePieces()
    local band = { page[1], page[2] }
    local body, edge = {}, {}
    local at, stop = DOCK_FILL_TO, DOCK_FILL_TO + T.DOCK_SHIFT
    while at < stop do
        local w = math.min(DOCK_FILL_TO - DOCK_FILL_FROM, stop - at)
        Cut(band, DOCK_FILL_FROM, DOCK_FILL_FROM + w, 0, DOCK_TOP_H, at - DOCK_FILL_FROM, body)
        at = at + w
    end
    Cut(page, DOCK_BODY_AT, DOCK_EDGE_AT, DOCK_TOP_H, T.HEIGHT, T.DOCK_SHIFT, body)
    Cut(page, DOCK_EDGE_AT, T.WIDTH, DOCK_TOP_H, T.HEIGHT, T.DOCK_SHIFT, edge)
    Cut(band, DOCK_FILL_TO, T.WIDTH, 0, DOCK_TOP_H, T.DOCK_SHIFT, edge)
    return body, edge
end
T.DockPieces = DockPieces

-- Over the doll page's art; the mouse taken over the new page only, as the window's own.
function T.BuildDock(page)
    local dock = ns.NewFrame("Frame", "ForeverClassicUISheetDock", page)
    dock:SetPoint("TOPLEFT", page, "TOPLEFT", DOCK_BODY_AT + T.DOCK_SHIFT, -DOCK_MOUSE_TOP)
    dock:SetSize(T.DOCK_SHIFT, DOCK_MOUSE_H)
    dock:SetFrameLevel(page:GetFrameLevel() + 1)
    dock:EnableMouse(true)
    local body, edge = DockPieces()
    dock.body = ns.DressPieces(dock, body, page, true)
    dock.edge = ns.DressPieces(dock, edge, page, true)
    dock:Hide()
    T.dock = dock
    return dock
end

-- How far right the docked page stands: 0 undocked, off the doll page, or with the sheet off.
function ns.SheetDockShift()
    return (T.active and T.docked and PaperDollFrame and PaperDollFrame:IsShown()) and T.DOCK_SHIFT or 0
end

-- How far the window's art reaches past the sheet's own: the docked page, then an open side panel.
function ns.SheetExtent()
    return ns.SheetDockShift() + (ns.EquipmentPaneExtent and ns.EquipmentPaneExtent() or 0)
end

-- Up while docked on the active sheet; its right edge only while no side panel covers it.
-- Docked, the doll's model is the docking addon's (its actual gear over ours): our rotate arrows stand down.
function T.SyncDock()
    local rotate = (T.active and not T.docked) and true or false
    if T.rotateLeft then ns.SetShownIf(T.rotateLeft, rotate) end
    if T.rotateRight then ns.SetShownIf(T.rotateRight, rotate) end
    local dock = T.dock
    if not dock then return end
    ns.SetShownIf(dock, (T.active and T.docked) and true or false)
    local edge = not (ns.EquipmentPaneExtent and ns.EquipmentPaneExtent() > 0)
    for _, tex in ipairs(dock.edge) do ns.SetShownIf(tex, edge) end
end

----------------------------------------------------------- docking API

-- Another addon's character window copy wears the same art: painted once, then toggled.
local dressed = setmetatable({}, { __mode = "k" })

-- For an addon docking a copy of the doll in the window (Transmog Inspector): on draws the window a doll page wider
-- and returns how far right that page stands, off narrows it again; 0 with the sheet off.
function ForeverClassicUI_DockCharacterSheet(on)
    on = on and true or false
    if (T.docked or false) ~= on then
        T.docked = on
        if T.active and T.built then
            T.SyncDock()
            T.Relayout()
        end
    end
    return ns.SheetDockShift()
end

-- Width, height, art right edge (past a docked page and the side panel while open), art left edge.
function ForeverClassicUI_CharacterSheetSize()
    return T.WIDTH, T.HEIGHT, T.ART_RIGHT_EDGE + ns.SheetExtent(), T.ART_LEFT_EDGE
end

-- True when the sheet is on and the art was drawn.
function ForeverClassicUI_SkinCharacterCopy(frame)
    if not frame then return false end
    if not dressed[frame] then
        dressed[frame] = ns.DressPieces(frame, ALL_EIGHT, nil, {})
        dressed[frame].ringOver = RingOver(frame, nil, "charTabTopLeft")
    end
    local active = T.active and true or false
    for _, tex in ipairs(dressed[frame]) do tex:SetShown(active) end
    dressed[frame].ringOver:SetShown(active)
    return active
end
