-- Offline test under Lua 5.4 for the drop downs of the Communities window (#288): the real dress step of PanelAfters.lua.
-- Run from the addon root (CI runs every tools/tests/*_test.lua).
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
    return (source:gsub("\r\n", "\n"))
end
local function Cut(source, from, to)
    local first = assert(source:find(from, 1, true), from)
    return source:sub(first, assert(source:find(to, first, true), to) - 1)
end

local dressed = {}
local ns = {
    SkinDropdown = function(drop) if drop then dressed[drop] = (dressed[drop] or 0) + 1 end end,
    Once = function() return false end,
}
local env = setmetatable({ ns = ns, P = {}, WatchBorder = function() end, PlateTabs = function() end, TintInner = function() end }, { __index = _G })
assert(load(Cut(Source("/UI/Dress.lua"), "function ns.EachKey(", "local function FadeKey("), "dress", "t", env))()
local source = Source("/Modules/ClassicUIForever_Windows/PanelAfters.lua")
local after = assert(load("local A = {}\n" .. Cut(source, "local COMMUNITY_TABS", "-- Side tab plate")
    .. Cut(source, "function A.CommunitiesFrame(frame)", "----------------------------------------------------------- spells window")
    .. "\nreturn A", "after", "t", env))()

local play = { LocaleDropdown = {}, DatacenterDropdown = {} }
local options = { ClubFilterDropdown = {}, ClubSizeDropdown = {}, SortByDropdown = {} }
local frame = { CommunitiesListDropdown = {}, StreamDropdown = {}, GuildPreferredPlaySettingsFrame = play,
    GuildFinderFrame = { OptionsList = options }, CommunityFinderFrame = {} }
after.CommunitiesFrame(frame)
Check(dressed[frame.CommunitiesListDropdown] and dressed[frame.StreamDropdown], "the window's own two drop downs are dressed")
Check(dressed[play.LocaleDropdown] and dressed[play.DatacenterDropdown], "so are the preferred play page's language and region")
Check(dressed[options.ClubFilterDropdown] and dressed[options.ClubSizeDropdown] and dressed[options.SortByDropdown],
    "and the guild finder's three")
-- A client without those pages.
Check(pcall(after.CommunitiesFrame, {}), "a window without those pages raises nothing")
os.exit(failed == 0 and 0 or 1)
