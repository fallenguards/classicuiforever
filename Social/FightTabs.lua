local _, ns = ...
local S = ns.social

-- The social window's Friends and Raid tabs in a fight, for a player in a raid (a raid leader works its raid page in
-- fights). The raid page is the game's own and protected: only a real click on a secure button turns to it, and the
-- tabs' everyday pads hang from the screen and are pulled as a fight starts (one left over a closed window took clicks).

-- So for the fight each tab gets a pad on the window itself, as the professions window's foot tabs have: it shows and
-- hides with the window, whoever shuts it. The window is a protected one while they are on it: the social and guild
-- keys, the buttons that press them, and Escape show and hide it by secure code then (TOGGLE here, UI/Escape.lua).

local pads = {}     -- each { pad, tab, client }
local riding = false

-- In a raid, with our tabs standing in for the game's (its new social window on). ns.DevFightTabs: the dev addon's
-- stand-in for a raid group (/fcuidev raidfight).
local function Wanted()
    if not (FriendsFrame and ns.SocialUIOn()) then return false end
    return ns.DevFightTabs == true or (IsInRaid ~= nil and IsInRaid() == true)
end

-- Friends in a fight: the raid frame handed back first, whichever page stands (its place cannot be read ahead; the raid
-- parent's first tab is a no-op with the frame already its own), then the game's Friends tab.
local function FightMacro(client)
    local text = "/click " .. client:GetName()
    if client == _G.FriendsFrameTab1 and _G.RaidParentFrameTab1 then text = "/click RaidParentFrameTab1\n" .. text end
    return text
end

local function NewPad(tab)
    local pad = ns.NewFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    pad:SetFrameStrata("HIGH")
    pad:RegisterForClicks("AnyUp", "AnyDown")
    pad:SetAttribute("useOnKeyDown", false)
    pad:SetAttribute("type", "macro")
    pad:SetAttribute("macrotext", "")
    ns.PadShowsTab(pad, tab)
    pad:SetScript("PostClick", function(_, _, down)
        if not down and S.AfterStandIn then S.AfterStandIn() end
    end)
    pad:Hide()
    return pad
end

-- From the tab's own making (Social/SocialWindow.lua StandInPad); made out of a fight.
function S.FightPad(tab, client)
    if not (tab and client and client:GetName()) then return end
    for _, entry in ipairs(pads) do
        if entry.tab == tab then return end
    end
    ns.WhenCalm("social.fightPad." .. tostring(tab:GetName()), function()
        pads[#pads + 1] = { pad = NewPad(tab), tab = tab, client = client }
    end)
end

-- As a fight starts (not yet locked as this dispatches): each shown tab's pad onto the window, at the tab's place in
-- the row (S.RowSpot: read from the row's layout, so a window not opened yet has it too).
local function Ride()
    if riding or not Wanted() then return end
    local window = FriendsFrame
    -- Never opened yet: the row's start, for the secure show to stand it at.
    if window:GetNumPoints() == 0 then
        local left, top = ns.GameRow()
        local dx, dy = ns.WindowRowShift()
        ns.SetPointOnce(window, "TOPLEFT", UIParent, "TOPLEFT", left + dx, top + dy)
    end
    for _, entry in ipairs(pads) do
        local pad, tab = entry.pad, entry.tab
        local left, bottom = S.RowSpot(tab)
        if left and tab:IsShown() then
            pad:SetParent(window)
            pad:SetFrameStrata("HIGH")
            pad:SetFrameLevel(tab:GetFrameLevel() + 5)
            ns.SetPointOnce(pad, "BOTTOMLEFT", window, "BOTTOMLEFT", left, bottom)
            pad:SetSize(tab:GetWidth(), tab:GetHeight())
            pad:SetHitRectInsets(tab:GetHitRectInsets())
            pad:SetAttribute("macrotext", FightMacro(entry.client))
            pad:Show()
            riding = true
        end
    end
end

-- The fight over: the pads off the window (it is a plain one again) and the everyday pads back (UI/SecurePad.lua).
local function Dismount()
    if not riding then return end
    riding = false
    for _, entry in ipairs(pads) do
        entry.pad:Hide()
        entry.pad:SetParent(UIParent)
    end
end

ns.EventFrame("PLAYER_REGEN_DISABLED", function() ns.SafeCall(Ride) end)
ns.EventFrame("PLAYER_REGEN_ENABLED", function() ns.SafeCall(Dismount) end)

-- The window shown and hidden by the press itself while it is a protected one in a fight (our pads on it, or the
-- game's raid frame in it): Lua cannot then. Out of a fight, and for a plain window, the press's own Lua does it.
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
    if not (button and FriendsFrame) or toggles[button] or InCombatLockdown() then return end
    toggles[button] = true
    SecureHandlerSetFrameRef(button, "social", FriendsFrame)
    SecureHandlerWrapScript(button, "OnClick", header, TOGGLE)
    if ns.EscHidesInFight then ns.EscHidesInFight(FriendsFrame) end
    -- Shown by the press it is off the game's panel list: our Escape stand-in closes it once the fight is over.
    if ns.EscStandIn then ns.EscStandIn(FriendsFrame) end
end

-- Read by the dev addon's probe.
function S.FightTabsState()
    local state = { riding = riding, wanted = Wanted(), pads = #pads }
    for i, entry in ipairs(pads) do
        state[i] = { tab = entry.tab:GetName(), shown = entry.pad:IsShown(), onWindow = entry.pad:GetParent() == FriendsFrame,
            pad = entry.pad, under = entry.tab }
    end
    return state
end
