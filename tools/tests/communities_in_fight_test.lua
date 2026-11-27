-- Offline test under Lua 5.4 for the Communities tab and button in a fight (Social/GuildOpeners.lua OpenCommunities).
-- The client's toggle opens no window for an addon in a fight, so the tab only said "not in combat" (the author,
-- 2026-11-27: "we dont let ppl open communities ... in combat. that is a big problem"). The Communities window is not
-- a protected one: in a fight it is shown outside the panel list (ns.ShowPanel), the social window put away first.
-- Run from the addon root: lua tools/tests/communities_in_fight_test.lua (CI runs every tools/tests/*_test.lua).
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
    local at = first and source:find(to, first, true)
    local last = at and source:find("\nend", at, true)
    assert(first and last, path .. ": the code to test is in the file")
    return source:sub(first, last + 3)
end

local fight, protected, clubs, online, socialStays = false, false, true, true, false
local log = {}
local function Did(what) log[#log + 1] = what end
local function Saw(what)
    for _, line in ipairs(log) do
        if line == what then return true end
    end
    return false
end

local function Window(name)
    local f = { shown = false }
    function f:IsShown() return self.shown end
    function f:IsProtected() return protected end
    f.name = name
    return f
end
local communities, social = Window("communities"), Window("social")
local panel = { IsShown = function() return false end }
local G = { panel = panel, clientToggleGuild = function() Did("the client's toggle") communities.shown = true end }
local ns = {
    SayNotInCombat = function() Did("said not in combat") end,
    HidePanel = function(frame)
        if frame.name == "social" and socialStays then return false end
        Did("hid " .. frame.name)
        frame.shown = false
        return true
    end,
    ShowPanel = function(frame)
        Did("shown outside the panel list: " .. frame.name)
        frame.shown = true
        return true
    end,
}
local env = setmetatable({
    ns = ns, G = G,
    InCombatLockdown = function() return fight end,
    PlaySound = function() end, SOUNDKIT = {},
    CommunitiesFrame = communities, FriendsFrame = social,
    C_Club = { IsEnabled = function() return clubs end, IsRestricted = function() return 0 end },
    Enum = { ClubRestrictionReason = { None = 0 } },
    BNConnected = function() return online end,
}, { __index = _G })
rawset(env, "_G", env)
local S = { OverSocial = function(frame, on) Did((on and "stands over the social window: " or "not over it: ") .. frame.name) end }
local Open = assert(load("local ns, G, S, DropGhost, HideGuild = ...\n" .. Cut("/Social/GuildOpeners.lua",
    "local function ClubsOpen()", "local function OpenCommunities()") .. "\nreturn OpenCommunities",
    "@Social/GuildOpeners.lua", "t", env))(ns, G, S, function() end, function() end)
function communities:Raise() Did("raised") end

local function Run(setup)
    log = {}
    communities.shown, social.shown = false, true
    fight, protected, clubs, online, socialStays = false, false, true, true, false
    setup()
    Open()
end

Run(function() fight = true end)
Check(Saw("shown outside the panel list: communities") and communities.shown, "in a fight: the Communities window opens")
Check(Saw("hid social") and not social.shown, "and the social window is put away first")
Check(not Saw("said not in combat") and not Saw("the client's toggle"),
    "with no red line and without the client's toggle, which opens nothing for an addon then")

-- The social window is a protected one in a fight (its fight pads on it): it cannot be put away.
Run(function() fight, socialStays = true, true end)
Check(social.shown and communities.shown and Saw("stands over the social window: communities") and Saw("raised"),
    "in a fight with the social window protected: the Communities window opens over it, in its place")
Check(log[1] == "stands over the social window: communities", "pinned before it shows, so nothing lays it elsewhere first")

Run(function() fight = false end)
Check(Saw("the client's toggle") and not Saw("shown outside the panel list: communities"),
    "out of a fight: the client's own toggle opens it, as before")

Run(function() fight, protected = true, true end)
Check(Saw("said not in combat") and not communities.shown and social.shown,
    "in a fight with the window protected: it waits, said in red, and the social window stays")

Run(function() fight, clubs = true, false end)
Check(Saw("said not in combat") and not communities.shown, "in a fight with communities off for the account: it waits")
Run(function() fight, online = true, false end)
Check(Saw("said not in combat") and not communities.shown, "in a fight with no Battle.net: it waits")

Run(function() fight = true communities.shown = true end)
Check(#log == 0 or not Saw("shown outside the panel list: communities"), "already up in a fight: nothing more is opened")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("communities_in_fight_test: ok")
