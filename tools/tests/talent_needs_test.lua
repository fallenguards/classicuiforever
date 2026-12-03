-- Offline test under Lua 5.4 for the talents window's red needs (Modules/ClassicUIForever_Windows/TalentWindow.lua AddNeeds): Forever's points-in-
-- the-tree need is a condition the client marks no gate (isGate false, /fcuidev talentgates 2026-11-15) whose amount is
-- the points still missing; the line names Era's total (missing plus spent in the tree), once, while unmet.
-- The talents it hangs from (the author's snip, 2026-11-30: Intimidation, Rank 1/1, with a red "Requires 1 point in
-- Bestial Wrath"): every unfilled talent with a link to the hovered one was listed as a need, and the game was never
-- asked whether the hovered talent's links are met. A talent you have meets them (the game's meetsEdgeRequirements, the
-- answer its own talent buttons go by); the tree below is read by the real Modules/ClassicUIForever_Windows/TraitTree.lua.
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

local source = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Windows/TalentWindow.lua")):read("a")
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

-- His hunter's column as the game's data holds it (Forever 1.60.1.70938, tree 1091, TraitEdge): Bestial Swiftness opens
-- Intimidation, Intimidation opens Bestial Wrath two rows down, and Bestial Wrath holds a link back UP to Intimidation.
-- All three are the "enough alone" kind (2). Ferocity opens Frenzy in the next column.
local SWIFT, INTIM, WRATH, FEROCITY, FRENZY = 104970, 104964, 104961, 104967, 104962
local NAMES = { "Bestial Swiftness", "Intimidation", "Bestial Wrath", "Ferocity", "Frenzy" }
local SPELL = { [SWIFT] = 1, [INTIM] = 2, [WRATH] = 3, [FEROCITY] = 4, [FRENZY] = 5 }
local game = {
    [SWIFT] = { posX = 1620, posY = 3330, ranksPurchased = 1, maxRanks = 1, meetsEdgeRequirements = true,
        visibleEdges = { { targetNode = INTIM, type = 2 } } },
    [INTIM] = { posX = 1620, posY = 4530, ranksPurchased = 1, maxRanks = 1, meetsEdgeRequirements = true,
        visibleEdges = { { targetNode = WRATH, type = 2 } } },
    [WRATH] = { posX = 1620, posY = 5730, ranksPurchased = 0, maxRanks = 1, meetsEdgeRequirements = true,
        visibleEdges = { { targetNode = INTIM, type = 2 } } },
    [FEROCITY] = { posX = 2220, posY = 3930, ranksPurchased = 2, maxRanks = 5, meetsEdgeRequirements = true,
        visibleEdges = { { targetNode = FRENZY, type = 2 } } },
    [FRENZY] = { posX = 2220, posY = 5130, ranksPurchased = 0, maxRanks = 5, meetsEdgeRequirements = false, visibleEdges = {} },
}
local treeEnv = setmetatable({
    C_Traits = {
        GetTreeCurrencyInfo = function() return { { quantity = 0, maxQuantity = 51, spent = 21 } } end,
        GetTreeNodes = function() return { SWIFT, INTIM, WRATH, FEROCITY, FRENZY } end,
        GetNodeInfo = function(_, nodeID)
            local node = game[nodeID]
            node.entryIDs, node.isVisible, node.conditionIDs = { nodeID }, true, {}
            return node
        end,
        GetEntryInfo = function(_, entryID) return { definitionID = entryID } end,
        GetDefinitionInfo = function(definitionID) return { spellID = SPELL[definitionID] } end,
        ConfigHasStagedChanges = function() return false end,
    },
    C_Spell = { GetSpellTexture = function() return 1 end },
}, { __index = _G })
local treeNs = { EMPTY = {} }
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/TraitTree.lua", "t", treeEnv))("ClassicUIForever", treeNs)
env.ns = treeNs
env.C_Spell.GetSpellName = function(id) return NAMES[id] end

local function Tree() return treeNs.ReadTraitTree(7, 1091, { name = "Beast Mastery" }) end
local function Needs(nodeID)
    local tree = Tree()
    lines = {}
    AddNeeds(tree.nodesByID[nodeID], tree, tree.tabs[1])
    return lines
end
local function Texts(list)
    local texts = {}
    for i, line in ipairs(list) do texts[i] = line.text end
    table.sort(texts)
    return table.concat(texts, " | ")
end

-- His snip: Intimidation, 1/1, Bestial Wrath not taken.
out = Needs(INTIM)
Check(#out == 0, "Intimidation, 1/1: no red line (" .. Texts(out) .. ")")
Check(#Needs(SWIFT) == 0, "a talent nothing hangs over: no line, as before")
out = Needs(WRATH)
Check(#out == 0, "Bestial Wrath with Intimidation taken: no line, as before (" .. Texts(out) .. ")")

-- The same hover whatever the client answers about its links: the link back up from Bestial Wrath is never a need.
game[INTIM].meetsEdgeRequirements = nil
out = Needs(INTIM)
Check(#out == 0, "Intimidation, 1/1, on a client that gives no answer: still no line (" .. Texts(out) .. ")")

-- Talents reset: Intimidation hangs from Bestial Swiftness alone; Bestial Wrath from Intimidation.
game[SWIFT].ranksPurchased, game[INTIM].ranksPurchased = 0, 0
game[INTIM].meetsEdgeRequirements, game[WRATH].meetsEdgeRequirements = false, false
out = Needs(INTIM)
Check(Texts(out) == "Requires 1 point in Bestial Swiftness" and out[1].r == 1 and out[1].g < 0.2,
    "Intimidation with nothing taken: Requires 1 point in Bestial Swiftness, red, and nothing about Bestial Wrath (" .. Texts(out) .. ")")
out = Needs(WRATH)
Check(Texts(out) == "Requires 1 point in Intimidation", "Bestial Wrath with nothing taken: Requires 1 point in Intimidation (" .. Texts(out) .. ")")
out = Needs(FRENZY)
Check(Texts(out) == "Requires 5 points in Ferocity", "Frenzy under Ferocity 2/5: Requires 5 points in Ferocity, as before (" .. Texts(out) .. ")")
game[FEROCITY].ranksPurchased, game[FRENZY].meetsEdgeRequirements = 5, true
Check(#Needs(FRENZY) == 0, "Ferocity full: Frenzy's line is gone, as before")

-- The game's word wins where it says met.
game[SWIFT].ranksPurchased, game[INTIM].meetsEdgeRequirements = 1, true
Check(#Needs(INTIM) == 0, "Bestial Swiftness taken, Intimidation open: no line")

---------------------------------------------------------------- the arrows (Modules/ClassicUIForever_Windows/TalentWindow.lua, the buttons' draw)

local arrows = source:match("    %-%- The arrows: from a talent to each one it opens%.\n(.-\n    end)\nend\n")
Check(arrows ~= nil, "the arrows' loop is found")
local drawn = {}
local Draw = assert(load("local tab, frame, DrawEdge, ns = ...\n" .. (arrows or ""), "arrows", "t", env))
local tree = Tree()
Draw(tree.tabs[1], { tree = tree }, function(_, from, to, lit)
    drawn[#drawn + 1] = NAMES[from.spellID] .. " > " .. NAMES[to.spellID] .. (lit and " lit" or " dim")
end, treeNs)
table.sort(drawn)
Check(table.concat(drawn, ", ") == "Bestial Swiftness > Intimidation lit, Ferocity > Frenzy lit, Intimidation > Bestial Wrath dim",
    "three arrows, each down from the talent that opens the next; none for the link back up (" .. table.concat(drawn, ", ") .. ")")

-- The rule itself: only a link back up from a talent the target opens is passed by.
local byID = tree.nodesByID
Check(treeNs.TraitLinkNeeded(byID[INTIM], { targetNode = WRATH, type = 2 }, byID[WRATH]) == true, "down the pair: a need")
Check(treeNs.TraitLinkNeeded(byID[WRATH], { targetNode = INTIM, type = 2 }, byID[INTIM]) == false, "back up the pair: no need")
Check(treeNs.TraitLinkNeeded(byID[WRATH], { targetNode = FEROCITY, type = 2 }, byID[FEROCITY]) == true,
    "a link up to a talent that does not open its source stays a need (none in the game's data)")
Check(treeNs.TraitLinkNeeded(byID[SWIFT], { targetNode = INTIM, type = 0 }, byID[INTIM]) == false, "a visual link: no need, as before")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("talent_needs_test: ok")
