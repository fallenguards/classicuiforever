-- Offline test under Lua 5.4 for the band's own spellbook button on retail (Modules/ClassicUIForever_ActionBars/BandMicro.lua).
-- Retail 12.1.7 has a SpellbookMicroButton frame the game keeps off by its rule; ours is made unless the game shows its own.
-- Run from the addon root: lua tools/tests/retail_book_button_test.lua (CI runs every tools/tests/*_test.lua).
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

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandMicro.lua", "r"))
local source = handle:read("a")
handle:close()

local body = source:match("(local function GameBookButton%(%)\n.-\nend)\n")
Check(body ~= nil, "GameBookButton is found")
Check(source:find("if GameBookButton() or not _G.PlayerSpellsMicroButton then return nil end", 1, true) ~= nil,
    "our button is decided by the game's rule")
Check(source:find("if _G.SpellbookMicroButton or not _G.PlayerSpellsMicroButton then return nil end", 1, true) == nil,
    "never by the frame being there")

-- The game's own answer in each client's state.
local function Shows(globals)
    local chunk = assert(load(body .. "\nreturn GameBookButton()", "GameBookButton", "t", { _G = globals, type = type }))
    return chunk()
end

local frame = {}
Check(Shows({ SpellbookMicroButton = frame, GameRulesUtil = { SpellBookMicroButtonDisabled = function() return true end } }) == false,
    "retail 12.1.7: the frame is there, the rule keeps it off, so ours is made")
Check(Shows({ SpellbookMicroButton = frame, GameRulesUtil = { SpellBookMicroButtonDisabled = function() return false end } }) == true,
    "Forever: the game shows its own, ours is not made")
Check(Shows({ GameRulesUtil = { SpellBookMicroButtonDisabled = function() return true end } }) == false,
    "the rule off and no frame: ours is made")
Check(Shows({ SpellbookMicroButton = frame, GameRulesUtil = {} }) == true, "no rule to ask: the frame tells, as before")
Check(Shows({ SpellbookMicroButton = frame }) == true, "no rules table at all: the frame tells")
Check(Shows({}) == false, "no rule and no frame: ours is made")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("retail_book_button_test: all checks passed")
