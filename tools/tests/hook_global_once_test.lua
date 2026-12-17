-- Offline test under Lua 5.4: ns.HookGlobal (Core/Hooks.lua) keeps one hook a global name and drops a later one without
-- a word, so a second ns.HookGlobal of the same name in shipped code never runs. Each name may be hooked at one place;
-- a second need rides the first hook (the Bags module's on UpdateContainerFrameAnchors calls both of its users).
-- Run from the addon root: lua tools/tests/hook_global_once_test.lua (CI runs every tools/tests/*_test.lua).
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
    local file = io.open(ROOT .. "/" .. path, "rb")
    if not file then return nil end
    local text = file:read("a")
    file:close()
    return text
end

-- The helper still drops a second hook of a name: the rule this test stands on.
local hooks = Read("Core/Hooks.lua") or ""
Check(hooks:find("if hookedGlobals[name] then return true end", 1, true) ~= nil,
    "Core/Hooks.lua: ns.HookGlobal keeps one hook a name (this test's rule; change both together)")

local pipe = io.popen('git -C "' .. ROOT .. '" ls-files "*.lua" 2>&1')
local listing = pipe and pipe:read("a") or ""
if pipe then pipe:close() end
local files = 0
local sites = {}   -- global name -> { "file:line", ... }
for path in listing:gmatch("[^\r\n]+") do
    if not path:find("^tools/") and not path:find("^dev/") then
        local text = Read(path)
        if text then
            files = files + 1
            local line = 0
            for row in (text .. "\n"):gmatch("(.-)\r?\n") do
                line = line + 1
                local name = row:match('ns%.HookGlobal%(%s*"([%w_]+)"')
                if name and not row:match("^%s*%-%-") then
                    sites[name] = sites[name] or {}
                    table.insert(sites[name], path .. ":" .. line)
                end
            end
        end
    end
end
Check(files > 100, "the shipped Lua files are listed through git (" .. files .. " read)")
local names = 0
for name, at in pairs(sites) do
    names = names + 1
    Check(#at == 1, name .. " is hooked with ns.HookGlobal at " .. #at .. " places, only the first runs: " .. table.concat(at, ", "))
end
Check(names > 5, "ns.HookGlobal calls are found (" .. names .. " names)")

if failed > 0 then
    print(failed .. " hook global check(s) failed")
    os.exit(1)
end
print("hook global once: all checks passed (" .. names .. " names)")
