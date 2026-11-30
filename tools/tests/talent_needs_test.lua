-- Offline test under Lua 5.4 for the talents window's red needs (UI/TalentWindow.lua AddNeeds): Forever's points-in-
-- the-tree need is a condition the client marks no gate (isGate false, /fcuidev talentgates 2026-11-15) whose amount is
-- the points still missing; the line names Era's total (missing plus spent in the tree), once, while unmet.
-- The talents it hangs from (the author's snip, 2026-11-30: Intimidation, Rank 1/1, with a red "Requires 1 point in
-- Bestial Wrath"): every unfilled talent with a link to the hovered one was listed as a need, and the game was never
-- asked whether the hovered talent's links are met. A talent you have meets them (the game's meetsEdgeRequirements, the
-- answer its own talent buttons go by); the tree below is read by the real UI/TraitTree.lua.
-- Run from the addon root: lua tools/tests/talent_needs_test.lua (CI runs every tools/tests/*_test.lua).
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

local source = assert(io.open(ROOT .. "/UI/TalentWindow.lua")):read("a")
local body = source:match("local function AddNeeds%(talent, tree, tab%)\n(.-)\nend\n")
Check(body ~= nil, "AddNeeds is found")

local lines = {}
local conds = {}
local env = setmetatable({
    GameTooltip = { AddLine = function(_, text, r, g, b) lines[#lines + 1] = { text = text, r = r, g = g, b = b } end },
    C_Traits = { GetConditionInfo = function(_, condID) return conds[condID] end },
    C_Spell = { GetSpellName = function(id) return "Spell" .. tostring(id) end },
    TOOLTIP_TALENT_TIER_POINTS = "Requires %d points in %s Talents",
    L = { SKILL_REQUIRES_N_POINT_IN_X = "Requires %d point in %s", SKILL_REQUIRES_N_POINTS_IN_X = "Requires %d points in %s" },
}, { __index = _G })
local AddNeeds = assert(load("local talent, tree, tab = ...\n" .. (body or ""), "AddNeeds", "t", env))

local function Run(talentConds, spent)
    lines = {}
    local talent = { nodeID = 1, conditions = talentConds }
    local tree = { configID = 7, nodesByID = {} }
    AddNeeds(talent, tree, { name = "Fury", spent = spent })
    return lines
end

conds[1] = { isGate = false, isMet = false, spentAmountRequired = 3, type = 0 }
local out = Run({ 1 }, 22)
Check(#out == 1 and out[1].text == "Requires 25 points in Fury Talents", "a non-gate tree need shows Era's total (" ..
    tostring(out[1] and out[1].text) .. ")")
Check(out[1] and out[1].r == 1 and out[1].g < 0.2, "the line is red")

conds[2] = { isGate = false, isMet = true, spentAmountRequired = 0, type = 0 }
Check(#Run({ 2 }, 30) == 0, "a met need shows nothing")

conds[3] = { isGate = true, isMet = false, spentAmountRequired = 8, type = 0 }
out = Run({ 1, 3 }, 2)
Check(#out == 1 and out[1].text == "Requires 10 points in Fury Talents", "two needs show the largest once")

Check(#Run({}, 0) == 0, "no conditions, no line")

---------------------------------------------------------------- the talents it hangs from, read by the real tree reader

-- His hunter's column: Bestial Swiftness (1/1) opens Intimidation (1/1), and a talent named Bestial Wrath (0/1) holds a
-- link to Intimidation as well, as his tooltip showed. The game says Intimidation's links are met: he has it.
local SWIFT, INTIM, WRATH, FRENZY = 11, 12, 13, 14
local NAMES = { [111] = "Bestial Swiftness", [112] = "Intimidation", [113] = "Bestial Wrath", [114] = "Frenzy" }
local game = {
    [SWIFT] = { posX = 600, posY = 1200, ranksPurchased = 1, maxRanks = 1, meetsEdgeRequirements = true,
        visibleEdges = { { targetNode = INTIM, type = 3 } } },
    [INTIM] = { posX = 600, posY = 2400, ranksPurchased = 1, maxRanks = 1, meetsEdgeRequirements = true,
        visibleEdges = { { targetNode = WRATH, type = 3 } } },
    [WRATH] = { posX = 600, posY = 3600, ranksPurchased = 0, maxRanks = 1, meetsEdgeRequirements = true,
        visibleEdges = { { targetNode = INTIM, type = 2 } } },
    [FRENZY] = { posX = 1200, posY = 3600, ranksPurchased = 0, maxRanks = 5, meetsEdgeRequirements = false, visibleEdges = {} },
}
local treeEnv = setmetatable({
    C_Traits = {
        GetTreeCurrencyInfo = function() return { { quantity = 0, maxQuantity = 51, spent = 21 } } end,
        GetTreeNodes = function() return { SWIFT, INTIM, WRATH, FRENZY } end,
        GetNodeInfo = function(_, nodeID)
            local node = game[nodeID]
            node.entryIDs, node.isVisible, node.conditionIDs = { nodeID + 20 }, true, {}
            return node
        end,
        GetEntryInfo = function(_, entryID) return { definitionID = entryID + 30 } end,
        GetDefinitionInfo = function(definitionID) return { spellID = definitionID + 50 } end,
        ConfigHasStagedChanges = function() return false end,
    },
    C_Spell = { GetSpellTexture = function() return 1 end },
}, { __index = _G })
local treeNs = { EMPTY = {} }
assert(loadfile(ROOT .. "/UI/TraitTree.lua", "t", treeEnv))("ClassicUIForever", treeNs)
env.C_Spell.GetSpellName = function(id) return NAMES[id] end

local function Needs(nodeID)
    local tree = treeNs.ReadTraitTree(7, 1, { name = "Beast Mastery" })
    lines = {}
    AddNeeds(tree.nodesByID[nodeID], tree, tree.tabs[1])
    return lines
end

out = Needs(INTIM)
Check(#out == 0, "Intimidation, 1/1, its links met by the game's word: no red line (" .. tostring(out[1] and out[1].text) .. ")")
Check(#Needs(SWIFT) == 0, "a talent nothing hangs over: no line, as before")

-- A talent you lack, its link unmet: the line as before, red.
game[INTIM].ranksPurchased, game[WRATH].meetsEdgeRequirements = 0, false
game[WRATH].visibleEdges = {}
out = Needs(WRATH)
Check(#out == 1 and out[1].text == "Requires 1 point in Intimidation" and out[1].r == 1 and out[1].g < 0.2,
    "Bestial Wrath without Intimidation: Requires 1 point in Intimidation, red, as before (" .. tostring(out[1] and out[1].text) .. ")")
game[INTIM].ranksPurchased, game[WRATH].meetsEdgeRequirements = 1, true
Check(#Needs(WRATH) == 0, "with Intimidation taken: the line is gone, as before")

-- A talent with more ranks, and a client that gives no answer: the links decide, as before.
game[SWIFT].visibleEdges = { { targetNode = INTIM, type = 3 }, { targetNode = FRENZY, type = 3 } }
game[SWIFT].ranksPurchased, game[SWIFT].maxRanks = 2, 5
game[INTIM].meetsEdgeRequirements, game[FRENZY].meetsEdgeRequirements = nil, nil
out = Needs(FRENZY)
Check(#out == 1 and out[1].text == "Requires 5 points in Bestial Swiftness", "no answer from the client: an unfilled talent it hangs from is named, as before")
game[SWIFT].ranksPurchased = 5
Check(#Needs(FRENZY) == 0, "and none once that talent is full")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("talent_needs_test: ok")
