local _, ns = ...

-- 1.x plate: 128x16 border with the level in its right slot, 103.75x10 health bar, name above, cast bar below.
-- We re-lay the client plate's pieces and fade its retail art; locked plates (friends in dungeons) stay the game's.

local Dress, DressNew, FadeKeys, IsSecret = ns.Dress, ns.DressNew, ns.FadeKeys, ns.IsSecret

local BORDER_W, BORDER_H = 128, 16
-- Era's classic plate: the bar 3.5 and 20.75 in from the border's ends, 0.5 above its 3-each centring.
local INSET_L, INSET_R, INSET_T, INSET_B = 3.5, 20.75, 2.5, 3.5
local BAR_W, BAR_H = BORDER_W - INSET_L - INSET_R, BORDER_H - INSET_T - INSET_B
local BORDER_GAP = 2       -- health border to cast border
local NAME_GAP = 2         -- name bottom above the border top
local AURA_GAP = 4         -- debuff row above the name
-- Level slot spans 109-124 of the sheet's 128: centre 11.5 from the right.
local LEVEL_X = -11.5
local ICON_SIZE = 14
-- Cast border has no level slot: the left half twice, the second mirrored; the bar runs into the slot's width.
local CAST_EXTRA = INSET_R - INSET_L
-- Era's classic cast bar: its own border under the health border, the icon 11.5 in at its left slot, a half-black
-- backing, the old spark, 4 between the health and cast boxes. Cast bar: icon beside it gives ours before back.
local ERA_CAST_GAP, ERA_ICON_X = 4, 11.5
local CAST_SPARK, CAST_SPARK_SIZE = "Interface\\CastingBar\\UI-CastingBar-Spark", 32
-- Era's shield on a cast that cannot be interrupted: the old small shield around the bar, the icon kept.
local SHIELD_L, SHIELD_T, SHIELD_R, SHIELD_B = 20, 11, 13, 13
-- Era brightens the fill of the target's plate and the moused-over one: the fill's own file added at a quarter.
local GLOW = { own = "glow", layer = "OVERLAY", sublevel = 0, blend = "ADD", alpha = 0.25, fill = true }
-- Under the icon and text (OVERLAY 1) as Era's (OVERLAY -1): its icon slot is filled art.
local CAST_BORDER = { own = "castBorder", layer = "OVERLAY", sublevel = -1, coords = { 0, 1, 0.5, 1 }, point = "TOPLEFT",
    x = -INSET_R, y = INSET_T, point2 = "BOTTOMRIGHT", x2 = INSET_L, y2 = -INSET_B, show = true }

local FULL = { 0, 1, 0, 1 }
local BORDER = { own = "border", layer = "OVERLAY", sublevel = 2, coords = { 0, 1, 0.5, 1 }, point = "TOPLEFT", x = -INSET_L, y = INSET_T,
    point2 = "BOTTOMRIGHT", x2 = INSET_R, y2 = -INSET_B, show = true }
local BORDER_L = { own = "borderL", layer = "OVERLAY", sublevel = 2, w = BORDER_W / 2, h = BORDER_H, coords = { 0, 0.5, 0.5, 1 },
    point = "TOPLEFT", x = -INSET_L, y = INSET_T, show = true }
local BORDER_R = { own = "borderR", layer = "OVERLAY", sublevel = 2, w = BORDER_W / 2, h = BORDER_H, coords = { 0.5, 0, 0.5, 1 },
    point = "TOPRIGHT", x = INSET_L, y = INSET_T, show = true }
local BAR_FILL = { coords = FULL }
local HEALTH_ART = { "bgTexture", "selectedBorder", "deselectedOverlay" }
-- The game's health numbers, shown by its Nameplate Information setting: over our border.
local HEALTH_TEXTS = { "Text", "LeftText", "RightText" }
-- Health numbers pick: each number's side and, sharing one, which stands at the edge. The game names them backwards:
-- RightText holds the value, LeftText the percent, Text one number alone (Blizzard_NamePlateUnitFrame.lua).
local TEXT_IN, TEXT_GAP = 4, 2
local HEALTH_LAYOUTS = {
    plateHealthTextRight = { value = "RIGHT", percent = "RIGHT", edge = "percent" },
    plateHealthTextRightSwap = { value = "RIGHT", percent = "RIGHT", edge = "value" },
    plateHealthTextSplit = { value = "LEFT", percent = "RIGHT" },
    plateHealthTextSplitSwap = { value = "RIGHT", percent = "LEFT" },
    plateHealthTextLeft = { value = "LEFT", percent = "LEFT", edge = "value" },
    plateHealthTextLeftSwap = { value = "LEFT", percent = "LEFT", edge = "percent" },
}
local HEALTH_LAYOUT_ORDER = { "plateHealthTextRight", "plateHealthTextRightSwap", "plateHealthTextSplit",
    "plateHealthTextSplitSwap", "plateHealthTextLeft", "plateHealthTextLeftSwap" }

local function AtEdge(text, health, side)
    ns.SetPointOnce(text, side, health, side, side == "LEFT" and TEXT_IN or -TEXT_IN, 0)
end

local function PlaceHealthTexts(health)
    local value, percent, single = health.RightText, health.LeftText, health.Text
    if not (value and percent and single) then return end
    local lay = HEALTH_LAYOUTS.plateHealthTextRight
    for _, key in ipairs(HEALTH_LAYOUT_ORDER) do
        if ns.db[key] then
            lay = HEALTH_LAYOUTS[key]
            break
        end
    end
    if lay.value == lay.percent then
        local outer, inner = percent, value
        if lay.edge == "value" then outer, inner = value, percent end
        AtEdge(outer, health, lay.value)
        if lay.value == "RIGHT" then
            ns.SetPointOnce(inner, "RIGHT", outer, "LEFT", -TEXT_GAP, 0)
        else
            ns.SetPointOnce(inner, "LEFT", outer, "RIGHT", TEXT_GAP, 0)
        end
    else
        AtEdge(value, health, lay.value)
        AtEdge(percent, health, lay.percent)
    end
    -- One number alone stands on that number's side (the game's own flags say which shows).
    AtEdge(single, health, health.showPercentage and not health.showNumeric and lay.percent or lay.value)
end
-- The client's classic-style glow too: ours shows in every style, theirs would add to it.
local BADGES = { "LevelFrame", "PlayerLevelDiffFrame", "ClassificationFrame", "selectionHighlight" }
local CAST_ART = { "Background", "Border" }
local PLATE_EVENTS = { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
    "UNIT_LEVEL", "PLAYER_TARGET_CHANGED", "UNIT_FACTION", "UNIT_FLAGS",
    "PLAYER_FOCUS_CHANGED", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "CVAR_UPDATE",
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
    "UNIT_SPELLCAST_INTERRUPTIBLE", "UPDATE_MOUSEOVER_UNIT", "GLOBAL_MOUSE_UP" }
local CAST_EVENTS = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_START = true,
    UNIT_SPELLCAST_CHANNEL_STOP = true, UNIT_SPELLCAST_INTERRUPTED = true, UNIT_SPELLCAST_NOT_INTERRUPTIBLE = true,
    UNIT_SPELLCAST_INTERRUPTIBLE = true }

-- The game's nameplate Size (Small..Huge) one classic-style step up: Forever's default (Small) draws Era's (Medium).
local SIZE_CVAR = "nameplateSize"
local SIZE_SCALES = { 1.0, 1.25, 1.4, 1.6, 1.8 }
-- Read at most once a second (every plate asks on every re-lay); CVAR_UPDATE clears it.
local plateScale, plateScaleAt = nil, 0
local function PlateScale()
    local now = GetTime()
    if plateScale and now - plateScaleAt < 1 then return plateScale end
    local value = tonumber(ns.GetCVar(SIZE_CVAR))
    plateScale, plateScaleAt = SIZE_SCALES[value or 1] or 1, now
    return plateScale
end

-- Shared with NamePlateText.lua and NamePlateOptions.lua; active is written only by SetActive.
local NP = { active = false, PlateScale = PlateScale }
ns.NP = NP

local skinned = setmetatable({}, { __mode = "k" })

local Forbidden = ns.IsForbidden

-- The settings sample plate's "preview" token makes the lookup error: that is no plate.
local function PlateFor(unitToken)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unitToken)
    return ok and plate and plate.UnitFrame or nil
end

-- Our own textures on a plate's bars keep their art through plate reuse: drawn on a bar's first layout and after any
-- toggle, not on every layout (#127). The game's own pieces (fill, spark, shield) are still set each time.
local artStamp = 0
ns.OnToggle(function() artStamp = artStamp + 1 end)
local healthDrawn = setmetatable({}, { __mode = "k" })
local castDrawn = setmetatable({}, { __mode = "k" })
local dragonDrawn = setmetatable({}, { __mode = "k" })   -- health bar -> the dragon key drawn at artStamp

-- Border sheet around a bar, above its fill.
local function Border(bar)
    return (DressNew(bar, "nameplateBorder", BORDER))
end

local function CastBorder(bar)
    local own = bar.fcui
    if own and own.border then own.border:Hide() end
    if own and own.castBorder then own.castBorder:Hide() end
    local left = DressNew(bar, "nameplateBorder", BORDER_L)
    DressNew(bar, "nameplateBorder", BORDER_R)
    return left
end

local function EraCastBorder(bar)
    local own = bar.fcui
    for _, key in ipairs({ "border", "borderL", "borderR" }) do
        if own and own[key] then own[key]:Hide() end
    end
    return DressNew(bar, "nameplateCastBorder", CAST_BORDER)
end

local function OldCast() return ns.db.plateCastBeside == true end
-- The plates' cast bars ours, or left whole to the game and any addon that styles them (the option): as the session
-- started, until the next /reload (Core/Defaults.lua RELOAD_KEYS), so nothing of ours is left half on.
local function CastOurs() return ns.ModuleInForce("plateCastBar") end

-- The client's spark (its pip) to the old spark and back; what it had kept to give back.
local sparkWas = setmetatable({}, { __mode = "k" })
local function OldSpark(cast, on)
    local spark = cast.Spark
    if not spark then return end
    if on then
        if not sparkWas[spark] then sparkWas[spark] = { spark:GetAtlas(), spark:GetWidth(), spark:GetHeight() } end
        spark:SetTexture(CAST_SPARK)
        spark:SetSize(CAST_SPARK_SIZE, CAST_SPARK_SIZE)
    elseif sparkWas[spark] then
        local was = sparkWas[spark]
        sparkWas[spark] = nil
        if was[1] and not IsSecret(was[1]) then spark:SetAtlas(was[1]) end
        spark:SetSize(was[2], was[3])
    end
end

-- The client's shield (a badge at the icon) to Era's round the bar and back: set blind (restricted region), back as its setup lays it.
local CLIENT_SHIELD, CLIENT_SHIELD_W, CLIENT_SHIELD_H = "nameplates-InterruptShield", 10, 12
local shieldTaken = setmetatable({}, { __mode = "k" })
local function EraShield(cast, on)
    local shield = cast.BorderShield
    if not shield then return end
    if on then
        shieldTaken[shield] = true
        Dress(shield, "castSmallShield", BAR_FILL)
        shield:SetSize(0, 0)
        shield:ClearAllPoints()
        shield:SetPoint("TOPLEFT", cast, "TOPLEFT", -SHIELD_L, SHIELD_T)
        shield:SetPoint("BOTTOMRIGHT", cast, "BOTTOMRIGHT", SHIELD_R, -SHIELD_B)
    elseif shieldTaken[shield] then
        shieldTaken[shield] = nil
        ns.UntintBronze(shield)
        ns.UnswapBronze(shield)
        shield:SetAtlas(CLIENT_SHIELD)
        local setup = _G.NamePlateSetupOptions
        shield:SetSize(setup and setup.castBarShieldWidth or CLIENT_SHIELD_W,
            setup and setup.castBarShieldHeight or CLIENT_SHIELD_H)
        shield:ClearAllPoints()
        if cast.Icon then shield:SetPoint("RIGHT", cast.Icon, "RIGHT", 0, 0) end
    end
end

-- Era's glow on the target's plate and the moused-over one, looked up afresh for each pass.
local glowTarget, glowOver
local function GlowPlate(unitFrame)
    local glow = ns.Path(unitFrame, "HealthBarsContainer", "healthBar", "fcui", "glow")
    if glow then glow:SetShown(unitFrame == glowTarget or unitFrame == glowOver) end
end

local function LookGlows()
    glowTarget, glowOver = PlateFor("target"), PlateFor("mouseover")
end

local function Glow(unitFrame, health, fresh)
    local fill = health.barTexture or health:GetStatusBarTexture()
    if not fill then return end
    if fresh then DressNew(health, "barFill", GLOW, fill):SetIgnoreParentAlpha(true) end
    LookGlows()
    GlowPlate(unitFrame)
end

local function ShadedFill(bar)
    local tex = bar.barTexture or (bar.GetStatusBarTexture and bar:GetStatusBarTexture())
    if not tex then return end
    tex:SetAtlas(nil)
    Dress(tex, "barFill", BAR_FILL)
end

local function UpdateLevel(unitFrame)
    local own = unitFrame.fcui
    local level, skull = own and own.level, own and own.skull
    if not level or not unitFrame.unit then return end
    -- The target frame's rule: the effective level shown, a skull where it or UnitLevel says "??" (bosses, friends too).
    local lvl = (UnitEffectiveLevel or UnitLevel)(unitFrame.unit)
    if lvl == nil or IsSecret(lvl) then
        level:SetText("")
        skull:Hide()
        return
    end
    if ns.SkullLevel(lvl, unitFrame.unit) or ns.SkullLevel(UnitLevel(unitFrame.unit), unitFrame.unit) then
        level:SetText("")
        skull:Show()
        return
    end
    skull:Hide()
    level:SetText(lvl)
    -- Target frame colour by unit (by level this client says yellow where the frame shows green); gold if not attackable.
    local color
    local foe = UnitCanAttack("player", unitFrame.unit)
    if IsSecret(foe) then foe = false end
    if foe then
        local rate = C_PlayerInfo and C_PlayerInfo.GetContentDifficultyCreatureForPlayer
        if rate and GetDifficultyColor then
            local ok, difficulty = pcall(rate, unitFrame.unit)
            if ok and difficulty then color = GetDifficultyColor(difficulty) end
        end
        if not color and GetCreatureDifficultyColor then color = GetCreatureDifficultyColor(lvl) end
        color = ns.EraLevelColor(color)
    end
    if color then level:SetTextColor(color.r, color.g, color.b) else level:SetTextColor(1, 0.82, 0) end
end

-- Elite dragons (an option, as Mists of Pandaria drew them): gold round an elite's level, silver round a rare's, under
-- the border. The 64x32 art (drawn 37x27 from its top left) hugs the level box's right end; its top left from the level's centre.
local DRAGON_X = -12.5
local DRAGON_Y = 12
local DRAGON_WIDTH = 57.5
local DRAGON_HEIGHT = 29
local DRAGON = { own = "dragon", layer = "OVERLAY", sublevel = 1, w = DRAGON_WIDTH, h = DRAGON_HEIGHT, coords = FULL,
    point = "TOPLEFT", relPoint = "RIGHT", x = LEVEL_X + DRAGON_X, y = DRAGON_Y }
local DRAGON_KEY = { elite = "plateElite", worldboss = "plateElite", rare = "plateRare", rareelite = "plateRare" }

local function UpdateDragon(unitFrame, health)
    local own = health.fcui
    local border = own and own.border
    if not border then return end
    local kind = ns.db and ns.db.plateDragons == true and unitFrame.unit and UnitClassification(unitFrame.unit)
    if IsSecret(kind) then kind = nil end
    local key = kind and DRAGON_KEY[kind]
    if key and (dragonDrawn[health] ~= key or healthDrawn[health] ~= artStamp) then
        DressNew(health, key, DRAGON, border)
        dragonDrawn[health] = key
    end
    if own.dragon then ns.SetShownIf(own.dragon, key ~= nil) end
end

-- Crowd control icons: the client puts them 5 past the bar, on our level slot. Past the level (and a dragon's tip) or
-- in the debuff row. Gaps in plate units: the border art ends 2 in from its edge.
local CC_FRAMES = { "CrowdControlListFrame", "LossOfControlFrame" }
local CC_GAP, CLIENT_CC_GAP = 2, 5
local DRAGON_TIP = LEVEL_X + DRAGON_X + DRAGON_WIDTH * 37 / 64

local function PlaceCrowdControl(unitFrame)
    local auras = unitFrame.AurasFrame
    local health = ns.Path(unitFrame, "HealthBarsContainer", "healthBar")
    local own = health and health.fcui
    local border = own and own.border
    if not auras or not border then return end
    local scale = PlateScale()
    for _, key in ipairs(CC_FRAMES) do
        local icons = auras[key]
        if icons and ns.db.plateCCAbove == true and auras.DebuffListFrame then
            ns.SetPointIf(icons, "BOTTOMLEFT", auras.DebuffListFrame, "BOTTOMRIGHT", CC_GAP, 0)
        elseif icons then
            local tip = own.dragon and own.dragon:IsShown() and DRAGON_TIP or 0
            ns.SetPointIf(icons, "LEFT", border, "RIGHT", (tip + CC_GAP) * scale, 0)
        end
    end
end

-- The client's own spot back, as its next anchor pass lays it.
local function UnplaceCrowdControl(unitFrame)
    local auras, container = unitFrame.AurasFrame, unitFrame.HealthBarsContainer
    if not auras or not container then return end
    for _, key in ipairs(CC_FRAMES) do
        if auras[key] then ns.SetPointIf(auras[key], "LEFT", container, "RIGHT", CLIENT_CC_GAP, 0) end
    end
end

-- The client's bottom-up chain at 1.x sizes, bars scaled by Size; name and auras keep the client's sizing.
local function LayChain(unitFrame, castContainer, container, health)
    local scale = PlateScale()
    ns.SetScaleIf(container, scale)
    ns.SetSizeIf(container, BAR_W, BAR_H)
    ns.SetTwoPointsIf(health, "TOPLEFT", container, "TOPLEFT", 0, 0, "BOTTOMRIGHT", container, "BOTTOMRIGHT", 0, 0)
    -- The cast bar left to the game: it and the health bar keep the game's own places.
    if not CastOurs() then return end
    ns.SetScaleIf(castContainer, scale)
    ns.SetSizeIf(castContainer, BAR_W, BAR_H)
    ns.SetPointIf(castContainer, "BOTTOM", unitFrame, "BOTTOM", 0, INSET_B)
    ns.SetPointIf(container, "BOTTOM", castContainer, "TOP", 0,
        OldCast() and INSET_T + BORDER_GAP + INSET_B or ERA_CAST_GAP)
end

-- Plate -> its cast was interrupted, till the next one starts (from our event watch: plates are never hooked).
local castCut = setmetatable({}, { __mode = "k" })

-- The game's "cast at you" glow (#223), shown by a value kept secret: its own texture wears a red copy of our border.
-- With the icon beside, the old border has no slot (#276): Era's cast border cut past its slot (columns 20 to 125), its
-- gold lines on the old border's, 3 in from each end; it ran 17 past the right end there.
local AIM = { layer = "OVERLAY", sublevel = 0, point = "TOPLEFT", y = INSET_T, point2 = "BOTTOMRIGHT", y2 = -INSET_B,
    blend = "ADD", vertex = { 1, 0.35, 0.2 } }
local AIM_ERA, AIM_OLD, AIM_OLD_IN = { 0, 1, 0.5, 1 }, { 20 / 128, 125 / 128, 0.5, 1 }, 3
local AIM_ATLAS = "ui-hud-nameplates-targetedbyenemy"
local function AimGlow(cast, old)
    local aim = cast.CastTargetIndicator
    if not aim then return end
    if old then
        AIM.coords, AIM.x, AIM.x2 = AIM_OLD, AIM_OLD_IN - INSET_L, INSET_L - AIM_OLD_IN
    else
        AIM.coords, AIM.x, AIM.x2 = AIM_ERA, -INSET_R, INSET_L
    end
    Dress(aim, "nameplateCastBorder", AIM)
end

-- Cast bar: same fill and border, icon to the left, text inside.
local function LayCast(castContainer, unitFrame)
    local cast = castContainer.castBar
    if not cast or not CastOurs() then return end
    local old = OldCast()
    ns.SetTwoPointsIf(cast, "TOPLEFT", castContainer, "TOPLEFT", old and 0 or CAST_EXTRA, 0, "BOTTOMRIGHT", castContainer,
        "BOTTOMRIGHT", CAST_EXTRA, 0)
    ShadedFill(cast)
    -- 1.x yellow cast, green channel, red and full once interrupted (on our own 0 to 1: its range is secret).
    if castCut[unitFrame] then
        ns.SetBarColorIf(cast, 1, 0, 0)
        cast:SetMinMaxValues(0, 1)
        cast:SetValue(1)
        if cast.Text and not ns.ModuleSetting("castBarInterrupter") then cast.Text:SetText(INTERRUPTED) end
    elseif cast.channeling then
        ns.SetBarColorIf(cast, 0, 1, 0)
    else
        ns.SetBarColorIf(cast, 1, 0.7, 0)
    end
    local castBorder
    if castDrawn[cast] ~= artStamp then
        castDrawn[cast] = artStamp
        castBorder = old and CastBorder(cast) or EraCastBorder(cast)
        local back = ns.OwnTexture(cast, "castBack", "BACKGROUND", -1)
        back:SetColorTexture(0, 0, 0, 0.5)
        back:SetAllPoints(cast)
        back:SetShown(not old)
    else
        castBorder = old and cast.fcui.borderL or cast.fcui.castBorder
    end
    FadeKeys(cast, CAST_ART)
    OldSpark(cast, not old)
    EraShield(cast, not old)
    AimGlow(cast, old)
    if cast.Icon then
        ns.SetSizeIf(cast.Icon, ICON_SIZE, ICON_SIZE)
        if old then
            ns.SetPointIf(cast.Icon, "RIGHT", castBorder, "LEFT", -1, 0)
        else
            ns.SetPointIf(cast.Icon, "CENTER", castBorder, "LEFT", ERA_ICON_X, 0)
            -- Era keeps the icon on a cast that cannot be interrupted; the client's own style hides it.
            if cast.showIcon ~= false and (cast.casting or cast.channeling) then cast.Icon:Show() end
        end
    end
    if cast.Text then
        ns.SetPointIf(cast.Text, "CENTER", cast, "CENTER", 0, 0)
        cast.Text:SetJustifyH("CENTER")
    end
    if cast.CastTargetNameText then ns.SetAlphaIf(cast.CastTargetNameText, 0) end
end

-- Plate pieces, nil for a plate we leave alone.
local function Pieces(unitFrame)
    if not NP.active or Forbidden(unitFrame) then return nil end
    local container = unitFrame.HealthBarsContainer
    local health = container and container.healthBar
    local castContainer = unitFrame.CastBarsContainer
    if not health or not castContainer then return nil end
    return container, health, castContainer
end

-- A cast starting or ending moves only the chain and the cast bar.
local function CastLayout(unitFrame)
    local container, health, castContainer = Pieces(unitFrame)
    if not container or not CastOurs() then return end
    LayChain(unitFrame, castContainer, container, health)
    LayCast(castContainer, unitFrame)
end

-- Runs after the client has anchored the unit frame.
local function Layout(unitFrame)
    local container, health, castContainer = Pieces(unitFrame)
    if not container then return end
    unitFrame.fcui = unitFrame.fcui or {}
    local own = unitFrame.fcui

    LayChain(unitFrame, castContainer, container, health)

    local fresh = healthDrawn[health] ~= artStamp
    ShadedFill(health)
    Glow(unitFrame, health, fresh)
    NP.ClassColor(unitFrame)
    local border = fresh and Border(health) or health.fcui.border
    FadeKeys(health, HEALTH_ART)
    for _, key in ipairs(HEALTH_TEXTS) do
        local text = health[key]
        if text then text:SetDrawLayer("OVERLAY", 4) end
    end
    PlaceHealthTexts(health)
    FadeKeys(unitFrame, BADGES)

    -- Level in the border slot, a skull when unknown.
    local level = own.level
    if not level then
        level = health:CreateFontString(nil, "OVERLAY", "SystemFont_NamePlateLevel")
        level:SetDrawLayer("OVERLAY", 3)
        own.level = level
        local skull = health:CreateTexture(nil, "OVERLAY", nil, 3)
        skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
        skull:SetSize(12, 12)
        skull:Hide()
        own.skull = skull
    end
    if fresh then NP.TextShadow(level) end
    ns.SetPointIf(level, "CENTER", border, "RIGHT", LEVEL_X, 0)
    ns.SetPointIf(own.skull, "CENTER", border, "RIGHT", LEVEL_X, 0)
    UpdateLevel(unitFrame)
    UpdateDragon(unitFrame, health)
    healthDrawn[health] = artStamp

    -- Name centred above the border, sized to its text; debuffs above it.
    local name = unitFrame.name
    if name then
        ns.SetPointIf(name, "BOTTOM", border, "TOP", 0, NAME_GAP)
        name:SetWidth(0)
        name:SetJustifyH("CENTER")
        NP.TextShadow(name)
        NP.NameSize(name, own)
        local debuffs = ns.Path(unitFrame, "AurasFrame", "DebuffListFrame")
        if debuffs then
            ns.SetTwoPointsIf(debuffs, "LEFT", border, "LEFT", 0, 0, "BOTTOM", name, "TOP", 0, AURA_GAP)
        end
    end
    PlaceCrowdControl(unitFrame)

    LayCast(castContainer, unitFrame)
end

-- From our passes, never a client hook: a pass our code joins is refused unit health for the rest of it.
local function SkinPlate(unitFrame)
    if not NP.active or Forbidden(unitFrame) then return end
    skinned[unitFrame] = true
    Layout(unitFrame)
end

local function LivePlate(unit)
    local unitFrame = unit and PlateFor(unit)
    if unitFrame and not Forbidden(unitFrame) then return unitFrame end
end
NP.LivePlate = LivePlate

-- Every plate on screen; forbidden ones only with withForbidden. Returns how many fn saw.
local function EachPlate(fn, withForbidden)
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return 0 end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then return 0 end
    local seen = 0
    for _, plate in ipairs(plates) do
        local unitFrame = plate and plate.UnitFrame
        if unitFrame and (withForbidden or not Forbidden(unitFrame)) then
            seen = seen + 1
            fn(unitFrame)
        end
    end
    return seen
end
NP.EachPlate = EachPlate

local function PlaceAllCrowdControl()
    EachPlate(function(unitFrame)
        if Pieces(unitFrame) then PlaceCrowdControl(unitFrame) end
    end)
end

-- Plates re-lay after the client's handlers for what re-anchors them, this frame and the next (a plate registers its
-- events after ours). Only player plates change color with no event (a duel, a flag, a death): a 1 s sweep while one shows.
local SWEEP = 1
local driver, sweepJob, overJob
-- Plates owed a re-lay in this frame's pass and in the next frame's; all = every plate.
local relaySoon = { plates = setmetatable({}, { __mode = "k" }) }
local relayNext = { plates = setmetatable({}, { __mode = "k" }) }
-- The plate laid as the target's and as the focus's: a change re-lays it and the new one, not every plate (#127).
local held = setmetatable({}, { __mode = "v" })

-- Sole writer of the sweep's awake state.
local function SetSweeping(on)
    if not sweepJob then return end
    if on then sweepJob:Wake() else sweepJob:Sleep() end
end

-- Era's classic plates turn the moused-over name yellow (Plate name on hover). The client paints every name again as
-- the mouse finds a unit, so ours comes a frame after; as it leaves, the color it had comes back.
local nameOver, nameWas, nameWasFor = nil, {}, nil
local function Yellow(name)
    local r, g, b = name:GetVertexColor()
    return ns.AnySecret(r, g, b) or (r == 1 and g == 1 and b == 0)
end
local function PaintNameOver(fresh)
    local over = NP.active and ns.db.plateNameHover ~= false and glowOver or nil
    -- Painted again under the mouse (a click targets it): its new color is the one to give back.
    if over and over == nameOver and over.name and not Yellow(over.name) then fresh = true end
    if fresh then nameOver = nil elseif nameOver == over then return end
    local was = nameOver and nameOver.name
    if was then
        local r, g, b = was:GetVertexColor()
        if not ns.AnySecret(r, g, b) and r == 1 and g == 1 and b == 0 then was:SetVertexColor(unpack(nameWas)) end
    end
    nameOver = over
    local name = over and over.name
    if not name then return end
    local r, g, b = name:GetVertexColor()
    if ns.AnySecret(r, g, b) then nameOver = nil return end
    -- The game's Classic style yellows the hovered name itself: the color taken before it stays the one to give back.
    if not (nameWasFor == over and r == 1 and g == 1 and b == 0) then
        nameWas[1], nameWas[2], nameWas[3] = r, g, b
        nameWasFor = over
    end
    name:SetVertexColor(1, 1, 0)
end
local function PaintNameFresh() PaintNameOver(true) end
-- Read by the dev addon's namehover probe: the plate painted yellow, and the one the mouse is over.
function NP.NameOverState() return nameOver, glowOver end

-- The client says when the mouse finds a unit, never when it leaves one: while a plate glows for it, look again.
local function OverGlow()
    LookGlows()
    EachPlate(GlowPlate)
    PaintNameOver()
    if not overJob then return end
    if glowOver then overJob:Wake() else overJob:Sleep() end
end
-- A press hides the mouseover unit until its release, with no event either way (namehover probe, #206): held, the
-- glow and the yellow name stay; the release looks again.
local function OverLeft()
    local over = PlateFor("mouseover")
    if not over and IsMouseButtonDown() then return end
    if over ~= glowOver then OverGlow() else PaintNameOver() end
end

-- Sole writer of NP.active.
local function SetActive(on)
    NP.active = on
    held.target, held.focus = on and LivePlate("target") or nil, on and LivePlate("focus") or nil
    SetSweeping(on)
    if overJob and not on then overJob:Sleep() end
    if not on then PaintNameOver() end
end

local function Relay(owed)
    local plates = owed.plates
    if owed.all then
        owed.all = false
        wipe(plates)
        EachPlate(SkinPlate)
        return
    end
    for unitFrame, kind in pairs(plates) do
        plates[unitFrame] = nil
        -- A plate never fully laid gets the whole pass.
        if kind == "cast" and skinned[unitFrame] then CastLayout(unitFrame) else SkinPlate(unitFrame) end
    end
end

local function RelaySoon() Relay(relaySoon) end
local function RelayNext() Relay(relayNext) end

-- kind: true for the whole plate, "cast" for the chain and cast bar; a whole pass owed stays whole.
local function Owe(owed, unitFrame, kind)
    if not unitFrame then
        owed.all = true
    elseif owed.plates[unitFrame] ~= true then
        owed.plates[unitFrame] = kind
    end
end

local function QueueRelay(unitFrame, kind)
    kind = kind or true
    Owe(relaySoon, unitFrame, kind)
    Owe(relayNext, unitFrame, kind)
    ns.Sched.Soon("namePlates.relay", RelaySoon)
    ns.Sched.NextFrame("namePlates.relay", RelayNext)
end

-- A secret answer counts as a player: the sweep then finds out.
local function MaybePlayer(unit)
    local isPlayer = UnitIsPlayer(unit)
    return IsSecret(isPlayer) or isPlayer
end

local swept
local function SweepPlate(unitFrame)
    local unit = unitFrame.unit or unitFrame.displayedUnit
    local isPlayer = unit and UnitIsPlayer(unit)
    local maybe = IsSecret(isPlayer) or isPlayer
    if maybe then swept = swept + 1 end
    -- Not a player: only a fill of ours it still wears needs the pass.
    if not maybe and not NP.Painted(unitFrame) then return end
    NP.ClassColor(unitFrame, isPlayer)
end

local function Sweep()
    if not NP.active then return end
    swept = 0
    EachPlate(SweepPlate)
    -- No player plate in view: sleep until one is added.
    if swept == 0 then SetSweeping(false) end
end

local ALL_EVENTS = { DISPLAY_SIZE_CHANGED = true, UI_SCALE_CHANGED = true, CVAR_UPDATE = true }
local HELD_UNIT = { PLAYER_TARGET_CHANGED = "target", PLAYER_FOCUS_CHANGED = "focus" }

local function OnEvent(_, event, unit, _, _, interruptedBy)
    if not NP.active then return end
    if event == "NAME_PLATE_UNIT_ADDED" then
        if MaybePlayer(unit) then SetSweeping(true) end
        local unitFrame = PlateFor(unit)
        if unitFrame then
            QueueRelay(unitFrame)
            if PlateFor("target") == unitFrame then held.target = unitFrame end
            if PlateFor("focus") == unitFrame then held.focus = unitFrame end
        end
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        local unitFrame = LivePlate(unit)
        if unitFrame then
            castCut[unitFrame] = nil
            NP.Unpaint(ns.Path(unitFrame, "HealthBarsContainer", "healthBar"))
            if held.target == unitFrame then held.target = nil end
            if held.focus == unitFrame then held.focus = nil end
        end
    elseif HELD_UNIT[event] then
        -- The client re-draws only the plate that lost the unit and the one that gained it (UpdateIsTarget, UpdateIsFocus).
        local token = HELD_UNIT[event]
        local was, now = held[token], LivePlate(token)
        held[token] = now
        if was and was ~= now then QueueRelay(was) end
        if now then QueueRelay(now) end
        if token == "target" then ns.Sched.NextFrame("namePlates.nameKept", PaintNameOver) end
    elseif event == "UNIT_FACTION" or event == "UNIT_FLAGS" then
        local unitFrame = LivePlate(unit)
        if unitFrame then
            NP.ClassColor(unitFrame)
            if event == "UNIT_FACTION" then QueueRelay(unitFrame) end
        end
    elseif event == "UNIT_LEVEL" then
        local unitFrame = LivePlate(unit)
        if unitFrame then UpdateLevel(unitFrame) end
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        OverGlow()
        ns.Sched.NextFrame("namePlates.nameOver", PaintNameFresh)
    elseif event == "GLOBAL_MOUSE_UP" then
        OverGlow()
    elseif CAST_EVENTS[event] then
        -- Cast start or stop re-lays only that plate's chain and cast bar; a channel's stop names who interrupted it.
        if not CastOurs() then return end
        local unitFrame = unit and PlateFor(unit)
        if unitFrame then
            if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
                castCut[unitFrame] = nil
            elseif event == "UNIT_SPELLCAST_INTERRUPTED" or (event == "UNIT_SPELLCAST_CHANNEL_STOP"
                and (ns.IsSecret(interruptedBy) or interruptedBy ~= nil)) then
                castCut[unitFrame] = true
            end
            QueueRelay(unitFrame, "cast")
        end
    elseif ALL_EVENTS[event] then
        if event == "CVAR_UPDATE" then
            -- unit holds the CVar's name; the client's plates and ours answer only to "nameplate" ones.
            if not unit:lower():find("nameplate", 1, true) then return end
            plateScale = nil
        end
        QueueRelay()
    end
end

local function Apply()
    SetActive(true)
    if not NamePlateDriverFrame then ns.MissingPiece("NamePlateDriverFrame") return end
    if not driver then
        driver = CreateFrame("Frame")
        ns.RegisterEvents(driver, PLATE_EVENTS)
        driver:SetScript("OnEvent", OnEvent)
        sweepJob = ns.Sched.Job({ name = "namePlates.sweep", every = SWEEP, fn = Sweep })
        overJob = ns.Sched.Job({ name = "namePlates.over", every = 0.1, awake = false, fn = OverLeft })
    end
    EachPlate(SkinPlate)
end

local function Restore()
    SetActive(false)
    -- Our art is hidden below: the next layout draws it again.
    wipe(healthDrawn)
    wipe(castDrawn)
    wipe(dragonDrawn)
    for unitFrame in pairs(skinned) do
        if unitFrame.fcui then
            -- Regions only: the table also keeps the name's sizes.
            for _, region in pairs(unitFrame.fcui) do
                if type(region) == "table" and region.Hide then region:Hide() end
            end
        end
        UnplaceCrowdControl(unitFrame)
        if unitFrame.HealthBarsContainer then unitFrame.HealthBarsContainer:SetScale(1) end
        local ours = CastOurs()
        if ours and unitFrame.CastBarsContainer then unitFrame.CastBarsContainer:SetScale(1) end
        local health = ns.Path(unitFrame, "HealthBarsContainer", "healthBar")
        local cast = ours and ns.Path(unitFrame, "CastBarsContainer", "castBar") or nil
        if cast then
            OldSpark(cast, false)
            EraShield(cast, false)
            local aim = cast.CastTargetIndicator
            if aim then aim:SetAtlas(AIM_ATLAS) aim:SetVertexColor(1, 1, 1) aim:SetBlendMode("BLEND") end
        end
        for _, bar in pairs({ health, cast }) do
            if bar and bar.fcui then
                for _, tex in pairs(bar.fcui) do tex:Hide() end
            end
        end
        NP.UnpinFill(health)
    end
    ns.needsReload = true
end

ns.RegisterModule("namePlates", { apply = Apply, restore = Restore })

-- Elite dragons, the cast bar's look and the crowd control spot turn at once, in a fight too.
local CC_KEYS = { plateCCBeside = true, plateCCAbove = true }
ns.OnToggle(function(key)
    if not NP.active then return end
    if HEALTH_LAYOUTS[key] then
        EachPlate(function(unitFrame)
            local _, health = Pieces(unitFrame)
            if health then PlaceHealthTexts(health) end
        end)
    elseif key == "plateDragons" then
        EachPlate(function(unitFrame)
            local _, health = Pieces(unitFrame)
            if health then UpdateDragon(unitFrame, health) end
        end)
        PlaceAllCrowdControl()
    elseif key == "plateCastBeside" and CastOurs() then
        EachPlate(CastLayout)
    elseif CC_KEYS[key] then
        PlaceAllCrowdControl()
    elseif key == "plateNameHover" then
        PaintNameOver()
    end
end)

-- The game's own plates take the theme's art while ours are off (Art/GameArt.lua): each new one, the frame after.
ns.EventFrame("NAME_PLATE_UNIT_ADDED", function()
    if ns.ready then ns.Sched.NextFrame("gameArt.plates", ns.GameArtNewPlates) end
end)
