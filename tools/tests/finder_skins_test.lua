-- Offline test under Lua 5.4 for the group finder and other authors' finder addons (Modules/ClassicUIForever_Windows/
-- GroupFinder.lua): LFG - How It Should Be 1.9.7 turns our Group finder off as it first loads (2026-12-06). With our
-- classic skin for it enabled the finder stays on (its row grayed, any change refused, any off put back at login);
-- without, the player is told who did it and which skin to get. Each login names a skin missing for an addon in use.
-- Run from the addon root: lua tools/tests/finder_skins_test.lua (CI runs every tools/tests/*_test.lua).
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

local printed, timers, loaded = {}, {}, {}
local claim, hold, onLogin
local game = {
    C_AddOns = { IsAddOnLoaded = function(name) return loaded[name] == true end },
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}
game._G = game
local ns = setmetatable({
    -- Each line its key with room for the two names it is given.
    L = setmetatable({}, { __index = function(_, k) return k .. " %s %s" end }),
    db = {},
    social = setmetatable({}, { __index = function() return Noop end }),
    Sched = setmetatable({}, { __index = function() return Noop end }),
    RegisterModule = Noop,
    Print = function(msg) printed[#printed + 1] = msg end,
    ChatLink = function(target, label) return "[" .. target .. "|" .. label .. "]" end,
    OnAddonSwitch = function(fn) claim = fn end,
    HoldToggle = function(key, fn) if key == "groupFinder" then hold = fn end end,
    EventFrame = function(events, fn)
        if events == "PLAYER_LOGIN" then onLogin = fn end
        return { UnregisterAllEvents = Noop }
    end,
}, { __index = function() return Noop end })
ns.ModuleSetting = function(key) return ns.db[key] end

local env = setmetatable({}, { __index = function(_, k)
    if game[k] ~= nil then return game[k] end
    if k == "unpack" then return table.unpack end
    return _G[k]
end })
local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Windows/GroupFinder.lua", "r"))
local source = handle:read("a")
handle:close()
assert(load(source, "GroupFinder", "t", env))(nil, ns)
assert(claim and hold and onLogin and ns.FinderSkinPage and ns.FinderHeldBySkin, "the claim, the hold, the login line")

local HOST, SKIN = "LFG - How It Should Be", "ClassicUIForever_LFGHowItShouldBe"
local function Login(switches)
    printed, timers = {}, {}
    claim(switches or {})
    onLogin({ UnregisterAllEvents = Noop })
    for _, fn in ipairs(timers) do fn() end
end
local function Said(key)
    for _, line in ipairs(printed) do
        if line:find(key, 1, true) then return line end
    end
end

------------------------------------------------------------------ its skin enabled

loaded[HOST], loaded[SKIN] = true, true
Check(ns.FinderHeldBySkin() == true, "its skin enabled: the finder held, its row grayed")
Check(hold(false) == "OPT_groupFinder_HELD %s %s" and hold(true) == nil, "turning it off is refused with the reason; on is fine")

ns.db = { groupFinder = true }
local switch = { key = "groupFinder", on = false, by = HOST, held = true }
Login({ switch })
Check(switch.told and ns.db.groupFinder == true and Said("SWITCH_FINDER_KEPT"), "its switch refused: said it stays on")

-- Switched before this version watched: its own account flag tells; put back once.
ns.db = { groupFinder = false }
game.LFGEnhancedAccountDB = { classicWindowDefaultSet = true }
Login()
Check(ns.db.groupFinder == true and Said("SWITCH_FINDER_BACK"), "its earlier switch found by its flag: put back, said")
Check(ns.db.finderSwitchSeen == true, "and noted, so it is said once")

-- Off by any other road (a write to our saved settings): on again while the skin is enabled.
ns.db.groupFinder = false
Login()
Check(ns.db.groupFinder == true and not Said("SWITCH_FINDER"), "any other off: back on, quietly")
Check(not Said("SKIN_DETECTED"), "its skin enabled: no line asking to install it")

------------------------------------------------------------------ no skin

loaded[SKIN] = nil
Check(ns.FinderHeldBySkin() == false and hold(false) == nil, "no skin: the finder is the player's to turn off")
-- Its switch went through (nothing held it): the finder off.
ns.db = { groupFinder = false }
Login({ { key = "groupFinder", on = false, by = HOST } })
local line = Said("SWITCH_FINDER_OFF")
Check(ns.db.groupFinder == false and line and line:find("skin:lfghsb", 1, true), "no skin: told who did it, the skin linked")
Check(not Said("SKIN_DETECTED"), "said once: no second line naming the same skin")

-- A later login, the finder on again: the skin named on its own line.
ns.db = { groupFinder = true, finderSwitchSeen = true }
Login()
local detected = Said("SKIN_DETECTED")
Check(detected and detected:find("skin:lfghsb", 1, true), "an addon in use without its skin: named each login")
ns.db.addonMessages = false
Login()
Check(not Said("SKIN_DETECTED"), "Addon messages off: hushed")
ns.db.addonMessages, ns.db.groupFinder = nil, false
Login()
Check(not Said("SKIN_DETECTED"), "our finder off by the player: no skin offered")

local name, url = ns.FinderSkinPage("lfgf")
Check(name == "ClassicUI Forever: LFG Forever Classic Skin" and url:find("classicui%-forever%-lfg%-forever%-classic%-skin"),
    "LFG Forever's skin: its page")
name, url = ns.FinderSkinPage("lfghsb")
Check(name == "ClassicUI Forever: LFG - How It Should Be Classic Skin" and url == "https://www.curseforge.com/projects/1857579",
    "LFG - How It Should Be's skin: its page by project id")

if failed > 0 then
    print("finder_skins_test: " .. failed .. " failed")
    os.exit(1)
end
print("finder_skins_test: ok")
