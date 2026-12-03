-- Offline test under Lua 5.4: the checker's MODULECALL rule (tools/check.py) on small unsafe and safe uses of a name
-- only one module addon defines, and its MODULEKEY rule on reads of a setting another module owns
-- (tools/tests/modulecall_cases.py holds the cases and runs both rules).
-- Run from the addon root: lua tools/tests/modulecall_rule_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local python = os.getenv("PYTHON") or "python3"
local pipe = assert(io.popen(python .. ' "' .. ROOT .. '/tools/tests/modulecall_cases.py" 2>&1'))
local out = pipe:read("a")
local ok = pipe:close()
io.write(out)
if not ok or not out:find("modulecall cases:", 1, true) or not out:find("modulekey cases:", 1, true) then
    print("modulecall rule: failed")
    os.exit(1)
end
print("modulecall rule: ok")
