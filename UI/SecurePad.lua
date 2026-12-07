local _, ns = ...

-- Secure pads: an unseen secure button over one of ours presses a client opener for the player, so the window opens in its name.
-- The map pad clicks the zone name button over the minimap (a map opened from our click taints its pins for later fights).
-- Hangs from UIParent, placed by measure out of combat: a frame a secure frame anchors to is locked in combat.
local mapPads = {}
local padWhen = {}   -- button -> its pad's when()
local padMacro = {}  -- button -> its pad's macro text function
local mapPadCount = 0   -- pads are named: the gamepad's A binds to one by name (UI/PadNav.lua)
local fightPads = {}    -- button -> its pad stands through this fight
local MapPad
local Report = ns.Report

-- Every pad's Place in creation order; one pad's error leaves the others placed.
local places = {}
local function PlaceAll()
    for i = 1, #places do xpcall(places[i], Report) end
end

-- Placed the frame after anything that moves, shows, hides, relevels or unlocks a button: its move and visibility, edit
-- mode, toggles, a fight's end, scale, and presses (a window raises itself on one).
local function QueuePlace()
    ns.Sched.NextFrame("pads", PlaceAll)
end

-- A pad over a button on the game's override bar (the micro row in a vehicle: the Action Bars module) goes as a fight
-- starts, not yet locked: that bar can go mid-fight, and a pad left where it stood would press for a button long gone.
local function DropBarPads()
    local bar = _G.OverrideActionBar
    if not bar then return end
    for button, pad in pairs(mapPads) do
        if pad:IsShown() and button:GetParent() == bar then pad:Hide() end
    end
end

local PLACE_EVENTS = { "PLAYER_REGEN_ENABLED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "PLAYER_ENTERING_WORLD",
    "GLOBAL_MOUSE_DOWN" }
local edgesMade = false
local function MakeEdges()
    if edgesMade then return end
    edgesMade = true
    ns.EventFrame(PLACE_EVENTS, QueuePlace)
    ns.EventFrame("PLAYER_REGEN_DISABLED", DropBarPads)
    ns.OnEditMode(QueuePlace)
    ns.OnToggle(QueuePlace)
end

-- A pad takes clicks only where its button does: a book tab's art reaches past its drawn tab. ratio: button to UIParent.
local function CopyHitInsets(pad, button, ratio)
    local l, r, t, b = button:GetHitRectInsets()
    l, r, t, b = l * ratio, r * ratio, t * ratio, b * ratio
    local pl, pr, pt, pb = pad:GetHitRectInsets()
    if math.abs(pl - l) + math.abs(pr - r) + math.abs(pt - t) + math.abs(pb - b) > 0.5 then pad:SetHitRectInsets(l, r, t, b) end
end

-- No art: the button under the pad shows the press and glow. A ring button's face presses too (Map/MinimapButton.lua).
local function PressLook(mapPad, button, after, target)
    mapPad:SetScript("OnMouseDown", function()
        button:SetButtonState("PUSHED")
        if ns.RingPress then ns.RingPress(button, true) end
    end)
    mapPad:SetScript("OnMouseUp", function()
        if ns.RingPress then ns.RingPress(button, false) end
        if after or target or not (WorldMapFrame and WorldMapFrame:IsShown()) then button:SetButtonState("NORMAL") end
    end)
end

-- The button's own enter and leave run for it: the client hides a micro button's icon on enter and shows it again on
-- leave, and shows its tooltip only while the button itself has the mouse (the pad has it), so that is ours.
local function HoverAndDrag(mapPad, button)
    mapPad:SetScript("OnEnter", function()
        button:LockHighlight()
        local enter = button:GetScript("OnEnter")
        if enter then enter(button) end
        local text = button.tooltipText
        if GameTooltip:GetOwner() ~= button and type(text) == "string" then
            GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
            GameTooltip:SetText(text, 1, 1, 1)
            GameTooltip:Show()
        end
        if ns.MicroTip then ns.MicroTip(button) end
    end)
    mapPad:SetScript("OnLeave", function()
        button:UnlockHighlight()
        local leave = button:GetScript("OnLeave")
        if leave then leave(button) end
        GameTooltip:Hide()
    end)
    -- A drag belongs to the button under the pad (a minimap ring button's).
    mapPad:RegisterForDrag("LeftButton")
    mapPad:SetScript("OnDragStart", function()
        local start = button:GetScript("OnDragStart")
        if start then start(button) end
    end)
    mapPad:SetScript("OnDragStop", function()
        local stop = button:GetScript("OnDragStop")
        if stop then stop(button) end
    end)
end

-- The pad over the button's rectangle, in UIParent units.
local function StandOver(mapPad, button, left, bottom)
    local ratio = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x, y, w, h = left * ratio, bottom * ratio, button:GetWidth() * ratio, button:GetHeight() * ratio
    if not mapPad:IsShown() or math.abs((mapPad.x or -1) - x) > 0.5 or math.abs((mapPad.y or -1) - y) > 0.5
        or math.abs((mapPad.w or -1) - w) > 0.5 or mapPad:GetFrameLevel() <= button:GetFrameLevel() then
        mapPad.x, mapPad.y, mapPad.w = x, y, w
        ns.SetPointOnce(mapPad, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
        mapPad:SetSize(w, h)
        mapPad:SetFrameLevel(button:GetFrameLevel() + 5)
        mapPad:Show()
    end
    CopyHitInsets(mapPad, button, ratio)
end

-- Set to pass its click on, though the button under it heard none of eight presses in the author's log (2026-12-01): its
-- owner turns its press off while unwanted, so one left over a shut window presses nothing (0.53.0's opened the map).
-- Set as the pad is made, out of a fight (the client refuses it in one).
local function PassClicks(mapPad)
    if InCombatLockdown() or not mapPad.SetPropagateMouseClicks then return false end
    mapPad:SetPropagateMouseClicks(true)
    return true
end

-- A fight pad left up over a shut window took every click meant for what lay under it, and our code can hide none in
-- a fight. So it is up only under the mouse: a secure sensor (motion, no click) shows and hides it, and a plain cover
-- of ours over the sensor (motion, no click) keeps the sensor deaf while the pad's press is not wanted.
local HOVER_SHOW = [[ if PlayerInCombat() then self:GetFrameRef("pad"):Show(true) end ]]
local HOVER_HIDE = [[ if PlayerInCombat() then self:GetFrameRef("pad"):Hide(true) end ]]
-- The sensor's code runs only as the mouse moves on or off (the client's rule), so a pad brought up can outlast its
-- window: a press in a fight takes the pad down with it, whatever came of the press.
local PRESS_PRE = [[ if not down and PlayerInCombat() then return nil, "down" end ]]
local PRESS_POST = [[ self:Hide(true) ]]
local hoverHeader
local hovers = {}   -- button -> { sensor, cover, inside, covered, lit } of its fight pad
-- button -> another window's button its fight pad serves in the same spot (the Communities window's foot tab).
local twinOf = {}
function ns.PadTwin(button, twin) twinOf[button] = twin end
-- The cover as its owner last asked. Not raised with the mouse on the sensor: that would end the sensor's hover with
-- no motion, its code would not run and the pad would stay up under the cover; it goes up as the mouse leaves.
local function LayCover(hover)
    if hover.covered and hover.inside then return end
    ns.SetShownIf(hover.cover, hover.covered == true)
end
local function FightHover(mapPad, button)
    hoverHeader = hoverHeader or CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
    SecureHandlerWrapScript(mapPad, "OnClick", hoverHeader, PRESS_PRE, PRESS_POST)
    local sensor = CreateFrame("Frame", nil, UIParent, "SecureHandlerEnterLeaveTemplate")
    sensor:SetFrameRef("pad", mapPad)
    sensor:SetAttribute("_onenter", HOVER_SHOW)
    sensor:SetAttribute("_onleave", HOVER_HIDE)
    local cover = CreateFrame("Frame", nil, UIParent)
    for _, part in ipairs({ sensor, cover }) do
        part:EnableMouse(true)
        part:SetMouseClickEnabled(false)
        part:Hide()
    end
    local hover = { sensor = sensor, cover = cover }
    hovers[button] = hover
    -- The tab under shows the mouse on it, as under the pad's own hover: the pad's button, or the other window's tab
    -- standing in its spot (ns.PadTwin), which stayed dark. And a cover waiting for the mouse to go.
    sensor:HookScript("OnEnter", function()
        hover.inside = true
        local twin = twinOf[button]
        local under = button:IsVisible() and button or (twin and twin:IsVisible() and twin) or nil
        if under then under:LockHighlight() end
        hover.lit = under
    end)
    sensor:HookScript("OnLeave", function()
        hover.inside = false
        button:UnlockHighlight()
        if hover.lit and hover.lit ~= button then hover.lit:UnlockHighlight() end
        hover.lit = nil
        LayCover(hover)
    end)
    return hover
end

-- Both over the pad's rectangle, the sensor a level over the pad and the cover one over the sensor; the pad down till
-- the mouse comes. covered: the cover up from the start. As a fight starts, before the lock.
local function StandHover(hover, mapPad, covered)
    local sensor, cover = hover.sensor, hover.cover
    for i, part in ipairs({ sensor, cover }) do
        part:SetFrameStrata(mapPad:GetFrameStrata())
        part:SetFrameLevel(mapPad:GetFrameLevel() + i)
        ns.SetPointOnce(part, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", mapPad.x, mapPad.y)
        part:SetSize(mapPad.w, mapPad:GetHeight())
        part:SetHitRectInsets(mapPad:GetHitRectInsets())
    end
    sensor:SetAttribute("_entered", nil)
    sensor:Show()
    hover.inside, hover.covered = false, covered and true or false
    cover:SetShown(hover.covered)
    mapPad:Hide()
end

local function LayHover(hover)
    if not hover then return end
    if hover.lit then hover.lit:UnlockHighlight() end
    hover.inside, hover.covered, hover.lit = false, false, nil
    hover.cover:Hide()
    if not InCombatLockdown() and hover.sensor:IsShown() then hover.sensor:Hide() end
end

-- The cover of the button's fight pad up or down, by the pad's owner, in a fight too: up while the pad's press is
-- not wanted (its window shut, or stood elsewhere).
function ns.PadCover(button, on)
    local hover = hovers[button]
    if not hover then return end
    hover.covered = on and true or false
    LayCover(hover)
end

-- Why a fight pad does not stand as a fight starts (said in the dev log), nil when it does.
local function NoStand(button, passes, text, placed)
    local why = (not passes and "its click cannot be passed on") or (not text and "no macro for a fight")
        or (not placed and "its button has no place")
        or (not button:IsShown() and "its button is hidden") or (ns.EditMode.Live() and "edit mode is open") or nil
    if ns.debugSink then ns.Persist("pads: " .. tostring(button:GetName()) .. " as a fight starts: " .. (why or "its pad stands")) end
    return why
end

-- strata: a strata, or the button's toplevel window for the pad to ride over (ns.StackOver). target: the button pressed
-- instead of the zone name, a macro text, or a function giving it now (nil: no pad). when(): the pad wanted now.
-- editMode: wanted only while edit mode is open. before(): ours right before the press (a window the macro's button needs).

-- fight(): a window's pad that stays through a fight; gives its macro text for one, or nil to hide as the rest do.
MapPad = function(button, strata, after, target, when, editMode, before, fight)
    local zone = target or (MinimapCluster and MinimapCluster.ZoneTextButton)
    local macroFn = type(target) == "function" and target
    if not button or mapPads[button] or not zone then return end
    -- Secure frames cannot be made in combat.
    if InCombatLockdown() then
        ns.EventFrame("PLAYER_REGEN_ENABLED", function(self)
            self:UnregisterAllEvents()
            MapPad(button, strata, after, target, when, editMode, before, fight)
        end)
        return
    end
    mapPadCount = mapPadCount + 1
    local mapPad = CreateFrame("Button", "ClassicUIForeverMapPad" .. mapPadCount, UIParent, "SecureActionButtonTemplate")
    mapPads[button] = mapPad
    padWhen[button] = when
    padMacro[button] = macroFn
    if macroFn or type(target) == "string" then
        mapPad:SetAttribute("type", "macro")
        mapPad:SetAttribute("macrotext", macroFn and "" or target)
    else
        mapPad:SetAttribute("type", "click")
        mapPad:SetAttribute("clickbutton", zone)
    end
    -- Fire on release regardless of cast-on-key-down.
    mapPad:SetAttribute("useOnKeyDown", false)
    mapPad:RegisterForClicks("AnyUp", "AnyDown")
    if type(strata) == "table" then
        ns.StackOver(strata, mapPad)
    else
        mapPad:SetFrameStrata(strata or "MEDIUM")
    end
    mapPad:Hide()
    PressLook(mapPad, button, after, target)
    local Place
    if before then mapPad:SetScript("PreClick", function(_, _, down) if not down then before() end end) end
    mapPad:SetScript("PostClick", function(_, _, down)
        if down then return end
        if after then after() end
        -- Now, not on the next tick: a quick second click would press a pad no longer wanted.
        Place()
    end)
    HoverAndDrag(mapPad, button)
    local function HidePad()
        if mapPad:IsShown() then mapPad:Hide() end
    end
    local function Stand(left, bottom) StandOver(mapPad, button, left, bottom) end
    local passes = fight ~= nil and PassClicks(mapPad)
    local hover = fight ~= nil and FightHover(mapPad, button) or nil
    -- As a fight starts (not yet locked as this dispatches): over its button where that stands, its window open or not,
    -- and down till the mouse comes onto the spot (FightHover).
    local function FightStand()
        fightPads[button] = nil
        local text = passes and fight()
        local left, bottom = button:GetLeft(), button:GetBottom()
        if NoStand(button, passes, text, left and bottom) then
            LayHover(hover)
            return HidePad()
        end
        ns.SetAttributeIf(mapPad, "macrotext", text)
        Stand(left, bottom)
        StandHover(hover, mapPad, not button:IsVisible())
        fightPads[button] = true
    end
    -- The button's own click is never reached under the pad; it stays for clients without the zone button.
    -- A window's pad (one with after) hides as combat starts: if the window shut mid-fight the
    -- pad would stay, unseen, opening the map on world clicks. The micro button keeps its pad.
    if after then ns.EventFrame("PLAYER_REGEN_DISABLED", fight and FightStand or HidePad) end
    function Place()
        if InCombatLockdown() then return end
        fightPads[button] = nil
        LayHover(hover)
        local left, bottom = button:GetLeft(), button:GetBottom()
        -- Tested before the macro text: a pad not wanted builds none. A micro button hidden in its seat (Keep the
        -- menu's width) is faded, not hidden: its pad goes too, or it would still open the window. The same for a
        -- button on the band while that is unseen under the game's override bar (the Action Bars module's ns.PadVeiled).
        if not button:IsVisible() or ns.EditMode.Live() ~= (editMode == true) or not left or not bottom
            or (when and not when()) or (ns.MicroSeatHidden and ns.MicroSeatHidden(button))
            or (ns.PadVeiled and ns.PadVeiled(button)) then
            HidePad()
            return
        end
        local text = macroFn and macroFn()
        if macroFn and not text then
            HidePad()
            return
        end
        if text then ns.SetAttributeIf(mapPad, "macrotext", text) end
        Stand(left, bottom)
    end
    places[#places + 1] = Place
    MakeEdges()
    ns.Sched.OnMove(button, QueuePlace)
    ns.Sched.OnVisible(button, "pads", QueuePlace)
    -- A window's pad or one with a live macro also looks each 0.2 s while its button shows: what it clicks can change unseen.
    if after or macroFn then ns.Sched.Attach(button, { name = "pads", every = 0.2, fn = Place }) end
    QueuePlace()
    return mapPad
end
ns.MapPad = MapPad
ns.PlacePads = QueuePlace

-- A secure pad on a window over one of its foot tabs: no art, the tab under it shows the press and glow.
function ns.PadShowsTab(pad, tab)
    pad:SetScript("OnMouseDown", function() if tab:IsEnabled() then tab:SetButtonState("PUSHED") end end)
    pad:SetScript("OnMouseUp", function() if tab:IsEnabled() then tab:SetButtonState("NORMAL") end end)
    pad:SetScript("OnEnter", function() tab:LockHighlight() end)
    pad:SetScript("OnLeave", function() tab:UnlockHighlight() end)
    -- Shut under the cursor by its own click: no OnLeave comes, so the glow goes here.
    pad:SetScript("OnHide", function()
        tab:UnlockHighlight()
        if tab:IsEnabled() then tab:SetButtonState("NORMAL") end
    end)
end

-- A named secure button a pad's macro runs with /click, pressing its clickbutton; sized and placed off screen: a button
-- with neither is never clicked. Made out of combat.
function ns.ClickProxy(name)
    local proxy = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
    proxy:SetSize(1, 1)
    proxy:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -500, 500)
    proxy:EnableMouse(false)
    proxy:RegisterForClicks("AnyUp", "AnyDown")
    proxy:SetAttribute("useOnKeyDown", false)
    proxy:SetAttribute("type", "click")
    return proxy
end

-- Read by the dev addon's probes: the pad over one of our buttons.
function ns.PadOf(button) return mapPads[button] end
-- The button's pad is up over it; and it is one standing through this fight.
function ns.PadUp(button) return mapPads[button] ~= nil and mapPads[button]:IsShown() end
-- (Up or down: a fight pad is up only under the mouse.)
function ns.PadFights(button) return fightPads[button] == true and InCombatLockdown() end

-- What another pad presses to do the button's work (a minimap icon for a micro button): its pad while that is
-- wanted, shown or not, else the button itself. A closer's pad runs nothing while nothing is in the way.
function ns.PressTarget(button)
    local pad, when, macro = mapPads[button], padWhen[button], padMacro[button]
    if pad and (not when or when()) and (not macro or macro()) then return pad end
    return button
end
