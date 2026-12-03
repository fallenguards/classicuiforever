-- Offline test under Lua 5.4 for dropping Classic style windows (Modules/ClassicUIForever_Windows/Panels.lua ns.DropWindowsSwitch): the switch's
-- saved value goes, from the account and every profile, and every window box keeps its own tick. The first upgrade
-- step forced every window off for a save with the switch off, and a player lost their classic bags and windows.
-- Run from the addon root: lua tools/tests/windows_switch_test.lua (CI runs every tools/tests/*_test.lua).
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

local ns = {}
assert(loadfile(ROOT .. "/Core/Upgrades.lua"))("ClassicUIForever", ns)

-- The switch off, the boxes under it as the player left them, a profile the same.
ns.db = { panels = false, bags = true, characterSheet = false, panelMail = true, dbVersion = 25,
    profiles = { old = { panels = false, spellBook = true } } }
ns.DropWindowsSwitch()
Check(ns.db.panels == nil and ns.db.profiles.old.panels == nil, "the switch's value goes from the account and the profile")
Check(ns.db.bags == true and ns.db.panelMail == true and ns.db.profiles.old.spellBook == true, "ticked boxes stay ticked")
Check(ns.db.characterSheet == false, "an unticked box stays unticked")
Check(ns.db.dbVersion == 26, "the step stamps its version")
local count = 0
for _ in pairs(ns.db) do count = count + 1 end
Check(count == 5, "nothing else is added (" .. count .. " keys)")

-- dbVersion 19's step (ns.KeepGameWindowsOff) unticks the windows of its list: the core's copy of the Windows module's
-- keyed entries (Panels.lua WINDOWS), held equal here. A window added later on purpose changes this check, with its reason.
local function Source(path)
    local handle = assert(io.open(ROOT .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end
local function Keys(text, open, pattern)
    local from = assert(text:find(open, 1, true), open)
    local to = assert(text:find("\n}", from, true) or text:find("}", from, true))
    local keys, count = {}, 0
    for key in text:sub(from, to):gmatch(pattern) do
        if not keys[key] then keys[key], count = true, count + 1 end
    end
    return keys, count
end
local copied, copies = Keys(Source("/Core/Upgrades.lua"), "local GAME_WINDOW_KEYS = {", '"(panel%w+)"')
local listed, lists = Keys(Source("/Modules/ClassicUIForever_Windows/Panels.lua"), "local WINDOWS = {", 'key = "(%w+)"')
Check(copies == lists and copies >= 30, "the step's list is as long as the module's (" .. copies .. " and " .. lists .. ")")
for key in pairs(listed) do Check(copied[key], "the step's list holds " .. key) end
for key in pairs(copied) do Check(listed[key], "the module's windows hold " .. key) end
ns.db = { panels = false, profiles = { old = { panels = false } } }
ns.KeepGameWindowsOff()
local unticked = 0
for key in pairs(listed) do if ns.db[key] == false and ns.db.profiles.old[key] == false then unticked = unticked + 1 end end
Check(unticked == lists and ns.db.panels == true and ns.db.profiles.old.panels == nil and ns.db.dbVersion == 19,
    "the step unticks every one of them, in the account and the profile (" .. unticked .. ")")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("windows_switch_test: ok")
