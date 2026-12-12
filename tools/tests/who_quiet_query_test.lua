-- Offline test under Lua 5.4 for our Who window and /who results it did not ask for (#297): with another addon that
-- looks players up on, the window kept opening every half minute or so. That addon asks the server quietly; our window
-- opened on every result (WHO_LIST_UPDATE). The game opens its own list only when asked (ShowWhoPanel, its finder's Who page shown);
-- ours now opens on those, and a result only fills it while it is up.
-- The real handlers are cut out of Modules/ClassicUIForever_Windows/WhoList.lua and run on stubs.
-- Run from the addon root: lua tools/tests/who_quiet_query_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Windows/WhoList.lua", "r"))
local source = handle:read("a")
handle:close()
local first = source:find("    -- Results fill ours while it is up", 1, true)
local last = first and source:find("    -- /who, the Who key or a finder reopened", first, true)
Check(first and last, "the who result handler and the ShowWhoPanel hook are in the file")
if not (first and last) then os.exit(1) end

-- The stub world: our panel, the event, the game's ShowWhoPanel and its post hook.
local events, hooks = {}, {}
local opened, refreshed = 0, 0
local panel = { visible = false }
function panel:IsVisible() return self.visible end
local env = setmetatable({
    active = true,
    panel = panel,
    S = { WhoInFinder = function() return false end },
    HideBlizzardPanels = function() end,
    DressWindow = function() end,
    Refresh = function() refreshed = refreshed + 1 end,
    FrontAgain = function() end,
    ShowWhoPanel = function() end,
    ns = {
        HookGlobal = function(name, fn) hooks[name] = fn return true end,
        EventFrame = function(event, fn) events[event] = fn end,
        OpenWhoList = function() opened = opened + 1 panel.visible = true return true end,
        Sched = { NextFrame = function() end },
    },
}, { __index = _G })
env._G = env
assert(load(source:sub(first, last - 1), "who handlers", "t", env))()

local Result, AskedFor = events.WHO_LIST_UPDATE, hooks.ShowWhoPanel
Check(Result ~= nil and AskedFor ~= nil, "a result handler and a hook on the game's ShowWhoPanel")

-- Another addon's quiet query, our window shut: nothing opens.
for _ = 1, 5 do Result() end
Check(opened == 0 and refreshed == 0, "five quiet who results with our window shut: it stays shut")

-- The game asks for its who list (a /who with more results than chat takes): ours opens instead.
AskedFor()
Check(opened == 1 and panel.visible, "the game's ShowWhoPanel opens ours")

-- Results while ours is up fill it, and open nothing more.
Result()
Check(refreshed == 1 and opened == 1, "a result while ours is up fills it")

-- Shut again: the next quiet result leaves it shut.
panel.visible = false
Result()
Check(opened == 1 and refreshed == 1, "shut again, a quiet result leaves it shut")

-- Our Who off (the module off) or left in the game's finder: the hook stands down.
env.active = false
AskedFor()
Check(opened == 1, "with our Who off, the game's own list answers")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("who_quiet_query_test: ok")
