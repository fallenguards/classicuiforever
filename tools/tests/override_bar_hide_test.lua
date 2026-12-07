-- Offline test under Lua 5.4 for the bars' holders while the game's override bar is up (a vehicle's or a quest's own bar)
-- (Modules/ClassicUIForever_ActionBars/BandBars.lua Driver). The game hides bar 1, the stance bar and every extra bar
-- there (ActionBarController, MultiActionBar_Update); ours hid bar 1 and the stance bar only.
-- Run from the addon root: lua tools/tests/override_bar_hide_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandBars.lua", "r"))
local source = handle:read("a")
handle:close()

local body = source:match("(local OVERRIDE_HIDE = .-\nlocal function Driver%(bar%)\n.-\nend)\n")
Check(body ~= nil, "the override rule and Driver are found")
Check(source:find('local driver = Driver(bar) or driverOf[bar] or "hide"', 1, true) ~= nil,
    "a bar off only by the override state keeps the rule its holder has")

local main, stance, pet, possess = { name = "main" }, { name = "stance" }, { name = "pet" }, { name = "possess" }
local function Bar(shownExternal, visibility)
    return { isShownExternal = shownExternal, visibility = visibility, IsShown = function() return shownExternal end }
end

-- normal: false while the game's bar controller is in its override state; nil: a client without that state.
local function Rule(bar, normal, db)
    local globals = {}
    if normal ~= nil then
        globals.LE_ACTIONBAR_STATE_OVERRIDE = 2
        globals.ActionBarController_GetCurrentActionBarState = function() return normal and 1 or 2 end
    end
    local env = { _G = globals, type = type, PetActionBar = pet, PossessActionBar = possess, StanceBar = stance,
        VISIBILITY = { InCombat = "[combat] show; hide", OutOfCombat = "[combat] hide; show" }, B = {},
        ns = { db = db or {}, GetMainBar = function() return main end } }
    local chunk = assert(load(body .. "\nreturn Driver(...)", "Driver", "t", env))
    return chunk(bar)
end

local HIDE = "[petbattle][overridebar][vehicleui] hide; "
stance.IsShown = function() return true end

Check(Rule(main, true) == HIDE .. "show", "bar 1 hides in a pet battle, with an override bar and in a vehicle")
Check(Rule(stance, true) == HIDE .. "show", "the stance bar too")
Check(Rule(Bar(true), true) == HIDE .. "show", "an extra bar hides with them (it stayed up before)")
Check(Rule(Bar(true, "InCombat"), true) == HIDE .. "[combat] show; hide", "its own In Combat rule follows the hide")
Check(Rule(Bar(true, "OutOfCombat"), true) == HIDE .. "[combat] hide; show", "and Out of Combat")
Check(Rule(Bar(true, "Hidden"), true) == "hide", "a bar set Hidden stays hidden")
Check(Rule(Bar(false), true) == "hide", "a bar the player turned off is hidden outright")

-- In the override state the game has every extra bar hidden: that is not the player's pick.
Check(Rule(Bar(false), false) == nil, "an extra bar the game hid for its override bar keeps its rule")
Check(Rule(Bar(false, "Hidden"), false) == "hide", "one set Hidden is still hidden outright there")
Check(Rule(Bar(true), false) == HIDE .. "show", "one still shown there takes the rule")
stance.IsShown = function() return false end
Check(Rule(stance, false) == nil, "the stance bar the game hid there keeps its rule")
Check(Rule(stance, true) == "hide", "the stance bar hidden in the normal state is hidden outright")
Check(Rule(stance, true, { hideStanceBar = true }) == "hide", "Hide stance bar wins")
Check(Rule(Bar(false), nil) == "hide", "a client without the state test: as before")

Check(Rule(pet, true) == "[petbattle][overridebar][vehicleui][possessbar] hide; [@pet,exists] show; hide", "the pet bar's rule is untouched")
-- A driven vehicle counts as possessed: the rule showed the possess bar's frame beside the game's vehicle bar.
Check(Rule(possess, true) == HIDE .. "[possessbar] show; hide", "the possess bar hides with them, else shows while possessing")
Check(source:find("holder:SetAlpha(B.veiled and 0 or bar:GetAlpha()", 1, true) ~= nil, "a holder laid while the band is unseen stays unseen")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("override_bar_hide_test: all checks passed")
