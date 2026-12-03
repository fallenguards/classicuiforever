-- Offline test under Lua 5.4: turning the Gamepad module addon off gives back the engine settings its layer wrote. The
-- whole module file (Modules/ClassicUIForever_Gamepad/PadBind.lua) loads against stand-ins and registers its hand-back
-- with the core (ns.OnModuleHandBack); run as Core/Modules.lua's ns.ModuleHandBack would, it writes each saved value
-- back and lets it go. Also that the core runs a module's registered hand-back with the rows' restores.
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

-- Anything the file asks for at load: a callable table that answers itself, so its setup runs to the end.
local function Anything()
    return setmetatable({}, { __index = function(t, k) local v = Anything() rawset(t, k, v) return v end,
        __call = function() return nil end })
end
local handBacks, writes = {}, {}
local ns = setmetatable({
    L = setmetatable({}, { __index = function(_, k) return k end }),
    db = { cvarWas = {} },
    OnModuleHandBack = function(id, fn) handBacks[#handBacks + 1] = { id = id, fn = fn } end,
    WriteCVar = function(name, value) writes[name] = value return true end,
    SetCVar = function(name, value) writes[name] = value return true end,
}, { __index = function(t, k) local v = Anything() rawset(t, k, v) return v end })
local env = setmetatable({}, { __index = function(_, k)
    local v = _G[k]
    if v ~= nil then return v end
    return Anything()
end })
local chunk = assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Gamepad/PadBind.lua", "t", env))
local ok, err = pcall(chunk, "ClassicUIForever_Gamepad", ns)
Check(ok, "the Gamepad module's file loads (" .. tostring(err) .. ")")

local mine
for _, entry in ipairs(handBacks) do if entry.id == "Gamepad" then mine = entry.fn end end
Check(mine ~= nil, "the layer registers its hand-back with the core for the Gamepad module")
ns.db.cvarWas.SoftTargetInteract = "0"
ns.db.cvarWas.someOtherSetting = "7"
if mine then mine() end
Check(writes.SoftTargetInteract == "0", "the hand-back writes the player's soft target interact setting back")
Check(ns.db.cvarWas.SoftTargetInteract == nil, "and lets its saved copy go")
Check(writes.someOtherSetting == nil and ns.db.cvarWas.someOtherSetting == "7", "another addon setting's copy is left alone")

-- The core runs a module's registered hand-backs as it hands that module back (Core/Modules.lua).
local core = setmetatable({ L = ns.L, modules = {}, SafeCall = function(fn, ...) return pcall(fn, ...) end },
    { __index = function(t, k) local v = Anything() rawset(t, k, v) return v end })
assert(loadfile(ROOT .. "/Core/Modules.lua", "t", env))("ClassicUIForever", core)
local ran = 0
core.OnModuleHandBack("Gamepad", function() ran = ran + 1 end)
core.OnModuleHandBack("Chat", function() ran = ran + 10 end)
core.ModuleHandBack("Gamepad")
Check(ran == 1, "ns.ModuleHandBack runs that module's hand-backs and no other's (" .. ran .. ")")

if failed > 0 then
    print(string.format("gamepad module off: %d failed", failed))
    os.exit(1)
end
print("gamepad module off: ok")
