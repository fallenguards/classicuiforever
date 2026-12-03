-- Offline test under Lua 5.4 for a recipe that costs no reagents in the old trade skill window (GH #345 and a second
-- report, 2026-11-30: "as rogue if you get the reagent economy talent you're unable to create poisons the button is
-- greyed out"). The Legacy talent Reagent Economy takes the reagents off a rogue's poisons. The window counted how many
-- the reagents in reach make; with nothing to count it fell back to the client's numAvailable, empty on Forever, read
-- that as "makes none" and grayed Create and Create All. The game's own page asks C_TradeSkillUI.HasNoReagentCost and
-- then offers Create alone, one at a time (Blizzard_ProfessionsCrafting.lua ValidateControls).
-- The real Modules/ClassicUIForever_Windows/TradeSkillReagents.lua is loaded whole, and the real Craft of Modules/ClassicUIForever_Windows/TradeSkill.lua is run.
-- Run from the addon root: lua tools/tests/trade_free_recipe_test.lua (CI runs every tools/tests/*_test.lua).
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

---------------------------------------------------------------- the game

local BASIC = 1
local DUST, VIAL = 2928, 3371
local POISON, FREE_POISON, STALE_POISON, HERB_NODE, ZERO_SLOT = 5763, 8694, 3420, 2366, 99
local bags = {}
local schematics = {
    [POISON] = { reagentSlotSchematics = {
        { reagentType = BASIC, quantityRequired = 1, reagents = { { itemID = DUST } } },
        { reagentType = BASIC, quantityRequired = 1, reagents = { { itemID = VIAL } } },
    } },
    -- Under Reagent Economy: nothing to pay.
    [FREE_POISON] = { reagentSlotSchematics = {} },
    [STALE_POISON] = { reagentSlotSchematics = {
        { reagentType = BASIC, quantityRequired = 1, reagents = { { itemID = DUST } } },
    } },
    [HERB_NODE] = { reagentSlotSchematics = {} },
    [ZERO_SLOT] = { reagentSlotSchematics = {
        { reagentType = BASIC, quantityRequired = 0, reagents = { { itemID = DUST } } },
    } },
}
local noCost, askErrors, haveAsk = {}, false, true
local crafted = {}
local api = {
    GetRecipeSchematic = function(recipeID) return schematics[recipeID] end,
    CraftRecipe = function(recipeID, count) crafted[#crafted + 1] = { recipeID, count } end,
}
local function Ask(recipeID)
    if askErrors then error("refused") end
    return noCost[recipeID] == true
end
local env = setmetatable({
    Enum = { CraftingReagentType = { Basic = BASIC }, TradeskillSlotDataType = { ModifiedReagent = 7 } },
    C_Item = { GetItemCount = function(itemID) return bags[itemID] or 0 end },
    C_TradeSkillUI = setmetatable({}, { __index = function(_, key)
        if key == "HasNoReagentCost" then return haveAsk and Ask or nil end
        return api[key]
    end }),
}, { __index = _G })
rawset(env, "_G", env)

local ns = { OnForever = function() return true end, EMPTY = {}, IsSecret = function() return false end }
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/TradeSkillReagents.lua", "t", env))("ClassicUIForever", ns)
local R = ns.tradeReagents

local function Info(recipeID, more)
    local info = { recipeID = recipeID, learned = true, numAvailable = 0 }
    for k, v in pairs(more or {}) do info[k] = v end
    return info
end
local function Buttons(info, gameOnly) return R.Buttons(info, R.Read(info.recipeID) or false, gameOnly) end

---------------------------------------------------------------- a recipe with reagents, as before

bags = { [DUST] = 3, [VIAL] = 5 }
local poison = Info(POISON)
local can, all = Buttons(poison)
Check(R.Makes(poison, R.Read(POISON)) == 3 and can and all, "a poison with reagents for three: Create and Create All, as before")
Check(R.CraftCount(poison, R.Read(POISON), 10) == 3 and R.CraftCount(poison, R.Read(POISON), 2) == 2,
    "its count runs to what the reagents make, as before")
bags = {}
can, all = Buttons(poison)
Check(not can and not all, "the same poison with no reagents in the bags: both gray, as before")
Check(R.Free(poison, R.Read(POISON)) == false, "and it is no free recipe")

---------------------------------------------------------------- Reagent Economy: no cost

noCost[FREE_POISON] = true
local free = Info(FREE_POISON)
can, all = Buttons(free)
Check(can == true, "a poison with no reagent cost and empty bags: Create works")
Check(all == false, "Create All stays gray: the game's page offers Create alone for it")
Check(R.CraftCount(free, R.Read(FREE_POISON), 20) == 1, "one press makes one, whatever the count box holds")

-- A client without the game's question, or one that answers no: the needs read empty all the same.
haveAsk = false
can = Buttons(free)
Check(can == true, "without C_TradeSkillUI.HasNoReagentCost: needs with nothing to pay still mean Create works")
haveAsk, noCost[FREE_POISON] = true, nil
can = Buttons(free)
Check(can == true, "the game answering no while the needs read empty: Create works")
askErrors = true
can = Buttons(free)
Check(can == true, "the question erroring: the needs decide")
askErrors = false
can = Buttons(Info(ZERO_SLOT))
Check(can == true, "a slot that asks for none of its reagent: nothing to pay")

-- The talent picked with the window's needs read before it: the game's answer wins over the old needs.
noCost[STALE_POISON] = true
local stale = Info(STALE_POISON)
local oldNeeds = R.Read(STALE_POISON)
can, all = R.Buttons(stale, oldNeeds, false)
Check(can == true and all == false and R.CraftCount(stale, oldNeeds, 5) == 1,
    "the game says no cost while older needs still list a reagent: Create works, one at a time")

---------------------------------------------------------------- still gray where it should be

noCost[FREE_POISON] = true
Check(Buttons(Info(FREE_POISON, { learned = false })) == false, "a free recipe not learned: gray")
Check(Buttons(Info(FREE_POISON, { disabled = true })) == false, "a free recipe the game disables: gray")
Check(Buttons(free, true) == false, "a recipe only the game's page runs: gray")
Check(Buttons(Info(HERB_NODE, { isGatheringRecipe = true })) == false, "a gathering entry with no reagents: gray, never called free")
Check(Buttons(Info(HERB_NODE, { isDummyRecipe = true })) == false, "a dummy entry: gray")
noCost[FREE_POISON] = nil
Check(R.Buttons(Info(POISON, { numAvailable = 2 }), false, false) == true,
    "needs that cannot be read: the client's own count decides, as before")
Check(R.Buttons(Info(POISON), false, false) == false and R.Free(Info(POISON), false) == false,
    "unreadable needs and no count from the client: gray, not free")

-- The dev addon's view (/fcuidev nocost): any recipe read as one with nothing to pay, to see the window without a rogue.
bags = {}
ns.DevNoCost = true
can, all = Buttons(poison)
Check(can == true and all == false, "the dev addon's no-cost view: a poison with empty bags shows Create on, Create All gray")
ns.DevNoCost = nil
can = Buttons(poison)
Check(can == false, "the view off: it counts its reagents again")

---------------------------------------------------------------- the window's own Create (Modules/ClassicUIForever_Windows/TradeSkill.lua Craft)

local trade = Source("/Modules/ClassicUIForever_Windows/TradeSkill.lua")
local first = assert(trade:find("local function Craft(all)", 1, true), "Craft is in the file")
local last = assert(trade:find("\nend\n", first, true))
local picked, box = free, 7
local panel = { count = { GetNumber = function() return box end, SetNumber = function(_, n) box = n end, ClearFocus = function() end } }
local needsOf = function(recipeID) return R.Read(recipeID) or false end
local Craft = assert(load("local SelectedInfo, Craftable, panel, R, Needs, reagentsOf = ...\n" .. trade:sub(first, last + 4)
    .. "\nreturn Craft", "@Modules/ClassicUIForever_Windows/TradeSkill.lua", "t", env))(function() return picked end,
    function(info) return R.Makes(info, needsOf(info.recipeID)) end, panel, R, needsOf, {})

noCost[FREE_POISON] = true
Craft(false)
Check(#crafted == 1 and crafted[1][1] == FREE_POISON and crafted[1][2] == 1 and box == 1,
    "Create on a free poison with 7 in the count box: the game is asked for one")
picked, box = poison, 2
bags = { [DUST] = 3, [VIAL] = 5 }
Craft(false)
Check(crafted[2][1] == POISON and crafted[2][2] == 2, "Create on a poison with reagents: the count asked for, as before")
Craft(true)
Check(crafted[3][2] == 3, "Create All on it: all the reagents make, as before")

-- The detail's buttons take the helper's two answers.
Check(trade:find("local can, all = R.Buttons(info, Needs(info.recipeID), gameOnly)", 1, true) ~= nil
    and trade:find("panel.create:SetEnabled(can)", 1, true) ~= nil and trade:find("panel.createAll:SetEnabled(all)", 1, true) ~= nil,
    "the window's Create and Create All are set from those answers")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("trade_free_recipe_test: ok")
