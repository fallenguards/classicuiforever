-- Offline test under Lua 5.4 for a quest's difficulty colour (UI/Colors.lua ns.QuestLevelColor and the three lists that
-- ask it). Forever's server keeps a quest green far below Era's green range and the game colours its own titles by
-- that answer (C_PlayerInfo.GetContentDifficultyQuestForPlayer), so our lists, on Era's level math, showed gray what
-- the game's map showed green (player report and the author's own log, 2026-11-27). A quest's colour is the game's
-- answer where it has one, in the 1.x shades; the level math stands for a client or a quest without one.
-- Run from the addon root: lua tools/tests/quest_game_tier_test.lua (CI runs every tools/tests/*_test.lua).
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
    return source
end
-- From a line of the file through the end of the function that starts at fn.
local function Cut(path, from, fn)
    local source = Source(path)
    local first = source:find(from, 1, true)
    local at = first and source:find(fn, first, true)
    local last = at and source:find("\nend", at, true)
    assert(first and last, path .. ": the code to test is in the file")
    return source:sub(first, last + 3)
end

local GRAY, GREEN, YELLOW, ORANGE, RED = "0.5 0.5 0.5", "0.25 0.75 0.25", "1 0.92 0", "1 0.5 0.25", "1 0.1 0.1"
local TIERS = { Trivial = 0, Easy = 1, Fair = 2, Difficult = 3, Impossible = 4 }
local SECRET = {}
local answers, asked = {}, {}
local ns = { IsSecret = function(v) return v == SECRET end }
local env = setmetatable({
    ns = ns,
    UnitLevel = function() return 30 end,
    UnitQuestTrivialLevelRange = function() return 7 end,
    Enum = { RelativeContentDifficulty = TIERS },
    C_PlayerInfo = { GetContentDifficultyQuestForPlayer = function(questID)
        asked[#asked + 1] = questID
        local answer = answers[questID]
        if answer == "error" then error("no such quest") end
        return answer
    end },
}, { __index = _G })
assert(load("local ns = ...\nlocal IsSecret = ns.IsSecret\n" .. Cut("/UI/Colors.lua", "local QUEST_COLOURS = {",
    "function ns.QuestLevelColor("), "@UI/Colors.lua", "t", env))(ns)

local function Color(level, questID)
    local r, g, b = ns.QuestLevelColor(level, questID)
    return string.format("%s %s %s", r, g, b)
end

-- The report: level 30, a level 12 quest the server still calls easy. Era's math says gray; the game shows green.
answers[101] = TIERS.Easy
Check(Color(12, 101) == GREEN, "a quest far below Era's green range the game calls easy: green, as on the game's map")
answers[102] = TIERS.Trivial
Check(Color(29, 102) == GRAY, "a quest at our level the game calls trivial: gray")
answers[103], answers[104], answers[105] = TIERS.Fair, TIERS.Difficult, TIERS.Impossible
Check(Color(12, 103) == YELLOW and Color(12, 104) == ORANGE and Color(12, 105) == RED,
    "the game's fair, difficult and impossible: the 1.x yellow, orange and red")

-- No answer: the level math, as before.
Check(Color(12) == GRAY and Color(25) == GREEN and Color(29) == YELLOW and Color(33) == ORANGE and Color(35) == RED
    and Color(0) == YELLOW, "no quest named: Era's level math")
answers[106] = "error"
Check(Color(12, 106) == GRAY, "the game's call fails: the level math")
answers[107] = SECRET
Check(Color(12, 107) == GRAY, "a hidden answer: the level math")
answers[108] = 99
Check(Color(25, 108) == GREEN, "an answer outside the game's five: the level math")
env.C_PlayerInfo = nil
Check(Color(12, 101) == GRAY, "a client without the call: the level math")

-- Each list hands its quest to the colour.
local got
local QL
do
    local dataNs = { GetCVar = function() return "1" end, OnForever = function() return true end,
        IsSecret = function() return false end, QuestYellow = function() return 1, 0.92, 0 end,
        QuestLevelColor = function(level, questID)
            got = { level, questID }
            return 0, 0, 0
        end }
    assert(loadfile(ROOT .. "/Quest/QuestLogData.lua"))("ClassicUIForever", dataNs)
    QL = dataNs.QL
end
QL.LevelColor({ level = 12, questID = 101 })
Check(got and got[1] == 12 and got[2] == 101, "the quest log and our map list ask by the quest, with its level")

local listNs = { QuestTitlesColored = function() return true end,
    QuestLevelColor = function(level, questID)
        got = { level, questID }
        return 0, 0, 0
    end }
local listEnv = setmetatable({ ns = listNs,
    C_QuestLog = { GetQuestDifficultyLevel = function(questID) return questID == 101 and 12 or 0 end } }, { __index = _G })
local Tracker = assert(load("local ns = ...\n" .. Cut("/Modules/ClassicUIForever_Windows/QuestTracker.lua", "local function QuestLevelAndColor(block)",
    "local function QuestLevelAndColor(block)") .. "\nreturn QuestLevelAndColor", "@Modules/ClassicUIForever_Windows/QuestTracker.lua", "t", listEnv))(listNs)
got = nil
Tracker({ id = 101 })
Check(got and got[1] == 12 and got[2] == 101, "the tracker asks by the quest, with its level")

local Pane = assert(load("local ns = ...\n" .. Cut("/Modules/ClassicUIForever_WorldMap/QuestMapPane.lua", "local function TitleColor(button)",
    "local function TitleColor(button)") .. "\nreturn TitleColor", "@Modules/ClassicUIForever_WorldMap/QuestMapPane.lua", "t", listEnv))(listNs)
got = nil
Pane({ questID = 101 })
Check(got and got[1] == 12 and got[2] == 101, "the game's map list, dressed, asks by the quest (its own id)")
got = nil
Pane({ info = { questID = 101, difficultyLevel = 12 } })
Check(got and got[1] == 12 and got[2] == 101, "and by the quest its row's info names")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("quest_game_tier_test: ok")
