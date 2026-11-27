local _, ns = ...
local S = ns.social

-- The social window's Friends and Raid tabs in a fight. The raid page is the game's own and protected: only a real
-- click on a secure button turns to it. So the tabs' pads stay through a fight (UI/SecurePad.lua's fight pads), and the
-- window stays a plain one: anything may open it in a fight, as ever (/who results, a tab of the Communities window).

-- A pad cannot be moved or hidden in a fight. So its press is off while the window is shut or stands elsewhere (the
-- game's tab it presses is disabled then, as the game's own picked tab is, and a press of a disabled button does
-- nothing); and the window, opened in a fight, is stood back where the pads are.

local tabs = {}   -- each { tab, client, live, off }
local window = FriendsFrame

-- A press of a disabled button does nothing on this client: read once from a button of ours. Without it a pad's press
-- cannot be turned off, and no pad stays through a fight.
local inert
function S.DisabledClickInert()
    if inert == nil then
        local heard = false
        local probe = CreateFrame("Button")
        probe:SetScript("OnClick", function() heard = true end)
        probe:Disable()
        probe:Click()
        inert = not heard
    end
    return inert
end

-- Friends in a fight: the raid frame handed back first (its place cannot be read ahead; the raid parent's tab is
-- disabled, so a no-op, while the frame is its own), then the game's Friends tab.
function S.FightMacro(client)
    if not (window and ns.SocialUIOn() and S.DisabledClickInert()) then return nil end
    local text = "/click " .. client:GetName()
    if client == _G.FriendsFrameTab1 and _G.RaidParentFrameTab1 then text = "/click RaidParentFrameTab1\n" .. text end
    return text
end

-- A window never opened has no anchor, and its tabs no place to stand a pad over: the row's start, as its first open
-- in a fight takes (UI/WindowPanels.lua).
local function EnsureAnchor()
    if not window or InCombatLockdown() or window:GetNumPoints() > 0 then return end
    local left, top = ns.GameRow()
    local dx, dy = ns.WindowRowShift()
    ns.SetPointOnce(window, "TOPLEFT", UIParent, "TOPLEFT", left + dx, top + dy)
end

-- From the tab's own making (Social/SocialWindow.lua StandInPad).
function S.FightTab(tab, client)
    for _, entry in ipairs(tabs) do
        if entry.tab == tab then return end
    end
    tabs[#tabs + 1] = { tab = tab, client = client }
    ns.WhenCalm("social.fightAnchor", EnsureAnchor)
end

-- How far the tab's pad stands from the tab, in UIParent units; nil with no pad standing or no rectangle.
local function Offset(tab)
    local pad = ns.PadOf(tab)
    local left, bottom = tab:GetLeft(), tab:GetBottom()
    if not (pad and pad.x and pad.y and left and bottom) then return nil end
    local k = tab:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return pad.x - left * k, pad.y - bottom * k
end

local function Standing()
    for _, entry in ipairs(tabs) do
        if ns.PadFights(entry.tab) then return entry end
    end
end

-- The window in a fight while its pads stand: out of the row's lay, which would move it off them.
function ns.FightPinned(frame) return frame == window and InCombatLockdown() and Standing() ~= nil end

-- The window back under its pads: opened in a fight it took the row's place of the moment. A protected one (the raid
-- frame in it) cannot be moved then and stays; its pads are off if it stands elsewhere.
local function Pin()
    local entry = Standing()
    if not entry or not window:IsShown() or window:IsProtected() or window:GetNumPoints() ~= 1 then return end
    local dx, dy = Offset(entry.tab)
    if not dx or (math.abs(dx) < 0.5 and math.abs(dy) < 0.5) then return end
    local point, rel, relPoint, x, y = window:GetPoint(1)
    if ns.AnySecret(point, relPoint, x, y) then return end
    local k = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
    ns.SetPointOnce(window, point, rel, relPoint, x + dx / k, y + dy / k)
end

-- Each pad's press on or off: on while the window shows with the tab under its pad.
local function Gate()
    if not InCombatLockdown() then return end
    local picked = PanelTemplates_GetSelectedTab(window)
    for _, entry in ipairs(tabs) do
        local dx, dy = Offset(entry.tab)
        local live = window:IsVisible() and ns.PadFights(entry.tab) and dx ~= nil and math.abs(dx) < 1.5 and math.abs(dy) < 1.5
        entry.live = live or false
        if not live then
            if entry.client:IsEnabled() then
                entry.client:Disable()
                entry.off = true
            end
        elseif entry.off and entry.client:GetID() ~= picked then
            entry.client:Enable()
            entry.off = nil
        end
    end
end

local function Sync()
    if not (window and InCombatLockdown()) then return end
    Pin()
    Gate()
end

-- The fight over: the game's tabs as it keeps them (its picked one disabled), ours no longer deciding.
local function Restore()
    local picked = window and PanelTemplates_GetSelectedTab(window)
    for _, entry in ipairs(tabs) do
        entry.live = false
        if entry.off then
            entry.off = nil
            if entry.client:GetID() ~= picked then entry.client:Enable() end
        end
    end
    EnsureAnchor()
end

function S.FightLive(tab)
    for _, entry in ipairs(tabs) do
        if entry.tab == tab then return entry.live == true and ns.PadFights(tab) end
    end
    return false
end

-- A pad's press was passed on to the tab under it, as a fight pad's must be (one that is not takes every click at its
-- spot once its window shuts): a press the tab did not hear turns fight pads off for the session.
local downEnabled, pressedAt, heardAt = {}, {}, {}
function S.PadGoesDown(tab) downEnabled[tab] = tab:IsEnabled() and tab:IsVisible() end
function S.TabHeard(tab) heardAt[tab] = GetTime() end
function S.PadPressed(tab)
    local at = GetTime()
    pressedAt[tab] = at
    Sync()
    if not downEnabled[tab] then return end
    ns.Sched.AfterPerFrame("social.padPass", 0.3, function()
        if pressedAt[tab] == at and heardAt[tab] ~= at then ns.FightPadsBroken() end
    end)
end

if window then
    -- The frame after: the pads take their stand in the same dispatch.
    ns.EventFrame("PLAYER_REGEN_DISABLED", function() ns.Sched.NextFrame("social.fightTabs", Sync) end)
    ns.EventFrame("PLAYER_REGEN_ENABLED", function() ns.SafeCall(Restore) end)
    window:HookScript("OnShow", Sync)
    window:HookScript("OnHide", Sync)
    ns.Sched.OnMove(window, Sync)
end

-- The window shown and hidden by the press itself while it is a protected one in a fight (the game's raid frame in
-- it): Lua cannot then. Out of a fight, and for a plain window, the press's own Lua does it.
local header = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
local TOGGLE = [[
    if down or not PlayerInCombat() then return end
    local window = self:GetFrameRef("social")
    if not (window and window:IsProtected()) then return end
    -- true: the game's window keeps its own statehidden.
    if window:IsShown() then window:Hide(true) else window:Show(true) end
]]
S.FIGHT_TOGGLE = TOGGLE
local toggles = {}
function S.SecureToggle(button)
    if not (button and window) or toggles[button] or InCombatLockdown() then return end
    toggles[button] = true
    SecureHandlerSetFrameRef(button, "social", window)
    SecureHandlerWrapScript(button, "OnClick", header, TOGGLE)
    if ns.EscHidesInFight then ns.EscHidesInFight(window) end
    -- Shown by the press it is off the game's panel list: our Escape stand-in closes it once the fight is over.
    if ns.EscStandIn then ns.EscStandIn(window) end
end

-- Read by the dev addon's recorder.
function S.FightTabsState()
    local state = { riding = Standing() ~= nil, wanted = window ~= nil and ns.SocialUIOn(), pads = #tabs,
        trusted = ns.FightPadsTrusted(), inert = inert }
    for i, entry in ipairs(tabs) do
        local pad = ns.PadOf(entry.tab)
        state[i] = { tab = entry.tab:GetName(), shown = pad ~= nil and pad:IsShown(), onWindow = false, pad = pad,
            under = entry.tab, live = entry.live == true, clientOn = entry.client:IsEnabled() }
    end
    return state
end
