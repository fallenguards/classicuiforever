local _, ns = ...

-- Shared unit frame state: our bars over the faded client ones; clicks, menus and auras stay the client's.

local FadeKeys, EachKey = ns.FadeKeys, ns.EachKey

local UF = {
    active = false,
    -- Set when combat refused a pass; PLAYER_REGEN_ENABLED runs the unit frames' own module (never every module's).
    combatPending = false,
    frames = {},    -- key -> { unit, frame, health, power[, bg] }
    taken = {},     -- party, raidManager -> true while our skin holds the game's parts (handed back once)
    keepers = {},   -- name -> fn(beat)
    FRAME_W = 232, FRAME_H = 100,
    BAR_W = 119, BAR_H = 12,
    -- Client frame is offset (19, -4) from the 1.x art: 1.x bars at (106, -41) land at (87, -45).
    HEALTH_Y = -45, POWER_Y = -56,
    -- Name and level text, off the host's top left.
    NAME_TEXT_Y = -30, LEVEL_TEXT_Y = -71,
    PORTRAIT = 64,
}
ns.UF = UF

-- Thick health bars: nil, "mana" (health over the mana slot, mana hidden) or "name" (over the name box, name above).
-- kind: "player", "target" or "focus", each picked under the option (on unless unchecked).
local THICK_KEYS = { player = "thickHealthPlayer", target = "thickHealthTarget", focus = "thickHealthFocus" }
function UF.Thick(kind)
    local db = ns.db
    if not (db and db.thickHealth == true) then return nil end
    local key = THICK_KEYS[kind]
    if not key or db[key] == false then return nil end
    return db.thickHealthMana == true and "mana" or "name"
end

-- The 1.x sheets with a thick copy (dev/tools/thick_frames.py); others keep their bars.
local THICK_SUFFIX = { mana = "ThickMana", name = "ThickName" }
local THICK_SHEETS = { targetingFrame = true, targetingElite = true, targetingRare = true, targetingRareElite = true }
function UF.ThickSheet(key, kind)
    local style = UF.Thick(kind)
    return (style and THICK_SHEETS[key]) and (key .. THICK_SUFFIX[style]) or key
end

-- Threat glow: 1.x art, or no file with Hide threat glow on, so the client's Show draws nothing (its number stays).
-- Each glow's last dress kept (weak keys) to redo it when the option turns.
local glowDress = setmetatable({}, { __mode = "k" })
function UF.DressGlow(tex, key, spec, rel, x, y, w, h, coords)
    ns.Dress(tex, key, spec, rel, x, y, w, h, coords)
    if not tex then return end
    local last = glowDress[tex]
    if not last then
        last = {}
        glowDress[tex] = last
    end
    last[1], last[2], last[3], last[4], last[5], last[6], last[7], last[8] = key, spec, rel, x, y, w, h, coords
    if ns.db and ns.db.hideThreatGlow == true then tex:SetTexture(nil) end
end

-- The options pass waits out a fight, where the glow shows; textures may change in one, so the option turns at once.
ns.OnToggle(function(key)
    if key ~= "hideThreatGlow" or not UF.active then return end
    for tex, last in pairs(glowDress) do
        UF.DressGlow(tex, last[1], last[2], last[3], last[4], last[5], last[6], last[7], last[8])
    end
end)

-- Per-frame toggles under the module switch.
local KEYS = { player = "unitFramePlayer", target = "unitFrameTarget", focus = "unitFrameFocus", pet = "unitFramePet",
    party = "unitFrameParty", boss = "unitFrameBoss" }
function UF.On(kind) return ns.db == nil or ns.db[KEYS[kind]] ~= false end

-- In combat unit frames and their children refuse points (blocked-addon warning): flag for after.
function UF.Busy()
    if not InCombatLockdown() then return false end
    UF.combatPending = true
    return true
end

------------------------------------------------------------------ keepers

-- Client rewrites are undone from our events, never a hook: a pass our code joins is refused unit health.
function UF.Keeper(key, fn)
    UF.keepers[key] = fn
    fn()
end

-- Player keepers skip the beat: every client write they undo runs from a driver event (Mainline/PlayerFrame.lua OnEvent).
local EVENT_KEEPERS = { ["player.art"] = true, ["player.anchors"] = true, ["player.level"] = true,
    ["player.status"] = true, ["player.role"] = true, ["player.pvp"] = true }
UF.EVENT_KEEPERS = EVENT_KEEPERS

-- beat: true on the edit mode beat (0.25 s), nil from an event.
function UF.KeepFrames(beat)
    if not UF.active then return end
    for key, fn in pairs(UF.keepers) do
        if not (beat and EVENT_KEEPERS[key]) then ns.SafeCall(fn, beat) end
    end
end

-- Kept client bars (pet) -> kind, re-dressed after the client's refresh; weak keys, never a field on its bar.
local keptBars = setmetatable({}, { __mode = "k" })

local function RecolorKept(bar)
    local kind = keptBars[bar]
    if not kind or not UF.active then return end
    ns.SetBarFill(bar)
    if kind == "health" then
        bar:SetStatusBarColor(0, 1, 0)
    else
        local unit = bar.unit or (bar:GetParent() and bar:GetParent().unit)
        if unit then bar:SetStatusBarColor(ns.PowerColor(unit)) end
    end
end

function UF.KeepBar(bar, kind)
    if not bar then return end
    keptBars[bar] = kind
    RecolorKept(bar)
end

-- The pet frame's unit: the pet, or the player while a vehicle takes the player frame (PlayerFrame.lua ToVehicleArt).
function UF.IsPetUnit(unit)
    return unit == "pet" or (PetFrame ~= nil and unit == PetFrame.unit)
end

-- The client repaints the pet bars white on its refresh events.
function UF.RepaintKept(unit)
    if not UF.IsPetUnit(unit) then return end
    RecolorKept(PetFrameHealthBar)
    RecolorKept(PetFrameManaBar)
end

------------------------------------------------------------------ bars

local ONCE, EVERY = { fill = "once" }, { fill = true }

-- Our child frame at parent.fcui[key], mouse off, filling the parent.
local function Child(parent, key, level)
    return ns.OwnFrame(parent, key, level, ONCE)
end
UF.Child = Child

-- Host for our bars, re-filled and re-levelled every pass.
function UF.Host(frame, level)
    return ns.OwnFrame(frame, "host", level, EVERY)
end

-- Texts get their own frame above the art; parented lower, the border covers them.
local function TextHolder(frame, above)
    return Child(frame, "texts", (above or frame):GetFrameLevel() + 3)
end

-- offsets: { point, x, y } per text; offsets.font a font object for all of them (small bars).
local function AttachTexts(bar, texts, offsets, textParent)
    for i, fs in ipairs(texts) do
        if fs then
            fs:SetParent(textParent or bar)
            fs:SetDrawLayer("OVERLAY")
            if offsets.font then fs:SetFontObject(offsets.font) end
            fs:ClearAllPoints()
            local o = offsets[i]
            fs:SetPoint(o[1], bar, o[1], o[2], o[3])
        end
    end
end

-- Forever re-anchors the target and focus right number to its parent's RIGHT -3 on each update (Camelot
-- UpdateHealthBarVisuals, 70790): each bar's texts get a parent ending where that lands on our right offset.
UF.CLIENT_RIGHT_X = -3
function UF.BarTextParent(holder, bar, offsets, power)
    local parent = Child(holder, power and "powerTexts" or "healthTexts", holder:GetFrameLevel())
    local right = offsets[3] and offsets[3][2] or 0
    parent:ClearAllPoints()
    parent:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    parent:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", right - UF.CLIENT_RIGHT_X, 0)
    return parent
end

-- Client texts onto our bar, plus our both-numbers hover strings.
function UF.BarTexts(frame, above, bar, texts, offsets, clientBar, owner, unit, power)
    local holder = TextHolder(frame, above)
    AttachTexts(bar, texts, offsets, UF.BarTextParent(holder, bar, offsets, power))
    UF.HoverBoth(clientBar, bar, holder, offsets, owner, unit, power)
end

local OVERLAY_BARS = { "MyHealPredictionBar", "OtherHealPredictionBar", "HealAbsorbBar", "TotalAbsorbBar" }
local OVERLAY_GLOWS = { "OverAbsorbGlow", "OverHealAbsorbGlow" }

-- The game lays each heal and absorb segment's mask off its own fill's end (StatusBarOverlaySegment.lua), on every
-- health change too; under ours that fill can run longer (Forever sizes its target bar by its container) and stand
-- thin. Watched while the segment shows: put back off our fill's end, the game's offset and width kept.
local function FollowOurFill(piece, clientBar, bar)
    local mask = piece.FillMask
    local theirs, ours = clientBar:GetStatusBarTexture(), bar:GetStatusBarTexture()
    if not (mask and theirs and ours) then return end
    local _, rel, _, x = mask:GetPoint(1)
    if rel ~= theirs then return end
    mask:ClearAllPoints()
    mask:SetPoint("TOPLEFT", ours, "TOPRIGHT", x or 0, 0)
    mask:SetPoint("BOTTOMLEFT", ours, "BOTTOMRIGHT", x or 0, 0)
end

-- Client heal prediction and absorb pieces follow our bar.
function UF.AttachOverlays(source, bar, mask)
    for _, key in ipairs(OVERLAY_BARS) do
        local piece = source[key]
        if piece then
            piece:SetParent(bar)
            piece:ClearAllPoints()
            piece:SetAllPoints(bar)
            if mask and piece.Fill and piece.Fill.RemoveMaskTexture then pcall(piece.Fill.RemoveMaskTexture, piece.Fill, mask) end
            if piece.Fill then ns.FillUnitTexture(piece.Fill) end
            if piece.FillMask then
                ns.Sched.Attach(piece, { name = "uf.healFollow", every = 0, fn = function() FollowOurFill(piece, source, bar) end })
            end
        end
    end
    for _, key in ipairs(OVERLAY_GLOWS) do
        local glow = source[key]
        if glow then
            glow:SetParent(bar)
            if mask and glow.RemoveMaskTexture then pcall(glow.RemoveMaskTexture, glow, mask) end
            glow:ClearAllPoints()
            if key == "OverAbsorbGlow" then
                glow:SetPoint("TOPLEFT", bar, "TOPRIGHT", -7, 0)
                glow:SetPoint("BOTTOMLEFT", bar, "BOTTOMRIGHT", -7, 0)
            else
                glow:SetPoint("TOPRIGHT", bar, "TOPLEFT", 7, 0)
                glow:SetPoint("BOTTOMRIGHT", bar, "BOTTOMLEFT", 7, 0)
            end
        end
    end
end

-- Health's top and height per style: the name box starts 19 over the health slot; the mana slot ends 11 under it.
local NAME_RISE, MANA_DROP = 19, 11
local NAME_ABOVE = 20   -- the name text's lift over the frame's top rail
local lays = setmetatable({}, { __mode = "k" })   -- unit frame -> { host, health, power, bg, x, bgY, bgH, powerTexts }

-- The bars for a style (nil: 1.x); the frame's host and spots as BuildBars left them.
function UF.LayBars(frame, style)
    local lay = lays[frame]
    if not lay or lay.style == (style or false) then return end
    -- Our bars hang under the protected unit frame: laid out of combat only, the change caught up after the fight.
    if UF.Busy() then return end
    lay.style = style or false
    local top = style == "name" and UF.HEALTH_Y + NAME_RISE or UF.HEALTH_Y
    local height = UF.BAR_H + (style == "name" and NAME_RISE or style == "mana" and MANA_DROP or 0)
    ns.SetPointOnce(lay.health, "TOPLEFT", lay.host, "TOPLEFT", lay.x, top)
    lay.health:SetHeight(height)
    -- Its own size too: re-placed at one corner (UF.HoldCover), it stays ours.
    if lay.clientHealth then lay.clientHealth:SetHeight(height) end
    local powerShown = style ~= "mana"
    ns.SetShownIf(lay.power, powerShown)
    -- Its faded client bar over the health bar there: the mouse goes through to health. Motion only, as the game makes
    -- it: a click goes on to the unit frame and opens its menu (#183).
    local client = lay.clientPower
    if client and client:IsMouseMotionEnabled() ~= powerShown then
        pcall(client.SetMouseMotionEnabled, client, powerShown)
    end
    if lay.clientPower and UF.HoverSensing then UF.HoverSensing(lay.clientPower, powerShown) end
    for _, fs in ipairs(lay.powerTexts or {}) do ns.SetAlphaIf(fs, powerShown and 1 or 0) end
    if lay.bg then
        local y = math.max(lay.bgY, top)
        lay.bg:SetSize(UF.BAR_W, lay.bgH + y - lay.bgY)
        ns.SetPointOnce(lay.bg, "TOPLEFT", lay.host, "TOPLEFT", lay.x, y)
    end
end

-- A client power bar hidden under a thick health bar ("mana" style): no hover numbers, its text kept hidden.
function UF.PowerHidden(clientBar)
    for _, lay in pairs(lays) do
        if lay.clientPower == clientBar then return lay.style == "mana" end
    end
    return false
end

-- The power bar's texts (client strings and our hover pair), hidden with it in the "mana" style.
function UF.PowerTexts(frame, texts)
    local lay = lays[frame]
    if not lay then return end
    local holder = frame.fcui and frame.fcui.texts
    local own = holder and holder.fcui
    lay.powerTexts = { texts[1], texts[2], texts[3], own and own.hoverPowerL, own and own.hoverPowerR }
    lay.style = nil
    UF.LayBars(frame, UF.Thick(lay.kind))
end

-- Dark backdrop under a bar pair.
function UF.BarBg(owner, sublevel, w, h, rel, x, y)
    local bg = ns.OwnTexture(owner, "barBg", "BACKGROUND", sublevel)
    bg:SetColorTexture(0, 0, 0, 0.5)
    bg:SetSize(w, h)
    ns.SetPointOnce(bg, "TOPLEFT", rel, "TOPLEFT", x, y)
    return bg
end

-- The faded client bar keeps the mouse (its hover shows the numbers), so it covers ours exactly.
function UF.Cover(clientBar, bar)
    ns.SetPointOnce(clientBar, "TOPLEFT", bar, "TOPLEFT", 0, 0)
    clientBar:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    clientBar:SetSize(bar:GetSize())
end

-- Forever's target and focus put their health bar back on each target change, in a fight too (Camelot TargetFrame.lua
-- UpdateHealthBarVisuals: its top left 3 over its container's, its own size kept). Container pinned under ours and the
-- size kept ours, it lands on ours: the heal and absorb fills, masked to that bar's texture, keep our height (thick).
local CLIENT_BAR_RISE = 3
function UF.HoldCover(container, bar)
    if not ns.OnForever() then return end
    container:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -CLIENT_BAR_RISE)
end

-- Bars under the art, art under icons and text; protected children are re-levelled only when different.
function UF.BuildBars(frame, container, contextual, x, bgH, bgY, unit, clientHealth, clientMana)
    local base = frame:GetFrameLevel()
    local host = UF.Host(frame, base + 1)
    ns.SetLevelIf(container, base + 3)
    ns.SetLevelIf(contextual, base + 4)
    local bg = UF.BarBg(host, nil, UF.BAR_W, bgH, host, x, bgY)
    local health = ns.CreateBar(host, "health", UF.BAR_W, UF.BAR_H)
    ns.SetPointOnce(health, "TOPLEFT", host, "TOPLEFT", x, UF.HEALTH_Y)
    health:SetStatusBarColor(ns.HealthColor(unit))
    local power = ns.CreateBar(host, "power", UF.BAR_W, UF.BAR_H)
    ns.SetPointOnce(power, "TOPLEFT", host, "TOPLEFT", x, UF.POWER_Y)
    if clientHealth then UF.Cover(clientHealth, health) end
    if clientMana then UF.Cover(clientMana, power) end
    lays[frame] = { host = host, health = health, power = power, bg = bg, x = x, bgY = bgY, bgH = bgH,
        powerTexts = lays[frame] and lays[frame].powerTexts, style = nil, kind = unit, clientPower = clientMana,
        clientHealth = clientHealth }
    UF.LayBars(frame, UF.Thick(unit))
    return host, health, power, bg
end

-- The name's top off the host: in its box, or over the frame when the health bar takes the box.
function UF.NameY(kind)
    return UF.NAME_TEXT_Y + (UF.Thick(kind) == "name" and NAME_ABOVE or 0)
end

-- There the threat percent's box (ThreatNumber.lua) covers the name on target and focus: while it shows, the name's
-- foot goes 1 over the box's top, whatever the name size.
local THREAT_KINDS = { target = true, focus = true }
function UF.NameSpot(kind)
    if THREAT_KINDS[kind] and UF.ThreatShown and UF.ThreatShown(kind) and UF.Thick(kind) == "name" then
        return "BOTTOMLEFT", UF.THREAT_BOX_TOP + 1
    end
    return "TOPLEFT", UF.NameY(kind)
end

-- Name size (option), on the client's small font; the client re-sets it on some updates.
ns.UNIT_NAME_MIN, ns.UNIT_NAME_MAX, ns.UNIT_NAME_SIZE = 8, 16, 10
function UF.NameFont(name)
    if not (name and GameFontNormalSmall) then return end
    local size = tonumber(ns.db and ns.db.unitNameSize) or ns.UNIT_NAME_SIZE
    local family = ns.FontFamily(GameFontNormalSmall, size)
    if family and name:GetFontObject() ~= family then ns.SetFontFamily(name, family) end
end

-- Client name text over our bars, above the art.
function UF.PlaceName(name, contextual, host, x, kind)
    if not name then return end
    name:SetParent(contextual)
    name:SetWidth(100)
    name:SetJustifyH("CENTER")
    local point, y = UF.NameSpot(kind)
    ns.SetPointOnce(name, point, host, "TOPLEFT", x, y)
    UF.NameFont(name)
end

-- Client level text in the circle by the portrait, above the art.
function UF.PlaceLevel(level, contextual, host, x, layer)
    if not level then return end
    level:SetParent(contextual)
    if layer then level:SetDrawLayer(layer) end
    level:SetFontObject("GameFontNormalSmall")
    level:SetJustifyH("CENTER")
    ns.SetPointOnce(level, "CENTER", host, "TOPLEFT", x, UF.LEVEL_TEXT_Y)
end

-- Back to the modern look: hide our bar host.
function UF.HideHost(frame)
    if frame and frame.fcui and frame.fcui.host then frame.fcui.host:Hide() end
end

------------------------------------------------------------------ PvP

-- Retail's gold faction circle covers the level spot (1.x kept the level); unnamed in client Lua, so faded on every pass.
local PVP_PARTS = { "PlayerFrameContentMain", "PlayerFrameContentContextual", "TargetFrameContentMain", "TargetFrameContentContextual" }
local PVP_CIRCLE = { "PvpBackgroundCircle", "PvpBackgroundIcon" }
local PVP_BADGES = { "PrestigePortrait", "PrestigeBadge" }

local function EachPvpCircle(frame, fn)
    local content = frame.PlayerFrameContent or frame.TargetFrameContent
    if not content then return end
    for i = 1, #PVP_PARTS do
        local part = content[PVP_PARTS[i]]
        if part then EachKey(part, PVP_CIRCLE, fn) end
    end
end

local function FadePvpCircle(frame)
    EachPvpCircle(frame, ns.Fade)
end
UF.FadePvpCircle = FadePvpCircle

-- Honor badge over the portrait; 1.x had none.
function UF.FadePvpBadges(contextual)
    FadeKeys(contextual, PVP_BADGES)
end

-- frame -> pieces its last walk faded. Only fixed keyed regions ever carry a SmallCircle atlas, so the beat replays them.
local pvpPieces = setmetatable({}, { __mode = "k" })
local collected

local function Collect(region)
    if not region.SetAlpha then return end
    region:SetAlpha(0)
    collected[#collected + 1] = region
end

-- Badges, PvP circles and SmallCircle art of circles1/circles2: walked and kept off the beat, replayed on it.
function UF.FadePvpPieces(frame, contextual, beat, circles1, circles2)
    local list = pvpPieces[frame]
    if beat and list then
        for i = 1, #list do list[i]:SetAlpha(0) end
        return
    end
    if list then
        wipe(list)
    else
        list = {}
        pvpPieces[frame] = list
    end
    collected = list
    EachKey(contextual, PVP_BADGES, Collect)
    EachPvpCircle(frame, Collect)
    if circles1 then ns.FadeAtlas(circles1, "smallcircle", false, Collect) end
    if circles2 then ns.FadeAtlas(circles2, "smallcircle", false, Collect) end
    collected = nil
end

-- Our 1.x faction emblem above the art: with an honor level the client swaps its icon for the badge we fade.
local PVP_ART = {
    Horde = "Interface\\TargetingFrame\\UI-PVP-Horde",
    Alliance = "Interface\\TargetingFrame\\UI-PVP-Alliance",
    FFA = "Interface\\TargetingFrame\\UI-PVP-FFA",
}

local function PvpArtOf(unit)
    if UnitIsPVPFreeForAll and UnitIsPVPFreeForAll(unit) then return PVP_ART.FFA end
    if UnitIsPVP(unit) then return PVP_ART[UnitFactionGroup(unit) or ""] end
    return nil
end

-- Emblem for the unit's flag: nil for none, false when the lookup errors (secret) and the client's icon stays.
local function PvpArt(unit)
    local ok, art = pcall(PvpArtOf, unit)
    if not ok then return false end
    return art
end

-- Our emblem's last art and anchor frame: only OwnPvpIcon writes them.
local emblemArt = setmetatable({}, { __mode = "k" })
local emblemAt = setmetatable({}, { __mode = "k" })

local GetHonorRewardInfo = C_PvP and C_PvP.GetHonorRewardInfo
local HONOR_RINGS = { Alliance = "honorsystem-portrait-alliance", Horde = "honorsystem-portrait-horde" }
local MERCENARY_SIDE = { Alliance = "Horde", Horde = "Alliance" }

-- Honor badge (retail): the ring atlas and badge file, nil with none or unreadable. The game's helper decides the
-- showing but hands addons no art (nil fields, /fcuidev honor): looked up as the client does.
local function HonorArt(unit)
    local util = not ns.OnForever() and ns.db.honorBadge == true and _G.UnitFrameUtil
    local info = util and util.GetUnitPvPIndicatorDisplayInfo and util.GetUnitPvPIndicatorDisplayInfo(unit, unit == "player")
    if not info or ns.IsSecret(info.showPrestigePortrait) or not info.showPrestigePortrait then return nil end
    local level, faction = UnitHonorLevel(unit), UnitFactionGroup(unit)
    if ns.AnySecret(level, faction, info.isFreeForAll) or not GetHonorRewardInfo then return nil end
    local reward = GetHonorRewardInfo(level)
    local badge = reward and reward.badgeFileDataID
    if not badge or ns.IsSecret(badge) then return nil end
    if unit == "player" and UnitIsMercenary(unit) then faction = MERCENARY_SIDE[faction] end
    local ring = info.isFreeForAll and "honorsystem-portrait-neutral" or HONOR_RINGS[faction]
    if not ring then return nil end
    return ring, badge
end

-- The game's ring and badge sizes, centered where our emblem's crest is drawn (20, 20.5 into its sheet).
local function ShowHonor(holder, icon, ringArt, badgeArt)
    local own = holder.fcui
    if not ringArt then
        if own and own.honorRing then
            own.honorRing:Hide()
            own.honorBadge:Hide()
        end
        return
    end
    local ring = ns.OwnTexture(holder, "honorRing", "OVERLAY", 1)
    local badge = ns.OwnTexture(holder, "honorBadge", "OVERLAY", 2)
    if emblemArt[ring] ~= ringArt then
        ring:SetAtlas(ringArt)
        ring:SetSize(50, 52)
        emblemArt[ring] = ringArt
    end
    if emblemArt[badge] ~= badgeArt then
        badge:SetTexture(badgeArt)
        badge:SetSize(30, 30)
        emblemArt[badge] = badgeArt
    end
    ns.SetPointIf(ring, "CENTER", icon, "TOPLEFT", 20, -20.5)
    ns.SetPointIf(badge, "CENTER", ring, "CENTER", 0, 0)
    ring:Show()
    badge:Show()
end

function UF.OwnPvpIcon(frame, holder, unit, clientIcon, point, x, y)
    if not holder then return nil end
    local icon = ns.OwnTexture(holder, "pvpIcon", "OVERLAY")
    local art = PvpArt(unit)
    if art == false then
        icon:Hide()
        ShowHonor(holder)
        ns.Unfade(clientIcon)
        return nil
    end
    ns.Fade(clientIcon)
    if not art then
        icon:Hide()
        ShowHonor(holder)
        return nil
    end
    if emblemArt[icon] ~= art then
        icon:SetTexture(art)
        -- Never mirrored (the Alliance crest would show it); caller offsets allow for the emblem's top-left spot in its sheet.
        icon:SetTexCoord(0, 1, 0, 1)
        icon:SetSize(64, 64)
        emblemArt[icon] = art
    end
    if emblemAt[icon] ~= frame then
        ns.SetPointIf(icon, point, frame, point, x, y)
        emblemAt[icon] = frame
    end
    -- With the honor badge shown the emblem stays placed, hidden: the PvP timer hangs on it.
    local ringArt, badgeArt = HonorArt(unit)
    icon:SetShown(ringArt == nil)
    ShowHonor(holder, icon, ringArt, badgeArt)
    return icon
end

function UF.HideOwnPvp(frame)
    local holder = frame and frame.fcui and frame.fcui.texts
    local own = holder and holder.fcui
    if not own then return end
    if own.pvpIcon then own.pvpIcon:Hide() end
    ShowHonor(holder)
end

------------------------------------------------------------------ fills

local function Update(entry, what)
    if not entry or not UnitExists(entry.unit) then return end
    if entry.frame and what == nil then FadePvpCircle(entry.frame) end
    if what ~= "power" and entry.health then ns.SetHealth(entry.health, entry.unit) end
    if what ~= "health" and entry.power then ns.SetPower(entry.power, entry.unit) end
end
UF.Update = Update

function UF.UpdateAll()
    for _, entry in pairs(UF.frames) do Update(entry) end
end
