local _, ns = ...
local L = ns.L

-- Colours, gold fonts and unit bar fills.

local IsSecret = ns.IsSecret

-- 1.x quest difficulty colours; the client's gold yellow reads orange on the old art.
local QUEST_COLOURS = {
    impossible = { 1, 0.1, 0.1 }, verydifficult = { 1, 0.5, 0.25 }, difficult = { 1, 0.92, 0 },
    standard = { 0.25, 0.75, 0.25 }, trivial = { 0.5, 0.5, 0.5 },
}
-- A level's difficulty colour as Era drew it: the same-level yellow is pure yellow there, gold in Forever's table.
local ERA_FAIR = { r = 1, g = 1, b = 0 }
function ns.EraLevelColor(color)
    local fair = QuestDifficultyColors and QuestDifficultyColors.difficult
    if color and fair and color.r == fair.r and color.g == fair.g and color.b == fair.b then return ERA_FAIR end
    return color
end
-- Quest log labels (All, Show Map) use the same yellow.
function ns.QuestYellow()
    local c = QUEST_COLOURS.difficult
    return c[1], c[2], c[3]
end

-- A quest's difficulty is the game's own answer for it (Forever's server keeps a quest green far below Era's range, and
-- the game's map shows that): nil on a client or quest without one, and the level math stands.
local GAME_TIERS = { Trivial = "trivial", Easy = "standard", Fair = "difficult", Difficult = "verydifficult",
    Impossible = "impossible" }
local function GameTier(questID)
    local ask = C_PlayerInfo and C_PlayerInfo.GetContentDifficultyQuestForPlayer
    local tiers = Enum and Enum.RelativeContentDifficulty
    if type(questID) ~= "number" or not (ask and tiers) then return nil end
    local ok, tier = pcall(ask, questID)
    if not ok or tier == nil or IsSecret(tier) then return nil end
    for name, key in pairs(GAME_TIERS) do
        if tiers[name] == tier then return key end
    end
    return nil
end

-- Era's level math: yellow to two levels under, green through the green range, gray below it.
local function LevelTier(level)
    local diff = level - (UnitLevel("player") or 1)
    if level <= 0 then return "difficult" end
    if diff >= 5 then return "impossible" end
    if diff >= 3 then return "verydifficult" end
    if diff >= -2 then return "difficult" end
    local range = 5
    if UnitQuestTrivialLevelRange then
        local ok, r = pcall(UnitQuestTrivialLevelRange, "player")
        if ok and tonumber(r) then range = r end
    elseif GetQuestGreenRange then
        local ok, r = pcall(GetQuestGreenRange)
        if ok and tonumber(r) then range = r end
    end
    return (-diff <= range) and "standard" or "trivial"
end

-- The 1.x colour of a quest: by the game's answer for questID, else by its level.
function ns.QuestLevelColor(level, questID)
    local c = QUEST_COLOURS[GameTier(questID) or LevelTier(tonumber(level) or 0)]
    return c[1], c[2], c[3]
end

-- Game fonts in the old gold, whatever colour the client gives them.
local function GoldFont(name, base)
    local font = CreateFont(name)
    font:SetFontObject(base)
    font:SetTextColor(1, 0.82, 0)
    return font
end
ns.FONT_GOLD = GoldFont("ClassicUIForeverGold", "GameFontNormal")
ns.FONT_GOLD_SMALL = GoldFont("ClassicUIForeverGoldSmall", "GameFontNormalSmall")
-- A global font name others may use; nothing here reads it.
GoldFont("ClassicUIForeverGoldLarge", "GameFontNormalLarge")

-- 1.x skull: over ten levels above, or -1 (bosses), hostile units only (neutral keeps the number).
-- UnitIsEnemy is secret in a fight; the skull stands then.
function ns.SkullLevel(level, unit)
    if level == nil then return false end
    if IsSecret(level) then return false end
    if level < 0 then return true end
    local isEnemy = _G.UnitIsEnemy
    if unit and isEnemy then
        local foe = isEnemy("player", unit)
        if not IsSecret(foe) and not foe then return false end
    end
    local mine = UnitLevel("player")
    if mine == nil or IsSecret(mine) then return false end
    return (level - mine) > 10
end

-- 1.x power colours; PowerBarColor covers anything not listed.
ns.POWER_COLORS = {
    MANA = { 0, 0, 1 }, RAGE = { 1, 0, 0 }, FOCUS = { 1, 0.5, 0.25 }, ENERGY = { 1, 1, 0 },
    RUNIC_POWER = { 0, 0.82, 1 }, LUNAR_POWER = { 0.3, 0.52, 0.9 }, MAELSTROM = { 0, 0.5, 1 },
    INSANITY = { 0.4, 0, 0.8 }, FURY = { 0.788, 0.259, 0.992 }, PAIN = { 1, 0.61, 0 },
    AMMOSLOT = { 0.8, 0.6, 0 }, FUEL = { 0, 0.55, 0.5 },
}

function ns.PowerColor(unit)
    local powerType, token, altR, altG, altB = UnitPowerType(unit)
    if IsSecret(token) or IsSecret(powerType) then return 0, 0, 1 end
    local c = token and ns.POWER_COLORS[token]
    if c then return c[1], c[2], c[3] end
    if altR and not IsSecret(altR) then return altR, altG, altB end
    local info = PowerBarColor and (PowerBarColor[token] or PowerBarColor[powerType])
    if info then return info.r, info.g, info.b end
    return 0, 0, 1
end

-- Unit frame bars' fill (Bar texture in the options): the 1.x one drawn smooth, or another bar the game draws. The
-- client's 1.x fill showed its compression on a thick bar (vertical lines, stepped shading); any other pick is ours.
ns.UNIT_BAR_TEXTURES = {
    { key = "classic", label = L["UI_BAR_CLASSIC"], tex = "barClassicHD" },
    { key = "raid", label = L["UI_BAR_RAID"], tex = "barRaid" },
    { key = "solid", label = L["UI_BAR_SOLID"], tex = "barSolid" },
    { key = "skills", label = L["UI_BAR_SKILLS"], tex = "skillsBar" },
}
local BAR_TEX = {}
for _, pick in ipairs(ns.UNIT_BAR_TEXTURES) do BAR_TEX[pick.key] = pick.tex end
local function UnitFill() return BAR_TEX[ns.db and ns.db.unitBarTexture] or "barClassicHD" end

-- Every unit frame bar of ours and the game's heal fills laid on them, refilled as the pick changes.
local unitBars, unitFills = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
function ns.FillUnitBar(bar)
    unitBars[bar] = true
    ns.SetBarFill(bar, UnitFill())
    bar:GetStatusBarTexture():SetTexCoord(0, 1, 0, 1)
end
function ns.FillUnitTexture(tex)
    unitFills[tex] = true
    tex:SetTexture((ns.TexPath(UnitFill())))
end
local function RefillUnitBars()
    for bar in pairs(unitBars) do ns.FillUnitBar(bar) end
    for tex in pairs(unitFills) do ns.FillUnitTexture(tex) end
end
-- Our textures on our bars: at once, in a fight too; a profile's pick through its toggle pass.
function ns.SetUnitBarTexture(key, value)
    ns.db[key] = value
    RefillUnitBars()
end
ns.OnToggle(function(key) if key == "unitBarTexture" then RefillUnitBars() end end)

-- Our StatusBar with the picked fill; takes no mouse.
local BAR = { kind = "StatusBar", show = false }
function ns.CreateBar(parent, key, width, height)
    local bar = ns.OwnFrame(parent, key, nil, BAR)
    bar:SetSize(width, height)
    ns.FillUnitBar(bar)
    -- A restore hides the bar; the next apply reuses it.
    bar:Show()
    return bar
end

-- 12.x unit values are secret, even the player's: StatusBar takes them, arithmetic does not.
-- Last max and value written per bar of ours (FillBar is their only writer); a secret is never kept, so always written.
local lastMax = setmetatable({}, { __mode = "k" })
local lastValue = setmetatable({}, { __mode = "k" })

local function FillBar(bar, value, max)
    if value == nil or max == nil then return end
    if not IsSecret(max) and max <= 0 then max, value = 1, 0 end
    local newMax = IsSecret(max) or lastMax[bar] ~= max
    if newMax then
        bar:SetMinMaxValues(0, max)
        lastMax[bar] = not IsSecret(max) and max or nil
    end
    -- A new range clamps the bar's value, so the value goes again with it.
    if newMax or IsSecret(value) or lastValue[bar] ~= value then
        bar:SetValue(value)
        lastValue[bar] = not IsSecret(value) and value or nil
    end
end

-- A class file's color, or nothing. A class the game hides (battlegrounds, dungeons) gets the game's class color as
-- hidden values, which only a color call reads: test the answer with IsSecret(r) or r, never r alone.
function ns.ClassRGB(classFile)
    if IsSecret(classFile) then
        local classColor = _G.C_ClassColor
        local getColor = classColor and classColor.GetClassColor
        if not getColor then return end
        local ok, r, g, b = pcall(function()
            local color = getColor(classFile)
            return color.r, color.g, color.b
        end)
        if ok then return r, g, b end
        return
    end
    if not classFile then return end
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if color then return color.r, color.g, color.b end
end

-- In a dungeon UnitIsPlayer and UnitClass are secret: such a unit stays green.
-- Enemy health on a thick bar (option): 1.x bar colours, green by default.
ns.ENEMY_HEALTH_COLORS = {
    { key = "green", label = L["UI_HEALTH_GREEN"], rgb = { 0, 1, 0 } },
    { key = "red", label = L["UI_FAILED_RED"], rgb = { 1, 0, 0 } },
    { key = "cast", label = L["UI_CAST_GOLD"], rgb = { 1, 0.7, 0 } },
    { key = "darkGold", label = L["UI_DARK_GOLD"], rgb = { 0.85, 0.55, 0 } },
    { key = "focus", label = L["UI_FOCUS_ORANGE"], rgb = { 1, 0.5, 0.25 } },
    { key = "energy", label = L["UI_ENERGY_YELLOW"], rgb = { 1, 1, 0 } },
    { key = "mana", label = L["UI_MANA_BLUE"], rgb = { 0, 0, 1 } },
    { key = "reaction", label = L["UI_BY_REACTION"], tip = L["UI_BY_REACTION_TIP"] },
}
local ENEMY_RGB = {}
for _, color in ipairs(ns.ENEMY_HEALTH_COLORS) do ENEMY_RGB[color.key] = color.rgb end
-- By reaction: neutral yellow, hostile red, a neutral one with the player on its threat list red.
-- A mob another player tagged is gray, the game's gray for its name box (#355: red under gray).
local HOSTILE_RGB, NEUTRAL_RGB, TAGGED_RGB, NEUTRAL = { 1, 0, 0 }, { 1, 1, 0 }, { 0.5, 0.5, 0.5 }, 4

local function ReactionColor(unit)
    local controlled, denied = UnitPlayerControlled(unit), UnitIsTapDenied(unit)
    if not IsSecret(controlled) and not IsSecret(denied) and not controlled and denied then return TAGGED_RGB end
    local reaction = UnitReaction(unit, "player")
    if IsSecret(reaction) or not reaction or reaction > NEUTRAL then return nil end
    if reaction < NEUTRAL then return HOSTILE_RGB end
    local fighting = UnitThreatSituation("player", unit)
    if not IsSecret(fighting) and fighting then return HOSTILE_RGB end
    return NEUTRAL_RGB
end

local function EnemyColor(unit)
    local key = ns.db and ns.db.thickEnemyColor
    local pick = ENEMY_RGB[key]
    if not (pick or key == "reaction") or key == "green" or not (ns.UF and ns.UF.Thick(unit)) then return nil end
    local hostile = UnitCanAttack("player", unit)
    if IsSecret(hostile) or not hostile then return nil end
    if key == "reaction" then return ReactionColor(unit) end
    return pick
end

-- Class colored health: the player, target and focus frames each picked under the option (on unless unchecked); any
-- other bar follows the option alone.
local CLASS_FRAMES = { player = "classColorHealthPlayer", target = "classColorHealthTarget", focus = "classColorHealthFocus" }
local function ClassColored(unit)
    local db = ns.db
    if not (db and ns.ModuleSetting("classColorHealth") and unit) then return false end
    local key = CLASS_FRAMES[unit]
    return key == nil or db[key] ~= false
end

-- One we can attack (a secret answer counts as not).
local function Hostile(unit)
    local hostile = UnitCanAttack("player", unit)
    return not IsSecret(hostile) and hostile == true
end

-- A player's class color first, unless their side (Friendly players, Enemy players) is off: an enemy's is then the
-- enemy color or green; then the enemy color.
function ns.HealthColor(unit)
    if ClassColored(unit) and UnitIsPlayer then
        local isPlayer = UnitIsPlayer(unit)
        local side = Hostile(unit) and "classColorHealthEnemies" or "classColorHealthFriends"
        if not IsSecret(isPlayer) and isPlayer and ns.db[side] ~= false then
            local _, class = UnitClass(unit)
            local r, g, b = ns.ClassRGB(class)
            if IsSecret(r) or r then return r, g, b end
        end
    end
    local enemy = unit and EnemyColor(unit)
    if enemy then return enemy[1], enemy[2], enemy[3] end
    return 0, 1, 0
end

-- dbVersion 19: enemy players took class colors over the enemy color; where both were picked, they keep the enemy color
-- (the account and every profile).
function ns.KeepEnemyPlayerColor()
    local db = ns.db
    local function Keep(t)
        local color = t.thickEnemyColor
        if t.classColorHealth == true and color ~= nil and color ~= "green" then t.classColorHealthEnemies = false end
    end
    Keep(db)
    for _, shot in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(shot) == "table" then Keep(shot) end
    end
end

-- A player's class colour for the name box (option, each frame picked under it), or nil: NPCs and hidden units
-- keep the client's.
local NAME_FRAMES = { player = "classColorNamesPlayer", target = "classColorNamesTarget", focus = "classColorNamesFocus" }
function ns.NameBoxColor(unit)
    local db = ns.db
    if not (db and ns.ModuleSetting("classColorNames") == true and unit) then return nil end
    local key = NAME_FRAMES[unit]
    if key and db[key] == false then return nil end
    local isPlayer = UnitIsPlayer(unit)
    if IsSecret(isPlayer) or not isPlayer then return nil end
    local side = Hostile(unit) and "classColorNamesEnemies" or "classColorNamesFriends"
    if db[side] == false then return nil end
    local _, class = UnitClass(unit)
    return ns.ClassRGB(class)
end

function ns.SetHealth(bar, unit)
    FillBar(bar, UnitHealth(unit), UnitHealthMax(unit))
    ns.SetBarColorIf(bar, ns.HealthColor(unit))
end

function ns.SetPower(bar, unit)
    FillBar(bar, UnitPower(unit), UnitPowerMax(unit))
    ns.SetBarColorIf(bar, ns.PowerColor(unit))
end
