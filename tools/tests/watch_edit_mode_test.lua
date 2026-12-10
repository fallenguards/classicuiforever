-- Offline test under Lua 5.4 for the Era quest watch's box in the game's own edit mode (UI/WindowsEditMode.lua
-- GameBoxes and KeepGlobal, UI/WindowList.lua). A player's report (#347) and the author: the watch should be editable in
-- edit mode as the objective tracker normally is; its box stood only in our Windows mode, a row to tick there.
-- Run from the addon root: lua tools/tests/watch_edit_mode_test.lua (CI runs every tools/tests/*_test.lua).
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
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end
local function Cut(text, from, upto)
    local a = assert(text:find(from, 1, true), from)
    local b = assert(text:find(upto, a, true), upto)
    return text:sub(a, b + #upto - 1)
end

------------------------------------------------------------------ the list entry

local list = Read("UI/WindowList.lua")
local entry = Cut(list, '{ key = "questWatch"', "end },")
Check(entry:find("gameEdit = true", 1, true) ~= nil, "the watch's box is in the game's own edit mode")
Check(entry:find("global = true", 1, true) ~= nil, "one place for every layout, as it always had")
Check(entry:find("section =", 1, true) == nil, "no row to tick in our Windows mode")
Check(entry:find("gameIf = function() return ns.QuestWatchFrame ~= nil and ns.QuestWatchFrame() ~= nil end", 1, true) ~= nil,
    "its box only while the watch is the pick")

------------------------------------------------------------------ the boxes and the preset save, run

local mode = Read("UI/WindowsEditMode.lua")
local chunk = Cut(mode, "local function GameBoxes(on)", "\nend\n") .. Cut(mode, "local function KeepGlobal(snap)", "\nend\n")
    .. "return GameBoxes, KeepGlobal"
local shownBoxes, barOn, watchUp = {}, false, true
local pos, scale = { questWatch = { 50, 60 }, gryphonLeft = { 1, 2 } }, { questWatch = 1.2 }
local env = setmetatable({
    WINDOWS = { { key = "gryphonLeft", gameEdit = true }, { key = "character" },
        { key = "questWatch", gameEdit = true, global = true, gameIf = function() return watchUp end } },
    ShowHandle = function(e, on) shownBoxes[e.key] = on end,
    Places = function() return pos end,
    Scales = function() return scale end,
    ns = { ClassicBarActive = function() return barOn end },
}, { __index = _G })
local GameBoxes, KeepGlobal = assert(load(chunk, "@WindowsEditMode.lua", "t", env))()

GameBoxes(true)
Check(shownBoxes.questWatch == true, "edit mode open, the watch up: its box shows, classic bar or not")
Check(shownBoxes.gryphonLeft == false, "the gryphons still only with the classic bar")
watchUp = false
GameBoxes(true)
Check(shownBoxes.questWatch == false, "the watch not the pick: no box")
watchUp = true
GameBoxes(false)
Check(shownBoxes.questWatch == false, "edit mode shut: no box")

-- A move on a preset layout (which keeps no layout's places) is saved as it stands: the game's Save does not drop it.
local snap = { pos = { questWatch = { 10, 10 }, gryphonLeft = { 1, 2 } }, scale = {} }
KeepGlobal(snap)
Check(snap.pos.questWatch[1] == 50 and snap.pos.questWatch[2] == 60 and snap.scale.questWatch == 1.2,
    "saved on a preset: the watch's new place and size kept")
Check(snap.pos.gryphonLeft[1] == 1, "the gryphons' unsaved places left for the new layout to take")
Check(mode:find("KeepGlobal(gameSaved)", 1, true) ~= nil and mode:find("else KeepGlobal(gameSaved) end", 1, true) ~= nil,
    "both the game's Save and its Save and Exit keep it")

if failed > 0 then
    print(string.format("watch edit mode: %d failed", failed))
    os.exit(1)
end
print("watch edit mode: ok")
