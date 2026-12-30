-- Offline test under Lua 5.4 for Sort by skill level: the real TradeSkillReagents.lua and the real Collect of TradeSkill.lua.
-- Run from the addon root (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local function Source(path)
    local handle = assert(io.open(ROOT .. path, "r"))
    local source = handle:read("a")
    handle:close()
    return (source:gsub("\r\n", "\n"))
end
local function Cut(source, from, to)
    local first = assert(source:find(from, 1, true), from)
    return source:sub(first, assert(source:find(to, first, true), to) - 1)
end

local recipes = {
    [1] = { recipeID = 1, name = "Copper Bracers", learned = true, categoryID = 10, relativeDifficulty = 3, maxTrivialLevel = 60 },
    [2] = { recipeID = 2, name = "Iron Buckle", learned = true, categoryID = 20, relativeDifficulty = 0, maxTrivialLevel = 165 },
    [3] = { recipeID = 3, name = "Bronze Mace", learned = true, categoryID = 10, relativeDifficulty = 2, maxTrivialLevel = 145 },
    [4] = { recipeID = 4, name = "Steel Belt", learned = true, categoryID = 20, relativeDifficulty = 0, maxTrivialLevel = 215 },
    [5] = { recipeID = 5, name = "Bronze Axe", learned = true, categoryID = 10, relativeDifficulty = 2, maxTrivialLevel = 145 },
    [6] = { recipeID = 6, name = "Rough Stone", learned = true, categoryID = 10, relativeDifficulty = 3 },
    [7] = { recipeID = 7, name = "Thorium Helm", learned = false, categoryID = 20, relativeDifficulty = 0, maxTrivialLevel = 300 },
}
local watchers, refreshed = {}, 0
local ns = {
    db = { tradeSkillByDifficulty = false, tradeSkillByLevel = false },
    OnForever = function() return true end, EMPTY = {}, IsSecret = function() return false end,
    OnToggle = function(fn) watchers[#watchers + 1] = fn end,
    RefreshOptionsWindow = function() refreshed = refreshed + 1 end,
}
local env = setmetatable({
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    Enum = { CraftingReagentType = { Basic = 1 }, TradeskillSlotDataType = { ModifiedReagent = 7 } },
    C_Item = {}, C_TradeSkillUI = {},
}, { __index = _G })
rawset(env, "_G", env)
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/TradeSkillReagents.lua", "t", env))("ClassicUIForever", ns)
local R = ns.tradeReagents

-- The list itself: the order the window builds, from the groups on.
local body = Cut(Source("/Modules/ClassicUIForever_Windows/TradeSkill.lua"), "    table.sort(order, R.GroupOrder)", "    -- The chosen recipe stays chosen")
local Lines = assert(load("local R, order, lines, collapsed, query = ...\n" .. body .. "\nreturn lines", "collect", "t", env))
local function Order()
    local low = { id = 10, name = "Low", sort = 1, recipes = { recipes[1], recipes[3], recipes[5], recipes[6] } }
    local high = { id = 20, name = "High", sort = 2, recipes = { recipes[2], recipes[4], recipes[7] } }
    local out = {}
    for _, line in ipairs(Lines(R, { low, high }, {}, {}, "")) do
        out[#out + 1] = line.header and line.name or tostring(line.info.recipeID)
    end
    return table.concat(out, " ")
end

Check(Order() == "Low 5 3 1 6 High 2 4 7", "off: recipes stay under their headers (" .. Order() .. ")")
Check(type(R.ToggleByLevel) == "function", "the Filter menu can sort by skill level")
if R.ToggleByLevel then
    R.ToggleByLevel()
    Check(Order() == "4 2 5 3 1 6 7", "by skill level: one list, highest first, ties by name, not learned last (" .. Order() .. ")")
    R.ToggleByDifficulty()
    Check(ns.db.tradeSkillByDifficulty and not ns.db.tradeSkillByLevel, "Sort by difficulty takes over from Sort by skill level")
    Check(Order() == "2 4 5 3 1 6 7", "by difficulty: as before (" .. Order() .. ")")
    -- The options window writes the setting, then tells the watchers.
    ns.db.tradeSkillByLevel = true
    for _, fn in ipairs(watchers) do fn("tradeSkillByLevel") end
    Check(not ns.db.tradeSkillByDifficulty and Order():sub(1, 3) == "4 2", "the box in the options switches the other sort off")
    Check(refreshed > 0, "an open options window shows the change")
    R.ToggleByLevel()
    Check(Order() == "Low 5 3 1 6 High 2 4 7", "off again: the headers are back")
end
os.exit(failed == 0 and 0 or 1)
