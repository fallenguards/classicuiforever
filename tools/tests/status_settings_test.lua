-- Offline test under Lua 5.4 for the status report's "Settings changed" line (Options/Status.lua ChangedSettings).
-- A player's report on CurseForge, 2026-12-11, read "bagsOldSpot=table: 0000015795666D70": a setting whose default is
-- off and whose value is a record kept per layout was written by its address. It is written by its keys now.
-- Run from the addon root: lua tools/tests/status_settings_test.lua (CI runs every tools/tests/*_test.lua).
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

local handle = assert(io.open(ROOT .. "/Options/Status.lua", "r"))
local text = handle:read("a"):gsub("\r\n", "\n")
handle:close()
local from = assert(text:find("local function Shown(value)", 1, true), "Shown is there")
local upto = assert(text:find("\nlocal function LayoutLine()", from, true), "the settings part ends before LayoutLine")
local source = text:sub(from, upto) .. "\nreturn ChangedSettings\n"

local ns = {
    DB_DEFAULTS = { bagsOldSpot = false, unitNameSize = 13, questLevels = false, dbVersion = 1 },
    TOGGLES = { { "collectionsWindow" } },
    db = { bagsOldSpot = { ["account:F"] = true, ["account:classic_better"] = true }, unitNameSize = 12,
        questLevels = true, dbVersion = 40, collectionsWindow = false },
}
local env = setmetatable({ ns = ns, INTERNAL = { dbVersion = true } }, { __index = _G })
local ChangedSettings = assert(load("local INTERNAL = INTERNAL\n" .. source, "@Options/Status.lua", "t", env))()
local line = table.concat(ChangedSettings(), ", ")

Check(not line:find("table:", 1, true), "no table is written by its address: " .. line)
Check(line:find("bagsOldSpot={account:F account:classic_better}", 1, true) ~= nil, "a table is written by its keys: " .. line)
Check(line:find("unitNameSize=12", 1, true) ~= nil and line:find("questLevels=true", 1, true) ~= nil,
    "plain values as before: " .. line)
Check(line:find("collectionsWindow=false", 1, true) ~= nil, "a toggle switched off, as before: " .. line)
Check(not line:find("dbVersion", 1, true), "bookkeeping keys stay out: " .. line)

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("status_settings_test: ok")
