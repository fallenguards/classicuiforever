-- Offline test under Lua 5.4: the Gamepad module addon's engine settings (Modules/ClassicUIForever_Gamepad/PadBind.lua,
-- the whole file loaded against stand-ins, with the core's Core/Modules.lua and Core/Settings.lua). Each setting the
-- layer writes keeps the player's value with the Gamepad module as its owner (ns.NoteCVarOwner), so the core gives it
-- back with the module gone; the layer turned off gives each back only once it reads back, a refused one kept.
-- Run from the addon root: lua tools/tests/gamepad_module_off_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

-- Anything the files ask for at load: a callable table that answers itself, so their setup runs to the end.
local function Anything()
    return setmetatable({}, { __index = function(t, k) local v = Anything() rawset(t, k, v) return v end,
        __call = function() return nil end })
end
local live, refuse = { SoftTargetInteract = "0" }, false
local toggles = {}
local ns = setmetatable({
    L = setmetatable({}, { __index = function(_, k) return k end }),
    db = { padClassic = true, padInteract = true },
    modules = {},
    OnToggle = function(fn) toggles[#toggles + 1] = fn end,
    WhenCalm = function(_, fn) fn() end,
    GetCVar = function(name) return live[name] end,
    WriteCVar = function(name, value) if not refuse then live[name] = tostring(value) end return true end,
    GamepadUI = function() return false end,
    handingBack = false,
}, { __index = function(t, k) local v = Anything() rawset(t, k, v) return v end })
local env = setmetatable({
    InCombatLockdown = function() return false end,
    C_CVar = {
        GetCVar = function(name) return live[name] end,
        SetCVar = function(name, value) if not refuse then live[name] = tostring(value) end end,
    },
}, { __index = function(_, k)
    local v = _G[k]
    if v ~= nil then return v end
    return Anything()
end })
assert(loadfile(ROOT .. "/Core/Settings.lua", "t", env))("ClassicUIForever", ns)
ns.GetCVar = function(name) return live[name] end
assert(loadfile(ROOT .. "/Core/Modules.lua", "t", env))("ClassicUIForever", ns)
local ok, err = pcall(assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Gamepad/PadBind.lua", "t", env)),
    "ClassicUIForever_Gamepad", ns)
Check(ok, "the Gamepad module's file loads (" .. tostring(err) .. ")")
local function Toggle(key) for _, fn in ipairs(toggles) do fn(key) end end

-- A pick on the Gamepad tab with the layer on: written, the player's value kept with its owner.
Toggle("padInteract")
Check(live.SoftTargetInteract == "1", "the layer writes soft target interact")
Check(ns.db.cvarWas and ns.db.cvarWas.SoftTargetInteract == "0", "the player's value is kept")
local owned = ns.db.cvarOwner and ns.db.cvarOwner.SoftTargetInteract
Check(owned and owned.owner == "Gamepad" and owned.ours == "1", "with the Gamepad module as its owner and ours")
Check(ns.ModuleOwnsCVar("SoftTargetInteract"), "so the whole addon's generic hand-back leaves it to the module's path")

-- The layer turned off while the game refuses the write: nothing is lost.
ns.db.padClassic = false
refuse = true
Toggle("padClassic")
Check(live.SoftTargetInteract == "1" and ns.db.cvarWas.SoftTargetInteract == "0"
    and ns.db.cvarOwner.SoftTargetInteract.owner == "Gamepad", "a refused give-back keeps the player's value and its owner")
refuse = false
Toggle("padClassic")
Check(live.SoftTargetInteract == "0", "given back once the game takes it")
Check(ns.db.cvarWas.SoftTargetInteract == nil and ns.db.cvarOwner.SoftTargetInteract == nil, "and let go only then")

-- The layer on again, then the player (or another addon) sets it: turning the layer off leaves the newer value.
ns.db.padClassic = true
Toggle("padInteract")
Check(live.SoftTargetInteract == "1", "the layer writes it again")
live.SoftTargetInteract = "2"
ns.db.padClassic = false
Toggle("padClassic")
Check(live.SoftTargetInteract == "2", "a newer value stands when the layer goes off")
Check(ns.db.cvarWas.SoftTargetInteract == nil and ns.db.cvarOwner.SoftTargetInteract == nil, "and our copy is let go")

if failed > 0 then
    print(string.format("gamepad module off: %d failed", failed))
    os.exit(1)
end
print("gamepad module off: ok")
