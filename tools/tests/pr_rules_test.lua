-- Offline test under Lua 5.4: the pull request rules (.github/scripts/pr_rules.py) on descriptions and locale diffs:
-- template sections and checklist kept and ticked, and a new option only with an issue that has the go-ahead label
-- (tools/tests/pr_rules_cases.py holds the cases and reads the repo's real template).
-- Run from the addon root: lua tools/tests/pr_rules_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local python = os.getenv("PYTHON") or "python3"
local pipe = assert(io.popen(python .. ' "' .. ROOT .. '/tools/tests/pr_rules_cases.py" 2>&1'))
local out = pipe:read("a")
local ok = pipe:close()
io.write(out)
if not ok or not out:find("pr rules cases:", 1, true) or not out:find("failed 0", 1, true) then
    print("pr rules: failed")
    os.exit(1)
end
print("pr rules: ok")
