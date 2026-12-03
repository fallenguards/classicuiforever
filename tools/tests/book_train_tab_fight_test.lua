-- Offline test under Lua 5.4: the spellbook's "What can I train?" tab turns to its page in a fight
-- (Modules/ClassicUIForever_Windows/SpellBook.lua TrainTab_OnClick, PlaceTrainPad, FollowLayer). In a fight the book's
-- casting buttons stand on a secure layer over the page, and the tab did nothing at all there (the author, 2026-12-03:
-- "i cant open what can i train from spellbook in combat"). A pad of the layer's over the tab now takes the layer down
-- by a secure click and then runs the tab's work, building the list there if the session has not yet (a book first
-- opened in a fight); the tab itself still does nothing under a layer that is up; and the book's key, pressed on that
-- page in a fight, gives the page back to the layer it raised.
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
    .. assert(source:match("\n(local TRAIN_TAB_X, TRAIN_TAB_Y, TRAIN_TAB_GAP = [^\n]+\n)"), "the tab's spot is named")
    .. Cut("local function PlaceTrainPad(f, there, above)") .. Cut("local function FollowLayer(_, _, down)")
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
local drawn = true
local f = { TrainPad = pad, Clicks = book.Clicks,
    TrainTab = { GetLeft = function() return drawn and 468 or nil end, GetTop = function() return drawn and 520 or nil end,
        GetHeight = function() return 32 end },
    GetLeft = function() return drawn and 100 or nil end, GetTop = function() return drawn and 700 or nil end,
    GetWidth = function() return 384 end }
fight = false
PlaceTrainPad(f, true)
Check(pad.shown == true and pad.point and pad.point[1] == "TOPLEFT" and pad.point[2] == book.Clicks and pad.point[4] == 368
    and pad.point[5] == -180, "out of a fight the pad stands on the tab's spot, hung on the layer")
Check(f.TrainTab.padPress == pad, "and the gamepad's press on the tab goes to the pad")
-- A fresh session, the list never yet built: the pad stands all the same, and its click in a fight builds the list.
attached = false
PlaceTrainPad(f, true)
Check(pad.shown == true and f.TrainTab.padPress == pad, "the list not yet built: the pad stands (a book first opened in a fight)")
Reset()
fight, layerUp = true, false   -- the pad's secure click has taken the layer down
TrainTab_OnClick(tab)
Check(state.training and refreshes == 1, "and the tab's work after it builds the list in the fight and turns the page")
Reset()
listThere = false
TrainTab_OnClick(tab)
Check(not state.training and refreshes == 0 and checked == false,
    "a list that cannot be built there: nothing turns (the book's key raises the layer again)")
listThere, fight = true, false
-- The list's own window picked (and no page in the book yet): the tab shows that window, no layer comes down for it.
ownWindow = true
PlaceTrainPad(f, true)
Check(pad.shown == false and f.TrainTab.padPress == nil, "its own window picked: no pad, the gamepad presses the tab itself")
attached = true
PlaceTrainPad(f, true)
Check(pad.shown == true, "its own window picked but its page already in the book: the pad stands for the page")
ownWindow = false
-- A book built at login and not yet drawn has no place to read: the pad goes to the tab's own spot, by its numbers.
drawn = false
PlaceTrainPad(f, true, 3)
Check(pad.shown == true and pad.point[4] == 384 - 32 and pad.point[5] == -65 - 3 * (32 + 17),
    "a book not yet drawn: the pad on the tab's spot under three skill tabs (" .. tostring(pad.point[4]) .. ", " .. tostring(pad.point[5]) .. ")")
PlaceTrainPad(f, true, 0)
Check(pad.point[5] == -65, "and at the column's top with no skill tab up")
drawn = true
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
Check(source:find("PlaceTrainPad(self, there, shown)", 1, true) ~= nil, "the pad is placed as the tabs are laid")
Check(source:find("ns.SafeCall(book.Refresh, book)", 1, true) ~= nil, "and the book is built and laid at login, out of a fight")

if failed > 0 then
    print(string.format("book train tab in a fight: %d failed", failed))
    os.exit(1)
end
print("book train tab in a fight: ok")
