-- Offline test under Lua 5.4 for the window list (UI/WindowList.lua): every game window in it says when it is ours
-- (dressed), so nothing of ours (place, size, lock, grip, drag strip, hooks) goes on it while its restyle is off (#192:
-- the map's lock and reset showed on the game's own map).
-- Run from the addon root: lua tools/tests/window_dressed_test.lua (CI runs every tools/tests/*_test.lua).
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

local ns = { L = setmetatable({}, { __index = function(_, k) return k end }), OnForever = function() return true end,
    db = { worldMap = false }, ModuleInForce = function() return false end, panels = { Dressing = function() return false end },
    ModuleKeyOff = function() return false end }
assert(loadfile(ROOT .. "/UI/WindowList.lua"))("ClassicUIForever", ns)

local seen = 0
for _, entry in ipairs(ns.WINDOW_LIST) do
    if entry.client or entry.quests then
        seen = seen + 1
        Check(type(entry.dressed) == "function", entry.key .. ": a game window with no dressed()")
        if type(entry.dressed) == "function" then
            Check(not entry.dressed(), entry.key .. ": dressed with every restyle off")
        end
    end
end
Check(seen >= 9, "the game windows are listed (saw " .. seen .. ")")

-- Each turns ours with its own restyle.
ns.ModuleInForce = function(key) return key == "characterSheet" end
local byKey = {}
for _, entry in ipairs(ns.WINDOW_LIST) do byKey[entry.key] = entry end
Check(byKey.character.dressed() and not byKey.social.dressed(), "the sheet's restyle dresses the character window alone")
ns.ModuleInForce = function() return false end
ns.panels.Dressing = function(key) return key == "panelSocial" end
Check(byKey.social.dressed() and not byKey.questGiver.dressed(), "Classic style windows' social box dresses social alone")
ns.db.worldMap = true
Check(byKey.map.dressed(), "the classic map dresses the map")
-- A module addon off: its windows and pieces are the game's (World Map), or have no frame of ours (the quest watch).
ns.ModuleKeyOff = function(key) return key == "worldMap" end
Check(not byKey.map.dressed(), "the World Map module off: the map is the game's, none of our place or size on it")
ns.ModuleKeyOff = function() return false end
Check(not byKey.questWatch.dressed(), "the quest watch has no box without its module's layer")
ns.LayQuestWatch = function() end
Check(byKey.questWatch.dressed(), "and has it with the module loaded")
ns.LayQuestWatch = nil
-- The quest log is the Windows and Menus module's own frame: no box with that module off, its box with it on.
ns.ModuleKeyOff = function(key) return key == "questLog" end
Check(not byKey.questLog.dressed(), "the Windows and Menus module off: no quest log box")
ns.ModuleKeyOff = function() return false end
Check(byKey.questLog.dressed(), "the module on: the quest log has its box")
-- The shop and the trainer: sized and placed by the player only while their own restyle is on.
ns.panels.Dressing = function(key) return key == "panelMerchant" end
Check(byKey.merchant and byKey.merchant.dressed() and not byKey.trainer.dressed(), "the shop's box dresses the shop alone")
ns.panels.Dressing = function() return false end
ns.ModuleInForce = function(key) return key == "trainer" end
Check(byKey.trainer.dressed() and not byKey.merchant.dressed(), "the classic trainer dresses the trainer alone")
Check(byKey.merchant.name == "MerchantFrame" and byKey.trainer.name == "ClassTrainerFrame", "each names the game's window")
-- An NPC's windows open one at a time on one spot: the gossip, shop and trainer windows wear the quest giver's place and size.
for _, key in ipairs({ "gossip", "merchant", "trainer" }) do
    local entry = byKey[key]
    Check(entry.follows == "questGiver" and entry.followSize == true and entry.followIf == nil
        and entry.followX == 0 and entry.followY == 0, key .. ": shares the quest giver's place and size")
end
-- No list entry carries the old page flag: sharing the size is what folds a window into its leader's row.
for _, entry in ipairs(ns.WINDOW_LIST) do Check(entry.page == nil, entry.key .. ": no page flag") end

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("window_dressed_test: ok")
