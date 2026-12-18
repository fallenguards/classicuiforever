-- Offline test under Lua 5.4 for the Guild tab in the Communities window's foot row (Modules/ClassicUIForever_Windows/CommunitiesTabs.lua) for a
-- player with no guild. The author, 2026-11-30, of a report that the Guild tab "does nothing": "guild tab is SUPPOSED
-- to be dead when not in one ... we incorrectly show it as clickable from communities tab when not in one though".
-- The social window's own Guild tab is grayed and disabled without a guild (Modules/ClassicUIForever_Windows/GuildOpeners.lua KeepTabState), or
-- gone while Communities stands in its place; the Communities window's copy stayed gold and clickable and took the
-- player to the social window's Friends page. The real file is loaded whole; the guild rule is the real one too.
-- Run from the addon root: lua tools/tests/communities_guild_tab_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local function Cut(path, from, to)
    local handle = assert(io.open(ROOT .. path, "r"))
    local source = handle:read("a")
    handle:close()
    local first = source:find(from, 1, true)
    local last = first and source:find(to, first, true)
    assert(first and last, path .. ": the code to test is in the file")
    return source:sub(first, last + #to - 1)
end

---------------------------------------------------------------- frames

local Frame = {}
Frame.__index = Frame
local function NewFrame(name)
    return setmetatable({ name = name, shown = true, enabled = true, width = 338, height = 424, scripts = {} }, Frame)
end
function Frame:GetName() return self.name end
function Frame:IsShown() return self.shown end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:GetWidth() return self.width end
function Frame:GetHeight() return self.height end
function Frame:SetSize(w, h) self.width, self.height = w, h end
function Frame:SetWidth(w) self.width = w end
function Frame:Enable() self.enabled = true end
function Frame:Disable() self.enabled = false end
function Frame:IsEnabled() return self.enabled end
function Frame:SetScript(key, fn) self.scripts[key] = fn end
function Frame:GetFontString()
    self.label = self.label or { SetTextColor = function(label, r, g, b) label.color = { r, g, b } end }
    return self.label
end
-- The engine's own rule: a press of a disabled button does nothing.
function Frame:Click()
    if self.enabled and self.shown and self.scripts.OnClick then self.scripts.OnClick(self) end
end
function Frame:GetDisplayMode() return 1 end

---------------------------------------------------------------- the guild rule (Modules/ClassicUIForever_Windows/GuildOpeners.lua)

local inGuild, button, swapOff = true, false, false
local ns = { db = setmetatable({}, { __index = function(_, key)
    if key == "communitiesButton" then return button end
    if key == "communitiesNoGuildTab" then return not swapOff end
    return nil
end }) }
local S = {}
ns.social = S
assert(load("local ns, S = ...\n" .. Cut("/Modules/ClassicUIForever_Windows/GuildOpeners.lua", "local function InGuild()", "S.GuildTabSwapped = Swapped"),
    "@Modules/ClassicUIForever_Windows/GuildOpeners.lua", "t", setmetatable({ IsInGuild = function() return inGuild end }, { __index = _G })))(ns, S)
Check(S.NoGuild() == false and S.GuildTabSwapped() == false, "in a guild: the Guild tab is a working one")
inGuild = false
Check(S.NoGuild() == true and S.GuildTabSwapped() == false, "no guild: dead, and in its own place while Communities is a tab")
button = true
Check(S.GuildTabSwapped() == true, "no guild with Communities as a button: Communities stands in the Guild tab's place")
swapOff = true
Check(S.GuildTabSwapped() == false, "unless that is turned off: the grayed Guild tab stays")
inGuild, button, swapOff = true, false, false
ns.DevNoGuild = true
Check(S.NoGuild() == true, "the dev addon's no-guild view answers as a player with none")
ns.DevNoGuild = nil

---------------------------------------------------------------- the foot row (Modules/ClassicUIForever_Windows/CommunitiesTabs.lua)

local opened, rosters, laidRows, attached = 0, 0, {}, nil
local inFight, gateAsks = false, 0
S.PadPressed = function() gateAsks = gateAsks + 1 end
local tabsByName = {}
local social, host = NewFrame("FriendsFrame"), NewFrame("CommunitiesFrame")
S.NewTab = function(_, name) return NewFrame(name) end
S.ClientTab = function() return NewFrame("FriendsFrameTab3") end
S.WhoTabHidden = function() return false end
S.StandInMacro = function() return "/click x" end
S.LayTabRow = function(_, order)
    local names = {}
    for i, tab in ipairs(order) do
        names[i] = tab:GetName()
        tabsByName[tab:GetName()] = tab
    end
    laidRows[#laidRows + 1] = table.concat(names, " ")
end
-- The real guard round a lay (a row the game refuses is owed, not an error).
assert(load("local S = ...\n" .. Cut("/Modules/ClassicUIForever_Windows/SocialWindow.lua", "local FAMILY_REFUSAL", "    error(err, 0)\nend"),
    "@Modules/ClassicUIForever_Windows/SocialWindow.lua"))(S)
ns.SetTabLift = function() end
ns.FitBottomTab = function(tab) tab.fitted = (tab.fitted or 0) + 1 end
ns.SetShownIf = function(frame, shown)
    if frame.shown == (shown and true or false) then return false end
    frame.shown = shown and true or false
    return true
end
ns.SetTwoPointsIf, ns.SetPointIf = function() end, function() end
ns.MapPad = function() end
ns.PadFights = function() return false end
ns.panels = { Dressing = function() return true end }
ns.Sched = { Attach = function(_, job) attached = job.fn end, OnMove = function() end }
ns.ShowPanel = function() opened = opened + 1 return true end
ns.HidePanel = function() end
ns.SayNotInCombat = function() end
ns.OpenGuildRoster = function() rosters = rosters + 1 end
ns.OpenWhoList = function() end
local env = setmetatable({
    FriendsFrame = social, FriendsFrameTab1 = NewFrame("FriendsFrameTab1"),
    COMMUNITIES_FRAME_DISPLAY_MODES = { MINIMIZED = 2 },
    PanelTemplates_DeselectTab = function(tab) tab.enabled = true end,
    PanelTemplates_SelectTab = function(tab) tab.enabled = false end,
    InCombatLockdown = function() return inFight end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}, { __index = _G })
rawset(env, "_G", env)
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/CommunitiesTabs.lua", "t", env))("ClassicUIForever", ns)

local function Gray(tab) return tab.label and tab.label.color and tab.label.color[1] == 0.5 end
local function Row() return laidRows[#laidRows] end

ns.CommunitiesFootTabs(host)
local guild = assert(tabsByName.ClassicUIForeverCommunitiesGuildTab, "in a guild the row the file laid holds a Guild tab")
Check(guild:IsShown() and guild:IsEnabled() and not Gray(guild), "in a guild: a working Guild tab in the row, enabled, not grayed")
guild:Click()
Check(opened == 1 and rosters == 1, "its click goes to the social window's roster")

inGuild = false
attached()
Check(guild:IsShown() and not guild:IsEnabled() and Gray(guild), "no guild: the Guild tab is grayed and disabled, as the social window's")
guild:Click()
Check(opened == 1 and rosters == 1, "and its click does nothing: no trip to the social window's Friends page")
guild.scripts.OnClick(guild)
Check(opened == 1 and rosters == 1, "even run by hand, its click opens nothing")

button = true
attached()
Check(not guild:IsShown() and Row():find("ClassicUIForeverCommunitiesGuildTab", 1, true) == nil,
    "no guild with Communities as a button: no Guild tab in the row, as in the social window's")
swapOff = true
attached()
Check(guild:IsShown() and not guild:IsEnabled() and Gray(guild), "with that swap turned off: the grayed Guild tab is back")

inGuild, button, swapOff = true, false, false
attached()
Check(guild:IsShown() and guild:IsEnabled() and not Gray(guild) and (guild.fitted or 0) >= 1,
    "a guild joined: the tab works again, its gold label back")
guild:Click()
Check(opened == 2 and rosters == 2, "and its click opens the roster")

---------------------------------------------------------------- the row in a fight: the pads' covers asked again

-- The author, 2026-12-06: the Raid tab dead from the Communities window in a fight, then "inconsistently clickable".
-- His record: the social window's pad stood right on the tab's spot under a cover, which is decided once as this
-- window shows (before its row stands there) and was never asked again. With the gate asked again every quarter
-- second while this window is up in a fight (the dev addon's switch) the press reached the raid page.
gateAsks = 0
attached()
Check(gateAsks == 0, "out of a fight the row's keeping asks the pads' gate nothing")
inFight = true
attached()
attached()
Check(gateAsks == 2, "in a fight each keeping of the row asks the pads' gate again: " .. gateAsks)
host.shown = false
attached()
Check(gateAsks == 2, "the window away: not asked")
host.shown = true
local keptGate = S.PadPressed
S.PadPressed = nil
Check(pcall(attached), "a social window without the gate (its file not loaded): nothing breaks")
S.PadPressed = keptGate
inFight = false

---------------------------------------------------------------- a lay the game refuses is owed

-- The window on the screen (a drag's place): the game refuses the row. No error, and the next pass lays it.
do
    local realLay, refuse = S.LayTabRow, true
    S.LayTabRow = function(...)
        if refuse then error("CommunitiesTabs.lua:1: Action[SetPoint] failed because[SetPoint would result in anchor family connection]", 0) end
        return realLay(...)
    end
    -- A wider window: the row has to be laid again.
    host.width = host.width + 2
    local before = #laidRows
    Check(pcall(attached) and #laidRows == before, "a refused lay of this row raises no error")
    refuse = false
    attached()
    Check(#laidRows == before + 1, "and the row is laid at its next pass, though nothing else changed")
    attached()
    Check(#laidRows == before + 1, "once laid it is not laid again")
    S.LayTabRow = realLay
    host.width = host.width - 2
end

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("communities_guild_tab_test: ok")
