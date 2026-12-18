-- Offline test under Lua 5.4 for the social window's Guild tab when the game refuses the tab row's placement as the
-- tab is built (Modules/ClassicUIForever_Windows/GuildOpeners.lua, SocialWindow.lua). A player's load raised
-- "Action[SetPoint] failed because[SetPoint would result in anchor family connection]: attempted from:
-- ClassicUIForeverFriendsTab:SetPoint" inside the guild roster's setup, and the Guild tab did nothing for the session:
-- the social window stood on the screen (a drag's or a window mover's place), our first tab hangs on UIParent too, and
-- the game joins no two such families. The tab is made once, so a setup stopped there left it without its click.
-- Both real files are loaded whole; the refusal is the game's own words, thrown from the first tab's SetPoint.
-- Run from the addon root: lua tools/tests/guild_tab_refused_row_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

local REFUSAL = "Interface/AddOns/ClassicUIForever/Modules/ClassicUIForever_Windows/SocialWindow.lua:290: Action[SetPoint] failed"
    .. " because[SetPoint would result in anchor family connection]: attempted from: ClassicUIForeverFriendsTab:SetPoint."

local quiet = { __index = function() return function() end end }

---------------------------------------------------------------- frames

-- The social window stands on the screen: the game refuses a tab anchored onto it.
local onScreen = false

local Tab = {}
Tab.__index = Tab
function Tab:IsShown() return self.shown end
function Tab:Show() self.shown = true end
function Tab:Hide() self.shown = false end
function Tab:ClearAllPoints() self.after, self.first = nil, nil end
function Tab:SetPoint(point, rel, _, x)
    if rel == FriendsFrame and onScreen then error(REFUSAL, 0) end
    if point == "LEFT" then self.after = rel end
    if point == "TOPLEFT" then self.first, self.x = true, x end
end
function Tab:SetScript(key, fn) self.scripts[key] = fn end
function Tab:GetScript(key) return self.scripts[key] end
function Tab:HookScript(key, fn)
    local was = self.scripts[key]
    self.scripts[key] = function(...)
        if was then was(...) end
        fn(...)
    end
end
function Tab:SetID(id) self.id = id end
function Tab:GetID() return self.id end
function Tab:SetText() end
function Tab:GetName() return self.name end
function Tab:GetWidth() return 70 end
function Tab:GetHeight() return 32 end
function Tab:EnableMouse() end
function Tab:Enable() self.enabled = true end
function Tab:Disable() self.enabled = false end
function Tab:IsEnabled() return self.enabled end
function Tab:GetFontString()
    self.label = self.label or { GetStringWidth = function() return 30 end, SetTextColor = function() end }
    return self.label
end
-- The engine's own rule: a press of a disabled or hidden button does nothing.
function Tab:Click()
    if self.enabled and self.shown and self.scripts.OnClick then self.scripts.OnClick(self) end
end

local function NewTab(name)
    return setmetatable({ name = name, shown = true, enabled = true, scripts = {} }, Tab)
end

-- A window: its hooks kept, fired as the game fires them.
local function NewWindow()
    local window = { hooks = {}, shown = false }
    function window:GetWidth() return 338 end
    function window:IsShown() return self.shown end
    function window:HookScript(key, fn)
        self.hooks[key] = self.hooks[key] or {}
        table.insert(self.hooks[key], fn)
    end
    function window:Fire(key) for _, fn in ipairs(self.hooks[key] or {}) do fn(self) end end
    function window:Show()
        self.shown = true
        self:Fire("OnShow")
    end
    return window
end

---------------------------------------------------------------- one addon, loaded whole

local function Load(file, ns)
    assert(loadfile(ROOT .. "/" .. file))("ClassicUIForever", ns)
end

-- Forever with the game's new social window on (the player's client): our Friends tab stands first in the row.
local function Fresh()
    for _, name in ipairs({ "ClassicUIForeverFriendsTab", "ClassicUIForeverGuildTab", "ClassicUIForeverRaidTab",
        "ClassicUIForeverCommunitiesTab", "FriendsFrameTab2" }) do
        _G[name] = nil
    end
    onScreen = false
    InCombatLockdown = function() return false end
    IsInGuild = function() return true end
    PlaySound, SOUNDKIT, GetTime = function() end, {}, function() return 0 end
    hooksecurefunc = function() end
    ClearOverrideBindings, SetOverrideBindingClick, GetBindingKey = function() end, function() end, function() end
    UIParent = {}
    CreateFrame = function() return setmetatable({}, quiet) end
    C_Club, GUILD = nil, "Guild"
    C_SocialUI = { IsSystemEnabled = function() return true end }
    SocialUIFrame = {}
    PanelTemplates_SelectTab = function(tab) tab.picked = true end
    PanelTemplates_DeselectTab = function(tab) tab.picked = false end
    PanelTemplates_GetSelectedTab = function() return 1 end
    FriendsFrame = NewWindow()
    FriendsFrameTab1, FriendsFrameTab3, FriendsFrameTab4 = NewTab("FriendsFrameTab1"), NewTab("FriendsFrameTab3"), NewTab("FriendsFrameTab4")
    FriendsFrameTab1.id, FriendsFrameTab3.id, FriendsFrameTab4.id = 1, 2, 3
    FRIEND_TAB_WHO, FRIEND_TAB_RAID, FRIEND_TAB_QUICK_JOIN = nil, 2, 3
    FriendsFrameTab1.shown, FriendsFrameTab3.shown = false, false

    local run = { reported = {}, openers = 0 }
    local ns = setmetatable({}, quiet)
    run.ns = ns
    ns.db = {}
    -- The dev addon's no-guild view is off (a quiet table would answer it with a function).
    ns.DevNoGuild = false
    ns.OnForever = function() return true end
    ns.Sched, ns.panels = setmetatable({}, quiet), setmetatable({}, quiet)
    ns.SetShownIf = function(region, on)
        on = on and true or false
        if region.shown == on then return false end
        region.shown = on
        return true
    end
    ns.NewFrame = function(_, name, _, template)
        if template ~= "PanelTabButtonTemplate" then return setmetatable({}, quiet) end
        local tab = NewTab(name)
        if name then _G[name] = tab end
        return tab
    end
    -- The core's guarded call, as Core/Core.lua has it: the error goes to the player's error handler and stops the job.
    ns.SafeCall = function(fn, ...)
        return xpcall(fn, function(err) run.reported[#run.reported + 1] = tostring(err) end, ...)
    end
    ns.WhenCalm = function(_, fn) return ns.SafeCall(fn) end
    ns.RegisterModule = function(key, def) if key == "guildRoster" then run.module = def end end
    ns.ShowPanel = function(frame)
        frame:Show()
        return true
    end
    local panel = { shown = false, hooks = {} }
    function panel:HookScript(key, fn) if key == "OnShow" then table.insert(self.hooks, fn) end end
    function panel:Show()
        local was = self.shown
        self.shown = true
        if not was then for _, fn in ipairs(self.hooks) do fn(self) end end
    end
    function panel:Hide() self.shown = false end
    function panel:IsShown() return self.shown end
    run.panel = panel
    ns.guild = { GuildTitle = function() return "" end, DropGhost = function() end, Refresh = function() end,
        HideBlizzardPanels = function() end, ShowBlizzardPanels = function() end }
    ns.guild.Build = function() ns.guild.panel = panel end
    Load("Modules/ClassicUIForever_Windows/SocialWindow.lua", ns)
    local S = ns.social
    run.S = S
    S.whoTab = NewTab("ClassicUIForeverWhoTab")
    S.SocialShown = function() return FriendsFrame:IsShown() end
    S.ToggleSocial = function() end
    S.OpenerMacro, S.ArmEscape = function() return "" end, function() end
    S.UseOpener = function(key, on) if key == "guildRoster" and on then run.openers = run.openers + 1 end end
    Load("Modules/ClassicUIForever_Windows/GuildOpeners.lua", ns)
    assert(run.module and run.module.apply, "the guild roster's module is registered by the real file")
    return run
end

local function Refused(list)
    for _, err in ipairs(list) do
        if err:find("anchor family connection", 1, true) then return true end
    end
    return false
end

---------------------------------------------------------------- the report: the row refused as the tab is built

do
    local run = Fresh()
    onScreen = true
    run.module.apply()
    local guild, friends = _G.ClassicUIForeverGuildTab, _G.ClassicUIForeverFriendsTab
    Check(guild ~= nil and friends ~= nil, "the Guild tab and our Friends tab are made")
    Check(#run.reported == 0, "the refused placement raises no error for the player ("
        .. tostring(run.reported[1]) .. ")")
    Check(guild ~= nil and guild:GetScript("OnClick") ~= nil, "the Guild tab has its click though the row was refused")
    Check(run.openers == 1, "the roster's setup went on past the tab: its opener is taken")
    Check(#(FriendsFrame.hooks.OnShow or {}) >= 1, "the window's own hooks are set: its next opening lays the row")
    Check(friends ~= nil and friends.first == nil, "the row is owed: the first tab hangs on nothing yet")

    -- The window opens: the game's manager has it on UIParent again, and the row is taken.
    onScreen = false
    FriendsFrame:Show()
    Check(friends.first == true and guild.after == run.S.whoTab, "at the window's opening the row is laid: Friends, Who, Guild")
    Check(run.panel:IsShown() == false, "the roster is down before the click")
    guild:Click()
    Check(run.panel:IsShown() == true, "a click on the Guild tab brings the roster up")
    Check(#run.reported == 0, "and no error came of any of it")
end

---------------------------------------------------------------- nothing refused: the row laid at once

do
    local run = Fresh()
    run.module.apply()
    local guild, friends = _G.ClassicUIForeverGuildTab, _G.ClassicUIForeverFriendsTab
    Check(friends.first == true and guild.after == run.S.whoTab and #run.reported == 0, "a window on UIParent: the row is laid as the tab is built")
    guild:Click()
    Check(run.panel:IsShown() == true, "and the Guild tab brings the roster up")
end

---------------------------------------------------------------- another error in the row is not hidden

do
    local run = Fresh()
    run.module.apply()
    local S = run.S
    local real = S.LayTabRow
    S.LayTabRow = function() error("SocialWindow.lua:1: attempt to index a nil value (local 'entry')", 0) end
    local ok, err = pcall(S.PlaceTabs)
    Check(ok == false and tostring(err):find("attempt to index", 1, true) ~= nil, "an error of the row's own is thrown on, not taken for a refusal")
    S.LayTabRow = real
    Check(pcall(S.PlaceTabs) == true, "the row lays again once its own code runs")
end

-- Such an error as the tab is built: reported, and the tab still has its click (it is made once).
do
    local run = Fresh()
    local S = run.S
    local real = S.LayTabRow
    S.LayTabRow = function() error("SocialWindow.lua:1: attempt to index a nil value (local 'entry')", 0) end
    run.module.apply()
    S.LayTabRow = real
    local guild = _G.ClassicUIForeverGuildTab
    Check(#run.reported == 1 and not Refused(run.reported), "an error of the row's own at the build is reported once")
    Check(guild ~= nil and guild:GetScript("OnClick") ~= nil, "and the Guild tab still has its click")
    FriendsFrame:Show()
    guild:Click()
    Check(run.panel:IsShown() == true, "which brings the roster up at the window's next opening")
end

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("guild_tab_refused_row_test: ok")
