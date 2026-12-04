local _, ns = ...
local L = ns.L
local B = ns.band

-- XP and reputation bars in the band's top strip: the client's two holders re-hung, re-drawn in 1.x art, and watched.

local PIECES = B.PIECES
local STRIP_H = 10
-- How far the XP strip is held in from each band end.
local STATUS_INSET = 2
-- Band top to the XP bar's top and the rep bar's foot. Era's spot: the XP rail fills the band's top 10, just above the
-- body's top edge line; 1 lower, its fill hid that line (#303). The rep art's last row lies under the XP rail.
local LOWER_Y = 0
local UPPER_Y = 0
-- A second bar over XP is 8 tall with its art 2 over it, as Era's (FrameXML/MainMenuBar.xml MainMenuBarWatchBarTemplate
-- and MainMenuTrackingBar_Configure, 1.13.2). At 7 tall the art stood a row low, its foot line under the XP rail.
local REP_H = 8
-- Reputation bar art when two bars show (rows of UI-ReputationWatchBar).
local REP_ROWS = { { 0, 0.171875 }, { 0.1875, 0.359375 }, { 0.375, 0.546875 }, { 0.5625, 0.734375 } }
local Remember, BandNow, Record, Differs, StatusPair = B.Remember, B.BandNow, B.Record, B.Differs, B.StatusPair
local Drifted, ArtWidth, Anchor = B.Drifted, B.ArtWidth, B.Anchor
local Dress, SetAlphaIf = ns.Dress, ns.SetAlphaIf
local StatusHidden, ShowHolderBars = B.StatusHidden, B.ShowHolderBars
local EditModeLive = ns.EditMode.Live

local REP_TOP = { point = "TOPLEFT", show = true }
local REP_RAIL = { tint = true, point = "TOPLEFT", show = true }
local RUN = {}   -- a strip's coords, refilled per piece

-- Art strips over a status bar so it reads as part of the band; at least n of them.
local function EnsureStrips(statusBar, n)
    local strips = statusBar.fcuiStrips
    if not strips then
        strips = {}
        statusBar.fcuiStrips = strips
    end
    for i = #strips + 1, n do
        strips[i] = statusBar:CreateTexture(nil, "ARTWORK", nil, 1)
    end
    return strips
end

-- On the band: the old art stretched to band width in whole segments near 51.2 each, at most 20 (a 21st has no art).
local function DrawBandStrips(status, w, isTop)
    local strips = EnsureStrips(status, 4)
    local count = math.max(1, math.min(20, math.floor(w / (1024 / 20) + 0.5)))
    local stretch = w / (count * 1024 / 20)
    local sheetTo = math.min(1024, count * 1024 / 20)
    for i = 1, 4 do
        local piece, tex = PIECES[i], strips[i]
        local from = (i - 1) * 256
        local to = math.min(sheetTo, i * 256)
        if to - from > 0.01 then
            local u1 = (to - from) / 256
            if isTop then
                -- 11 rows, 2 over the fill: its 8 rows lie under the art's rows 2 to 9, the open channel is rows 4 to 8.
                RUN[1], RUN[2], RUN[3], RUN[4] = 0, u1, REP_ROWS[i][1], REP_ROWS[i][2]
                Dress(tex, "repBar", REP_TOP, status, from * stretch, 2, (to - from) * stretch, 11, RUN)
            else
                -- Cut from the band's sheets, which stay stone; only the rail tints bronze.
                RUN[1], RUN[2], RUN[3], RUN[4] = 0, u1, piece.strip[1], piece.strip[2]
                Dress(tex, piece.stripKey or piece.key, REP_RAIL, status, from * stretch, 0, (to - from) * stretch, STRIP_H, RUN)
            end
        else
            tex:Hide()
        end
    end
    return 4
end

-- Moved off: Era's standalone art (13 tall, tick diamond caps) in whole post-to-post segments stretched to the bar's width.
local OWN_H = 13
local OWN_PITCH = 1024 / 20
-- The sheet holds four copies of the bar 12 rows apart, each in rows 2 to 10 of its band; posts at 50, 101, 153, 204.
local function RepBand(k) return (12 * k + 2) / 64, (12 * k + 11) / 64 end
local SEG_U0, SEG_U1 = 50 / 256, 101 / 256
local OWN_CAP = 9
local OWN_CAP_TOP, OWN_CAP_BOTTOM = { 0.28125, 0.6875, 0.09375, 0.5 }, { 0.28125, 0.6875, 0.5, 0.09375 }
local OWN_CAP_SPEC = { tint = true, point = "TOPLEFT", show = true }
local function DrawOwnStrips(status, w)
    local count = math.max(1, math.floor(w / OWN_PITCH + 0.5))
    local strips = EnsureStrips(status, count + 4)
    local segW = w / count
    local v0, v1 = RepBand(0)
    for i = 1, count do
        RUN[1], RUN[2], RUN[3], RUN[4] = SEG_U0, SEG_U1, v0, v1
        Dress(strips[i], "repBar", REP_RAIL, status, (i - 1) * segW, 0, segW, OWN_H, RUN)
        strips[i]:SetDrawLayer("ARTWORK", 1)
    end
    -- Centred on each end post, 3 over the top, the lower one flipped under the upper.
    for k, at in ipairs({ 0, w }) do
        local top, bottom = strips[count + k * 2 - 1], strips[count + k * 2]
        Dress(top, "exhaustionTick", OWN_CAP_SPEC, status, at - OWN_CAP / 2, 3, OWN_CAP, OWN_CAP, OWN_CAP_TOP)
        Dress(bottom, "exhaustionTick", OWN_CAP_SPEC, status, at - OWN_CAP / 2, 3 - OWN_CAP, OWN_CAP, OWN_CAP, OWN_CAP_BOTTOM)
        top:SetDrawLayer("ARTWORK", 2)
        bottom:SetDrawLayer("ARTWORK", 2)
    end
    return count + 4
end

-- The client's fills are coloured atlases; the 1.x fill takes its colour from the atlas the client asked for.
local BAR_COLORS = {
    { "Rested", 0, 0.39, 0.88 }, { "Experience", 0.58, 0, 0.55 },
    { "Faction-Red", 0.8, 0.13, 0.13 }, { "Faction-Orange", 1, 0.5, 0 }, { "Faction-Yellow", 1, 1, 0 },
    { "Faction-Green", 0, 0.6, 0.1 }, { "Faction-Blue", 0, 0.6, 1 },
    { "Honor", 1, 0.24, 0 }, { "Artifact", 0.9, 0.8, 0.6 }, { "Azerite", 1, 0.8, 0.2 },
}

local function RecolorStatus(status, atlas)
    if not B.active then return end
    if atlas then
        status.fcuiAtlas = atlas
    else
        local tex = status:GetStatusBarTexture()
        status.fcuiAtlas = status.fcuiAtlas or (tex and tex.GetAtlas and tex:GetAtlas())
        atlas = status.fcuiAtlas
    end
    -- Shaded down its height only: the bar re-cuts its fill coords as the value changes, so a sheet column came out as blocks.
    ns.SetBarFill(status, "statusBarFlat")
    local r, g, b = 0.58, 0, 0.55
    if status.fcuiXP then
        -- Known by its tick. Rested (blue): the run to the tick, the amount, the client's flag, the fill atlas, the rest state.
        local rested = false
        local run = status.fcuiRun
        if run and run:IsShown() and (run:GetWidth() or 0) > 0 then rested = true end
        if not rested and GetXPExhaustion then
            local amount = GetXPExhaustion()
            if amount and not ns.IsSecret(amount) and amount > 0 then rested = true end
        end
        if not rested and status.fcuiRested then rested = true end
        if not rested and atlas and atlas:find("Rested", 1, true) then rested = true end
        if not rested and GetRestState then
            local state = GetRestState()
            if not ns.IsSecret(state) and state == 1 then rested = true end
        end
        if rested then r, g, b = 0, 0.39, 0.88 end
        -- The run to the tick stays the faint 1.x wash; the client restores its own texture on every fill update.
        if run then
            run:SetColorTexture(0, 0.39, 0.88, 0.15)
            run:SetVertexColor(1, 1, 1, 1)
            run:SetAlpha(1)
            run:SetDrawLayer("BACKGROUND", 0)
        end
    elseif status.fcuiBar and status.fcuiBar.factionID and C_Reputation and C_Reputation.GetWatchedFactionData then
        -- Watched faction in the old standing colours: red hostile, orange unfriendly, yellow neutral, green friendly up.
        local ok, data = pcall(C_Reputation.GetWatchedFactionData)
        local reaction = ok and data and data.reaction
        if type(reaction) == "number" and not ns.IsSecret(reaction) then
            if reaction <= 2 then r, g, b = 0.8, 0.3, 0.22
            elseif reaction == 3 then r, g, b = 0.75, 0.27, 0
            elseif reaction == 4 then r, g, b = 0.9, 0.7, 0
            else r, g, b = 0, 0.6, 0.1 end
        else
            r, g, b = 0, 0.6, 0.1
        end
    elseif atlas then
        for _, entry in ipairs(BAR_COLORS) do
            if atlas:find(entry[1], 1, true) then r, g, b = entry[2], entry[3], entry[4] break end
        end
    end
    status:SetStatusBarColor(r, g, b)
end

-- The client picks the XP fill by rest state through this method; keep its answer and recolour, blue exactly when its own is.
local function HookRestedState(bar, status)
    if not bar.UpdateStatusBarTextures then return end
    ns.HookMethod(bar, "UpdateStatusBarTextures", function(self, isRested)
        local sb = self.StatusBar or status
        if not sb then return end
        sb.fcuiRested = isRested and true or false
        RecolorStatus(sb)
    end)
end

local SetDividers, PostsBack = B.SetDividers, B.PostsBack

-- The client rebuilds its posts on each layout: fade them as it does.
local function OnDividers(self)
    if B.active then SetDividers(self, 0) end
end

local BaseSetters = ns.BaseSetters

local function AnchorOf(info)
    local rel = type(info.relativeTo) == "string" and _G[info.relativeTo] or info.relativeTo
    if type(rel) ~= "table" then rel = UIParent end
    return rel, info.relativePoint or info.point
end

-- A moved holder at the layout's spot and band scale, only when not there already.
local function PlaceOwn(container)
    local info = container.systemInfo and container.systemInfo.anchorInfo
    if not (info and info.point) then return end
    local scale = BandNow()
    local setScale, clearPoints, setPoint = BaseSetters(container)
    Remember(container)
    if math.abs((container:GetScale() or 1) - scale) > 0.001 then setScale(container, scale) end
    local rel, relPoint = AnchorOf(info)
    local x, y = (info.offsetX or 0) / scale, (info.offsetY or 0) / scale
    local point, at, atPoint, px, py = container:GetPoint(1)
    if point ~= info.point or at ~= rel or atPoint ~= relPoint
        or math.abs((px or 0) - x) > 0.05 or math.abs((py or 0) - y) > 0.05 then
        clearPoints(container)
        setPoint(container, info.point, rel, relPoint, x, y)
        local second = container.systemInfo.anchorInfo2
        if second and second.point then
            local rel2, relPoint2 = AnchorOf(second)
            setPoint(container, second.point, rel2, relPoint2, (second.offsetX or 0) / scale, (second.offsetY or 0) / scale)
        end
    end
end

local function SizeSetting()
    return Enum and Enum.EditModeStatusTrackingBarSetting and Enum.EditModeStatusTrackingBarSetting.Size
end

-- Edit mode's Width for a holder as a fraction (100% = band length).
local function HolderPct(container)
    local setting = SizeSetting()
    if setting == nil or not container.GetSettingValue then return 1 end
    local ok, size = pcall(container.GetSettingValue, container, setting)
    if ok and type(size) == "number" and size > 0 then return size / 100 end
    return 1
end

local function Protected(frame)
    return frame.IsProtected and frame:IsProtected() and true or false
end

local function RelayStatus()
    if B.StatusBack then B.StatusBack() end
end

-- A holder at its spot and size (moved: the layout's); nil while a snapped client bar locks it in a fight.
local function PlaceHolder(container, isTop, own)
    if InCombatLockdown() and Protected(container) then
        ns.WhenCalm("statusRelay", RelayStatus)
        return nil
    end
    if own then isTop = false end
    -- In the player's hand it follows the mouse.
    if not container.isDragging and own then
        PlaceOwn(container)
    elseif not container.isDragging then
        -- In a fight the band frame keeps its old width while the art is drawn to the new one from the left: centre on the art.
        local dx = 0
        if InCombatLockdown() and B.art:GetWidth() then dx = (ArtWidth() - B.art:GetWidth()) / 2 end
        Anchor(container, isTop and "BOTTOM" or "TOP", "TOP", dx, isTop and UPPER_Y or LOWER_Y, BandNow())
    end
    -- Off the band it carries its own 2-row lower rail.
    local h = isTop and REP_H or own and OWN_H or STRIP_H
    -- Inside the band frame (ends showed past a hidden gryphon); moved off, the old bar's width times its Size.
    local w = (own and B.ART_W or ArtWidth()) - STATUS_INSET * 2
    if own then w = w * HolderPct(container) end
    container:SetSize(w, h)
    return isTop, w, h
end

-- The client places the tick and sizes the run only on XP events, so a Width change moved neither.
local function FitRested(bar, tick, run, w)
    if not (UnitXP and UnitXPMax and GetXPExhaustion) then return end
    local xp, most, rest = UnitXP("player"), UnitXPMax("player"), GetXPExhaustion()
    if ns.AnySecret(xp, most, rest) then return end
    if type(xp) ~= "number" or type(most) ~= "number" or type(rest) ~= "number" or most <= 0 or rest <= 0 then return end
    local at = math.max((xp + rest) / most * w, 0)
    -- Past the end the client either clamps to the edge (run shown) or drops the tick's anchor (run hidden).
    local over = at > w
    at = math.min(at, w)
    if tick:IsShown() and not (over and not (run and run:IsShown())) then
        ns.SetPointOnce(tick, "CENTER", bar, "LEFT", at, _G.EXHAUSTION_TICK_OFFSET_Y or 0)
    end
    if run and run:IsShown() then run:SetWidth(at) end
end

-- A holder's bars drawn in 1.x art at w x h.
local function DressBars(container, w, h, own, isTop)
    if container.BarFrameTexture then container.BarFrameTexture:SetAlpha(0) end
    B.CutStatusFades(container)
    OnDividers(container)
    ns.HookMethod(container, "UpdateDividers", OnDividers)
    for _, bar in pairs(container.bars or {}) do
        -- Kept for the hand-back: the holder goes back to its own size, so its bars must too; the run and tick their look.
        B.KeepStatusLook(bar)
        Remember(bar)
        ns.SetPointOnce(bar, "TOPLEFT", container, "TOPLEFT", 0, 0)
        bar:SetSize(w, h)
        local status = bar.StatusBar
        if status then
            Remember(status)
            ns.SetPointOnce(status, "TOPLEFT", bar, "TOPLEFT", 0, 0)
            status:SetSize(w, h)
            status.fcuiXP = bar.ExhaustionTick ~= nil
            status.fcuiBar = bar
            ns.HookMethod(status, "SetBarTexture", RecolorStatus)
            HookRestedState(bar, status)
            RecolorStatus(status)
            B.StatusBacking(status)
            -- Rested: the run to the tick moves onto the status bar, under the backing and fill; the tick wears the old marker.
            local run = bar.ExhaustionLevelFillBar
            status.fcuiRun = run
            local tick = bar.ExhaustionTick
            if tick and tick.UpdateTickPosition then
                ns.HookMethod(tick, "UpdateTickPosition", function() RecolorStatus(status) end)
            end
            if run then
                if run.SetParent then run:SetParent(status) end
                run:SetDrawLayer("BACKGROUND", 0)
                run:SetVertexColor(1, 1, 1, 1)
                -- Flat 15% blue: the client re-cuts the run's coords by its width, which on a sheet sampled other columns.
                run:SetColorTexture(0, 0.39, 0.88, 0.15)
                ns.SetPointOnce(run, "BOTTOMLEFT", status, "BOTTOMLEFT", 0, 0)
                run:SetHeight(h)
            end
            if tick then B.SkinTick(tick) end
            local used = own and DrawOwnStrips(status, w) or DrawBandStrips(status, w, isTop)
            local strips = status.fcuiStrips
            for k = used + 1, #strips do strips[k]:Hide() end
            if tick then FitRested(bar, tick, run, w) end
        end
    end
end

-- XP bar in the band's top 10 px; a second bar (reputation, honor) over it in the old reputation watch bar art.
local function LayoutStatusBar(container, isTop)
    if not container then return end
    -- A moved holder stays at the layout's spot and Reset To Default Position brings it back.
    local own = B.SystemMoved(container)
    local top, w, h = PlaceHolder(container, isTop, own)
    if not w then
        -- Locked: its own bars (not protected) re-dressed where it stands.
        top, w, h = isTop and not own, container:GetWidth(), container:GetHeight()
        if not (w and w > 0 and h and h > 0) then return end
    end
    DressBars(container, w, h, own, top)
end

local function HasVisibleBar(container)
    if not container or StatusHidden(container) then return false end
    for _, bar in pairs(container.bars or {}) do
        if bar:IsShown() then return true end
    end
    return false
end
B.HasVisibleBar = HasVisibleBar

-- Recheck the XP fill against rest state: on rest events and on entering the world (when the state is known).
function B.RecolorExpBars()
    if not B.active then return end
    for _, container in ipairs(StatusPair()) do
        for _, bar in pairs(container and container.bars or {}) do
            if bar.ExhaustionTick and bar.StatusBar then
                bar.StatusBar.fcuiRested = nil
                RecolorStatus(bar.StatusBar)
            end
        end
    end
end

-- Whether a holder is showing the XP bar.
local function ShowsExperience(container)
    for _, bar in pairs(container and container.bars or {}) do
        if bar:IsShown() and bar.ExhaustionTick then return true end
    end
    return false
end

-- Out of edit mode, bars stack on the one moved holder: home, low, high (high nil: a lone bar); mainUp/secondUp or nil.
local function StackPlan(main, second, mainUp, secondUp)
    if not (main and second) or ns.sessionEnding or EditModeLive() then return nil end
    if main.isDragging or second.isDragging then return nil end
    local home, other = main, second
    local homeUp, otherUp = mainUp, secondUp
    if B.SystemMoved(second) then home, other, homeUp, otherUp = second, main, secondUp, mainUp end
    if not B.SystemMoved(home) or B.SystemMoved(other) then return nil end
    if otherUp == nil then otherUp = HasVisibleBar(other) end
    if not otherUp then return nil end
    if homeUp == nil then homeUp = HasVisibleBar(home) end
    if not homeUp then return home, other, nil end
    if ShowsExperience(other) and not ShowsExperience(home) then return home, other, home end
    return home, home, other
end

local stacked = setmetatable({}, { __mode = "k" })

-- Whether a frame stands on the band: not moved in edit mode and not in the stack.
function B.OnBand(frame)
    return not stacked[frame] and not B.SystemMoved(frame)
end

-- The rows over the band: 9 up for a faction bar over XP (1.x); with no bar on the band (max level), 5 down to the thin
-- strip, as Era's (UIParentManageFramePositions: 5 for a shown holder at its spot, edit mode's empty one too).
local TWO_BAR_LIFT, STRIP_DROP = 9, 5
local function Standing(container)
    return container ~= nil and not B.SystemMoved(container) and container:IsShown() and not StatusHidden(container)
end
function B.RowsLift()
    local main, second = MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer
    if Standing(main) and Standing(second) and HasVisibleBar(main) and HasVisibleBar(second) then return TWO_BAR_LIFT end
    if StackPlan(main, second) or not (Standing(main) or Standing(second)) then return -STRIP_DROP end
    return 0
end

local function IsHolder(frame)
    return frame ~= nil and (frame == MainStatusTrackingBarContainer or frame == SecondaryStatusTrackingBarContainer)
end

-- A stacked holder hung on the other is set loose at its screen spot first, or re-laying that other would loop.
local function Unstack()
    for holder in pairs(stacked) do
        local _, at = holder:GetPoint(1)
        if IsHolder(at) then
            local left, bottom = holder:GetLeft(), holder:GetBottom()
            local _, clearPoints, setPoint = BaseSetters(holder)
            clearPoints(holder)
            if left and bottom then setPoint(holder, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom) end
        end
    end
    wipe(stacked)
end

local function LayoutLocked(info)
    if not (info and info.point) then return false end
    local rel = AnchorOf(info)
    return rel ~= UIParent and not IsHolder(rel) and Protected(rel)
end

-- In a fight the stack moves only while nothing it hangs on is locked: a frame anchored to a protected one is locked too.
local function StackLocked(main, second)
    if not InCombatLockdown() then return false end
    if Protected(main) or Protected(second) or (B.art and Protected(B.art)) then return true end
    for i = 1, 2 do
        local holder = i == 1 and main or second
        local system = holder.systemInfo
        if system and B.SystemMoved(holder) and (LayoutLocked(system.anchorInfo) or LayoutLocked(system.anchorInfo2)) then
            return true
        end
    end
    return false
end

-- Unstacked spots first (band before moved: either may snap to the other), then the stack on the moved holder's spot.
local function LayoutStack(home, other, low, high)
    PlaceHolder(other, false, false)
    local _, w, h = PlaceHolder(home, false, true)
    local left, bottom = home:GetLeft(), home:GetBottom()
    if not (w and left and bottom) then return false end
    local scale = BandNow()
    for i = 1, 2 do
        local holder = i == 1 and low or high
        if holder then
            local setScale, clearPoints, setPoint = BaseSetters(holder)
            Remember(holder)
            if math.abs((holder:GetScale() or 1) - scale) > 0.001 then setScale(holder, scale) end
            clearPoints(holder)
            -- The low one by screen spot: an anchor to home could loop through home's own snap to the other holder.
            if i == 1 then
                setPoint(holder, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
            else
                setPoint(holder, "BOTTOMLEFT", low, "TOPLEFT", 0, 0)
            end
            holder:SetSize(w, h)
            DressBars(holder, w, h, true, false)
            stacked[holder] = true
        end
    end
    return true
end

local function LayoutStatusBars()
    local main, second = MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer
    local home, low, high = StackPlan(main, second)
    if (home or next(stacked)) and StackLocked(main, second) then
        ns.WhenCalm("statusRelay", RelayStatus)
        return
    end
    Unstack()
    if not (home and LayoutStack(home, home == main and second or main, low, high)) then
        -- With two bars up XP keeps the band strip and the faction stands over it; the client gives its first holder to the faction.
        local swap = HasVisibleBar(main) and HasVisibleBar(second) and ShowsExperience(second) and not ShowsExperience(main)
        -- A holder moved off the band leaves the strip to the other, with nothing over it.
        local mainOn = main and not B.SystemMoved(main) and not StatusHidden(main)
        local secondOn = second and not B.SystemMoved(second) and not StatusHidden(second)
        LayoutStatusBar(main, (swap and secondOn) and true or false)
        LayoutStatusBar(second, ((not swap) and mainOn) and true or false)
    end
    -- Holder alpha is the client's (set mid-swap, both stuck at 0); the thin top bar stands in for a missing strip.
    local anyShown = (main and B.OnBand(main) and main:IsShown() and not StatusHidden(main))
        or (second and B.OnBand(second) and second:IsShown() and not StatusHidden(second))
    if main then ShowHolderBars(main) end
    if second then ShowHolderBars(second) end
    local art = B.art
    for _, tex in ipairs(art.maxLevel) do tex:SetShown(not anyShown and tex.fcuiInBand == true and not art.artHidden) end
end
B.LayoutStatusBars = LayoutStatusBars

-- What is up, which way round and whether stacked, as one number; the second value moves the rows over the band.
local function BarsState(mainUp, secondUp)
    local main, second = MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer
    if mainUp == nil then mainUp = HasVisibleBar(main) end
    if secondUp == nil then secondUp = HasVisibleBar(second) end
    local swap = mainUp and secondUp and ShowsExperience(second) and not ShowsExperience(main)
    local stack = StackPlan(main, second, mainUp, secondUp) ~= nil
    local state = (mainUp and 1 or 0) + (secondUp and 2 or 0) + (swap and 4 or 0) + (stack and 8 or 0)
    return state, stack and 2 or (mainUp and secondUp) and 1 or 0
end

-- Polled: the client swaps bars over stacking fades. A settled state is laid once; a holder at alpha 0, a bar up, no fade: restored.
local FADES = { "FadeInAnimation", "FadeOutAnimation", "MaxLevelFadeOutAnimation" }
local function Playing(container)
    for i = 1, #FADES do
        local group = container[FADES[i]]
        if group and group.IsPlaying and group:IsPlaying() then return true end
    end
    return false
end

-- The manager holds a swap until a holder's animation ends, then swaps with no event; IsAnimating only reads (fail = animating).
local function Animating()
    for _, container in ipairs(StatusPair()) do
        if container.IsAnimating then
            local ok, animating = pcall(container.IsAnimating, container)
            if not ok or ns.IsSecret(animating) or animating then return true end
        end
    end
    return false
end

-- A faction watched or dropped re-lays the bars once the client is done; 20 Hz awake, from the band's lane (BandWatch).
local barsWatch = B.barsWatch
function B.BarsTick()
    local watch = barsWatch
    if not (B.active and B.art) then return end
    local busy, restored = false, false
    -- Each holder's HasVisibleBar read once, for BarsState too (slot 1 main, 2 second).
    local mainUp, secondUp
    for i, container in ipairs(StatusPair()) do
        if container then ShowHolderBars(container) end
        if Playing(container) then
            busy = true
        else
            local up = HasVisibleBar(container)
            if i == 1 then mainUp = up else secondUp = up end
            if up and (container:GetAlpha() or 1) < 1 then
                container:SetAlpha(1)
                restored = true
            end
        end
    end
    -- Only once the client has finished moving, and out of combat.
    if busy or InCombatLockdown() then return end
    local state, two = BarsState(mainUp, secondUp)
    if state ~= watch.state then
        watch.state = state
        pcall(LayoutStatusBars)
        -- The rows over the band rise and fall with the bars (B.RowsLift, against the last laid); a stack re-lays them too.
        if two ~= watch.two or B.RowsLift() ~= B.rowsLaid then
            watch.two = two
            ns.QueueApply()
        end
        return
    end
    -- Settled a second after the last wake: asleep until a status event, a band pass, a hot moment or edit mode.
    if restored or EditModeLive() or GetTime() - watch.wokeAt < 1 or Animating() then return end
    B.WakeBars(true)
end
B.BarsState = BarsState

-- Still heading to the last request (a fade, or a state not yet laid): Show as Experience Bar waits on it; a mismatch wakes.
function ns.StatusBarsBusy()
    if not (B.active and B.art) then return false end
    for _, container in ipairs(StatusPair()) do
        if container and Playing(container) then return true end
    end
    if (BarsState()) ~= barsWatch.state then
        B.WakeBars()
        return true
    end
    return false
end

-- Whether a watched faction's bar is up now.
function ns.StatusBarsShowFaction()
    for _, container in ipairs(StatusPair()) do
        for _, bar in pairs(container and container.bars or {}) do
            if bar:IsShown() and not bar.ExhaustionTick and bar.factionID then return true end
        end
    end
    return false
end

-- Holders go back into the band in a fight too; one locked by a snapped client bar waits for the end (PlaceHolder).
local statusList
local function StatusFrames()
    if statusList then return statusList end
    statusList = {}
    for _, frame in ipairs(StatusPair()) do
        if frame and frame.GetPoint then statusList[#statusList + 1] = frame end
    end
    return statusList
end

-- The client resizes a holder's bars without moving it: the sample counts them and sums their sizes (order-free).
local statusMark = {}
local function BarSums(container)
    local count, width, height = 0, 0, 0
    for _, bar in pairs(container.bars or {}) do
        count = count + 1
        local w, h = bar:GetSize()
        width = width + (w or 0)
        height = height + (h or 0)
        local status = bar.StatusBar
        if status then
            w, h = status:GetSize()
            width = width + (w or 0)
            height = height + (h or 0)
        end
    end
    return count, width, height
end

function B.MarkStatus()
    local list = StatusFrames()
    for i = 1, #list do
        local frame = list[i]
        local mark = Record(frame, statusMark[frame])
        mark.count, mark.width, mark.height = BarSums(frame)
        local bar = frame.bars and frame.bars[1]
        mark.bar1 = bar and bar:GetWidth() or 0
        statusMark[frame] = mark
    end
    -- Every band pass ends here: the cast bar re-measures its stand, the status watch looks again.
    B.castWatch.want = nil
    B.WakeBars()
end

-- Per-frame tripwire: the client re-anchors and resizes the holders when a fade ends (UpdateShownState from OnFinished), no event.
function B.hot.StatusTrip()
    local list = statusList
    if not list then return false end
    for i = 1, #list do
        local frame = list[i]
        -- The game's frame art comes back at full alpha as the world loads (no Lua call); a login mid-fight kept it.
        local art = frame.BarFrameTexture
        if art and art:GetAlpha() > 0.01 then return true end
        if PostsBack(frame) then return true end
        local mark = statusMark[frame]
        if mark then
            if Drifted(frame, mark) then return true end
            local d = (frame:GetWidth() or 0) - mark.w
            if d > 0.05 or d < -0.05 then return true end
            local bar = frame.bars and frame.bars[1]
            if bar then
                d = (bar:GetWidth() or 0) - mark.bar1
                if d > 0.05 or d < -0.05 then return true end
            end
        end
    end
    return false
end

function B.StatusMoved()
    local list = StatusFrames()
    for i = 1, #list do
        local frame = list[i]
        local mark = statusMark[frame]
        if Differs(frame, mark) then return true end
        local count, width, height = BarSums(frame)
        if count ~= mark.count or math.abs(width - mark.width) > 0.05 or math.abs(height - mark.height) > 0.05 then
            return true
        end
    end
    return false
end

-- Only carried off, as the game's re-stacks on stance and target changes do: size, scale, shown state and bars as laid.
local function OnlyCarried(list)
    for i = 1, #list do
        local frame = list[i]
        local mark = statusMark[frame]
        if not mark or (InCombatLockdown() and Protected(frame)) then return false end
        local w, h = frame:GetSize()
        if math.abs((w or 0) - mark.w) > 0.05 or math.abs((h or 0) - mark.h) > 0.05
            or math.abs((frame:GetScale() or 1) - (mark.scale or 1)) > 0.001
            or (frame:IsShown() and true or false) ~= mark.shown then
            return false
        end
        local count, width, height = BarSums(frame)
        if count ~= mark.count or math.abs(width - mark.width) > 0.05 or math.abs(height - mark.height) > 0.05 then return false end
    end
    return true
end

function B.StatusBack()
    B.WakeBars()
    if not B.active or B.applying then return end
    -- A dragged holder moves every frame; the drop's pass lays it.
    local list = StatusFrames()
    for i = 1, #list do
        if list[i].isDragging then return end
    end
    -- The game's frame art back at full alpha as the world loads (a reload in a fight): the carried path dresses nothing.
    for i = 1, #list do
        local art = list[i].BarFrameTexture
        if art then ns.SetAlphaIf(art, 0) end
        if PostsBack(list[i]) then SetDividers(list[i], 0) end
    end
    ns.stripPasses = (ns.stripPasses or 0) + 1
    if OnlyCarried(list) then
        -- Back on the spot it stood, its bars as dressed: a full lay cost each stance change a millisecond.
        for i = 1, #list do
            local frame, mark = list[i], statusMark[list[i]]
            if mark.point then ns.SetPointIf(frame, mark.point, mark.rel, mark.relPoint, mark.x, mark.y) end
        end
    else
        B.WhileApplying(LayoutStatusBars)
    end
    B.MarkStatus()
end

-- On the band a holder ignores its Width: that slider is dimmed under our veil and a note (display only, never its value).
local DIM = 0.3
local dimmed = setmetatable({}, { __mode = "k" })
local veil

local function Undim()
    for frame in pairs(dimmed) do frame:SetAlpha(1) end
    wipe(dimmed)
end

local function Veil()
    if veil then return veil end
    veil = CreateFrame("Frame")
    veil:EnableMouse(true)
    veil:EnableMouseWheel(true)
    veil:SetScript("OnMouseWheel", function() end)
    -- Hung on the slider row it goes with the dialog at once, and stays down so a reused row comes back bare.
    veil:SetScript("OnHide", function(self)
        self:Hide()
        Undim()
    end)
    local note = veil:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    note:SetText(L["BAR_FOLLOWS_THE_CLASSIC_BAR"])
    veil.note = note
    veil:Hide()
    return veil
end

local function WidthRow(dialog, setting)
    local pools = dialog.pools
    if not (pools and pools.EnumerateActiveByTemplate) then return nil end
    for row in pools:EnumerateActiveByTemplate("EditModeSettingSliderTemplate") do
        if row.setting == setting and row:IsShown() then return row end
    end
    return nil
end

-- On the edit beat (BandWatch) and on restore (editing false).
function B.FollowStatusDialog(editing)
    local dialog = EditModeSystemSettingsDialog
    local holder = editing and B.active and dialog and dialog:IsShown() and dialog.attachedToSystem
    B.FollowHideBox(dialog, holder or nil)
    local setting = SizeSetting()
    local row
    if holder and setting ~= nil and (holder == MainStatusTrackingBarContainer or holder == SecondaryStatusTrackingBarContainer)
        and B.OnBand(holder) then
        row = WidthRow(dialog, setting)
    end
    local slider = row and (row.Slider or row)
    for frame in pairs(dimmed) do
        if frame ~= slider then
            frame:SetAlpha(1)
            dimmed[frame] = nil
        end
    end
    if not slider then
        if veil and veil:IsShown() then veil:Hide() end
        return
    end
    local v = Veil()
    if v.row ~= row then
        v.row = row
        v:SetParent(row)
        v:ClearAllPoints()
        v:SetAllPoints(row)
        ns.SetPointOnce(v.note, "CENTER", slider, "CENTER", 0, 0)
    end
    if v:GetFrameStrata() ~= dialog:GetFrameStrata() then v:SetFrameStrata(dialog:GetFrameStrata()) end
    ns.SetLevelIf(v, math.min(row:GetFrameLevel() + 20, 9000))
    -- After the veil moves: its hide un-dims.
    SetAlphaIf(slider, DIM)
    dimmed[slider] = true
    if not v:IsShown() then v:Show() end
end

-- Band off: nothing stacked (loose before the hand-back re-anchors), no dimmed slider; posts walked afresh next time.
function B.StatusRestore()
    Unstack()
    B.ForgetFadedPosts()
    B.FollowStatusDialog(false)
end
