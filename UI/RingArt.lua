local _, ns = ...

-- The minimap's round button look and Era's queue eye, worn off the minimap too (the guild window's Communities button,
-- the group finder's portrait, the public API): in the core, there with the Minimap module off.

local FULL = { 0, 1, 0, 1 }
-- Ring centre is at (20, 19) on its 64px sheet; the face's edge hides under the ring.
local RING_SIZE = 54
local CX, CY = RING_SIZE * 20 / 64, -RING_SIZE * 19 / 64
local FACE = 24
-- An icon file's face, cropped past its own border.
local ICON_FACE = { layer = "ARTWORK", coords = { 0.08, 0.92, 0.08, 0.92 }, w = FACE, h = FACE,
    point = "CENTER", relPoint = "TOPLEFT", x = CX, y = CY }
ns.RING_ICON_FACE = ICON_FACE
-- Black disc under it: the zoomed art's own disc no longer reaches the ring everywhere.
local BACK = { layer = "BACKGROUND", w = FACE, h = FACE, point = "CENTER", relPoint = "TOPLEFT", x = CX, y = CY,
    vertex = { 0, 0, 0 } }
local RING = { layer = "OVERLAY", w = RING_SIZE, h = RING_SIZE, point = "TOPLEFT" }
ns.RING_HIGHLIGHT = { coords = FULL, fill = true, add = true, states = { "Highlight" } }

-- A ring button's look on a 32 square frame: the black disc, the face, the ring. offMap: a ring off the minimap keeps
-- its border whatever Hide button borders says. Returns the face.
function ns.RingLook(frame, face, name, offMap)
    ns.DressNew(frame, "portraitMask", BACK)
    -- Round mask first: RoundIcon sets its own crop, which the dress then replaces.
    local icon = frame:CreateTexture(name)
    ns.RoundIcon(icon)
    face(icon)
    local ring = ns.DressNew(frame, "trackingBorder", RING)
    if not offMap and ns.MinimapButtonBorder then ns.MinimapButtonBorder(ring, "hideBorderIcons") end
    return icon
end

-- Era's LFG-Eye sheet: 29 frames of 64 on 512 x 256, 0.1 s each (its LFGEye.lua).
local FRAMES, PER_ROW, FRAME_U, FRAME_V, FRAME_TIME = 29, 8, 64 / 512, 64 / 256, 0.1

-- Era's LFG-Eye sheet frame n (0 to 28) on tex, cropped as c crops its first frame. The group finder's portrait too.
function ns.EraEyeFrame(tex, n, c)
    local u, v = (n % PER_ROW) * FRAME_U, math.floor(n / PER_ROW) * FRAME_V
    tex:SetTexCoord(c[1] + u, c[2] + u, c[3] + v, c[4] + v)
end
ns.ERA_EYE_FRAMES, ns.ERA_EYE_TIME = FRAMES, FRAME_TIME
