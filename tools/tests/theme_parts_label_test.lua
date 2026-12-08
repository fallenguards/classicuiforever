-- Offline test under Lua 5.4: the custom theme's drop down of parts (Options/Toggles.lua, group themeParts) says what it
-- holds. Labelled "Themed" alone, a player did not find the Parchment pages row in it (#257): in every language the
-- label carries that language's word for parts, the one the Textured color drop down beside it is named by.
-- Run from the addon root: lua tools/tests/theme_parts_label_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failures = 0
local function Check(ok, what)
    if not ok then
        failures = failures + 1
        print("FAIL: " .. what)
    end
end

-- A language's strings: English first, its own file over it, as the game loads them.
local function Strings(locale)
    local ns = { L = {}, LOCALE = locale }
    assert(loadfile(ROOT .. "/Locales/enUS.lua"))("ClassicUIForever", ns)
    if locale ~= "enUS" then assert(loadfile(ROOT .. "/Locales/" .. locale .. ".lua"))("ClassicUIForever", ns) end
    return ns.L
end

for _, locale in ipairs({ "enUS", "deDE", "esES", "frFR", "itIT" }) do
    local L = Strings(locale)
    local label, parts = L["OPT_DROP_THEMED"], L["OPT_DROP_PARTS"]
    Check(type(label) == "string" and type(parts) == "string" and label:lower():find(parts:lower(), 1, true) ~= nil,
        string.format("%s: the themed parts drop down's label \"%s\" names the parts (\"%s\")", locale, tostring(label),
            tostring(parts)))
end

-- The options row that carries the label: the group's first entry names the drop down.
local L = setmetatable({}, { __index = function(_, key) return key end })
local ns = setmetatable({ L = L, EMPTY = {}, db = {}, PACKAGE = false },
    { __index = function() return function() end end })
ns.OnForever = function() return true end
assert(loadfile(ROOT .. "/Options/Toggles.lua"))("ClassicUIForever", ns)
local first
for _, entry in ipairs(ns.TOGGLES) do
    if entry.checks == "themeParts" then
        first = entry
        break
    end
end
Check(first ~= nil and first.dropLabel == "OPT_DROP_THEMED", "the themed parts drop down is named by OPT_DROP_THEMED")

if failures > 0 then
    print(failures .. " FAILED")
    os.exit(1)
end
print("theme_parts_label_test: ok")
