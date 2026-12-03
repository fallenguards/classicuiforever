-- Offline test under Lua 5.4: no test walks ClassicUIForever.toc alone. A file moved into a module addon is listed in
-- that module's TOC, so such a walk loses it without a word (a registration, a file check); tests walk
-- tools/tests/toc_list.lua's every TOC instead. The few that test the core TOC itself are named here.
-- Run from the addon root: lua tools/tests/toc_walk_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

-- The core TOC's own tests: its order and its listing, not what the addon loads in all.
local CORE_TOC_ONLY = { ["toc_list.lua"] = true, ["toc_walk_test.lua"] = true }

local failed, seen = 0, 0
local pipe = assert(io.popen('git -C "' .. ROOT .. '" ls-files "tools/tests/*.lua"'))
for path in pipe:lines() do
    local name = path:match("([^/]+)$")
    if not CORE_TOC_ONLY[name] then
        seen = seen + 1
        local handle = assert(io.open(ROOT .. "/" .. path, "rb"))
        local text = handle:read("a")
        handle:close()
        if text:find("ClassicUIForever.toc", 1, true) then
            failed = failed + 1
            print("FAIL " .. path .. " reads ClassicUIForever.toc alone: walk dofile(ROOT .. \"/tools/tests/toc_list.lua\")(ROOT)")
        end
    end
end
pipe:close()
if seen < 100 then
    failed = failed + 1
    print("FAIL the tests were not listed (" .. seen .. ")")
end
if failed > 0 then
    print(string.format("toc walk: %d failed", failed))
    os.exit(1)
end
print("toc walk: " .. seen .. " tests, none reads the core TOC alone")
