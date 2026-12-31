local _, ns = ...

-- A class emblem on the rim of each player portrait. The unit frame keeps all its mouse actions.
local UF = ns.UF
local SHEET = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
local X, Y = math.cos(math.rad(42)), math.sin(math.rad(42))
local icons = {}
local pass, enabled = 0, false

-- Clients without the coordinate table still ship the original nine tiles on the four-column sheet.
local tiles = {}
for i, class in ipairs({ "WARRIOR", "MAGE", "ROGUE", "DRUID", "HUNTER", "SHAMAN", "PRIEST", "WARLOCK", "PALADIN" }) do
    local u, v = ((i - 1) % 4) / 4, math.floor((i - 1) / 4) / 4
    tiles[class] = { u, u + 0.25, v, v + 0.25 }
end

local function Coords(unit)
    if not ns.Safe(unit) or not ns.Safe(UnitExists(unit)) or not ns.Safe(UnitIsPlayer(unit)) then return end
    local _, class = UnitClass(unit)
    if ns.IsSecret(class) or not class then return end
    return CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class] or tiles[class]
end

local function NewIcon(frame, size)
    local icon = ns.OwnFrame(frame, "classIcon", frame:GetFrameLevel() + 10)
    icon:SetSize(size, size)
    local back = icon:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0.10, 0.065, 0.035, 1)
    ns.RoundIcon(back, 0, 0)
    local face = icon:CreateTexture(nil, "ARTWORK")
    face:SetPoint("TOPLEFT", icon, "TOPLEFT", 2.8, -2.8)
    face:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -2.8, 2.8)
    face:SetTexture(SHEET)
    ns.RoundIcon(face)
    local ring = icon:CreateTexture(nil, "OVERLAY")
    ring:SetAllPoints()
    ring:SetTexture((ns.TexPath("trackingBorder")))
    ring:SetTexCoord(3 / 64, 35 / 64, 2 / 64, 34 / 64)
    icon.face, icon.ring = face, ring
    icons[frame] = icon
    return icon
end

-- Match the finished frame rather than the minimap's tint. An elite frame can opt out of the theme.
local function Tint(ring, art)
    if not art then return end
    local r, g, b = art:GetVertexColor()
    local gray = art:IsDesaturated()
    if ns.AnySecret(r, g, b, gray) then return end
    if ring:IsDesaturated() ~= gray then ring:SetDesaturated(gray) end
    ns.SetVertexColorIf(ring, r, g, b)
end

local function Mark(frame, kind, unit)
    if not frame or ns.IsForbidden(frame) or not UF.On(kind) then return end
    local container = frame.PlayerFrameContainer or frame.TargetFrameContainer or frame
    local portrait = container.PlayerPortrait or container.Portrait or frame.portrait
    if not portrait then return end
    local icon = icons[frame]
    -- Lay out even an empty target slot now. In combat only the artwork and visibility change.
    if not InCombatLockdown() then
        local width = ns.Safe(portrait:GetWidth(), 0)
        if width <= 0 then return end
        local party, small = kind == "party", unit == "targettarget"
        local scale = small and width / UF.PORTRAIT or 1
        local radius = width / (2 * scale) + (party and 2 or 3)
        local dx = (party or kind == "player") and X or -X
        icon = icon or NewIcon(frame, party and 18 or 26)
        ns.SetScaleIf(icon, scale)
        ns.SetPointIf(icon, "CENTER", portrait, "CENTER", radius * dx, radius * (small and -Y or Y))
    end
    if not icon then return end
    icon.pass = pass
    local coords = Coords(unit)
    if coords then
        if icon.coords ~= coords then
            icon.face:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
            icon.coords = coords
        end
        Tint(icon.ring, container.FrameTexture or frame.Texture)
    end
    ns.SetShownIf(icon, coords ~= nil)
end

local watching
local function Queue()
    if UF.active and ns.db.unitClassIcons then ns.Sched.NextFrame("unitFrames.classIcons", UF.SyncClassIcons) end
end

local function WatchPortraits()
    watching = true
    local target = ns.EventFrame("UNIT_PORTRAIT_UPDATE", Queue, "target", "targettarget")
    ns.RegisterEvents(target, { "UNIT_TARGET" }, "target")
    ns.EventFrame("UNIT_PORTRAIT_UPDATE", Queue, "player", "focus")
    ns.EventFrame("UNIT_PORTRAIT_UPDATE", Queue, "party1", "party2")
    ns.EventFrame("UNIT_PORTRAIT_UPDATE", Queue, "party3", "party4")
end

function UF.SyncClassIcons()
    local show = UF.active and ns.db.unitClassIcons
    if not show and not enabled then return end
    enabled = show
    pass = pass + 1
    if show then
        if not watching then WatchPortraits() end
        Mark(PlayerFrame, "player", "player")
        Mark(TargetFrame, "target", "target")
        Mark(TargetFrame and TargetFrame.totFrame, "target", "targettarget")
        Mark(FocusFrame, "focus", "focus")
        local pool = PartyFrame and PartyFrame.PartyMemberFramePool
        if pool then
            for frame in pool:EnumerateActive() do Mark(frame, "party", ns.Safe(frame.unit)) end
        end
    end
    -- A party slot can leave the pool before its unit changes.
    for _, icon in pairs(icons) do
        if icon.pass ~= pass then ns.SetShownIf(icon, false) end
    end
end
