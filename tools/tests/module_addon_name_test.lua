-- Offline test under Lua 5.4: a module addon's files run under their module's addon name, not the core's. The art folder
-- is the core's (Core/Core.lua ns.MEDIA): a path built from a module file's own name points at a folder that is not there
-- (the chat's voice button and the damage meter's blank buttons drew nothing). The game blames a blocked call of moved
-- code on its module addon, so the core's watchdog takes those names too (ns.IsModuleAddon), and the status report keeps
-- our own modules out of the other addons' list.
-- Run from the addon root: lua tools/tests/module_addon_name_test.lua (CI runs every tools/tests/*_test.lua).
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
local function Read(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end
-- The lines of a file that start with one of the given texts, in the file's order.
local function Lines(text, starts)
    local out = {}
    for line in text:gmatch("[^\n]+") do
        for _, start in ipairs(starts) do
            if line:sub(1, #start) == start then out[#out + 1] = line end
        end
    end
    return table.concat(out, "\n")
end

local CORE_MEDIA = "Interface\\AddOns\\ClassicUIForever\\media\\"
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(load("local ADDON, ns = ...\n" .. Lines(Read("Core/Core.lua"), { "ns.MEDIA = " }), "@Core/Core.lua"))("ClassicUIForever", ns)
Check(ns.MEDIA == CORE_MEDIA, "ns.MEDIA is the core's art folder: " .. tostring(ns.MEDIA))

-- The two files' own lines, run under their module's addon name as the game runs them.
local function Art(path, addon, starts, give)
    local chunk = assert(load(Lines(Read(path), starts) .. "\nreturn " .. give, "@" .. path))
    return chunk(addon, ns)
end
local voice = Art("Modules/ClassicUIForever_Chat/Chat.lua", "ClassicUIForever_Chat",
    { "local ADDON, ns = ...", "local _, ns = ...", "local MEDIA = ", "local VOICE = " }, "VOICE")
Check(voice == CORE_MEDIA .. "UI-ChatIcon-Voice", "the chat's voice art is in the core's folder: " .. tostring(voice))
local up, down = Art("Modules/ClassicUIForever_DamageMeter/DamageMeter.lua", "ClassicUIForever_DamageMeter",
    { "local ADDON, ns = ...", "local _, ns = ...", "local MEDIA = ", "local BLANK = " }, "BLANK.up, BLANK.down")
Check(up == CORE_MEDIA .. "UI-ChatIcon-Blank-Up" and down == CORE_MEDIA .. "UI-ChatIcon-Blank-Down",
    "the damage meter's blank button art is in the core's folder: " .. tostring(up))
for _, name in ipairs({ "UI-ChatIcon-Voice-Up.tga", "UI-ChatIcon-Blank-Up.tga", "UI-ChatIcon-Blank-Down.tga" }) do
    local handle = io.open(ROOT .. "/media/" .. name, "rb")
    Check(handle ~= nil, "media/" .. name .. " ships in the core's folder")
    if handle then handle:close() end
end

-- Every module file: its own addon name is never taken, and no art path is built in it.
local tocs = dofile(ROOT .. "/tools/tests/toc_list.lua")(ROOT)
local walked = 0
for _, file in ipairs(tocs.files) do
    if file:match("^/?Modules/") then
        walked = walked + 1
        local text = Read((file:gsub("^/", "")))
        local name = text:match("^local%s+([%a_][%w_]*)%s*,%s*[%a_][%w_]*%s*=%s*%.%.%.")
        Check(name == nil or name == "_", file .. " takes its addon name (" .. tostring(name) .. "): it is the module's, not the core's")
        Check(not text:find("Interface\\\\AddOns\\\\", 1, true), file .. " builds a path under AddOns: read ns.MEDIA")
    end
end
Check(walked > 100, "the module addons' files were walked (" .. walked .. ")")

-- The watchdog (Core/Core.lua), with the real module list (Core/Modules.lua).
function UnitGUID() return "Player-1-0001" end
assert(loadfile(ROOT .. "/Core/Modules.lua"))("ClassicUIForever", ns)
Check(ns.IsModuleAddon("ClassicUIForever_ActionBars") and not ns.IsModuleAddon("ClassicUIForever")
    and not ns.IsModuleAddon("ClassicUIForever_Nope") and not ns.IsModuleAddon(nil), "ns.IsModuleAddon knows the module folders only")
local core = Read("Core/Core.lua")
local first = core:find("ns.blocked = {}", 1, true)
local last = first and core:find("\nend)\n", first, true)
assert(first and last, "the watchdog is in Core/Core.lua")
local onEvent
function CreateFrame()
    return { RegisterEvent = function() end, SetScript = function(_, _, fn) onEvent = fn end }
end
function InCombatLockdown() return false end
ns.EditMode = { Live = function() return false end }
assert(load("local ADDON, ns = ...\n" .. core:sub(first, last + 5), "@Core/Core.lua"))("ClassicUIForever", ns)
onEvent(nil, "ADDON_ACTION_BLOCKED", "ClassicUIForever", "Frame:Show()")
Check(#ns.blocked == 1, "a blocked call of the core's is kept")
onEvent(nil, "ADDON_ACTION_BLOCKED", "ClassicUIForever_ActionBars", "Bar:SetPoint()")
Check(#ns.blocked == 2 and ns.blocked[1].func == "Bar:SetPoint()", "a blocked call of a module addon's is kept too")
onEvent(nil, "ADDON_ACTION_BLOCKED", "SomeOtherAddon", "X()")
onEvent(nil, "ADDON_ACTION_FORBIDDEN", "ClassicUIForever_Nope", "Y()")
Check(#ns.blocked == 2, "another addon's is not ours")

-- The status report's other addons (Options/Status.lua): our own modules are not among them; those off get their line.
local status = Read("Options/Status.lua")
first = status:find("local function OtherAddons()", 1, true)
last = first and status:find("\nend\n", first, true)
assert(first and last, "OtherAddons is in Options/Status.lua")
local list = { "ClassicUIForever", "ClassicUIForever_Chat", "Blizzard_Calendar", "SomeAddon" }
C_AddOns = {
    GetNumAddOns = function() return #list end,
    GetAddOnInfo = function(i) return list[i] end,
    IsAddOnLoaded = function() return true end,
    GetAddOnMetadata = function() return "1.0" end,
}
local OtherAddons = assert(load("local ADDON, ns = ...\n" .. status:sub(first, last + 4) .. "return OtherAddons", "@Options/Status.lua"))(
    "ClassicUIForever", ns)
Check(table.concat(OtherAddons(), ",") == "SomeAddon 1.0", "other addons: ours left out (" .. table.concat(OtherAddons(), ",") .. ")")
Check(#ns.ModulesNotRunning() == 10, "no module attached: all ten are off")
ForeverClassicUI_AttachModule("ClassicUIForever_Chat", {})
local off = table.concat(ns.ModulesNotRunning(), ",")
Check(#ns.ModulesNotRunning() == 9 and not off:find("Chat", 1, true), "an attached module is not listed as off: " .. off)
Check(status:find('Add("Modules off: " .. table.concat(off, ", "))', 1, true) ~= nil, "the report names the modules that are off")

if failed > 0 then
    print(string.format("module addon name: %d failed", failed))
    os.exit(1)
end
print("module addon name: ok")
