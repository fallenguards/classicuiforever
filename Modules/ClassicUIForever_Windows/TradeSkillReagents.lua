local _, ns = ...

-- The old trade skill window's reagent sums (Skills/TradeSkill.lua): a slot's needs and what is in reach, the list a
-- craft hands the game, and on retail the expansion whose recipes show.

local R = {}
ns.tradeReagents = R

local RETAIL = not ns.OnForever()
local EMPTY = ns.EMPTY
local BASIC = Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
local TIERED = Enum.TradeskillSlotDataType and Enum.TradeskillSlotDataType.ModifiedReagent

-- Forever: bags only (the bank offered crafts crafting cannot reach). Retail crafts from the banks too, as its page counts.
local function Count(itemID)
    if RETAIL then return C_Item.GetItemCount(itemID, true, false, true, true) or 0 end
    return C_Item.GetItemCount(itemID, false, false, false) or 0
end

function R.IsBasic(slot)
    return BASIC == nil or slot.reagentType == BASIC
end

-- Every tier of a slot's reagent counts as one.
function R.Have(slot)
    local total = 0
    for _, reagent in ipairs(slot.reagents or EMPTY) do
        if reagent.itemID then total = total + Count(reagent.itemID) end
    end
    return total
end

-- Basic slots as { itemID shown, quantity (may be 0), slot }; nil if the schematic is unreadable.
-- ns.DevNoCost: the dev addon's view of every recipe as one with nothing to pay (/fcuidev nocost).
function R.Read(recipeID)
    if ns.DevNoCost then return {} end
    local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
    if not ok or not schematic or not schematic.reagentSlotSchematics then return nil end
    local list = {}
    for _, slot in ipairs(schematic.reagentSlotSchematics) do
        local first = slot.reagents and slot.reagents[1]
        if R.IsBasic(slot) and first and first.itemID then
            list[#list + 1] = { first.itemID, slot.quantityRequired or 0, slot }
        end
    end
    return list
end

-- How many the reagents in reach make. The client's numAvailable is empty on Forever (no counts): the fallback only,
-- for needs that cannot be read or hold nothing to count.
function R.Makes(info, needs)
    if not info or not info.recipeID then return 0 end
    local best = info.numAvailable or 0
    if not needs then return best end
    local count
    for _, need in ipairs(needs) do
        if need[2] > 0 then
            local makes = math.floor(R.Have(need[3]) / need[2])
            if not count or makes < count then count = makes end
        end
    end
    return count or best
end

-- A recipe that costs no reagents (a rogue's poisons under the Legacy talent Reagent Economy): the game says so, or
-- its needs read with nothing to pay. Never a recipe the game's page will not run either.
function R.Free(info, needs)
    if not info or not info.recipeID then return false end
    if info.isDummyRecipe or info.isGatheringRecipe or info.isSalvageRecipe or info.isRecraft then return false end
    local ask = C_TradeSkillUI.HasNoReagentCost
    if ask then
        local ok, free = pcall(ask, info.recipeID)
        if ok and not ns.IsSecret(free) and free == true then return true end
    end
    if not needs then return false end
    for _, need in ipairs(needs) do
        if need[2] > 0 then return false end
    end
    return true
end

-- Create and Create All for the picked recipe. One with no cost has no count to run to: Create alone, as the game's
-- page has it (it read as "makes none" here, and both buttons were gray).
function R.Buttons(info, needs, gameOnly)
    local free = R.Free(info, needs)
    local can = (free or R.Makes(info, needs) > 0) and not info.disabled and not gameOnly and info.learned ~= false
    return can, can and not free
end

-- How many one press makes: the count asked for, within what the reagents allow; one where there is no cost.
function R.CraftCount(info, needs, asked)
    if R.Free(info, needs) then return 1 end
    return math.max(1, math.min(asked or 1, math.max(1, R.Makes(info, needs))))
end

-- One craft's share of a tiered slot from what is in reach: lowest tier first, or best first.
local function Fill(list, slot, best)
    local reagents = slot.reagents
    local left = slot.quantityRequired or 0
    local from, to, step = 1, #reagents, 1
    if best then from, to, step = #reagents, 1, -1 end
    for i = from, to, step do
        local reagent = reagents[i]
        local take = math.min(left, reagent.itemID and Count(reagent.itemID) or 0)
        if take > 0 then
            list[#list + 1] = { reagent = reagent, dataSlotIndex = slot.dataSlotIndex, quantity = take }
            left = left - take
        end
        if left <= 0 then return end
    end
end

-- What a craft hands the game beside the recipe: its tiered slots filled, as the game's own page fills them. nil with none.
function R.Infos(needs, best)
    local list
    for _, need in ipairs(needs or EMPTY) do
        local slot = need[3]
        if TIERED and slot.dataSlotType == TIERED then
            list = list or {}
            Fill(list, slot, best)
        end
    end
    return list
end

function R.Tiered(schematic)
    for _, slot in ipairs(schematic and schematic.reagentSlotSchematics or EMPTY) do
        if TIERED and slot.dataSlotType == TIERED and R.IsBasic(slot) then return true end
    end
    return false
end

-- Retail recipes the old window cannot run: they pick an item, or a slot of theirs must take an extra reagent.
function R.GameOnly(info, schematic)
    if not RETAIL then return false end
    if info.isSalvageRecipe or info.isRecraft or info.isEnchantingRecipe or info.isGatheringRecipe or info.isDummyRecipe then
        return true
    end
    for _, slot in ipairs(schematic and schematic.reagentSlotSchematics or EMPTY) do
        if slot.required and not R.IsBasic(slot) then return true end
    end
    return false
end

-- Optional or finishing reagents, or a quality to steer: the game's page has them.
function R.HasExtras(info, schematic)
    if not RETAIL then return false end
    if info.supportsQualities then return true end
    for _, slot in ipairs(schematic and schematic.reagentSlotSchematics or EMPTY) do
        if not R.IsBasic(slot) then return true end
    end
    return false
end

------------------------------------------------------------------ retail: one expansion's recipes

local picked   -- the expansion's skill line; ours alone, the game's own pick is left as it is

-- The profession's expansions, newest first as the game lists them; none on Forever, a linked or an NPC's list.
function R.Lines()
    if not RETAIL or not C_TradeSkillUI.GetChildProfessionInfos then return EMPTY end
    return C_TradeSkillUI.GetChildProfessionInfos() or EMPTY
end

-- The picked expansion's info (name, rank); the game's own pick until ours is one of this profession's.
function R.Line()
    local lines = R.Lines()
    local current = #lines > 0 and C_TradeSkillUI.GetChildProfessionInfo() or nil
    local own
    for _, line in ipairs(lines) do
        if line.professionID == picked then return line end
        if current and line.professionID == current.professionID then own = line end
    end
    return own or lines[1]
end

function R.PickLine(professionID)
    picked = professionID
    if R.Changed then R.Changed() end
end

-- Headers by the client's order; recipes hardest first (orange, yellow, green, gray), not learned last, then by name.
function R.GroupOrder(a, b)
    if a.sort ~= b.sort then return a.sort < b.sort end
    return a.name < b.name
end
function R.RecipeOrder(a, b)
    local da, db = a.learned == false and 4 or a.relativeDifficulty or 3, b.learned == false and 4 or b.relativeDifficulty or 3
    if da ~= db then return da < db end
    return (a.name or "") < (b.name or "")
end

-- By the skill a recipe goes gray at, highest first, as the game's own list ranks one color; not learned last, then by name.
function R.LevelOrder(a, b)
    local ua, ub = a.learned == false, b.learned == false
    if ua ~= ub then return ub end
    local la, lb = a.maxTrivialLevel or 0, b.maxTrivialLevel or 0
    if la ~= lb then return la > lb end
    return R.RecipeOrder(a, b)
end

-- Sort by difficulty or by skill level (the Filter menu and the options), one at a time: one list across the headers.
function R.ByDifficulty() return ns.db ~= nil and ns.db.tradeSkillByDifficulty == true end
function R.ToggleByDifficulty()
    ns.db.tradeSkillByDifficulty = not R.ByDifficulty()
    R.SortChanged("tradeSkillByDifficulty")
end
function R.ByLevel() return ns.db ~= nil and ns.db.tradeSkillByLevel == true end
function R.ToggleByLevel()
    ns.db.tradeSkillByLevel = not R.ByLevel()
    R.SortChanged("tradeSkillByLevel")
end
local OTHER_SORT = { tradeSkillByDifficulty = "tradeSkillByLevel", tradeSkillByLevel = "tradeSkillByDifficulty" }
function R.SortChanged(key)
    local other = OTHER_SORT[key]
    if not other then return end
    if ns.db[key] == true then ns.db[other] = false end
    if ns.RefreshOptionsWindow then ns.RefreshOptionsWindow() end
    if R.Changed then R.Changed() end
end
if ns.OnToggle then ns.OnToggle(R.SortChanged) end

-- Recipes not learned yet listed too, as the game's Show Unlearned; R.Changed is the window's refresh.
local unlearned = false
function R.Unlearned() return unlearned end
function R.ToggleUnlearned()
    unlearned = not unlearned
    if R.Changed then R.Changed() end
end

------------------------------------------------------------------ Era's subclass filter: what a recipe makes

-- The item type a recipe makes ("Consumable", "Trade Goods"), the names Era's subclass list shows; false: nothing.
local typeOf = {}
function R.TypeOf(recipeID)
    local known = typeOf[recipeID]
    if known ~= nil then return known or nil end
    local api = C_TradeSkillUI
    local schematic = api.GetRecipeSchematic and api.GetRecipeSchematic(recipeID, false)
    local item = schematic and schematic.outputItemID
    local itemType = item and select(2, C_Item.GetItemInfoInstant(item)) or nil
    typeOf[recipeID] = itemType or false
    return itemType
end

-- The types picked to show; none picked lists every recipe. Cleared as a profession opens, as Era's list is.
local shownTypes = {}
R.types = {}   -- the open profession's types, sorted (the window's Collect fills it)
function R.TypeShown(itemType) return next(shownTypes) == nil or (itemType ~= nil and shownTypes[itemType] == true) end
function R.TypePicked(itemType) return shownTypes[itemType] == true end
function R.ToggleType(itemType)
    shownTypes[itemType] = not shownTypes[itemType] or nil
    if R.Changed then R.Changed() end
end
function R.ClearTypes() wipe(shownTypes) end
