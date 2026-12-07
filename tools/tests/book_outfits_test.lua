-- Offline test under Lua 5.4 for the spellbook's Transmogrify tab (Modules/ClassicUIForever_Windows/BookOutfits.lua and
-- its hooks in SpellBook.lua, the gamepad bind in Modules/ClassicUIForever_Gamepad/PadBind.lua). The game's own
-- spellbook lists the transmog outfits in gamepad mode alone; ours lists them either way, unless its option hides the
-- tab (the author's call, 2026-12-06). The whole real BookOutfits.lua is loaded on a stub client; the spellbook's
-- functions that ask it are read from the source and run.
-- Run from the addon root: lua tools/tests/book_outfits_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 212 311

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end
local function Read(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a")
    handle:close()
    return text
end

------------------------------------------------------------------ the stub client and addon

local SECRET = {}
local fight = false
function InCombatLockdown() return fight end
Constants = { TransmogOutfitDataConsts = { CLEAR_TRANSMOG_OUTFIT_MANUAL_SPELL_ID = 501, EQUIP_TRANSMOG_OUTFIT_MANUAL_SPELL_ID = 502 } }
TRANSMOGRIFY, TRANSMOG_SHOW_EQUIPPED_GEAR = "Transmogrify", "Show Equipped Gear"
local cooldown = { startTime = 10, duration = 3, modRate = 1, isEnabled = true }
C_Spell = {
    GetSpellInfo = function(id) return id == 501 and { name = "Clear", iconID = 9001 } or nil end,
    GetSpellCooldown = function(id) return id == 502 and cooldown or nil end,
}
local outfits = {
    { outfitID = 7, name = "Raid look", icon = 111, playerFacingOutfitIndex = 1 },
    { outfitID = 12, name = "Town look", icon = 222, playerFacingOutfitIndex = 2 },
}
local enabled, picked = true, {}
C_TransmogOutfitInfo = {
    IsTransmogEnabled = function() return enabled end,
    GetOutfitsInfo = function() return outfits end,
    PickupOutfit = function(id) picked[#picked + 1] = id end,
}
local tip = { calls = {} }
function tip:SetOwner(owner, anchor) self.owner = owner end
function tip:SetSpellByID(id) self.calls[#self.calls + 1] = "spell " .. id end
function tip:SetOutfit(id) self.calls[#self.calls + 1] = "outfit " .. id end
function tip:Show() self.shown = true end
GameTooltip = tip

local option, relists, toggles, flyoutArmed = nil, 0, {}, {}
local transmogOff, switchHeard = false, {}
local lines = { 1, 2, 3 }
local ns = {
    EMPTY = {},
    TransmogOff = function() return transmogOff end,
    OnTransmogOff = function(fn) switchHeard[#switchHeard + 1] = fn end,
    IsSecret = function(v) return v == SECRET end,
    ModuleSetting = function(key) if key == "spellBookOutfitsTab" then return option end end,
    BookLines = function(out, max)
        for k in pairs(out) do out[k] = nil end
        for i, line in ipairs(lines) do if i <= (max or #lines) then out[i] = line end end
        return out
    end,
    ArmBookFlyout = function(btn, id) flyoutArmed[btn] = id == nil and "none" or id end,
    OnToggle = function(fn) toggles[#toggles + 1] = fn end,
    RelistSpellBook = function() relists = relists + 1 end,
}
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/BookOutfits.lua"))("ClassicUIForever_Windows", ns)

local function Button()
    local b = { attrs = {}, sets = 0 }
    function b:SetAttribute(key, value) self.attrs[key] = value self.sets = self.sets + 1 end
    function b:GetAttribute(key) return self.attrs[key] end
    return b
end

------------------------------------------------------------------ when the tab stands

Check(ns.OUTFIT_LINE == 1000, "the tab's line is past every real skill line")
Check(ns.OutfitsListed() == true, "transmog on and an outfit made: the tab stands, gamepad or not")
option = false
Check(ns.OutfitsListed() == false, "the option off: no tab")
option = nil
transmogOff = true
Check(ns.OutfitsListed() == false, "transmog switched off at a transmogrifier: no tab")
transmogOff = false
enabled = false
Check(ns.OutfitsListed() == true, "the game's own answer is not what the tab goes by (it misses the transmogrifier's switch)")
enabled = true
local kept = outfits
outfits = {}
Check(ns.OutfitsListed() == false, "no outfit made: no tab, as the game's")
outfits = nil
Check(ns.OutfitsListed() == false, "no list given: no tab, no error")
outfits = kept
local api = C_TransmogOutfitInfo
C_TransmogOutfitInfo = nil
Check(ns.OutfitsListed() == false, "a client without the outfit calls: no tab")
C_TransmogOutfitInfo = api

-- Among the side tabs: after the skill lines, while one is free.
local tabs = ns.BookTabLines({}, 8)
Check(#tabs == 4 and tabs[4] == 1000 and tabs[1] == 1, "the tab comes after the skill lines")
tabs = ns.BookTabLines({}, 3)
Check(#tabs == 3 and tabs[3] == 3, "no side tab free: the skill lines keep them all")
option = false
Check(#ns.BookTabLines({}, 8) == 3, "hidden by its option: the skill lines alone")
option = nil
local tab = ns.OutfitTabInfo()
Check(tab.name == "Transmogrify" and tab.iconID ~= nil, "the tab wears the game's word for it and an icon")

------------------------------------------------------------------ its entries

local slots = ns.OutfitSlots({})
Check(#slots == 3 and slots[1] == 100000 and slots[2] == 100007 and slots[3] == 100012, "Show Equipped Gear first, then each outfit by its id")
Check(ns.OutfitSlot(100007) == true and ns.OutfitSlot(42) == false and ns.OutfitSlot(nil) == false and ns.OutfitSlot(SECRET) == false,
    "an entry's slot is told from a spell's")
local clear, raid = ns.OutfitInfo(100000), ns.OutfitInfo(100007)
Check(clear.name == "Show Equipped Gear" and clear.iconID == 9001 and clear.outfit == 0 and clear.isPassive == false, "Show Equipped Gear, with its spell's icon")
Check(raid.name == "Raid look" and raid.iconID == 111 and raid.outfit == 7 and raid.index == 1 and raid.subName == "", "an outfit in a spell's shape")
Check(ns.OutfitInfo(100099) == nil, "an outfit gone since: nothing")

------------------------------------------------------------------ arming a casting button

local btn = Button()
btn.poolCount, btn.attrs.pool1, btn.attrs.spell, btn.attrs.dragspell, btn.attrs.trade = 1, 5, 133, 133, true
btn.macroName = "Fireball"
Check(ns.ArmOutfit(btn, raid) == true, "an outfit is taken")
Check(btn.attrs.type1 == "outfit" and btn.attrs.action1 == "toggle" and btn.attrs["outfit-index1"] == 1, "the game's secure outfit action, by the outfit's index")
Check(btn.attrs.spell == nil and btn.attrs.dragspell == nil and btn.attrs.pool1 == nil and btn.attrs.trade == nil, "nothing of a spell is left on the button")
Check(btn.macroName == nil and btn.outfit == 7 and flyoutArmed[btn] == "none", "no macro text, no flyout")
ns.ArmOutfit(btn, clear)
Check(btn.attrs.type1 == "outfit" and btn.attrs.action1 == "clear" and btn.attrs["outfit-index1"] == nil, "Show Equipped Gear clears the outfit")
ns.ArmOutfit(btn, { outfit = 9, index = SECRET })
Check(btn.attrs.type1 == nil and btn.attrs.action1 == nil, "an index the game holds back: the button casts nothing")
ns.ArmOutfit(btn, raid)
local sets = btn.sets
Check(ns.ArmOutfit(btn, { name = "Fireball", actionID = 133 }) == false, "a spell is not taken")
Check(btn.attrs.action1 == nil and btn.attrs["outfit-index1"] == nil and btn.outfit == nil, "and the outfit is cleared off the button for it")
sets = btn.sets
Check(ns.ArmOutfit(btn, nil) == false and btn.sets == sets, "an empty slot on a button with no outfit: nothing written")

------------------------------------------------------------------ tooltip, drag, cooldown

local owner = {}
Check(ns.OutfitTooltip(owner, 100007) == true and tip.calls[#tip.calls] == "outfit 7" and tip.owner == owner and tip.shown, "an outfit's own tooltip")
Check(ns.OutfitTooltip(owner, 100000) == true and tip.calls[#tip.calls] == "spell 501", "Show Equipped Gear's spell tooltip")
local calls = #tip.calls
Check(ns.OutfitTooltip(owner, 42) == false and #tip.calls == calls, "a spell's slot is left to the book")

Check(ns.OutfitDrag(100012) == true and picked[#picked] == 12, "an entry dragged out of a fight is picked up for a bar")
Check(ns.OutfitDrag(100000) == true and picked[#picked] == 0, "Show Equipped Gear too")
fight = true
local before = #picked
Check(ns.OutfitDrag(100007) == true and #picked == before, "in a fight nothing is picked up, and the book does not try a spell")
fight = false
Check(ns.OutfitDrag(42) == false, "a spell's slot is left to the book")

local cd = { cleared = 0 }
function cd:Clear() self.cleared = self.cleared + 1 end
function cd:SetCooldown(start, duration, rate) self.set = { start, duration, rate } end
Check(ns.OutfitCooldown(cd, 100007) == true and cd.set[1] == 10 and cd.set[2] == 3, "the outfit change's cooldown on the swirl")
cooldown.startTime = SECRET
Check(ns.OutfitCooldown(cd, 100007) == true and cd.cleared == 1, "numbers the game holds back: the swirl cleared")
cooldown.startTime = 10
Check(ns.OutfitCooldown(cd, 42) == false, "a spell's slot is left to the book")

------------------------------------------------------------------ the option relists the book

Check(#toggles == 1, "the option is listened for")
toggles[1]("spellBookOutfitsTab")
toggles[1]("somethingElse")
Check(relists == 1, "the tab's option relists the book; another does not")
Check(#switchHeard == 1, "the transmogrifier's switch is listened for")
switchHeard[1](true)
Check(relists == 2, "transmog switched off or on relists the book")

------------------------------------------------------------------ the spellbook's own functions that ask

local book = Read("Modules/ClassicUIForever_Windows/SpellBook.lua")
local itemInfo = book:match("(local function ItemInfo%(slot, bank%)\n.-\nend)\n")
local armSpell = book:match("(local function ArmSpell%(btn, slot, bank%)\n.-\nend)\n")
Check(itemInfo ~= nil and armSpell ~= nil, "SpellBook.lua's ItemInfo and ArmSpell are found")
if itemInfo and armSpell then
    local asked = 0
    local env = { ns = ns, IsSecret = ns.IsSecret, BANK_PLAYER = 0, BANK_PET = 1, ITEM_SPELL = 1, ITEM_FLYOUT = 2, pcall = pcall, type = type, math = math,
        state = { bank = 0 },
        C_SpellBook = { GetSpellBookItemInfo = function(slot)
            asked = asked + 1
            return slot == 5 and { name = "Fireball", actionID = 133, spellID = 133, itemType = 1, isPassive = false } or nil
        end, GetSpellBookItemType = function() return nil end },
        C_Spell = C_Spell }
    ns.PetPoolSlots = function() return nil end
    ns.prof = nil
    local chunk = assert(load(itemInfo .. "\nlocal function CastID(info) return info.actionID or info.spellID end\n" .. armSpell
        .. "\nreturn ItemInfo, ArmSpell", "book", "t", env))
    local ItemInfo, ArmSpell = chunk()
    local info = ItemInfo(100012, 0)
    Check(info and info.outfit == 12 and asked == 0, "the book's item read gives an outfit for an entry and asks the game nothing")
    Check(ItemInfo(5, 0).name == "Fireball" and asked == 1, "a spell's slot is read from the game as before")

    local pick = Button()
    ArmSpell(pick, 100012, 0)
    Check(pick.slot == 100012 and pick.attrs.type1 == "outfit" and pick.attrs["outfit-index1"] == 2 and pick.attrs.spell == nil,
        "the book arms a page button for an outfit with the outfit action")
    ArmSpell(pick, 5, 0)
    Check(pick.attrs.type1 == "spell" and pick.attrs.spell == 133 and pick.attrs.action1 == nil and pick.attrs["outfit-index1"] == nil and pick.outfit == nil,
        "the same button armed for a spell after it carries nothing of the outfit")
    ArmSpell(pick, nil, 0)
    Check(pick.slot == nil and pick.attrs.type1 == nil, "an empty slot casts nothing")
end

for _, piece in ipairs({
    { "if state.line == ns.OUTFIT_LINE then\n        ns.OutfitSlots(slots)\n        return\n    end", "the tab's page lists the outfits" },
    { "if ns.OutfitCooldown(cd, btn.slot) then return end", "an entry's swirl is the outfit change's" },
    { "ns.OutfitSlot(btn.slot) or not C_SpellBook.IsSpellBookItemUsable", "an entry is never tinted as an unusable spell" },
    { "if not self.slot or ns.OutfitTooltip(self, self.slot) then return end", "an entry shows the game's outfit tooltip" },
    { "InCombatLockdown() or ns.OutfitDrag(self.slot) then return end", "an entry drags as an outfit" },
    { "if down or not self.slot or ns.OutfitSlot(self.slot) then return end", "an entry is not noted or linked as a spell" },
    { "local lines = ns.BookTabLines({}, MAX_SKILL_TABS)", "the tab's pages are armed with the skill lines'" },
    { "local info = i == ns.OUTFIT_LINE and ns.OutfitTabInfo() or C_SpellBook.GetSpellBookSkillLineInfo(i)", "the side tab is drawn" },
    { '"TRANSMOG_OUTFITS_CHANGED"', "an outfit made or removed relists the book" },
    { "ns.RelistSpellBook = RelistBook", "the option can relist the book" },
}) do
    Check(book:find(piece[1], 1, true) ~= nil, "SpellBook.lua: " .. piece[2])
end
-- A search still walks the skill lines alone: the tab's line is no skill line to read.
Check(book:find("for _, line in ipairs(ns.BookLines(state.lines)) do", 1, true) ~= nil, "a search reads the real skill lines only")

-- The gamepad's bind of the entry under the pointer.
local pad = Read("Modules/ClassicUIForever_Gamepad/PadBind.lua")
Check(pad:find("local outfit = ns.OutfitSlot and ns.OutfitSlot(slot) and ns.OutfitInfo(slot) or nil", 1, true) ~= nil, "PadBind.lua: an entry is taken as an outfit")
Check(pad:find("util.AssignActionToGamepadStandardSlot(slot, outfits.PickupOutfit, pending.outfit)", 1, true) ~= nil, "PadBind.lua: and bound by the outfit's own pickup")

-- The option: on by default, on the settings page under the spellbook, in every language.
Check(Read("Core/Defaults.lua"):find("spellBookOutfitsTab = true,", 1, true) ~= nil, "the tab is on by default")
Check(Read("Options/Toggles.lua"):find('{ "spellBookOutfitsTab", L["OPT_spellBookOutfitsTab"], L["OPT_spellBookOutfitsTab_TIP"], parent = "spellBook"', 1, true) ~= nil,
    "its option stands under the spellbook's")
for _, lang in ipairs({ "enUS", "deDE", "esES", "frFR", "itIT" }) do
    local text = Read("Locales/" .. lang .. "_Collections.lua")
    Check(text:find('L["OPT_spellBookOutfitsTab"] = "', 1, true) ~= nil and text:find('L["OPT_spellBookOutfitsTab_TIP"] = "', 1, true) ~= nil,
        lang .. ": the option's label and tip")
    Check(text:find('L["OPT_spellBookOutfitsTab_OFF"] = "', 1, true) ~= nil, lang .. ": why the option is grayed")
end

-- Transmog switched off at a transmogrifier: the tab is hidden (above) and its option grayed, its tooltip saying why.
-- The telling itself: tools/tests/transmog_off_test.lua.
local toggleSource = Read("Options/Toggles.lua")
Check(toggleSource:find("local function TransmogOff() return ns.TransmogOff() end", 1, true) ~= nil, "Toggles.lua asks the core whether transmog is off")
Check(toggleSource:find('grayIf = TransmogOff, grayTip = L["OPT_spellBookOutfitsTab_OFF"]', 1, true) ~= nil,
    "the option is grayed by it, with its own reason for the tooltip")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("book_outfits_test: all checks passed")
