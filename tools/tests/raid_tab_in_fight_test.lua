-- Offline test under Lua 5.4 for the social window's Raid and Friends tabs in a fight (Social/FightTabs.lua, the row's
-- spots in Social/SocialWindow.lua, Escape's press in UI/Escape.lua, Social/CommunitiesTabs.lua OpenSocial). The author,
-- 2026-11-27: "we dont let ppl open ... raid tab in combat. that is a big problem"; a raid leader works the raid page
-- in fights. The raid page is protected, so a tab needs a secure pad that lives through the fight: for a player in a
-- raid each tab's pad rides the window for the fight (it shows and hides with it), and the window, protected with them
-- on it, is shown and hidden by the key's press and by Escape in secure code.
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
-- A snippet's text: the long string given to a local of that name.
local function Snippet(path, name)
    local body = Source(path):match("local " .. name .. " = %[%[(.-)%]%]")
    assert(body, path .. ": the snippet " .. name .. " is in the file")
    return body
end

---------------------------------------------------------------- frames

local Frame = {}
Frame.__index = Frame
local function NewFrame(name, parent)
    return setmetatable({ name = name, parent = parent, shown = true, points = {}, attributes = {}, scripts = {},
        width = 0, height = 0, level = 1, enabled = true }, Frame)
end
function Frame:GetName() return self.name end
function Frame:GetParent() return self.parent end
function Frame:SetParent(parent) self.parent = parent end
function Frame:IsShown() return self.shown end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:GetNumPoints() return #self.points end
function Frame:ClearAllPoints() self.points = {} end
function Frame:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Frame:SetSize(w, h) self.width, self.height = w, h end
function Frame:GetWidth() return self.width end
function Frame:GetHeight() return self.height end
function Frame:GetFrameLevel() return self.level end
function Frame:SetFrameLevel(level) self.level = level end
function Frame:SetFrameStrata(strata) self.strata = strata end
function Frame:GetHitRectInsets() return 3, 3, 0, 4 end
function Frame:SetHitRectInsets(...) self.insets = { ... } end
function Frame:RegisterForClicks() end
function Frame:SetAttribute(key, value) self.attributes[key] = value end
function Frame:GetAttribute(key) return self.attributes[key] end
function Frame:SetScript(key, fn) self.scripts[key] = fn end
function Frame:SetFrameRef(label, frame) self.attributes["frameref-" .. label] = frame end
local windowHide
function Frame:HookScript(key, fn)
    if self.name == "FriendsFrame" and key == "OnHide" then windowHide = fn end
end

local fight, inRaid, newSocial = false, true, true
local UIParent = NewFrame("UIParent")
local window = NewFrame("FriendsFrame", UIParent)
window.shown = false
window.points = { { "TOPLEFT", UIParent, "TOPLEFT", 16, -116 } }
local clientFriends, clientRaid = NewFrame("FriendsFrameTab1", window), NewFrame("FriendsFrameTab4", window)
local friendsTab, raidTab = NewFrame("ClassicUIForeverFriendsTab", window), NewFrame("ClassicUIForeverRaidTab", window)
friendsTab.width, friendsTab.height, friendsTab.level = 60, 32, 7
raidTab.width, raidTab.height, raidTab.level = 52, 32, 7

local events, wraps, refs, escTold = {}, {}, {}, nil
local made = {}   -- the pads, in the order made
local spots = { [friendsTab] = { 5, -30 }, [raidTab] = { 180, -30 } }
local pressed = 0
local S = { RowSpot = function(tab)
    local spot = spots[tab]
    if spot then return spot[1], spot[2] end
end, AfterStandIn = function() pressed = pressed + 1 end }
local ns = {
    social = S,
    SocialUIOn = function() return newSocial end,
    NewFrame = function(_, name, parent)
        local pad = NewFrame(name, parent)
        made[#made + 1] = pad
        return pad
    end,
    PadShowsTab = function() end,
    WhenCalm = function(_, fn) fn() end,
    SafeCall = function(fn) fn() end,
    EventFrame = function(event, fn) events[event] = fn end,
    SetPointOnce = function(frame, ...)
        frame:ClearAllPoints()
        frame:SetPoint(...)
    end,
    GameRow = function() return 16, -116 end,
    WindowRowShift = function() return 0, 0 end,
    EscHidesInFight = function(frame) escTold = frame end,
}
local env = setmetatable({
    UIParent = UIParent, FriendsFrame = window, FriendsFrameTab1 = clientFriends, RaidParentFrameTab1 = NewFrame("RaidParentFrameTab1"),
    IsInRaid = function() return inRaid end,
    InCombatLockdown = function() return fight end,
    CreateFrame = function(_, name, parent) return NewFrame(name, parent) end,
    SecureHandlerSetFrameRef = function(frame, label, ref) refs[frame] = { label, ref } end,
    SecureHandlerWrapScript = function(frame, script, _, body) wraps[#wraps + 1] = { frame, script, body } end,
}, { __index = _G })
rawset(env, "_G", env)
assert(loadfile(ROOT .. "/Social/FightTabs.lua", "t", env))("ClassicUIForever", ns)

S.FightPad(friendsTab, clientFriends)
S.FightPad(raidTab, clientRaid)
S.FightPad(raidTab, clientRaid)
local state = S.FightTabsState()
Check(state.pads == 2, "one pad a tab, made once")
local function PadOf(tab)
    for i = 1, state.pads do
        if state[i].tab == tab:GetName() then return i end
    end
end

---------------------------------------------------------------- the fight

local function Start()
    events.PLAYER_REGEN_DISABLED()
    fight = true
    state = S.FightTabsState()
end
local function End()
    fight = false
    events.PLAYER_REGEN_ENABLED()
    state = S.FightTabsState()
end

Check(not state[1].shown and not state[1].onWindow, "out of a fight the pads are off the window: it is a plain one")
Start()
local raid, friends = state[PadOf(raidTab)], state[PadOf(friendsTab)]
Check(state.riding and raid.shown and raid.onWindow and friends.shown and friends.onWindow,
    "in a raid, as a fight starts: each tab's pad is on the window, so it shows and hides with it")
End()
Check(not state.riding and not state[1].shown and not state[1].onWindow and not state[2].onWindow,
    "the fight over: the pads are off the window again")

-- The pads themselves: where, what size, what they press.
local friendsPad, raidPad = made[1], made[2]
Start()
local at = raidPad.points[1]
Check(#raidPad.points == 1 and at[1] == "BOTTOMLEFT" and at[2] == window and at[3] == "BOTTOMLEFT" and at[4] == 180
    and at[5] == -30 and raidPad.width == 52 and raidPad.height == 32, "the Raid pad stands on the Raid tab's place in the row")
Check(raidPad.attributes.macrotext == "/click FriendsFrameTab4", "and presses the game's own Raid tab")
Check(friendsPad.attributes.macrotext == "/click RaidParentFrameTab1\n/click FriendsFrameTab1",
    "the Friends pad hands the raid frame back first, then presses the game's Friends tab")
Check(raidPad.strata == "HIGH" and raidPad.level > raidTab.level, "over the tab")
raidPad.scripts.PostClick(raidPad, "LeftButton", true)
raidPad.scripts.PostClick(raidPad, "LeftButton", false)
Check(pressed == 1, "a press settles our own pages once, on the release")
End()

-- Who gets them: anyone whose tabs are ours.
inRaid = false
Start()
Check(state.riding and state[1].onWindow, "not in a raid, alone: the pads ride all the same")
End()
inRaid, newSocial = true, false
Start()
Check(not state.riding, "the game's own tabs in use (its new social window off): none of ours ride")
End()
newSocial = true
raidTab.shown = false
Start()
Check(not state[PadOf(raidTab)].shown and state[PadOf(friendsTab)].shown, "a tab not in the row gets no pad")
End()
raidTab.shown = true
window.points = {}
Start()
local spot = window.points[1]
Check(spot and spot[1] == "TOPLEFT" and spot[4] == 16 and spot[5] == -116,
    "a window never opened yet gets the row's start, for the secure show to stand it at")
End()

---------------------------------------------------------------- a page over the window

local page = NewFrame("CommunitiesFrame", UIParent)
page.scale, window.scale = 1, 1
function Frame:GetScale() return self.scale or 1 end
function Frame:GetPoint(i)
    local p = self.points[i]
    if p then return p[1], p[2], p[3], p[4], p[5] end
end
local hidden = {}
ns.HidePanel = function(frame)
    hidden[#hidden + 1] = frame
    frame.shown = false
    return true
end
window.points = { { "TOPLEFT", UIParent, "TOPLEFT", 16, -116 } }
window.shown = true
Start()
S.OverSocial(page, true)
page.shown = true
local pin = page.points[1]
Check(#page.points == 1 and pin[1] == "TOPLEFT" and pin[2] == window and pin[3] == "TOPLEFT" and pin[4] == 0 and pin[5] == 0,
    "a page opened from the social window in a fight stands on that window's corner")
Check(ns.FightOverlay(page) == true, "and is out of the row's lay for the fight")
raidPad.scripts.PostClick(raidPad, "LeftButton", false)
Check(hidden[1] == page and not page.shown and not ns.FightOverlay(page),
    "a press of a foot tab's pad puts the page away: the social window's page shows")
S.OverSocial(page, true)
page.shown = true
hidden = {}
window.scripts = window.scripts or {}
Check(type(windowHide) == "function", "the social window's hide is watched")
windowHide()
Check(hidden[1] == page, "the social window shut in the fight: the page goes with it")
S.OverSocial(page, true)
page.shown, window.shown = true, true
hidden = {}
End()
local settled = page.points[1]
Check(settled[2] == UIParent and settled[4] == 16 and settled[5] == -116 and hidden[1] == window,
    "the fight over: the page takes the social window's place on the screen's own anchor and that window goes")
Check(not ns.FightOverlay(page), "and it is the row's again")
S.OverSocial(page, false)
window.shown = false

---------------------------------------------------------------- the key's press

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
Check(h.shown and h.calls[1] == "show true", "the key in a fight, the window protected and shut: shown by the press itself")
Press(TOGGLE, h, false, true, "social")
Check(not h.shown and h.calls[2] == "hide true", "pressed again: hidden by the press itself")
Press(TOGGLE, h, true, true, "social")
Check(#h.calls == 2, "the key's down half does nothing")
Press(TOGGLE, h, false, false, "social")
Check(#h.calls == 2, "out of a fight the press's own Lua does it, as before")
h = Handle(false, false)
Press(TOGGLE, h, false, true, "social")
Check(#h.calls == 0, "a plain window in a fight is Lua's to show, as before")

local key = NewFrame("ForeverClassicUISocialOpen", UIParent)
fight = false
S.SecureToggle(key)
S.SecureToggle(key)
local wrapped = 0
for _, wrap in ipairs(wraps) do
    if wrap[1] == key and wrap[2] == "OnClick" and wrap[3] == TOGGLE then wrapped = wrapped + 1 end
end
Check(wrapped == 1 and refs[key] and refs[key][1] == "social" and refs[key][2] == window,
    "the key's button carries that press, once, with the window's handle")
Check(escTold == window, "and Escape is told the window")

---------------------------------------------------------------- Escape's press

local ESC = Snippet("/UI/Escape.lua", "ESC_PRESS")
h = Handle(true, true)
Press(ESC, h, false, true, "locked")
Check(not h.shown and h.calls[1] == "hide true", "Escape in a fight hides the protected window by the press itself")
h = Handle(false, true)
Press(ESC, h, false, true, "locked")
Check(h.shown and #h.calls == 0, "a plain window is left to our Lua close, as before")
h = Handle(true, true)
Press(ESC, h, false, false, "locked")
Check(h.shown, "out of a fight the press does none of it")

---------------------------------------------------------------- the row's spots

local rowEnv = setmetatable({}, { __index = _G })
local rowS = {}
local Lay = assert(load("local S, ns, RowFit, TAB_GAP, SOCIAL_TAB_Y = ...\n" .. Cut("/Social/SocialWindow.lua",
    "local rowSpot = setmetatable", "function S.LayTabRow(") .. "\nreturn S.LayTabRow", "@Social/SocialWindow.lua", "t", rowEnv))(
    rowS, { FitBottomTab = function() end }, function() return 5, 38 end, -14, 2)
local a, b, c, d = NewFrame("a"), NewFrame("b"), NewFrame("c"), NewFrame("d")
a.width, b.width, c.width, d.width = 60, 50, 44, 70
a.height, b.height, c.height, d.height = 32, 32, 32, 32
c.shown = false
Lay(window, { a, b, c, d })
local ax, ay = rowS.RowSpot(a)
local bx = rowS.RowSpot(b)
local dx, dy = rowS.RowSpot(d)
Check(ax == 5 and ay == -30, "the first tab's spot: the row's start, its bottom a tab's height under the row's top")
Check(bx == 51 and dx == 87 and dy == -30, "each next tab's: past the one before, the hidden one skipped")
Check(rowS.RowSpot(c) == nil, "a tab not laid has none")

---------------------------------------------------------------- back from the Communities window

local said, hidHost, canShow = 0, 0, false
local host = NewFrame("CommunitiesFrame", UIParent)
local OpenSocial = assert(load("local ns, host = ...\n" .. Cut("/Social/CommunitiesTabs.lua", "local function OpenSocial()")
    .. "\nreturn OpenSocial", "@Social/CommunitiesTabs.lua", "t", setmetatable({ FriendsFrame = window }, { __index = _G })))({
    ShowPanel = function() return canShow end,
    HidePanel = function() hidHost = hidHost + 1 end,
    SayNotInCombat = function() said = said + 1 end,
}, host)
Check(OpenSocial() == false and said == 1 and hidHost == 0,
    "the social window cannot open from a tab's click (protected in a fight): said in red, the Communities window stays")
canShow = true
Check(OpenSocial() == true and said == 1 and hidHost == 1, "it can: it opens and the Communities window goes, as before")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("raid_tab_in_fight_test: ok")
