-- Offline test under Lua 5.4: the spellbook's "What can I train?" tab turns to its page in a fight
-- (Modules/ClassicUIForever_Windows/SpellBook.lua TrainTab_OnClick, PlaceTrainPad, FollowLayer). In a fight the book's
-- casting buttons stand on a secure layer over the page, and the tab did nothing at all there (the author, 2026-12-03:
-- "i cant open what can i train from spellbook in combat"). A pad of the layer's over the tab now takes the layer down
-- by a secure click and then runs the tab's work; the tab itself still does nothing under a layer that is up; and the
-- book's key, pressed on that page in a fight, gives the page back to the layer it raised.
-- Run from the addon root: lua tools/tests/book_train_tab_fight_test.lua (CI runs every tools/tests/*_test.lua).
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

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Windows/SpellBook.lua", "r"))
local source = handle:read("a"):gsub("\r\n", "\n")
handle:close()
local function Cut(head)
    local first = assert(source:find(head, 1, true), head .. " is in SpellBook.lua")
    local last = assert(source:find("\nend\n", first, true))
    return source:sub(first, last + 4)
end

-- The world the three functions see.
local fight, layerUp, ownWindow, attached, listThere = false, false, false, true, true
local refreshes, sounds, windows, hides, shows, checked = 0, 0, 0, 0, 0, nil
local state = { training = false }
local book = {
    LayerUp = function() return layerUp end,
    Refresh = function()
        refreshes = refreshes + 1
        -- The book's own rule (Refresh): the page yields to a layer a fight holds up.
        if fight and state.training and layerUp then state.training = false end
    end,
    IsShown = function() return true end,
    Clicks = { name = "layer", fcuiLinked = true },
}
local ns = {
    TrainingOwnWindow = function() return ownWindow end,
    TrainingAttached = function() return attached end,
    TrainingList = function() return listThere and {} or nil end,
    ToggleTrainingWindow = function() windows = windows + 1 end,
    SetPointOnce = function(region, ...) region.point = { ... } end,
}
local env = setmetatable({
    ns = ns, state = state, book = book, active = true,
    InCombatLockdown = function() return fight end,
    PlaySound = function() sounds = sounds + 1 end, SOUNDKIT = { IG_ABILITY_PAGE_TURN = 1 },
    Show = function() shows = shows + 1 end,
    -- The book's own Hide: in a fight it stays over a layer that is up (only a secure click drops it).
    Hide = function() hides = hides + 1 end,
    Toggle = function() end,
}, { __index = _G })
local TrainTab_OnClick, PlaceTrainPad, FollowLayer = assert(load(Cut("local function TrainTab_OnClick(self)")
    .. Cut("local function PlaceTrainPad(f, there)") .. Cut("local function FollowLayer(_, _, down)")
    .. "return TrainTab_OnClick, PlaceTrainPad, FollowLayer", "@Modules/ClassicUIForever_Windows/SpellBook.lua", "t", env))()
local tab = { SetChecked = function(_, on) checked = on end }
local function Reset()
    refreshes, sounds, windows, hides, shows, checked = 0, 0, 0, 0, 0, nil
    state.training = false
end

-- The tab's click.
Reset()
fight, layerUp = false, true
TrainTab_OnClick(tab)
Check(state.training and refreshes == 1 and sounds == 1, "out of a fight the tab turns to the list's page")
Reset()
fight, layerUp = true, true
TrainTab_OnClick(tab)
Check(not state.training and refreshes == 0 and checked == false, "in a fight under a layer that is up the tab itself does nothing")
Reset()
fight, layerUp = true, false
TrainTab_OnClick(tab)
Check(state.training and refreshes == 1, "in a fight with the layer down (its pad's click took it) the page turns")
Reset()
listThere = false
TrainTab_OnClick(tab)
Check(not state.training and refreshes == 0, "no list to show: nothing turns")
listThere = true
Reset()
ownWindow, attached = true, false
fight, layerUp = true, true
TrainTab_OnClick(tab)
Check(windows == 1 and not state.training and checked == false, "its own window picked: the tab shows that window, in a fight too")
ownWindow, attached = false, true

-- The pad over the tab: the layer's, on the tab's spot from the book's corner.
local pad = { SetShown = function(self, on) self.shown = on end }
local f = { TrainPad = pad, Clicks = book.Clicks, TrainTab = { GetLeft = function() return 468 end, GetTop = function() return 520 end },
    GetLeft = function() return 100 end, GetTop = function() return 700 end }
fight = false
PlaceTrainPad(f, true)
Check(pad.shown == true and pad.point and pad.point[1] == "TOPLEFT" and pad.point[2] == book.Clicks and pad.point[4] == 368
    and pad.point[5] == -180, "out of a fight the pad stands on the tab's spot, hung on the layer")
Check(f.TrainTab.padPress == pad, "and the gamepad's press on the tab goes to the pad")
attached = false
PlaceTrainPad(f, true)
Check(pad.shown == false and f.TrainTab.padPress == nil,
    "the list not yet in the book: no pad (a fight builds no list), and the gamepad presses the tab itself")
attached = true
PlaceTrainPad(f, false)
Check(pad.shown == false, "the tab not up: no pad")
pad.shown, pad.point = "as it was", nil
fight = true
PlaceTrainPad(f, true)
Check(pad.shown == "as it was" and pad.point == nil, "in a fight the pad is left alone: it is a protected frame")
f.TrainPad = nil
Check(pcall(PlaceTrainPad, f, true), "a book with no pad (the layer not yet linked): no error")

-- The book's key on the trainer list's page.
Reset()
state.training, fight, layerUp = true, true, true
FollowLayer(nil, nil, false)
Check(hides == 1 and refreshes == 1 and state.training == false,
    "in a fight the key raised the layer under the list's page: the page gives way to the spells (" .. refreshes .. " refresh)")
Reset()
state.training, fight, layerUp = true, false, true
FollowLayer(nil, nil, false)
Check(hides == 1 and refreshes == 0, "out of a fight that press shuts the book, as before")
Reset()
state.training, fight, layerUp = false, true, true
FollowLayer(nil, nil, false)
Check(shows == 1 and hides == 0 and refreshes == 0, "on a spells page the key's press shows the book, as before")
FollowLayer(nil, nil, true)
Check(shows == 1, "the press's down half does nothing")

-- The wiring in the book's build.
Check(source:find('f.TrainTab:SetScript("OnClick", TrainTab_OnClick)', 1, true) ~= nil, "the tab's click is that function")
Check(source:find('f.TrainPad = LayerPad(f.TrainTab, w, h, "TOPLEFT", 0, 0, function() TrainTab_OnClick(f.TrainTab) end)', 1, true) ~= nil,
    "its pad is one of the layer's pads (the secure click takes the layer down), running the tab's work after")
Check(source:find("PlaceTrainPad(self, there)", 1, true) ~= nil, "the pad is placed as the tabs are laid")

Check(source:find("ns.CarryTrainingList(self, state.training)", 1, true) ~= nil, "the list is carried in as the tabs are laid")

-- The list carried into the book ahead of a fight (BookTraining.lua CarryTrainingList): once a session, out of a fight.
do
    local handle2 = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Windows/BookTraining.lua", "r"))
    local text = handle2:read("a"):gsub("\r\n", "\n")
    handle2:close()
    local first = assert(text:find("local carryTried = false", 1, true), "CarryTrainingList is in BookTraining.lua")
    local last = assert(text:find("\nend\n", first, true))
    local function World(opts)
        local w = { tries = 0, hidden = 0, windowHidden = 0 }
        local carried = { Hide = function() w.hidden = w.hidden + 1 end }
        local globals = { WhatsTrainingFloatingFrame = opts.windowBefore and {} or nil }
        local n = { TrainingOwnWindow = function() return opts.own == true end }
        n.TrainingList = function()
            w.tries = w.tries + 1
            if opts.givesWindowOnly then globals.WhatsTrainingFloatingFrame = { Hide = function() w.windowHidden = w.windowHidden + 1 end } end
            return opts.gives ~= false and not opts.givesWindowOnly and carried or nil
        end
        w.inFight = opts.fight == true
        local e = setmetatable({ ns = n, _G = globals, InCombatLockdown = function() return w.inFight end }, { __index = _G })
        assert(load("local list = ...\n" .. text:sub(first, last + 4), "@BookTraining.lua", "t", e))(opts.list)
        w.Carry = function(pageUp) n.CarryTrainingList({}, pageUp) end
        return w
    end
    local w = World({})
    w.Carry(false)
    w.Carry(false)
    Check(w.tries == 1 and w.hidden == 1, "carried once a session and put away, its page not being up (" .. w.tries .. " tries)")
    w = World({})
    w.Carry(true)
    Check(w.tries == 1 and w.hidden == 0, "with its page up it is left showing")
    w = World({ fight = true })
    w.Carry(false)
    Check(w.tries == 0, "not in a fight")
    w.inFight = false
    w.Carry(false)
    Check(w.tries == 1, "and still owed after it")
    w = World({ own = true })
    w.Carry(false)
    Check(w.tries == 0, "not with its own window picked")
    w = World({ list = {} })
    w.Carry(false)
    Check(w.tries == 0, "not when it is in the book already")
    w = World({ givesWindowOnly = true })
    w.Carry(false)
    w.Carry(false)
    Check(w.tries == 1 and w.windowHidden == 1, "a window that came up and gave no list is put away, and not asked for again")
end

if failed > 0 then
    print(string.format("book train tab in a fight: %d failed", failed))
    os.exit(1)
end
print("book train tab in a fight: ok")
