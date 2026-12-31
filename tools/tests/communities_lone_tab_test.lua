-- Offline test under Lua 5.4 for the social window's Communities tab with the guild roster off (#288): the real
-- Modules/ClassicUIForever_Windows/GuildOpeners.lua. The Communities window's own row shows the tab whenever that window
-- is dressed; the social window's row had it only while the guild roster was on, so it came and went between the two.
-- Run from the addon root (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Windows/GuildOpeners.lua", "r"))
local source = handle:read("a"):gsub("\r\n", "\n")
handle:close()
local function Cut(first, last)
    local from = source:find(first, 1, true)
    local _, to = source:find(last, from or 1, true)
    return from and to and source:sub(from, to)
end
local build = Cut("local function BuildCommunitiesTab(host)", "local function LoneWhenCalm() ns.WhenCalm(\"communities.lone\", LoneTab) end\n")
local restore = Cut("local function Restore()", "\nend\n")
Check(build ~= nil, "the tab's builder and the roster-off rule are in the file")
Check(restore ~= nil, "the roster's restore is in the file")
if not (build and restore) then os.exit(1) end

local function Frame(shown)
    local f = { shown = shown }
    function f:IsShown() return self.shown end
    function f:Hide() self.shown = false end
    function f:Show() self.shown = true end
    function f:SetScript(_, fn) self.click = fn end
    return f
end

local placed, dressed, made, calm = 0, true, 0, 0
local social = Frame(true)
local env
env = setmetatable({
    G = { active = false },
    S = {
        PlaceTabs = function() placed = placed + 1 end,
        NewTab = function(host, name)
            made = made + 1
            local t = Frame(true)
            t.host, t.name = host, name
            return t
        end,
        UseOpener = function() end,
    },
    ns = {
        db = {},
        panels = { Dressing = function(key) return key == "panelCommunities" and dressed end },
        SetShownIf = function(f, on)
            on = on and true or false
            if f.shown == on then return false end
            f.shown = on
            return true
        end,
        WhenCalm = function(_, fn) calm = calm + 1 fn() end,
        UpdateGuildBinding = function() end,
    },
    C_Club = {},
    FriendsFrame = social,
    HideGuild = function() end,
    OpenCommunities = function() end,
    PanelTemplates_DeselectTab = function() end,
    tab = Frame(true),
}, { __index = _G })
local LoneTab, LoneWhenCalm, Restore = assert(load(build .. restore .. "\nreturn LoneTab, LoneWhenCalm, Restore", "lone", "t", env))()

-- The social window opens with the roster off.
LoneWhenCalm()
local tab = env.communitiesTab
Check(calm == 1 and tab ~= nil and tab.host == social and tab.name == "ClassicUIForeverCommunitiesTab",
    "roster off: the social window gets its Communities tab as it opens")
Check(tab ~= nil and tab.shown and tab.click == env.OpenCommunities, "it shows, and a click opens the Communities window")
Check(placed == 1, "the row is laid once for it")
LoneTab()
LoneTab()
Check(placed == 1 and made == 1, "opened again: no second tab, no second lay")

-- The Communities window left to the game: its own row is not ours, so the social row has no tab either.
dressed = false
LoneTab()
Check(not tab.shown and placed == 2, "the Communities window not dressed: the tab leaves the row")
dressed = true
LoneTab()
Check(tab.shown and placed == 3, "dressed again: the tab is back")

-- The roster on: its own rule has the tab (the button choice, no guild), this one keeps out.
env.G.active = true
tab.shown = false
LoneTab()
Check(not tab.shown and placed == 3, "roster on: left to the roster's own rule")

-- The roster turned off in the options: the tab stays, where it used to be hidden with the Guild tab.
tab.shown = true
Restore()
Check(env.G.active == false and env.tab.shown == false, "roster turned off: the Guild tab goes")
Check(tab.shown, "and the Communities tab stays on the row")
dressed = false
env.G.active = true
Restore()
Check(not tab.shown, "turned off with the Communities window not dressed: no tab")

-- No club system on this client: never built.
env.communitiesTab, env.C_Club, dressed, env.G.active = nil, nil, true, false
LoneTab()
Check(env.communitiesTab == nil, "a client without communities: no tab")
Check(source:find('ns.HookScriptOnce(FriendsFrame, "OnShow", LoneWhenCalm, "loneCommunities")', 1, true) ~= nil,
    "asked each time the social window opens")
os.exit(failed == 0 and 0 or 1)
