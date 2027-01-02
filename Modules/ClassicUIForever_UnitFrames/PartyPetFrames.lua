local _, ns = ...

-- Pet and party frames on 1.x art.

local UF = ns.UF
local On, Busy, Update = UF.On, UF.Busy, UF.Update
local Host, BarBg, Cover, BarTexts, AttachOverlays, KeepBar, HideHost = UF.Host, UF.BarBg, UF.Cover, UF.BarTexts, UF.AttachOverlays, UF.KeepBar, UF.HideHost
local Dress, FadeKeys, Near = ns.Dress, ns.FadeKeys, ns.Near

local FULL = { 0, 1, 0, 1 }
local PET_ART = { coords = FULL, w = 128, h = 64, point = "TOPLEFT", y = -2 }
local PET_FLASH = { coords = { 0, 1, 1, 0 }, w = 128, h = 64, point = "TOPLEFT", x = -4, y = 11, layer = "BACKGROUND" }
local PET_ATTACK = { coords = { 0.703125, 1, 0, 1 }, w = 76, h = 64, point = "TOPLEFT", x = 6, y = -9 }
local PARTY_ART = { coords = FULL, w = 128, h = 64, point = "TOPLEFT", y = -10 }
local PARTY_ART_LAYERED = { coords = FULL, w = 128, h = 64, point = "TOPLEFT", y = -10, layer = "ARTWORK", sublevel = 7 }
local PARTY_FLASH = { coords = FULL, w = 128, h = 64, point = "TOPLEFT", x = -3, y = -6 }
local PARTY_FLASH_LAYERED = { coords = FULL, w = 128, h = 64, point = "TOPLEFT", x = -3, y = -6, layer = "BACKGROUND", sublevel = 0 }
local PARTY_LEADER = { coords = FULL, w = 16, h = 16, point = "TOPLEFT", y = -8 }
-- Era's debuff ring round the portrait (PartyFrameTemplates.xml Status); the game colors it by the debuff's type.
local PARTY_STATUS = { coords = { 0, 0.2734375, 0, 0.5625 }, w = 36, h = 36, point = "CENTER" }
-- StatusFont.lua keeps the party and pet number sizes together when a size is picked.
local SMALL_FONT = "ForeverClassicUISmallBarText"
local SMALL_TEXTS = { { "CENTER", 0, 0 }, { "LEFT", 3, 0 }, { "RIGHT", -3, 0 }, font = SMALL_FONT }
-- Classic fonts: the pet defaults to Era's bar size at Era's spots (PetFrame.xml): health on its
-- bar, the resource line 5 lower than its bar's middle; the side numbers 1 past the left edge, 3 inside the right.
local ERA_PET_HEALTH = { { "CENTER", 0, 0 }, { "LEFT", -1, 0 }, { "RIGHT", -3, 0 }, font = "ForeverClassicUIPetBarText" }
local ERA_PET_POWER = { { "CENTER", 0, -5 }, { "LEFT", -1, -5 }, { "RIGHT", -3, -5 }, font = "ForeverClassicUIPetBarText" }
-- Power slot starts 4 left of health (portrait curve): its text sits 4 further in to align the columns.
local PARTY_POWER_TEXTS = { { "CENTER", 2, 0 }, { "LEFT", 7, 0 }, { "RIGHT", -3, 0 }, font = SMALL_FONT }
local PARTY_CLIENT_BARS = { "HealthBarContainer", "ManaBar" }
-- Pet bars: from the frame's top left, under its border (the rims cap their ends, as on the player frame).
local PET_HEALTH_X = 47
local PET_HEALTH_Y = -22
local PET_HEALTH_W = 69
local PET_HEALTH_H = 8
-- The resource bar fills its inset 1 further left and down than the health bar's numbers.
local PET_MANA_X = 46
local PET_MANA_Y = -29
local PET_MANA_W = 70
local PET_MANA_H = 9

-- Rounded distance between the two lines' centres: 10 for party, 8 for pet, 13 with Era's lower power line.
-- Give the power line the extra height only for an explicit size. Leave the bars and their hit areas in place.
local function PowerTexts(offsets, distance)
    if not ns.db.partyValueSize or ns.db.partyValueSize == 0 then return offsets end
    local extra = ns.PartyValueSize() - distance
    if extra <= 0 then return offsets end
    local moved = { font = offsets.font }
    for i, point in ipairs(offsets) do moved[i] = { point[1], point[2], point[3] - extra } end
    return moved
end

------------------------------------------------------------------ pet

local function SkinPet()
    if Busy() then return end
    local frame = PetFrame
    if not frame then return end
    frame:SetSize(128, 53)
    if PetPortrait then ns.SetPointOnce(PetPortrait, "TOPLEFT", frame, "TOPLEFT", 7, -6) end
    if PetName then
        PetName:SetWidth(0)
        ns.SetPointOnce(PetName, "BOTTOMLEFT", frame, "BOTTOMLEFT", 53, 33)
    end
    -- The border rides a frame above the bars (the client's bars are the frame's children, over its own art), with the
    -- name, hit text and attack glow over it.
    local base = frame:GetFrameLevel()
    local art = ns.OwnFrame(frame, "petArt", base + 2)
    art:SetAllPoints(frame)
    for _, region in ipairs({ PetFrameTexture, PetName, PetHitIndicator, PetAttackModeTexture }) do
        if region and region:GetParent() ~= art then region:SetParent(art) end
    end
    if PetName then PetName:SetDrawLayer("OVERLAY") end
    if PetHitIndicator then PetHitIndicator:SetDrawLayer("OVERLAY") end
    Dress(PetFrameTexture, "smallTargetingFrame", PET_ART, frame)
    UF.DressGlow(PetFrameFlash, "partyFlash", PET_FLASH, frame)
    local bars = { { PetFrameHealthBar, PET_HEALTH_X, PET_HEALTH_Y, PET_HEALTH_W, PET_HEALTH_H, PetFrameHealthBarMask,
            { PetFrameHealthBarText, PetFrameHealthBarTextLeft, PetFrameHealthBarTextRight }, false },
        { PetFrameManaBar, PET_MANA_X, PET_MANA_Y, PET_MANA_W, PET_MANA_H, PetFrameManaBarMask,
            { PetFrameManaBarText, PetFrameManaBarTextLeft, PetFrameManaBarTextRight }, true } }
    for _, b in ipairs(bars) do
        local bar, x, y, w, h, mask, texts = b[1], b[2], b[3], b[4], b[5], b[6], b[7]
        if bar then
            ns.SetBarFill(bar)
            ns.SetLevelIf(bar, base + 1)
            bar:SetSize(w, h)
            ns.SetPointOnce(bar, "TOPLEFT", frame, "TOPLEFT", x, y)
            -- The client's mask cuts the fill to its own rounded slot, short of Era's at the left and the ends.
            local fill = bar:GetStatusBarTexture()
            if mask and fill and fill.RemoveMaskTexture then pcall(fill.RemoveMaskTexture, fill, mask) end
            local era = ns.ClassicFonts() and (b[8] and ERA_PET_POWER or ERA_PET_HEALTH)
            local offsets = era or SMALL_TEXTS
            if b[8] then offsets = PowerTexts(offsets, era and 13 or 8) end
            BarTexts(frame, nil, bar, texts, offsets, bar, nil, "pet", b[8])
        end
    end
    KeepBar(PetFrameHealthBar, "health")
    KeepBar(PetFrameManaBar, "power")
    Dress(PetAttackModeTexture, "petAttackStatus", PET_ATTACK, frame)
    if PetHitIndicator then ns.SetPointOnce(PetHitIndicator, "CENTER", frame, "TOPLEFT", 28, -27) end
end

------------------------------------------------------------------ party

-- Forever's bronze pet ring and vehicle frame: silver without the theme.
local function DrainPartyTrim(frame, undo)
    local paint = undo and ns.UndrainBronze or ns.DrainBronze
    paint(ns.Path(frame, "PetFrame", "Texture"))
    paint(frame.VehicleTexture)
end

-- Under the portrait by the point the client lays it with (TOPRIGHT, each art state): its lay-out moves the icon, never
-- stretches it between two points (a join mid fight smeared it until the fight's end); the keeper puts it back.
local function PlaceRoleIcon(frame)
    local icon = frame.PartyMemberOverlay and frame.PartyMemberOverlay.RoleIcon
    if icon then ns.SetPointOnce(icon, "TOPRIGHT", frame, "TOPLEFT", 19, -41) end
end

-- The disconnect icon where Era has it on the portrait (PartyFrameTemplates.xml: LEFT -7, -1 on the 53 high frame, the
-- 37 portrait at 7, -6): from our portrait's middle, as ours stands 8 lower it stood off it (#359).
local DISCONNECT_X, DISCONNECT_Y = -0.5, -3
local function PlaceDisconnect(frame)
    local icon = frame.PartyMemberOverlay and frame.PartyMemberOverlay.Disconnect
    if icon and frame.Portrait then ns.SetPointOnce(icon, "CENTER", frame.Portrait, "CENTER", DISCONNECT_X, DISCONNECT_Y) end
end

-- Placed for the game's own frame art, it stood above our portrait (#225).
local function DressStatus(frame)
    local overlay = frame.PartyMemberOverlay
    if overlay and overlay.Status and frame.Portrait then Dress(overlay.Status, "partyStatus", PARTY_STATUS, frame.Portrait) end
end

-- Saved profiles use an offset. Show actual points, independent of locale and of the last rendered height.
local PARTY_NAME_BASE = 10
ns.PARTY_NAME_MIN, ns.PARTY_NAME_MAX = 7, 18
local sized = setmetatable({}, { __mode = "k" })
local function NamePoints(value)
    return math.max(ns.PARTY_NAME_MIN, math.min(ns.PARTY_NAME_MAX, math.floor(value)))
end

function ns.PartyNameSize()
    return NamePoints(PARTY_NAME_BASE + (tonumber(ns.db and ns.db.partyNameSize) or 0))
end

local function PlacePartyName(frame, size)
    local name = frame.Name
    if not name then return end
    local original = sized[frame]
    local font = name:GetFontObject()
    if ns.IsSecret(font) then return end
    local file, height, flags = name:GetFont()
    if ns.IsSecret(file) or ns.IsSecret(height) or ns.IsSecret(flags) or not file or not height then return end
    if not original or original.name ~= name then
        original = { name = name, font = font, file = file, height = height, flags = flags,
            width = ns.Safe(name:GetWidth(), 57), box = ns.Safe(name:GetHeight(), 12),
            wrap = name:CanWordWrap(), nonSpace = name:CanNonSpaceWrap(), lines = name:GetMaxLines() }
        sized[frame] = original
        name:SetHeight(0)
    end
    -- Render the actual point size. Stretching a smaller glyph blurs its stems, especially in Chinese.
    local family = ns.FontFamily(GameFontNormalSmall, size)
    if family then
        if font ~= family then ns.SetFontFamily(name, family) end
    elseif not Near(height, size, 0.05) then
        name:SetFont(file, size, flags)
    end
    -- UpdateArt sets the width back to 56/57 even when only the party member's state changes.
    -- Let the complete name grow to the right. Chinese can wrap between any two characters.
    name:SetWidth(0)
    if name:CanWordWrap() then name:SetWordWrap(false) end
    if name:CanNonSpaceWrap() then name:SetNonSpaceWrap(false) end
    if name:GetMaxLines() ~= 1 then name:SetMaxLines(1) end
    ns.SetPointIf(name, "BOTTOMLEFT", frame, "TOPLEFT", 49, -18)
end

local function RestoreNames()
    for frame, was in pairs(sized) do
        local name = was.name
        if was.font then ns.SetFontFamily(name, was.font) else name:SetFont(was.file, was.height, was.flags) end
        name:SetWidth(was.width)
        name:SetHeight(was.box)
        name:SetWordWrap(was.wrap)
        name:SetNonSpaceWrap(was.nonSpace)
        name:SetMaxLines(was.lines)
        ns.SetPointIf(name, "TOPLEFT", frame, "TOPLEFT", 49, -7)
        sized[frame] = nil
    end
end

function ns.SetPartyNameSize(value)
    local size = tonumber(value) or 0
    size = size == 0 and PARTY_NAME_BASE or NamePoints(size)
    ns.db.partyNameSize = size - PARTY_NAME_BASE
    local pool = PartyFrame and PartyFrame.PartyMemberFramePool
    if not pool or not UF.active or not On("party") or Busy() then return end
    for frame in pool:EnumerateActive() do PlacePartyName(frame, size) end
end

local function SkinPartyMember(frame)
    if Busy() then return end
    UF.taken.party = true
    DrainPartyTrim(frame)
    Dress(frame.Texture, "partyFrame", PARTY_ART_LAYERED, frame)
    if frame.Portrait then ns.SetPointOnce(frame.Portrait, "TOPLEFT", frame, "TOPLEFT", 7, -14) end
    PlacePartyName(frame, ns.PartyNameSize())
    BarBg(frame, -7, 72, 20, frame, 45, -19)
    -- Bars under the art (its borders cap their ends); texts ride a frame above.
    local host = Host(frame, math.max(0, frame:GetFrameLevel() - 1))
    local health = ns.CreateBar(host, "health", 70, 10)
    ns.SetPointOnce(health, "TOPLEFT", host, "TOPLEFT", 45, -19)
    health:SetStatusBarColor(0, 1, 0)
    local power = ns.CreateBar(host, "power", 74, 7)
    ns.SetPointOnce(power, "TOPLEFT", host, "TOPLEFT", 41, -30)
    local unit = frame.unit or "party1"
    local container = frame.HealthBarContainer
    local blizzHealth = ns.Path(frame, "HealthBarContainer", "HealthBar")
    if container then
        ns.Fade(container)
        if blizzHealth then
            Cover(blizzHealth, health)
            BarTexts(frame, nil, health, { container.CenterText, container.LeftText, container.RightText },
                SMALL_TEXTS, blizzHealth, frame, unit, false)
            AttachOverlays(blizzHealth, health, container.HealthBarMask)
        end
    end
    local mana = frame.ManaBar
    if mana then
        ns.Fade(mana)
        Cover(mana, power)
        BarTexts(frame, nil, power, { mana.CenterText, mana.LeftText, mana.RightText },
            PowerTexts(PARTY_POWER_TEXTS, 10), mana, frame, unit, true)
    end
    UF.frames[frame] = { unit = unit, frame = frame, health = health, power = power }
    Update(UF.frames[frame])
    local overlay = frame.PartyMemberOverlay
    if overlay then
        Dress(overlay.LeaderIcon, "leaderIcon", PARTY_LEADER, frame)
        if overlay.PVPIcon then ns.SetPointOnce(overlay.PVPIcon, "TOPLEFT", frame, "TOPLEFT", -9, -23) end
    end
    PlaceRoleIcon(frame)
    PlaceDisconnect(frame)
    DressStatus(frame)
    UF.DressGlow(frame.Flash, "partyFlash", PARTY_FLASH_LAYERED, frame)
end

-- From our passes, never a hook: one on the party layout runs inside it, and the raid frames set up next are refused health.
local function SkinParty()
    if not UF.active or not On("party") then return end
    local pool = PartyFrame and PartyFrame.PartyMemberFramePool
    if not pool then return end
    if Busy() then return end
    for frame in pool:EnumerateActive() do SkinPartyMember(frame) end
end

-- The client re-lays party frames on its own (group level-up): art returns on its events (textures are fine
-- in combat), the full skin now or after combat.
local function PartyArtUndone(frame)
    local tex = frame.Texture
    if not tex then return false end
    -- The client may restore its atlas without touching size or place (a join mid fight); ours is a file, never an atlas.
    local atlas = tex.GetAtlas and tex:GetAtlas()
    if atlas and not ns.IsSecret(atlas) then return true end
    local w, h = tex:GetSize()
    local point, relativeTo, _, x, y = tex:GetPoint(1)
    -- Secret in combat: unknown.
    if ns.AnySecret(w, h, point, x, y) then return nil end
    if not Near(w or 0, 128, 0.5) or not Near(h or 0, 64, 0.5) then return true end
    return point ~= "TOPLEFT" or relativeTo ~= frame or not Near(x or 0, 0, 0.5) or not Near(y or 0, -10, 0.5)
end

local function KeepParty()
    if not UF.active or not On("party") then return end
    local pool = PartyFrame and PartyFrame.PartyMemberFramePool
    if not pool then return end
    -- Empty until the party frame first shows; skips the pool's iterator.
    local active = pool.GetNumActive and pool:GetNumActive()
    if not ns.IsSecret(active) and active == 0 then return end
    local frames = UF.frames
    for frame in pool:EnumerateActive() do
        if frames[frame] and not InCombatLockdown() then PlacePartyName(frame, ns.PartyNameSize()) end
        local undone = frames[frame] and PartyArtUndone(frame)
        -- Unknown counts as undone for the cheap art, not the full skin.
        if undone or undone == nil and frames[frame] then
            Dress(frame.Texture, "partyFrame", PARTY_ART, frame)
            if frame.Portrait then ns.SetPointOnce(frame.Portrait, "TOPLEFT", frame, "TOPLEFT", 7, -14) end
            UF.DressGlow(frame.Flash, "partyFlash", PARTY_FLASH, frame)
            DressStatus(frame)
            PlaceRoleIcon(frame)
            PlaceDisconnect(frame)
            DrainPartyTrim(frame)
            if undone and not Busy() then SkinPartyMember(frame) end
        end
    end
end

-- Roster events land before the client lays the party out: redo on later frames; same-frame timers share one.
local function SkinPartySoon()
    if not UF.active or not On("party") then return end
    SkinParty()
    ns.Sched.AfterPerFrame("unitFrames.party", 0, SkinParty)
    ns.Sched.AfterPerFrame("unitFrames.party", 0.3, SkinParty)
end

local function RestoreParty()
    local pool = PartyFrame and PartyFrame.PartyMemberFramePool
    if not pool or not UF.taken.party then return end
    UF.taken.party = nil
    RestoreNames()
    for frame in pool:EnumerateActive() do
        UF.frames[frame] = nil
        DrainPartyTrim(frame, true)
        HideHost(frame)
        FadeKeys(frame, PARTY_CLIENT_BARS, 1)
    end
    ns.needsReload = true
end

UF.SkinPet, UF.SkinParty, UF.SkinPartySoon, UF.KeepParty, UF.RestoreParty = SkinPet, SkinParty, SkinPartySoon, KeepParty, RestoreParty
UF.DressPartyStatus = DressStatus
