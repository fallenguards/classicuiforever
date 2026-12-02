-- Offline test under Lua 5.4: what the core calls at its own ADDON_LOADED (Core/Core.lua: the saved settings' upgrades
-- in Migrate and the load handler's steps) is defined in a file of the core's TOC. A module addon's files load after
-- the core's ADDON_LOADED, so a name they define is nil there (and stays nil while the module is off).
-- Run from the addon root: lua tools/tests/core_load_calls_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54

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
    local handle = assert(io.open(path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end

-- Where each ns function is defined: "core" or the module addon's folder.
local definedIn = {}
local tocs = dofile(ROOT .. "/tools/tests/toc_list.lua")(ROOT)
Check(#tocs >= 2, "the module addons' TOCs are read too")
for _, toc in ipairs(tocs) do
    local owner = toc.folder == "" and "core" or toc.folder
    for line in Read(toc.path):gmatch("[^\n]+") do
        local file = line:match("^([^#%s].-%.lua)%s*$")
        if file then
            local text = Read(ROOT .. "/" .. toc.folder .. file:gsub("\\", "/"))
            for name in text:gmatch("\nfunction ns%.([%w_]+)%s*%(") do
                definedIn[name] = definedIn[name] or owner
            end
            for name in text:gmatch("\nns%.([%w_]+)%s*=%s*function") do
                definedIn[name] = definedIn[name] or owner
            end
        end
    end
end

local core = Read(ROOT .. "/Core/Core.lua")
local first = core:find("local function Migrate(saved)", 1, true)
local last = first and core:find("\nend\n", first, true)
local loadFrom = core:find('if event == "ADDON_LOADED" then', 1, true)
local loadTo = loadFrom and core:find('elseif event == "PLAYER_LOGIN" then', loadFrom, true)
assert(first and last and loadFrom and loadTo, "Migrate and the ADDON_LOADED branch are in Core/Core.lua")
local calls, seen = 0, {}
for _, part in ipairs({ core:sub(first, last), core:sub(loadFrom, loadTo) }) do
    for line in part:gmatch("[^\n]+") do
        local code = line:gsub("%-%-.*", "")
        for name in code:gmatch("ns%.([%w_]+)%(") do
            -- A guarded call (`ns.X and ns.X()`) is fine wherever X lives.
            if not seen[name] and not code:find("ns%." .. name .. "%s+and%s") then
                seen[name] = true
                calls = calls + 1
                Check(definedIn[name] == "core", "the core's load calls ns." .. name .. ", defined in "
                    .. tostring(definedIn[name] or "no TOC file") .. " (a core file must define it)")
            end
        end
    end
end
Check(calls > 40, "the load's calls were read (" .. calls .. ")")

if failed > 0 then
    print(string.format("core load calls: %d failed", failed))
    os.exit(1)
end
print("core load calls: " .. calls .. " calls, all defined in the core")
