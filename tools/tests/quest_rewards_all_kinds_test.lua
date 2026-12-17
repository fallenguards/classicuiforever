-- Offline test under Lua 5.4: the quest log's page lists every kind of reward the game's own quest page lists (#363: a
-- quest paying only Honor Points and Rank Points showed no Rewards at all). The real Quest/QuestLogRewards.lua and
-- Quest/QuestLogDetail.lua are loaded over a stand-in client and the page is filled as the window fills it.
-- Run from the addon root: lua tools/tests/quest_rewards_all_kinds_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

------------------------------------------------------------------ the stand-in client: one quest's rewards at a time

unpack = table.unpack
local quest          -- the rewards the client holds for the selected quest
local selected
local tipCalls, links, handled, waited = {}, {}, {}, {}

REWARD_CHOICES, REWARD_ITEMS, REWARD_ITEMS_ONLY = "Choose one:", "You will also receive:", "You will receive:"
QUEST_REWARDS, REWARD_XP, REWARD_TITLE, HONOR = "Rewards", "Experience", "You shall be granted the title:", "Honor"
REWARD_SPELL, REWARD_AURA, REWARD_ABILITY = "You will learn:", "The following will be cast on you:", "You will learn the ability:"
BONUS_SKILLPOINTS, BONUS_SKILLPOINTS_TOOLTIP = "%s", "+%d %s"
PLAYER_FACTION_GROUP = { [0] = "Horde", [1] = "Alliance" }
Enum = { QuestCompleteSpellType = { LegacyBehavior = 0, Follower = 1, Tradeskill = 2, Ability = 3, Aura = 4, Spell = 5,
    Unlock = 6, Companion = 7, QuestlineUnlock = 8, QuestlineReward = 9, QuestlineUnlockPart = 10, PossibleReward = 11 },
    SpellBookSpellBank = { Player = 0 } }
Constants = { CurrencyConsts = { HONOR_CURRENCY_ID = 1792 } }

function UnitFactionGroup() return "Horde" end
function BreakUpLargeNumbers(n) return tostring(n) end
function AbbreviateNumbers(n) return n >= 1000 and string.format("%dK", n // 1000) or tostring(n) end
function GetColorForCurrencyReward(id, amount)
    return { GetRGB = function() if quest.capped and quest.capped[id] then return 1, 0.1, 0.1 end return 1, 1, 1 end }
end
CurrencyContainerUtil = { GetCurrencyContainerInfo = function(id, amount, name, texture, quality) return name, texture, amount, quality end }

function GetNumQuestLogChoices() return #(quest.choices or {}) end
function GetNumQuestLogRewards() return #(quest.items or {}) end
function GetQuestLogRewardMoney() return quest.money or 0 end
function GetQuestLogRewardXP() return quest.xp or 0 end
function GetQuestLogRewardHonor() return quest.honor or 0 end
function GetQuestLogRewardTitle() return quest.title end
function GetQuestLogRewardSkillPoints()
    if quest.skill then return quest.skill[1], quest.skill[2], quest.skill[3] end
end
function GetQuestLogRewardArtifactXP() return 0 end
function GetQuestLogChoiceInfoLootType(i) return quest.choices[i].currencyID and 1 or 0 end
function GetQuestLogChoiceInfo(i)
    local c = quest.choices[i]
    return c.name, c.icon, c.count, 1, true, c.itemID
end
function GetQuestLogRewardInfo(i)
    local c = quest.items[i]
    return c.name, c.icon, c.count, 1, true, c.itemID
end
function GetQuestLogItemLink(kind, index) return "link:" .. kind .. ":" .. index end
function IsModifiedClick() return true end
function HandleModifiedItemClick(link) handled[#handled + 1] = link end
ChatFrameUtil = { InsertLink = function(link) links[#links + 1] = link end }
C_Spell = { GetSpellLink = function(id) return "spell:" .. id end }
C_SpellBook = { IsSpellInSpellBook = function(id) return quest.known and quest.known[id] or false end }
C_Item = { GetItemNameByID = function() return nil end, GetItemIconByID = function() return nil end }
C_QuestInfoSystem = {
    GetQuestRewardCurrencies = function() return quest.currencies or {} end,
    GetQuestRewardSpells = function() return quest.spells or {} end,
    GetQuestRewardSpellInfo = function(_, id) return quest.spellInfo and quest.spellInfo[id] end,
}
C_QuestLog = {
    SetSelectedQuest = function(id) selected = id end,
    ShouldShowQuestRewards = function() return not quest.hidden end,
    GetQuestRewardCurrencyInfo = function(_, i, isChoice) return isChoice and quest.choices[i] or nil end,
}
function GetQuestLogQuestText() return "", "" end
function GetNumQuestLeaderBoards() return 0 end
function GetMoney() return 0 end

GameTooltip = {}
function GameTooltip:SetOwner() end
function GameTooltip:Show() end
function GameTooltip:AddLine() end
for _, method in ipairs({ "SetQuestLogItem", "SetQuestLogCurrency", "SetSpellByID", "SetCurrencyByID", "SetItemByID", "SetText" }) do
    GameTooltip[method] = function(_, ...) tipCalls[#tipCalls + 1] = { method, ... } end
end

-- Regions: only what the page writes and the checks read.
local function Region(kind)
    local r = { kind = kind, shown = true, text = nil, scripts = {} }
    function r:SetText(t) self.text = t end
    function r:SetTexture(t) self.texture = t end
    function r:SetTextColor(...) self.color = { ... } end
    function r:Show() self.shown = true end
    function r:Hide() self.shown = false end
    function r:SetScale(s) self.scale = s end
    function r:SetScript(name, fn) self.scripts[name] = fn end
    function r:GetStringWidth() return 100 end
    function r:GetTop() return 600 end
    function r:GetBottom() return 300 end
    function r:GetEffectiveScale() return 1 end
    function r:CreateFontString() return Region("text") end
    setmetatable(r, { __index = function() return function() end end })
    return r
end

local ns = { QL = {}, EMPTY = {} }
function ns.SetPointOnce() end
function ns.HideTip() end
function ns.CoinText(copper) return copper .. "c" end
function ns.PageInk(r, g, b) return r, g, b end
function ns.PageDark() return false end
function ns.RewardSlot(parent, onEnter, onClick)
    local button = Region("button")
    button.icon, button.count, button.name = Region("texture"), Region("text"), Region("text")
    button.scripts.OnEnter, button.scripts.OnClick = onEnter, onClick
    parent.buttons[#parent.buttons + 1] = button
    return button
end
function ns.QL.WaitForItem(id) waited[#waited + 1] = id end

for _, file in ipairs({ "Quest/QuestLogRewards.lua", "Quest/QuestLogDetail.lua" }) do
    assert(loadfile(ROOT .. "/" .. file))("ClassicUIForever", ns)
end
local QL = ns.QL

-- A window as the quest log's: one child for the text and the rewards, a scroll bar.
local child = Region("frame")
child.buttons = {}
local window = { detailChild = child, detailBar = { SetRange = function() end } }
local function Fill(rewards)
    quest = rewards
    QL.ResetDetail(window)
    QL.FillDetail(window, { questID = 77, questLogIndex = 1, title = "A quest" }, 300, function() end)
    local shown = {}
    for _, button in ipairs(child.buttons) do
        if button.shown then shown[#shown + 1] = button end
    end
    return shown
end
local function Named(buttons, name)
    for _, button in ipairs(buttons) do
        if button.name.text == name then return button end
    end
end
-- The page's font strings are made by child:CreateFontString: keep each to read its text.
child.strings = {}
function child:CreateFontString()
    local fs = Region("text")
    self.strings[#self.strings + 1] = fs
    return fs
end
local function Has(text)
    for _, fs in ipairs(child.strings) do
        if fs.shown and fs.text == text then return true end
    end
    return false
end
local function Tip(button)
    tipCalls = {}
    button.scripts.OnEnter(button)
    return tipCalls[1] or {}
end

------------------------------------------------------------------ #363: only currencies (Honor Points, Rank Points)

local shown = Fill({ currencies = {
    { currencyID = 1901, name = "Honor Points", texture = "honor", totalRewardAmount = 300 },
    { currencyID = 1902, name = "Rank Points", texture = "rank", totalRewardAmount = 750 },
} })
Check(selected == 77, "the page selects its quest before reading the rewards")
Check(Has("Rewards") and Has("You will receive:"), "a quest paying only currencies gets the Rewards title and the receive header")
Check(#shown == 2, "and one button a currency (" .. #shown .. ")")
local honorPoints, rankPoints = Named(shown, "Honor Points"), Named(shown, "Rank Points")
Check(honorPoints and honorPoints.count.text == "300" and honorPoints.icon.texture == "honor", "Honor Points with its icon and 300 on it")
Check(rankPoints and rankPoints.count.text == "750", "Rank Points with 750 on it")
local call = rankPoints and Tip(rankPoints) or {}
Check(call[1] == "SetQuestLogCurrency" and call[2] == "reward" and call[3] == 2 and call[4] == 77,
    "a currency's tooltip is the game's own, by its place among the currencies")

------------------------------------------------------------------ items as before, currencies after them

shown = Fill({ money = 1500, xp = 900, items = { { name = "Boots", icon = "boots", count = 1, itemID = 11 }, { name = "Bandage", icon = "b", count = 5, itemID = 12 } },
    currencies = { { currencyID = 5, name = "Marks", texture = "m", totalRewardAmount = 2500 } }, capped = { [5] = true } })
Check(#shown == 3 and shown[1].name.text == "Boots" and shown[2].name.text == "Bandage" and shown[3].name.text == "Marks",
    "fixed items first, then the currencies, in the game's order")
Check(shown[1].count.text == "" and shown[2].count.text == 5, "an item's count shows past 1, as before")
Check(shown[3].count.text == "2K" and shown[3].count.color[2] == 0.1, "a large currency amount is shortened, red when it would pass the cap")
Check(shown[1].count.color[1] == 1 and shown[1].count.color[2] == 1, "and an item's count is white again on a reused button")
Check(Has("1500c") and Has("Experience: 900"), "the coins and the experience line are still there")
call = Tip(shown[2])
Check(call[1] == "SetQuestLogItem" and call[2] == "reward" and call[3] == 2, "an item's tooltip is unchanged")
-- #269: a modified click on an item goes to the game's own handler (a chat link, the dressing room on Ctrl-click).
handled = {}
shown[2].scripts.OnClick(shown[2])
Check(handled[1] == "link:reward:2", "an item's modified click goes to the game's handler with the item's link (#269)")

------------------------------------------------------------------ choices: items and currencies counted apart

shown = Fill({ choices = { { name = "Sword", icon = "s", count = 1, itemID = 21 }, { currencyID = 9, name = "Tokens", texture = "t", totalRewardAmount = 40 },
    { name = "Shield", icon = "sh", count = 1, itemID = 22 } } })
Check(Has("Choose one:") and #shown == 3, "choices under their header, a currency among them")
local tokens, shield = Named(shown, "Tokens"), Named(shown, "Shield")
call = tokens and Tip(tokens) or {}
Check(call[1] == "SetQuestLogCurrency" and call[2] == "choice" and call[3] == 1, "a currency choice's tooltip counts currencies only")
call = shield and Tip(shield) or {}
Check(call[1] == "SetQuestLogItem" and call[2] == "choice" and call[3] == 2, "an item choice's tooltip counts items only")

------------------------------------------------------------------ honor, a title, skill points, spells

shown = Fill({ honor = 1250, title = "Scarab Lord", skill = { "Fishing", "fish", 5 },
    spells = { 100, 101, 102 }, known = { [102] = true },
    spellInfo = { [100] = { texture = "sp", name = "Summon Felsteed", isSpellLearned = true },
        [101] = { texture = "au", name = "Blessing" }, [102] = { texture = "kn", name = "Known Already", isSpellLearned = true } } })
Check(Named(shown, "Honor") and Named(shown, "Honor").count.text == "1250" and Named(shown, "Honor").icon.texture:find("Honor%-Horde"),
    "honor with the player's faction icon and the amount")
Check(Tip(Named(shown, "Honor"))[1] == "SetCurrencyByID", "honor's tooltip is the game's honor currency")
Check(Has("You shall be granted the title:") and Named(shown, "Scarab Lord") ~= nil, "a title under the game's header")
Check(Named(shown, "Fishing") and Named(shown, "Fishing").count.text == 5, "skill points with the skill's icon and the points")
call = Tip(Named(shown, "Fishing"))
Check(call[1] == "SetText" and call[2] == "+5 Fishing", "skill points show the game's tooltip line")
Check(Has("You will learn:") and Named(shown, "Summon Felsteed") ~= nil, "a spell to learn under the game's header")
Check(Has("The following will be cast on you:") and Named(shown, "Blessing") ~= nil, "a spell cast on the player under its own header")
Check(Named(shown, "Known Already") == nil, "a spell the player already knows is left out, as the game leaves it")
call = Tip(Named(shown, "Summon Felsteed"))
Check(call[1] == "SetSpellByID" and call[2] == 100, "a spell's tooltip is the spell's")
links = {}
Named(shown, "Summon Felsteed").scripts.OnClick(Named(shown, "Summon Felsteed"))
Check(links[1] == "spell:100", "a spell's chat-link click links it")
Check(Has("You will also receive:"), "with a title or spells the fixed rewards read 'also'")

------------------------------------------------------------------ nothing to show, and hidden rewards

shown = Fill({})
Check(#shown == 0 and not Has("Rewards"), "a quest with no reward gets no Rewards section")
shown = Fill({ hidden = true, money = 100, xp = 50, honor = 10, items = { { name = "Boots", icon = "b", count = 1, itemID = 11 } } })
Check(#shown == 0 and not Has("Rewards"), "a quest the game hides the rewards of shows none here either")

if failed > 0 then
    print("quest_rewards_all_kinds_test: " .. failed .. " failed")
    os.exit(1)
end
print("quest_rewards_all_kinds_test: ok")
