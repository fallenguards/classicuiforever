-- Offline test under Lua 5.4 for the social window's Raid and Friends tabs in a fight (UI/SecurePad.lua fight pads,
-- Modules/ClassicUIForever_Windows/FightTabs.lua, the tabs' clicks in Modules/ClassicUIForever_Windows/SocialWindow.lua, Escape's press in UI/Escape.lua, OpenSocial in
-- Modules/ClassicUIForever_Windows/CommunitiesTabs.lua). The author, 2026-11-27: "we dont let ppl open ... raid tab in combat. that is a big
-- problem"; then, of a fix that made the window a protected one for the fight (so /who results could not open it):
-- "that's not an acceptable compromise". The raid page is protected, so a tab needs a secure pad that lives through
-- the fight; the window stays a plain one. The pads stay up and their press is off while the window is shut or stands
-- elsewhere. 2026-12-01, his word: "raid tab seems clickable in combat now!! except from communities tab". His log: the
-- Communities window opened in the social window's place, its Raid tab under the social window's Raid pad, which was
-- off (that window shut); and the check that a pad's press reaches the tab under it (it never does on Forever: none
-- of eight) switched every fight pad off for the session 30 seconds in.
-- Run from the addon root: lua tools/tests/raid_tab_in_fight_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local function Source(path)
    local handle = assert(io.open(ROOT .. path, "r"))
    local source = handle:read("a")
    handle:close()
    return source
end
local function Cut(path, from, to)
    local source = Source(path)
    local first = source:find(from, 1, true)
    local at = first and source:find(to or from, first, true)
    local last = at and source:find("\nend", at, true)
    assert(first and last, path .. ": the code to test is in the file")
    return source:sub(first, last + 3)
end
local function Snippet(path, name)
    local body = Source(path):match("local " .. name .. " = %[%[(.-)%]%]")
    assert(body, path .. ": the snippet " .. name .. " is in the file")
    return body
end

---------------------------------------------------------------- frames

local fight, now = false, 100
local clickInert = true
local Frame = {}
Frame.__index = Frame
local function NewFrame(name, parent)
    return setmetatable({ name = name, parent = parent, shown = true, points = {}, attributes = {}, scripts = {},
        hooks = {}, width = 60, height = 32, level = 1, enabled = true, scale = 1, passes = nil }, Frame)
end
function Frame:GetName() return self.name end
function Frame:GetParent() return self.parent end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown and (self.parent == nil or self.parent:IsVisible()) end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsProtected() return self.protected == true end
function Frame:GetNumPoints() return #self.points end
function Frame:ClearAllPoints() self.points = {} end
function Frame:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Frame:GetPoint(i)
    local p = self.points[i]
    if p then return p[1], p[2], p[3], p[4], p[5] end
end
function Frame:SetSize(w, h) self.width, self.height = w, h end
function Frame:GetWidth() return self.width end
function Frame:GetHeight() return self.height end
function Frame:GetLeft() return self.left end
function Frame:GetBottom() return self.bottom end
function Frame:GetScale() return self.scale end
function Frame:GetEffectiveScale() return self.scale end
function Frame:GetFrameLevel() return self.level end
function Frame:SetFrameLevel(level) self.level = level end
function Frame:SetFrameStrata(strata) self.strata = strata end
function Frame:GetHitRectInsets() return 0, 0, 0, 0 end
function Frame:SetHitRectInsets() end
function Frame:RegisterForClicks() end
function Frame:RegisterForDrag() end
function Frame:SetAttribute(key, value) self.attributes[key] = value end
function Frame:GetAttribute(key) return self.attributes[key] end
function Frame:SetScript(key, fn) self.scripts[key] = fn end
function Frame:GetScript(key) return self.scripts[key] end
function Frame:HookScript(key, fn) self.hooks[key] = fn end
function Frame:SetFrameRef(label, frame) self.attributes["frameref-" .. label] = frame end
function Frame:GetFrameRef(label) return self.attributes["frameref-" .. label] end
function Frame:EnableMouse(on) self.mouse = on end
function Frame:SetMouseClickEnabled(on) self.clicks = on end
function Frame:SetShown(on) self.shown = on and true or false end
function Frame:GetFrameStrata() return self.strata end
function Frame:SetPropagateMouseClicks(on) self.passes = on end
function Frame:Enable() self.enabled = true end
function Frame:Disable() self.enabled = false end
function Frame:IsEnabled() return self.enabled end
function Frame:IsMouseOver() return self.over ~= false end
function Frame:GetID() return self.id end
function Frame:SetButtonState() end
function Frame:LockHighlight() end
function Frame:UnlockHighlight() end
-- The engine's own rule: a press of a disabled button does nothing.
function Frame:Click()
    if (self.enabled or not clickInert) and self.scripts.OnClick then self.scripts.OnClick(self) end
end

local UIParent = NewFrame("UIParent")
local made = {}   -- every frame the files make, in order, with its template
local padWraps = {}   -- every secure wrap the pads' file makes: { frame, script, body before, body after }
local handlers = {}
local function Fire(event)
    for _, fn in ipairs(handlers[event] or {}) do fn({ UnregisterAllEvents = function() end }, event) end
end
local later = {}
local function BaseNs()
    return {
        EventFrame = function(events, fn)
            for _, event in ipairs(type(events) == "table" and events or { events }) do
                handlers[event] = handlers[event] or {}
                table.insert(handlers[event], fn)
            end
        end,
        Sched = { NextFrame = function(_, fn) fn() end, OnMove = function() end, OnVisible = function() end,
            Attach = function() end, AfterPerFrame = function(_, _, fn) later[#later + 1] = fn end },
        OnEditMode = function() end, OnToggle = function() end, EditMode = { Live = function() return false end },
        SetPointOnce = function(frame, ...)
            frame:ClearAllPoints()
            frame:SetPoint(...)
        end,
        SetAttributeIf = function(frame, key, value) frame:SetAttribute(key, value) end,
        SetShownIf = function(frame, on) if frame.shown ~= on then frame.shown = on end end,
        Report = function() end, SafeCall = function(fn) fn() end, WhenCalm = function(_, fn) fn() end,
        AnySecret = function() return false end,
        GameRow = function() return 16, -116 end, WindowRowShift = function() return 0, 0 end,
    }
end
local function Env(ns, extra)
    local env = setmetatable({ ns = ns, UIParent = UIParent, InCombatLockdown = function() return fight end,
        SecureHandlerWrapScript = function(frame, script, _, pre, post) padWraps[#padWraps + 1] = { frame, script, pre, post } end,
        CreateFrame = function(_, name, parent, template)
            local frame = NewFrame(name, parent)
            frame.template = template
            made[#made + 1] = frame
            return frame
        end,
        GetTime = function() return now end, GameTooltip = { Hide = function() end, GetOwner = function() end } },
        { __index = _G })
    for k, v in pairs(extra or {}) do rawset(env, k, v) end
    rawset(env, "_G", env)
    return env
end

---------------------------------------------------------------- the pads (UI/SecurePad.lua)

local ns = BaseNs()
assert(loadfile(ROOT .. "/UI/SecurePad.lua", "t", Env(ns)))("ClassicUIForever", ns)

local window = NewFrame("FriendsFrame", UIParent)
local function Tab(name, left)
    local tab = NewFrame(name, window)
    tab.left, tab.bottom = left, 300
    return tab
end
local raidTab, plainTab, lateTab = Tab("ClassicUIForeverRaidTab", 200), Tab("Plain", 300), Tab("Late", 400)
local up, fightText = true, "/click FriendsFrameTab4"
local pressed, downs = 0, 0
local pad = ns.MapPad(raidTab, "HIGH", function() pressed = pressed + 1 end, function() return "/click out" end,
    function() return up end, nil, function() downs = downs + 1 end, function() return fightText end)
local plain = ns.MapPad(plainTab, "HIGH", function() end, function() return "/click out" end, function() return up end)
Check(pad.passes == true, "a fight pad passes its click on to what is under it")
Check(plain.passes == nil, "an everyday window pad does not")
Check(pad.shown and plain.shown and pad.attributes.macrotext == "/click out", "out of a fight both stand over their buttons")

local function Start()
    Fire("PLAYER_REGEN_DISABLED")
    fight = true
end
local function End()
    fight = false
    Fire("PLAYER_REGEN_ENABLED")
end
-- A fight pad is up only under the mouse (2026-12-03, the author: chat tabs under the social window's shut tabs took
-- no click in a fight). Its sensor (secure, hears the mouse and takes no click) shows and hides it; its cover (plain,
-- ours to show in a fight, takes no click either) keeps the sensor deaf while the pad's press is not wanted.
local sensor, cover
for _, frame in ipairs(made) do
    if frame.template == "SecureHandlerEnterLeaveTemplate" and frame.attributes["frameref-pad"] == pad then sensor = frame end
end
for i, frame in ipairs(made) do
    if frame == sensor then cover = made[i + 1] end
end
Check(sensor ~= nil and cover ~= nil and cover.template == nil, "a fight pad has a secure sensor and a plain cover; an everyday pad none")
Check(sensor.mouse == true and sensor.clicks == false and cover.mouse == true and cover.clicks == false,
    "both hear the mouse and take no click: a click goes on to the pad, or to what lies under")
Check(not sensor.shown and not cover.shown, "out of a fight neither is up")
local function Hover(script)
    assert(load("local self, PlayerInCombat = ...\n" .. sensor.attributes[script], script))(sensor, function() return fight end)
end
Start()
Check(not plain.shown, "a fight starts: the everyday pad is pulled, as before")
Check(not pad.shown and pad.attributes.macrotext == fightText and ns.PadFights(raidTab),
    "the fight pad is placed with its press for the fight and stays down until the mouse comes")
Check(sensor.shown and sensor.points[1][4] == 200 and sensor.points[1][5] == 300 and sensor.width == pad.width
    and sensor.level == pad.level + 1 and cover.level == pad.level + 2, "its sensor stands over its spot, a level over it; the cover over that")
Check(not cover.shown, "its window open as the fight starts: no cover, the sensor hears the mouse")
Hover("_onenter")
Check(pad.shown, "the mouse comes onto the spot: the sensor's secure code brings the pad up")
Hover("_onleave")
Check(not pad.shown, "the mouse goes: the pad is down again")
ns.PadCover(raidTab, true)
Check(cover.shown, "its owner covers the sensor (the window shut in the fight)")
ns.PadCover(raidTab, false)
Check(not cover.shown, "and uncovers it (the window opened again)")
-- The window shut with the mouse resting on the spot and the pad up: a cover raised then would end the sensor's
-- hover with no motion, its code would not run and the pad would stay up under the cover for the rest of the fight.
Hover("_onenter")
sensor.hooks.OnEnter()
ns.PadCover(raidTab, true)
Check(pad.shown and not cover.shown, "the window shut under a resting mouse, the pad up: the cover waits")
-- A press there meanwhile: the pad takes it and goes down with it (its press is off; the next click is the chat's).
local padWrap
for _, wrap in ipairs(padWraps) do
    if wrap[1] == pad and wrap[2] == "OnClick" then padWrap = wrap end
end
Check(padWrap ~= nil, "a fight pad's press is wrapped; an everyday pad's is not")
local function PressPad(down)
    local pre = assert(load("local self, button, down, PlayerInCombat = ...\n" .. padWrap[3], "pre"))
    local _, message = pre(pad, "LeftButton", down, function() return fight end)
    if message ~= nil then assert(load("local self, message = ...\n" .. padWrap[4], "post"))(pad, message) end
end
PressPad(true)
Check(pad.shown, "the press's down half leaves the pad up")
PressPad(false)
Check(not pad.shown, "the press takes the pad down with it")
Hover("_onenter")
sensor.hooks.OnLeave()
Hover("_onleave")
Check(not pad.shown and cover.shown, "the mouse goes: the pad down by the sensor's code, and the waiting cover goes up")
ns.PadCover(raidTab, false)
End()
Check(pad.shown and not ns.PadFights(raidTab) and not sensor.shown and not cover.shown,
    "the fight over: an everyday pad again, the sensor and the cover put away")
Hover("_onleave")
Check(pad.shown, "out of a fight the sensor's code does nothing")
PressPad(false)
Check(pad.shown, "nor does a press take the pad down out of a fight")

-- The hover lights the button under the mouse. The author, 2026-12-06, of the Communities window's row in a fight: "the
-- tab doesn't engage at all when i hover it like it's supposed to. like the highlight". It lit only the pad's own
-- button: now that one while it shows, else the other window's tab told to stand in its spot (ns.PadTwin).
local lit = {}
local function Lights(frame)
    function frame:LockHighlight() lit[self] = true end
    function frame:UnlockHighlight() lit[self] = nil end
end
local otherWindow = NewFrame("CommunitiesFrame", UIParent)
local otherTab = NewFrame("ClassicUIForeverCommunitiesRaidTab", otherWindow)
Lights(raidTab)
Lights(otherTab)
otherWindow.shown = false
ns.PadTwin(raidTab, otherTab)
Start()
sensor.hooks.OnEnter()
Check(lit[raidTab] and not lit[otherTab], "the pad's own tab showing: it is lit under the mouse, the other window's tab is not")
sensor.hooks.OnLeave()
Check(not lit[raidTab], "the mouse gone: unlit")
window.shown, otherWindow.shown = false, true
sensor.hooks.OnEnter()
Check(lit[otherTab] and not lit[raidTab], "the other window up in its place: its tab is lit under the mouse")
sensor.hooks.OnLeave()
Check(not lit[otherTab], "and unlit as the mouse goes")
otherWindow.shown = false
sensor.hooks.OnEnter()
Check(not lit[otherTab] and not lit[raidTab], "both windows away: nothing is lit")
sensor.hooks.OnLeave()
otherWindow.shown = true
sensor.hooks.OnEnter()
End()
Check(not lit[otherTab], "the fight over with the mouse resting there: the other window's tab is not left lit")
window.shown, otherWindow.shown = true, false

-- Its window shut as the fight starts: over the tab's place all the same, for the window opened in the fight.
window.shown = false
up = false
End()
Check(not pad.shown, "its window shut out of a fight: no pad")
Start()
Check(not pad.shown and pad.x == 200 and pad.y == 300 and ns.PadFights(raidTab),
    "its window shut as a fight starts: the pad is placed on the tab's spot for when it opens, and down")
Check(sensor.shown and cover.shown, "and the sensor is covered: nothing of the shut window takes a click there")
End()
window.shown, up = true, true
fightText = nil
Start()
Check(not pad.shown and not sensor.shown and not cover.shown, "no press for a fight (its owner says so): pulled like the rest, sensor and cover too")
End()
fightText = "/click FriendsFrameTab4"
Start()
Check(ns.PadFights(raidTab) and sensor.shown, "fight after fight its pad stands ready: nothing switches fight pads off for a session")
End()

-- Made in a fight, a pad waits for its end and keeps its press hooks (the one before the press was dropped).
fight = true
ns.MapPad(lateTab, "HIGH", function() end, "/click x", nil, nil, function() downs = downs + 1 end)
Check(ns.PadOf(lateTab) == nil, "asked for in a fight: none yet")
fight = false
Fire("PLAYER_REGEN_ENABLED")
local late = ns.PadOf(lateTab)
Check(late ~= nil and type(late.scripts.PreClick) == "function", "made as the fight ends, with its hook before the press")

---------------------------------------------------------------- the tabs' fight (Modules/ClassicUIForever_Windows/FightTabs.lua)

handlers, later = {}, {}
local newSocial, picked, broken = true, 1, 0
local padOf, fights = {}, {}
local covered = {}   -- tab -> its pad's cover up, as the tabs' owner last said (ns.PadCover)
local function LoadFightTabs()
    local fns = BaseNs()
    fns.social = {}
    fns.SocialUIOn = function() return newSocial end
    fns.PadOf = function(tab) return padOf[tab] end
    fns.PadFights = function(tab) return fights[tab] == true and fight end
    fns.FightPadsBroken = function() broken = broken + 1 end
    fns.FightPadsTrusted = function() return broken == 0 end
    fns.PadCover = function(tab, on) covered[tab] = on end
    fns.padTwins = {}
    fns.PadTwin = function(tab, twin) fns.padTwins[tab] = twin end
    local wraps, refs = {}, {}
    local env = Env(fns, { FriendsFrame = window, FriendsFrameTab1 = fns.clientFriends,
        RaidParentFrameTab1 = NewFrame("RaidParentFrameTab1"),
        PanelTemplates_GetSelectedTab = function() return picked end,
        SecureHandlerSetFrameRef = function(frame, label, ref) refs[frame] = { label, ref } end,
        SecureHandlerWrapScript = function(frame, script, _, body) wraps[#wraps + 1] = { frame, script, body } end })
    return fns, env, wraps, refs
end
local clientFriends, clientRaid = NewFrame("FriendsFrameTab1", window), NewFrame("FriendsFrameTab4", window)
clientFriends.id, clientRaid.id = 1, 4
local friendsTab = Tab("ClassicUIForeverFriendsTab", 21)
local fns, env, wraps, refs = LoadFightTabs()
rawset(env, "FriendsFrameTab1", clientFriends)
window.points = {}
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/FightTabs.lua", "t", env))("ClassicUIForever", fns)
local S = fns.social

Check(S.FightMacro(clientRaid) == "/click FriendsFrameTab4", "the Raid pad's press in a fight: the game's own Raid tab")
Check(S.FightMacro(clientFriends) == "/click RaidParentFrameTab1\n/click FriendsFrameTab1",
    "the Friends pad's: the raid frame handed back first, then the game's Friends tab")
newSocial = false
Check(S.FightMacro(clientRaid) == nil, "the game's own tabs in use (its new social window off): no fight pads")
newSocial = true

S.FightTab(friendsTab, clientFriends)
S.FightTab(raidTab, clientRaid)
local spot = window.points[1]
Check(spot and spot[1] == "TOPLEFT" and spot[4] == 16 and spot[5] == -116,
    "a window never opened yet gets the row's start, so its tabs have a place for the pads")

-- The pads stand where the tabs were as the fight started.
padOf[friendsTab], padOf[raidTab] = NewFrame("FriendsPad"), NewFrame("RaidPad")
padOf[friendsTab].x, padOf[friendsTab].y, padOf[raidTab].x, padOf[raidTab].y = 21, 300, 200, 300
fights[friendsTab], fights[raidTab] = true, true
local function FightStart()
    fight = true
    Fire("PLAYER_REGEN_DISABLED")
end
window.shown = false
FightStart()
Check(not clientRaid.enabled and not clientFriends.enabled and not S.FightLive(raidTab),
    "the window shut in a fight: both pads' presses are off (a leftover pad presses nothing)")
Check(covered[raidTab] == true and covered[friendsTab] == true,
    "and both pads' sensors are covered: the shut window takes no click on its tabs' spots (the chat's tabs under them do)")
Check(fns.FightPinned(window) == true, "and the window is out of the row's lay for the fight: it stays under its pads")

window.shown = true
window.hooks.OnShow()
Check(clientRaid.enabled and S.FightLive(raidTab), "the window opened in the fight, its tabs under the pads: the Raid press is on")
Check(covered[raidTab] == false and covered[friendsTab] == false, "and the covers are down: the mouse on a tab brings its pad up")
Check(not clientFriends.enabled and S.FightLive(friendsTab), "the game's picked tab stays disabled, as the game has it")

-- Opened elsewhere (the row's place of the moment): stood back under the pads.
friendsTab.left, raidTab.left = 61, 240
window.points = { { "TOPLEFT", UIParent, "TOPLEFT", 56, -116 } }
window.hooks.OnShow()
Check(window.points[1][4] == 16 and window.points[1][5] == -116, "opened 40 to the right of its pads: moved back under them")
friendsTab.left, raidTab.left = 21, 200
window.hooks.OnShow()
Check(S.FightLive(raidTab) and clientRaid.enabled, "and the Raid press is on")

-- A protected window (the raid frame in it) cannot be moved in a fight: off while it stands elsewhere.
window.protected = true
friendsTab.left, raidTab.left = 61, 240
window.points = { { "TOPLEFT", UIParent, "TOPLEFT", 56, -116 } }
window.hooks.OnShow()
Check(window.points[1][4] == 56 and not S.FightLive(raidTab) and not clientRaid.enabled,
    "a protected window standing elsewhere is left there and its pads' presses are off")
Check(covered[raidTab] == true, "and covered: a pad off its tab takes no click either")
window.protected = false
friendsTab.left, raidTab.left = 21, 200
window.points = { { "TOPLEFT", UIParent, "TOPLEFT", 16, -116 } }

-- The fight over.
window.shown = false
window.hooks.OnHide()
Check(not clientRaid.enabled and covered[raidTab] == true, "shut again in the fight: off again, and covered again")
fight = false
Fire("PLAYER_REGEN_ENABLED")
Check(clientRaid.enabled and not clientFriends.enabled and not S.FightLive(raidTab) and not fns.FightPinned(window),
    "the fight over: the game's tabs as it keeps them, the window the row's again")

-- His log: the tab under a pad heard none of its presses. Those presses no longer switch the pads off for the session.
window.shown = true
for _ = 1, 4 do
    now = now + 1
    local down = padOf[raidTab].hooks.OnMouseDown
    if down then down() end
    for i = #later, 1, -1 do table.remove(later, i)() end
end
Check(broken == 0, "four presses the tab under the pad never heard: fight pads stay on (they switched off after two)")

---------------------------------------------------------------- the Communities window's tabs in a fight

-- The Communities window opened in the fight where the social window stands, its foot row as that one's: its Raid and
-- Friends tabs lie under the social window's pads, which press for them (his log: 14 presses there, all off).
local host = NewFrame("CommunitiesFrame", UIParent)
local function Twin(name, left, bottom)
    local tab = NewFrame(name, host)
    tab.left, tab.bottom = left, bottom
    return tab
end
-- Its full mode stands 2 lower than the social window's row: the tab's middle is still on the pad.
local commRaid, commFriends = Twin("ClassicUIForeverCommunitiesRaidTab", 200, 298), Twin("ClassicUIForeverCommunitiesFriendsTab", 21, 298)
padOf[raidTab].w, padOf[friendsTab].w = 60, 60
local raidPage, swaps = false, 0
clientRaid.scripts.OnClick = function() raidPage = true end
local function Swap()
    swaps = swaps + 1
    window.shown = true
    window.hooks.OnShow()
    host.shown = false
end
S.FightTwin(clientRaid, commRaid, host, Swap)
S.FightTwin(clientFriends, commFriends, host, Swap)
-- The pad's press: its hook before the press, then its macro's /click of the game's tab.
local function PadPress(tab, client)
    S.FightSwap(tab)
    client:Click()
end

picked = 1
FightStart()
window.shown, host.shown = false, true
window.hooks.OnHide()
Check(not clientRaid.enabled, "the Communities window up in the fight, the social window shut: the game's Raid tab off")
Check(covered[raidTab] == false, "its Raid tab under the social window's Raid pad: that pad's cover is down, the pad serves it")
Check(type(host.hooks.OnShow) == "function" and type(host.hooks.OnHide) == "function", "the Communities window showing or going is told to the covers")
PadPress(raidTab, clientRaid)
Check(swaps == 1 and window.shown and not host.shown, "a press of the Raid pad over the Communities window's Raid tab: the social window up in its place")
Check(raidPage and clientRaid.enabled, "and the game's Raid tab, on by then, turns to the raid page")

raidPage = false
window.shown, host.shown = false, true
window.hooks.OnHide()
commRaid.left = 330
host.hooks.OnShow()
Check(covered[raidTab] == true, "its Raid tab elsewhere: the pad is covered")
PadPress(raidTab, clientRaid)
Check(swaps == 1 and not raidPage and not window.shown, "its Raid tab elsewhere (another row): the pad over something else of it presses nothing")
commRaid.left = 200
host.shown = false
PadPress(raidTab, clientRaid)
Check(swaps == 1 and not raidPage and not window.shown, "neither window up (a click on the world there): nothing opens, nothing is pressed")

host.shown = true
fights[raidTab] = false
PadPress(raidTab, clientRaid)
Check(swaps == 1 and not raidPage, "no pad standing for the fight: nothing")
fights[raidTab] = true
window.shown = true
window.hooks.OnShow()
host.shown = true
PadPress(raidTab, clientRaid)
Check(swaps == 1 and raidPage, "the social window itself up: its own tab's press, no swap")

fight = false
Fire("PLAYER_REGEN_ENABLED")
window.shown = false
S.FightSwap(raidTab)
Check(swaps == 1, "out of a fight: the Communities window's own pad does it, as before")

-- Told before the social window's tabs exist (the Communities window built first): kept for them.
local fnsT, envT = LoadFightTabs()
rawset(envT, "FriendsFrameTab1", clientFriends)
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/FightTabs.lua", "t", envT))("ClassicUIForever", fnsT)
fnsT.social.FightTwin(clientRaid, commRaid, host, Swap)
fnsT.social.FightTab(raidTab, clientRaid)
local twinState = fnsT.social.FightTabsState()[1]
Check(twinState and twinState.twin == "ClassicUIForeverCommunitiesRaidTab", "a twin told before the tab is made is kept for it")
Check(fnsT.padTwins[raidTab] == commRaid, "and the tab's pad is told of it, to light it under the mouse")
-- Told after: the pad of a tab already made is told too.
local fnsA, envA = LoadFightTabs()
rawset(envA, "FriendsFrameTab1", clientFriends)
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/FightTabs.lua", "t", envA))("ClassicUIForever", fnsA)
fnsA.social.FightTab(raidTab, clientRaid)
Check(fnsA.padTwins[raidTab] == nil, "a tab with no twin yet: its pad is told nothing")
fnsA.social.FightTwin(clientRaid, commRaid, host, Swap)
Check(fnsA.padTwins[raidTab] == commRaid, "a twin told after the tab is made: its pad is told then")

-- A client where a disabled button still takes a press: no pad may stay, its press could not be turned off.
clickInert = false
local fns2, env2 = LoadFightTabs()
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/FightTabs.lua", "t", env2))("ClassicUIForever", fns2)
Check(fns2.social.FightMacro(clientRaid) == nil, "a disabled button that still takes a press: no fight pads on that client")
clickInert = true

---------------------------------------------------------------- the tabs' own clicks (Modules/ClassicUIForever_Windows/SocialWindow.lua)

local padUp, live, onRaid, said, worked = true, false, false, 0, 0
local clickNs = { PadUp = function() return padUp end, SayNotInCombat = function() said = said + 1 end }
local tabClicks = 0
local clickS = { TabClicked = function() tabClicks = tabClicks + 1 end, FightLive = function() return live end }
local FriendsTabClick = assert(load("local ns, S, OnRaidPage, HideOurLists, SyncFriendsTab = ...\n" .. Cut(
    "/Modules/ClassicUIForever_Windows/SocialWindow.lua", "local function FriendsTabClick(self)") .. "\nreturn FriendsTabClick", "@Modules/ClassicUIForever_Windows/SocialWindow.lua",
    "t", Env(clickNs, { PlaySound = function() end, SOUNDKIT = {} })))(clickNs, clickS, function() return onRaid end,
    function() worked = worked + 1 end, function() end)
fight = false
FriendsTabClick(friendsTab)
Check(worked == 0, "out of a fight a click the pad passed on does nothing more: the pad's press did the work")
fight, live = true, true
FriendsTabClick(friendsTab)
Check(worked == 0 and said == 0, "in a fight with the pad's press on: the same")
live, onRaid = false, true
FriendsTabClick(friendsTab)
Check(said == 1 and worked == 0, "in a fight with its press off, on the raid page: said in red, as before")
onRaid = false
FriendsTabClick(friendsTab)
Check(worked == 1, "in a fight with its press off, off the raid page: our lists step aside, as before")
fight = false

---------------------------------------------------------------- the key's press on a protected window

local function Handle(protected, shown)
    local h = { shown = shown, calls = {} }
    function h:IsProtected() return protected end
    function h:IsShown() return self.shown end
    function h:Show(keep)
        self.shown = true
        self.calls[#self.calls + 1] = "show " .. tostring(keep)
    end
    function h:Hide(keep)
        self.shown = false
        self.calls[#self.calls + 1] = "hide " .. tostring(keep)
    end
    return h
end
local function Press(body, handle, down, inFight, label)
    local run = assert(load("local self, control, button, down, PlayerInCombat = ...\n" .. body))
    local holder = { GetFrameRef = function(_, key) return key == label and handle or nil end, ClearBindings = function() end,
        SetAttribute = function() end }
    run(holder, holder, "LeftButton", down, function() return inFight end)
end

local TOGGLE = S.FIGHT_TOGGLE
local h = Handle(true, false)
Press(TOGGLE, h, false, true, "social")
Check(h.shown and h.calls[1] == "show true", "the key in a fight, the window protected (the raid frame in it) and shut: shown by the press")
Press(TOGGLE, h, false, true, "social")
Check(not h.shown and h.calls[2] == "hide true", "pressed again: hidden by the press")
Press(TOGGLE, h, true, true, "social")
Press(TOGGLE, h, false, false, "social")
Check(#h.calls == 2, "the key's down half, and any press out of a fight, do none of it")
h = Handle(false, false)
Press(TOGGLE, h, false, true, "social")
Check(#h.calls == 0, "a plain window in a fight is Lua's to show, as ever: /who results and the rest open it")

local key = NewFrame("ForeverClassicUISocialOpen", UIParent)
local escTold
fns.EscHidesInFight = function(frame) escTold = frame end
S.SecureToggle(key)
S.SecureToggle(key)
local wrapped = 0
for _, wrap in ipairs(wraps) do
    if wrap[1] == key and wrap[2] == "OnClick" and wrap[3] == TOGGLE then wrapped = wrapped + 1 end
end
Check(wrapped == 1 and refs[key] and refs[key][1] == "social" and refs[key][2] == window and escTold == window,
    "the key's button carries that press once, with the window's handle, and Escape is told the window")

local ESC = Snippet("/UI/Escape.lua", "ESC_PRESS")
h = Handle(true, true)
Press(ESC, h, false, true, "locked")
Check(not h.shown and h.calls[1] == "hide true", "Escape in a fight hides the protected window by the press itself")
h = Handle(false, true)
Press(ESC, h, false, true, "locked")
Check(h.shown and #h.calls == 0, "a plain window is left to our Lua close, as before")

---------------------------------------------------------------- the Communities window's own pads (Modules/ClassicUIForever_Windows/CommunitiesTabs.lua)

local told = {}
local PadTo = assert(load("local ns, S, Pressed, Up, OpenSocial, host = ...\n" .. Cut("/Modules/ClassicUIForever_Windows/CommunitiesTabs.lua",
    "local function PadTo(tab, client)") .. "\nreturn PadTo", "@Modules/ClassicUIForever_Windows/CommunitiesTabs.lua", "t", Env(ns)))(ns,
    { StandInMacro = function() return "/click out" end, FightMacro = function() return "/click FriendsFrameTab4" end,
      FightTwin = function(...) told[#told + 1] = { ... } end },
    function() end, function() return true end, function() end, host)
local ownTab = Twin("OwnRaidTab", 200, 298)
host.shown = true
PadTo(ownTab, clientRaid)
Check(told[1] and told[1][1] == clientRaid and told[1][2] == ownTab and told[1][3] == host,
    "each of its pad tabs is told to the social window's fight tabs as the twin of the game's tab it presses")
local own = ns.PadOf(ownTab)
Check(own and own.shown, "out of a fight its own pad stands over it, as before")
Start()
Check(not own.shown, "a fight starts: its own pad is pulled, the social window's over the same spot serves it")
End()

---------------------------------------------------------------- back from the Communities window

local saidBack, hidHost, canShow = 0, 0, false
local OpenSocial = assert(load("local ns, host = ...\n" .. Cut("/Modules/ClassicUIForever_Windows/CommunitiesTabs.lua", "local function OpenSocial()")
    .. "\nreturn OpenSocial", "@Modules/ClassicUIForever_Windows/CommunitiesTabs.lua", "t", setmetatable({ FriendsFrame = window }, { __index = _G })))({
    ShowPanel = function() return canShow end,
    HidePanel = function() hidHost = hidHost + 1 end,
    SayNotInCombat = function() saidBack = saidBack + 1 end,
}, NewFrame("CommunitiesFrame", UIParent))
Check(OpenSocial() == false and saidBack == 1 and hidHost == 0,
    "the social window cannot open (protected in a fight): said in red, the Communities window stays")
canShow = true
Check(OpenSocial() == true and saidBack == 1 and hidHost == 1, "it can: it opens and the Communities window goes")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("raid_tab_in_fight_test: ok")
