local _, ns = ...

-- Edit mode's Boss Frames preview on Forever: five flag carrier frames at the very spot the real ones take (MM.FlagSpot),
-- the game's box fitted round them, in place of its five sample bosses (#371).

local MM = ns.MM
-- The client's five, 32 tall and 10 apart, and the box round them from their top right corner: the name stands over the
-- first, the faction badge past the edge.
local COUNT, STEP, TALL = 5, 42, 200
local LEFT, RIGHT, TOP, BOTTOM = -116, 12, 6, -TALL - 4
local ART = "Interface\\ArenaEnemyFrame\\UI-ArenaTargetingFrame"
local BAR = "Interface\\TargetingFrame\\UI-StatusBar"
local MANA, ENERGY, RAGE = { 0, 0, 1 }, { 1, 1, 0 }, { 1, 0, 0 }
-- Each faction in turn.
local SAMPLES = { { "DRUID", MANA }, { "ROGUE", ENERGY }, { "WARRIOR", RAGE }, { "PRIEST", MANA }, { "HUNTER", MANA } }

local boss, sheet, held
local showing = false

local function Piece(frame, layer, file, w, h, point, x, y)
    local tex = frame:CreateTexture(nil, layer)
    tex:SetTexture(file)
    tex:SetSize(w, h)
    tex:SetPoint(point, frame, point, x, y)
    return tex
end

-- One carrier in the client's own shape (Blizzard_Deprecated_ArenaUI's ArenaEnemyMatchFrameTemplate).
local function Sample(index)
    local class, power = SAMPLES[index][1], SAMPLES[index][2]
    local alliance = index % 2 == 1
    local frame = ns.NewFrame("Frame", nil, sheet)
    frame:SetSize(112, 32)
    frame:SetPoint("TOPRIGHT", sheet, "TOPRIGHT", 0, -STEP * (index - 1))
    local face = Piece(frame, "BACKGROUND", "Interface\\TargetingFrame\\UI-Classes-Circles", 30, 30, "TOPRIGHT", -11, -4)
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then face:SetTexCoord(coords[1], coords[2], coords[3], coords[4]) end
    Piece(frame, "BORDER", BAR, 70, 8, "TOPLEFT", 2, -12):SetVertexColor(0, 1, 0)
    Piece(frame, "BORDER", BAR, 70, 8, "TOPLEFT", 2, -20):SetVertexColor(power[1], power[2], power[3])
    Piece(frame, "ARTWORK", ART, 102, 32, "TOPLEFT", 0, -2):SetTexCoord(0, 0.796, 0, 0.5)
    local badge = frame:CreateTexture(nil, "OVERLAY")
    badge:SetTexture("Interface\\TargetingFrame\\UI-PVP-" .. (alliance and "Alliance" or "Horde"))
    badge:SetSize(40, 40)
    badge:SetPoint("LEFT", frame, "RIGHT", -12, -10)
    local name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    name:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 3, 24)
    name:SetText(alliance and FACTION_ALLIANCE or FACTION_HORDE)
end

local function Wanted() return MM.active and ns.EditMode.Live() and boss.Selection ~= nil end

-- From Boss Frames' corner to the carriers', on the screen's scale; dragged, the same corner.
local function Offset(k)
    if boss.isDragging then return 0, 0 end
    local top, right = boss:GetTop(), boss:GetRight()
    if not top or not right then return 0, 0 end
    local x, y = MM.FlagSpot()
    if not x then
        local box = ArenaEnemyMatchFramesContainer
        if not (box and box:GetTop() and box:GetRight()) then return 0, 0 end
        x, y = box:GetRight() - UIParent:GetWidth(), box:GetTop() - UIParent:GetHeight()
    end
    return x + UIParent:GetWidth() - right * k, y + UIParent:GetHeight() - top * k
end

-- Points kept as the client's (each corner on its own), which its snapping reads back.
local function Fit()
    if not Wanted() then return end
    local pick = boss.Selection
    if not sheet then
        sheet = ns.NewFrame("Frame", nil, pick)
        sheet:SetSize(112, TALL)
        for i = 1, COUNT do Sample(i) end
        -- The real carriers' strata, under the box: its blue or yellow tint and its name lie over them, as over any preview.
        sheet:SetFrameStrata("LOW")
    end
    showing = true
    local k = boss:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x, y = Offset(k)
    local w, h = boss:GetWidth(), boss:GetHeight()
    pick:ClearAllPoints()
    pick:SetPoint("TOPLEFT", boss, "TOPLEFT", w + (x + LEFT) / k, (y + TOP) / k)
    pick:SetPoint("BOTTOMRIGHT", boss, "BOTTOMRIGHT", (x + RIGHT) / k, h + (y + BOTTOM) / k)
    sheet:SetScale(1 / k)
    ns.SetPointOnce(sheet, "TOPRIGHT", pick, "TOPRIGHT", -RIGHT, -TOP)
    boss:SetAlpha(0)
    if not InCombatLockdown() then boss:UpdateClampOffsets() end
end

local function FitSoon() ns.Sched.NextFrame("minimap.flagPreview", Fit) end

-- Pressed at the default spot: Boss Frames itself goes under the preview, so a drag starts where the carriers are seen.
local function Grab()
    if not Wanted() or held or InCombatLockdown() or ns.InDefaultPosition(boss, true) ~= true then return end
    local x, y = MM.FlagSpot()
    if not x then return end
    local k = boss:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local points = ns.PointsOf(boss)
    ns.SetPointOnce(boss, "TOPRIGHT", UIParent, "TOPRIGHT", x / k, y / k)
    held = points
    Fit()
end

-- Its place is the client's again: dropped after a drag, reset, or laid by a layout.
local function Laid()
    held = nil
    FitSoon()
end

local function Close()
    if held and ns.InDefaultPosition(boss, true) == true then ns.PutPoints(boss, held) end
    held = nil
end

function MM.WatchFlagPreview()
    boss = BossTargetFrameContainer
    if not (boss and boss.Selection and ns.OnForever()) then return end
    ns.HookMethod(boss, "AnchorSelectionFrame", Fit)
    ns.HookMethod(boss, "OnDragStart", Fit)
    ns.HookMethod(boss, "ApplySystemAnchor", Laid)
    ns.HookMethod(boss, "OnSystemPositionChange", Laid)
    ns.HookScriptOnce(boss, "OnSizeChanged", FitSoon, "flagPreview")
    ns.HookScriptOnce(boss.Selection, "OnMouseDown", Grab, "flagPreview")
    ns.OnEditMode(function()
        if ns.EditMode.Live() then return FitSoon() end
        -- At once, a fight or not: a real boss shows through this alpha.
        if showing then boss:SetAlpha(1) end
        showing = false
        ns.WhenCalm("minimap.flagPreview", Close)
    end)
end
