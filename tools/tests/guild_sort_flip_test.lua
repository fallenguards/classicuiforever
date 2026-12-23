-- Offline test under Lua 5.4: the guild roster's sort stays through the page flip (Player Status, Guild Status), as Era's.
-- Runs the real data file (GuildData.lua), the shared S.ToggleSort and the flip button's own click from GuildRoster.lua.
-- Run from the addon root: lua tools/tests/guild_sort_flip_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local DIR = "Modules/ClassicUIForever_Windows/"
local function Read(name)
    local handle = assert(io.open(ROOT .. "/" .. DIR .. name, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end
local function Cut(text, from, upto)
    local a = assert(text:find(from, 1, true), from)
    local b = assert(text:find(upto, a, true), upto)
    return text:sub(a, b + #upto - 1)
end

-- name, rank, rank index, level, class, zone: by name Amy Bob Cat, by rank Cat Amy Bob, by level Bob Cat Amy.
local MEMBERS = {
    { "Amy", "Officer", 1, 60, "Mage", "Tanaris" },
    { "Bob", "Member", 2, 10, "Rogue", "Durotar" },
    { "Cat", "Leader", 0, 30, "Druid", "Ashenvale" },
}
local ns = { IsSecret = function() return false end, Safe = function(v, d) if v == nil then return d end return v end }
local env = setmetatable({
    IsInGuild = function() return true end,
    InCombatLockdown = function() return false end,
    GetNumGuildMembers = function() return #MEMBERS, #MEMBERS end,
    GetGuildRosterInfo = function(i)
        local m = MEMBERS[i]
        return m[1], m[2], m[3], m[4], m[5], m[6], "", "", true, 0, m[5]:upper()
    end,
}, { __index = _G })
assert(load(Read("GuildData.lua"), "@GuildData.lua", "t", env))("ClassicUIForever_Windows", ns)
local G = ns.guild

local S = {}
assert(load(Cut(Read("SocialWindow.lua"), "function S.ToggleSort(sort, key)", "\nend\n"), "@SocialWindow.lua", "t", { S = S }))()

-- The page flip as the button runs it; its refresh is the roster's own collect and sort.
local source = Read("GuildRoster.lua")
local button = { SetScript = function(self, _, fn) self.click = fn end }
local flip = setmetatable({
    panel = { status = button }, G = G, statusView = false,
    STATUS_COLUMNS = { { key = "name" }, { key = "rank" }, { key = "note" }, { key = "lastOnline" } },
    COLUMNS = { { key = "name" }, { key = "zone" }, { key = "level" }, { key = "class" } },
    PlaySound = function() end, SOUNDKIT = {}, ApplyView = function() end,
    Refresh = function() G.CollectRoster() G.SortRoster() end,
    GameTooltip = { IsOwned = function() return false end },
}, { __index = _G })
assert(load(Cut(source, '    panel.status:SetScript("OnClick"', "\n    end)\n"), "@GuildRoster.lua", "t", flip))()

local function Order()
    local names = {}
    for i, entry in ipairs(G.roster) do names[i] = entry.name end
    return table.concat(names, " ")
end
local function Sort(key) S.ToggleSort(G.sort, key) flip.Refresh() end

flip.Refresh()
Check(Order() == "Amy Bob Cat", "opens by name: " .. Order())
button:click()
Check(flip.statusView == true and Order() == "Amy Bob Cat", "a flip alone changes no order")
Sort("rank")
Check(Order() == "Cat Amy Bob", "Guild Status page by rank: " .. Order())
button:click()
Check(flip.statusView == false and Order() == "Cat Amy Bob", "flipped to the page with no rank column, still by rank: " .. Order())
button:click()
Check(G.sort.field == "rank" and Order() == "Cat Amy Bob", "flipped back, still by rank: " .. Order())
Sort("rank")
button:click()
button:click()
Check(G.sort.reverse == true and Order() == "Bob Amy Cat", "a turned order stays turned: " .. Order())
button:click()
Sort("level")
button:click()
Check(Order() == "Bob Cat Amy", "Player Status page by level, flipped, still by level: " .. Order())
Sort("name")
Check(Order() == "Amy Bob Cat", "a click on Name still sorts by name: " .. Order())

if failed > 0 then print(failed .. " failed") os.exit(1) end
print("guild_sort_flip_test: all passed")
