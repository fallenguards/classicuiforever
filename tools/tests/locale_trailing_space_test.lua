-- Offline test under Lua 5.4: a string English ends in a space has text joined on after it (Points in Arms: 12), so every
-- translation ends in one too. Reads the real locale files, then draws both talent point lines in each language.
-- Run from the addon root: lua tools/tests/locale_trailing_space_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local PARTS = { "", "_Collections", "_Colors", "_Help", "_Legacy", "_Map", "_Minimap", "_Profiles", "_WhatsNew",
    "_WhatsNewEarly", "_Windows" }

local function Strings(lang)
    local found, files = {}, 0
    for _, part in ipairs(PARTS) do
        local file = io.open(ROOT .. "/Locales/" .. lang .. part .. ".lua", "r")
        if file then
            files = files + 1
            for line in file:lines() do
                local key, text = line:match('^%s*L%["([^"]+)"%]%s*=%s*"(.*)"%s*$')
                if key then found[key] = text end
            end
            file:close()
        end
    end
    return found, files
end

local english, count = Strings("enUS")
Check(count == #PARTS, "every English file is read")
local joined = {}
for key, text in pairs(english) do
    if text:match("%S $") then joined[#joined + 1] = key end
end
table.sort(joined)
Check(#joined >= 2, "English strings with text joined on: " .. #joined)

for _, lang in ipairs({ "deDE", "esES", "frFR", "itIT" }) do
    local own = Strings(lang)
    local bad = {}
    for _, key in ipairs(joined) do
        if own[key] and not own[key]:match("%S $") then bad[#bad + 1] = key end
    end
    Check(#bad == 0, lang .. ": each ends in one space " .. table.concat(bad, ", "))
    for _, key in ipairs({ "SKILL_POINTS_SPENT_IN_X_TALENTS", "SKILL_POINTS_IN_X" }) do
        local line = own[key] and string.format(own[key], "X") .. "12"
        Check(line ~= nil and line:match("%S 12$") ~= nil, lang .. ": " .. tostring(line))
    end
end

if failed > 0 then print(failed .. " failed") os.exit(1) end
print("locale_trailing_space_test: all passed")
