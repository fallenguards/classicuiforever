-- Offline test under Lua 5.4 for the frames the band's row watch looks at (Modules/ClassicUIForever_ActionBars/
-- BandWatch.lua RowFrames and the tripwire's ends). On retail the bags "bounced out of their slots" on each item pickup
-- and drop (2026-12-06): the game re-lays its bag bar on CURSOR_CHANGED with the bag buttons' anchors as ours, so only
-- the reagent bag's anchor tells, and that bag was dropped from the list: the list was built from the frames
-- themselves, and it ended at the key ring retail lacks. The real functions are read from the source and run.
-- Run from the addon root: lua tools/tests/bag_row_watch_test.lua (CI runs every tools/tests/*_test.lua).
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

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandWatch.lua", "r"))
local source = handle:read("a")
handle:close()

local rowFrames = source:match("(local function RowFrames%(%)\n.-\nend)\n")
Check(rowFrames ~= nil, "BandWatch.lua's RowFrames is found")

local BAG_BUTTONS = { "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot" }

-- The row list on a client with these extra frames; micro: its micro buttons.
local function Rows(globals, micro)
    local env = { _G = globals, ipairs = ipairs, BAG_BUTTONS = BAG_BUTTONS, MicroButtonList = function() return micro end }
    setmetatable(env, { __index = globals })
    local chunk = assert(load("local rowList\n" .. rowFrames .. "\nreturn RowFrames()", "RowFrames", "t", env))
    return chunk()
end
local function Has(list, frame)
    for _, each in ipairs(list) do
        if each == frame then return true end
    end
    return false
end

if rowFrames then
    local bags = {}
    for _, name in ipairs(BAG_BUTTONS) do bags[name] = { name = name } end
    local reagent, keyRing, micro = { name = "reagent" }, { name = "key ring" }, { { name = "micro" } }

    -- Retail: a reagent bag and no key ring.
    local retail = { CharacterReagentBag0Slot = reagent }
    for k, v in pairs(bags) do retail[k] = v end
    local list = Rows(retail, micro)
    Check(Has(list, reagent), "with no key ring the reagent bag is still watched")
    Check(#list == 5 + 1 + 1, "five bags, the reagent bag and the micro button: " .. #list)

    -- Both.
    local both = { CharacterReagentBag0Slot = reagent, KeyRingButton = keyRing }
    for k, v in pairs(bags) do both[k] = v end
    list = Rows(both, micro)
    Check(Has(list, reagent) and Has(list, keyRing), "with a key ring both are watched")

    -- A key ring alone, and neither.
    local ring = { KeyRingButton = keyRing }
    for k, v in pairs(bags) do ring[k] = v end
    list = Rows(ring, micro)
    Check(Has(list, keyRing) and #list == 7, "a key ring and no reagent bag")
    list = Rows(bags, micro)
    Check(#list == 6, "neither: the bags and the micro button alone")
end

-- The tripwire's own short list already goes by name; it reads each frame's mark from the row list's.
Check(source:find('for _, name in ipairs({ BAG_BUTTONS[1], BAG_BUTTONS[#BAG_BUTTONS], "KeyRingButton", "CharacterReagentBag0Slot" }) do', 1, true) ~= nil,
    "the tripwire's ends go by name")
Check(source:find("ipairs({ KeyRingButton", 1, true) == nil, "no list of the frames themselves is left to end at a missing one")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("bag_row_watch_test: all checks passed")
