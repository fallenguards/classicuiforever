-- Offline test under Lua 5.4: with the Nameplates module addon not loaded, the core registers no nameplate event. The
-- real Art/GameArt.lua and Units/LastNames.lua load and run their first pass (Last names on) against a stub client
-- that records every event registration; with the module loaded (ns.NP), Last names hears plates again.
-- Run from the addon root: lua tools/tests/plates_off_events_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

-- Anything not named below: callable, indexable, doing nothing.
local Loose = setmetatable({}, {})
getmetatable(Loose).__index = function() return Loose end
getmetatable(Loose).__call = function() return Loose end

local registered
local function Note(event)
    if type(event) == "string" then registered[event] = (registered[event] or 0) + 1 end
end
local function NewFrame()
    local f = {}
    function f.RegisterEvent(_, event) Note(event) end
    function f.RegisterUnitEvent(_, event) Note(event) end
    return setmetatable(f, { __index = function() return function() return Loose end end })
end

local env = setmetatable({
    CreateFrame = function() return NewFrame() end,
    InCombatLockdown = function() return false end,
    GetTime = function() return 0 end,
    hooksecurefunc = function() end,
}, { __index = function(_, key) local v = _G[key] if v ~= nil then return v end return Loose end })

local function Load(withPlates)
    registered = {}
    local modules = {}
    local ns = setmetatable({}, { __index = function() return Loose end })
    ns.db = { hideLastNames = true }
    ns.ready = true
    -- false, not nil: this stub namespace answers every missing name.
    ns.NP = withPlates and { EachPlate = function() return 0 end } or false
    ns.IsSecret = function() return false end
    ns.bronze = setmetatable({ BUNDLED = "Interface\\AddOns\\ClassicUIForever\\media\\" },
        { __index = function() return Loose end })
    function ns.RegisterModule(key, mod) modules[key] = mod end
    function ns.EventFrame(events)
        if type(events) == "table" then for _, e in ipairs(events) do Note(e) end else Note(events) end
        return NewFrame()
    end
    function ns.RegisterEvents(_, events)
        for _, e in ipairs(events or {}) do Note(e) end
    end
    ns.Sched = setmetatable({}, { __index = function() return function() return Loose end end })
    for _, file in ipairs({ "Art/GameArt.lua", "Units/LastNames.lua" }) do
        assert(loadfile(ROOT .. "/" .. file, "t", env))("ClassicUIForever", ns)
    end
    -- Its first pass registers its events, then walks frames the stub never ends: capped once they are in.
    for key, mod in pairs(modules) do
        if key == "hideLastNames" and mod.apply then
            debug.sethook(function() error("capped") end, "", 5000000)
            pcall(mod.apply)
            debug.sethook()
        end
    end
    return registered
end

local function PlateEvents(list)
    local found = {}
    for event in pairs(list) do
        if event:find("^NAME_PLATE_") then found[#found + 1] = event end
    end
    table.sort(found)
    return found
end

local off = PlateEvents(Load(false))
Check(#off == 0, "module not loaded: the core registers no plate event, got " .. table.concat(off, ", "))
local on = PlateEvents(Load(true))
Check(#on > 0, "module loaded: Last names hears plates again")

if failed > 0 then
    print(string.format("plates off events: %d failed", failed))
    os.exit(1)
end
print("plates off events: ok")
