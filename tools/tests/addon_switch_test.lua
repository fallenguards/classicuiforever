-- Offline test under Lua 5.4 for toggles another addon sends through /fcui before login (Options/Options.lua): LFG -
-- How It Should Be 1.9.7 sends "groupFinder off" as it loads, once per account, and says nothing of it
-- (2026-12-06). Before login no player can type: the switch is noted, the module owning the setting claims it, and
-- any other is said at login. A module may hold its setting: the change is refused, from an addon or the player.
-- Run from the addon root: lua tools/tests/addon_switch_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 213

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end
local function Noop() end

local printed, timers, changed = {}, {}, {}
local stack = ""
local game = {
    SlashCmdList = {},
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
    debugstack = function() return stack end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    UNKNOWN = "Unknown",
    StaticPopup_Show = Noop,
}
game._G = game
local ns = setmetatable({
    L = setmetatable({}, { __index = function(_, k) return k end }),
    options = { TITLE = "ClassicUI Forever" },
    db = { groupFinder = true, minimap = true },
    DB_DEFAULTS = { groupFinder = true, minimap = true },
    TOGGLES = { { "groupFinder", "Group finder" }, { "minimap", "Classic minimap" } },
    Print = function(msg) printed[#printed + 1] = msg end,
    ToggleChanged = function(key) changed[#changed + 1] = key end,
    SafeCall = function(fn, ...) return fn(...) end,
    RegisterModule = Noop,
    PACKAGE = false,
}, { __index = function() return Noop end })

local env = setmetatable({}, { __index = function(_, k)
    if game[k] ~= nil then return game[k] end
    return _G[k]
end, __newindex = function(_, k, v) game[k] = v end })
local handle = assert(io.open(ROOT .. "/Options/Options.lua", "r"))
local source = handle:read("a")
handle:close()
assert(load(source, "Options", "t", env))(nil, ns)
local Slash = game.SlashCmdList.FOREVERCLASSICUI
assert(Slash and ns.TellSwitches and ns.OnAddonSwitch and ns.HoldToggle, "the command, the login check and the hooks")

local seen = {}
ns.OnAddonSwitch(function(switches)
    for _, switch in ipairs(switches) do
        seen[#seen + 1] = switch
        if switch.key == "groupFinder" then switch.told = true end
    end
end)
local function Login()
    printed, timers, seen = {}, {}, {}
    ns.TellSwitches()
    for _, fn in ipairs(timers) do fn() end
end
local function Said(key)
    for _, line in ipairs(printed) do
        if line:find(key, 1, true) then return true end
    end
    return false
end

------------------------------------------------------------------ before login: an addon's switch

ns.ready = false
stack = '[string "@Interface/AddOns/ClassicUIForever/Options/Options.lua"]:120: in function <...>\n'
    .. '[string "@Interface/AddOns/LFG - How It Should Be/Browse.lua"]:2534: in function <...>\n'
Slash("groupfinder off")
Check(ns.db.groupFinder == false and #changed == 0 and #printed == 0,
    "before login: the switch kept, nothing applied or printed in its name")
Login()
Check(seen[1] and seen[1].key == "groupFinder" and seen[1].by == "LFG - How It Should Be" and seen[1].on == false,
    "its module is handed the switch, with who sent it")
Check(not Said("SWITCH_OTHER"), "a switch its module claimed is not said again")

stack = '[string "@Interface/AddOns/SomeOtherUI/Core.lua"]:10: in function <...>\n'
Slash("minimap off")
Login()
Check(Said("SWITCH_OTHER"), "a switch no module claims is said")

------------------------------------------------------------------ a held setting

ns.db.groupFinder = true
ns.HoldToggle("groupFinder", function(on) if on == false then return "HELD_REASON" end end)
Slash("groupfinder off")
Check(ns.db.groupFinder == true, "held: an addon's switch before login is refused")
Login()
Check(seen[1] and seen[1].held == true, "and its module hears it was refused")

ns.ready = true
changed, printed = {}, {}
Slash("groupfinder off")
Check(ns.db.groupFinder == true and #changed == 0 and Said("HELD_REASON"), "held: the player's command refused, the reason said")
Slash("minimap off")
Check(ns.db.minimap == false and changed[1] == "minimap", "after login: the player's own command on another setting, applied")

if failed > 0 then
    print("addon_switch_test: " .. failed .. " failed")
    os.exit(1)
end
print("addon_switch_test: ok")
