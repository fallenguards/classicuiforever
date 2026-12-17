local _, ns = ...

-- The rewards of a quest in the log, every kind the game's own quest page lists (its QuestInfo_ShowRewards) in its
-- order: what to draw for each, its tooltip and its click. Quest/QuestLogDetail.lua lays them down the page.

local QL = ns.QL

local GREEN = { 0.1, 1, 0.1 }
local TITLE_ICON, WAR_MODE_ICON = "Interface\\Icons\\INV_Misc_Note_02", "Interface\\Icons\\UI_WARMODE"
local HONOR_HORDE, HONOR_ALLIANCE = "Interface\\Icons\\PVPCurrency-Honor-Horde", "Interface\\Icons\\PVPCurrency-Honor-Alliance"
local FACTION_ICON = "Interface\\Icons\\UI_MajorFaction_%s"
local SESSION_BONUS_ITEM = 171305   -- the game's party sync bonus reward
local LOOT_CURRENCY = 1             -- GetQuestLogChoiceInfoLootType: 0 an item, 1 a currency

-- The game's spell reward kinds (Enum.QuestCompleteSpellType) in its order, each with its header's global string.
local SPELL_KINDS = {
    { "Follower", "REWARD_FOLLOWER" }, { "Companion", "REWARD_COMPANION" }, { "Tradeskill", "REWARD_TRADESKILL_SPELL" },
    { "Ability", "REWARD_ABILITY" }, { "Aura", "REWARD_AURA" }, { "Spell", "REWARD_SPELL" }, { "Unlock", "REWARD_UNLOCK" },
    { "QuestlineUnlock", "REWARD_QUESTLINE_UNLOCK" }, { "QuestlineReward", "REWARD_QUESTLINE_REWARD" },
    { "QuestlineUnlockPart", "REWARD_QUESTLINE_UNLOCK_PART" }, { "PossibleReward", "REWARD_POSSIBLE_QUEST_REWARD" },
}

local function Big(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end
local function Short(n) return AbbreviateNumbers and AbbreviateNumbers(n) or tostring(n) end

-- An item: read at `index`, its tooltip and link at `tipIndex` (among choices the game counts items and currencies apart).
local function Item(rewardType, index, tipIndex, questID)
    local read = rewardType == "choice" and GetQuestLogChoiceInfo or GetQuestLogRewardInfo
    local name, icon, count, _, _, itemID = read(index, questID)
    if itemID and (name == nil or name == "" or icon == nil) then QL.WaitForItem(itemID) end
    return { kind = "item", rewardType = rewardType, index = tipIndex, icon = icon, itemID = itemID,
        name = name or (itemID and ("item " .. itemID)) or "", count = (count or 0) > 1 and count or "" }
end

-- A currency as the game's reward button shows it: its container's name and icon, the amount on the icon past 1.
local function Currency(info, rewardType, index)
    local name, icon, amount = info.name, info.texture, info.totalRewardAmount or 0
    if CurrencyContainerUtil and CurrencyContainerUtil.GetCurrencyContainerInfo then
        name, icon, amount = CurrencyContainerUtil.GetCurrencyContainerInfo(info.currencyID, amount, name, icon, info.quality)
    end
    amount = amount or 0
    local color = GetColorForCurrencyReward and GetColorForCurrencyReward(info.currencyID, amount)
    return { kind = "currency", rewardType = rewardType, index = index, icon = icon, name = name or "",
        count = amount > 1 and Short(amount) or "", countColor = color and { color:GetRGB() } or nil }
end

-- A spell reward still worth showing: not known, a boost spell only on a fresh boost, a follower only when not owned.
local function SpellWanted(info, spellID)
    local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    if bank and C_SpellBook and C_SpellBook.IsSpellInSpellBook and C_SpellBook.IsSpellInSpellBook(spellID, bank, true) then
        return false
    end
    if info.isBoostSpell and not (IsCharacterNewlyBoosted and IsCharacterNewlyBoosted()) then return false end
    local garrison = C_Garrison
    return not (info.garrFollowerID and garrison and garrison.IsFollowerCollected and garrison.IsFollowerCollected(info.garrFollowerID))
end

local function Follower(id)
    return C_Garrison and C_Garrison.GetFollowerInfo and C_Garrison.GetFollowerInfo(id) or nil
end

-- The game's kind for a spell reward (its GetRewardSpellBucketType).
local function SpellKind(info, kinds)
    if info.type and info.type ~= kinds.LegacyBehavior then return info.type end
    if info.isTradeskillSpell then return kinds.Tradeskill end
    if info.isBoostSpell then return kinds.Ability end
    if info.garrFollowerID then
        local follower = Follower(info.garrFollowerID)
        local companion = Enum.GarrisonFollowerType and Enum.GarrisonFollowerType.FollowerType_9_0_GarrisonFollower
        if follower and companion and follower.followerTypeID == companion then return kinds.Companion end
        return kinds.Follower
    end
    if info.isSpellLearned then return kinds.Spell end
    if info.genericUnlock then return kinds.Unlock end
    return kinds.Aura
end

local function SpellEntry(info, spellID)
    local follower = info.garrFollowerID and Follower(info.garrFollowerID)
    if follower then
        return { kind = "follower", id = info.garrFollowerID, icon = follower.portraitIconID, name = follower.name or "" }
    end
    return { kind = "spell", spellID = spellID, icon = info.texture, name = info.name or "" }
end

-- Adds a section a spell kind; returns how many spells the quest lists (the "also" in the next header reads it).
local function SpellSections(questID, sections)
    local kinds, system = Enum.QuestCompleteSpellType, C_QuestInfoSystem
    if not (kinds and system and system.GetQuestRewardSpells and system.GetQuestRewardSpellInfo) then return 0 end
    local spells = system.GetQuestRewardSpells(questID) or ns.EMPTY
    local buckets = {}
    for _, spellID in ipairs(spells) do
        local info = spellID and spellID > 0 and system.GetQuestRewardSpellInfo(questID, spellID)
        if info and info.texture and SpellWanted(info, spellID) then
            local kind = SpellKind(info, kinds)
            local bucket = buckets[kind]
            if not bucket then
                -- The game writes a kind's header unless its first spell hides the learn text.
                bucket = { quiet = info.hideSpellLearnText, entries = {} }
                buckets[kind] = bucket
            end
            bucket.entries[#bucket.entries + 1] = SpellEntry(info, spellID)
        end
    end
    for _, pair in ipairs(SPELL_KINDS) do
        local bucket = kinds[pair[1]] ~= nil and buckets[kinds[pair[1]]]
        if bucket then
            sections[#sections + 1] = { header = not bucket.quiet and _G[pair[2]] or nil, entries = bucket.entries }
        end
    end
    return #spells
end

-- The choices: items, and currencies where the game offers one.
local function ChoiceSection(questID, count, sections)
    if count <= 0 then return end
    local entries, items, currencies = {}, 0, 0
    for i = 1, count do
        if GetQuestLogChoiceInfoLootType and GetQuestLogChoiceInfoLootType(i) == LOOT_CURRENCY then
            local info = C_QuestLog.GetQuestRewardCurrencyInfo and C_QuestLog.GetQuestRewardCurrencyInfo(questID, i, true)
            if info and info.currencyID then
                currencies = currencies + 1
                entries[#entries + 1] = Currency(info, "choice", currencies)
            end
        else
            items = items + 1
            entries[#entries + 1] = Item("choice", i, items, questID)
        end
    end
    sections[#sections + 1] = { header = REWARD_CHOICES or "Choose one of the following rewards:", entries = entries }
end

local function ArtifactSection(sections)
    if not GetQuestLogRewardArtifactXP then return end
    local amount, category = GetQuestLogRewardArtifactXP()
    if (amount or 0) <= 0 then return end
    local icon
    if C_ArtifactUI and C_ArtifactUI.GetArtifactXPRewardTargetInfo then
        icon = select(2, C_ArtifactUI.GetArtifactXPRewardTargetInfo(category))
    end
    sections[#sections + 1] = { entries = { { kind = "artifact", icon = icon or "Interface\\Icons\\INV_Misc_QuestionMark",
        name = Big(amount), tip = ARTIFACT_XP_REWARD } } }
end

-- The fixed rewards past the items, as the game orders them: currencies, renown, the War Mode bonus, honor.
local function FixedExtras(questID, shown, entries)
    local system = C_QuestInfoSystem
    for i, info in ipairs(system and system.GetQuestRewardCurrencies and system.GetQuestRewardCurrencies(questID) or ns.EMPTY) do
        entries[#entries + 1] = Currency(info, "reward", i)
    end
    if not shown then return end
    local log = C_QuestLog
    local reps = log.GetQuestLogMajorFactionReputationRewards and log.GetQuestLogMajorFactionReputationRewards(questID)
    for _, rep in ipairs(reps or ns.EMPTY) do
        local data = C_MajorFactions and C_MajorFactions.GetMajorFactionData and C_MajorFactions.GetMajorFactionData(rep.factionID)
        if data then
            entries[#entries + 1] = { kind = "faction", id = data.factionID, faction = data.name, amount = rep.rewardAmount,
                icon = FACTION_ICON:format(data.textureKit or ""), count = Short(rep.rewardAmount or 0),
                name = (QUEST_REPUTATION_REWARD_TITLE or "%s"):format(data.name or "") }
        end
    end
    if log.QuestHasWarModeBonus and log.QuestHasWarModeBonus(questID) and C_PvP and C_PvP.IsWarModeDesired
        and C_PvP.IsWarModeDesired() then
        entries[#entries + 1] = { kind = "warmode", icon = WAR_MODE_ICON, name = WAR_MODE_BONUS or "", nameColor = GREEN,
            count = (PLUS_PERCENT_FORMAT or "+%d%%"):format(C_PvP.GetWarModeRewardBonus() or 0), countColor = GREEN }
    end
    local honor = GetQuestLogRewardHonor and GetQuestLogRewardHonor() or 0
    if honor > 0 then
        local horde = UnitFactionGroup("player") == (PLAYER_FACTION_GROUP and PLAYER_FACTION_GROUP[0] or "Horde")
        entries[#entries + 1] = { kind = "honor", icon = horde and HONOR_HORDE or HONOR_ALLIANCE, name = HONOR or "", count = Big(honor) }
    end
end

local function SkillEntry(entries)
    if not GetQuestLogRewardSkillPoints then return end
    local skill, icon, points = GetQuestLogRewardSkillPoints()
    if (points or 0) <= 0 then return end
    entries[#entries + 1] = { kind = "skill", icon = icon, count = points,
        name = skill and BONUS_SKILLPOINTS and BONUS_SKILLPOINTS:format(skill) or "",
        tip = skill and BONUS_SKILLPOINTS_TOOLTIP and BONUS_SKILLPOINTS_TOOLTIP:format(points, skill) or nil }
end

-- RewardSections(questID) -> sections, xp, for the log's selected quest (the game's readers of honor, title and skill
-- points take no quest). A section: header or nil, coins or nil, entries; an entry: kind, icon, name, count and
-- what its tooltip and click read.
function QL.RewardSections(questID)
    local sections = {}
    local shown = not C_QuestLog.ShouldShowQuestRewards or C_QuestLog.ShouldShowQuestRewards(questID)
    local numChoices = shown and GetNumQuestLogChoices(questID, true) or 0
    local numItems = shown and GetNumQuestLogRewards(questID) or 0
    local money = shown and GetQuestLogRewardMoney(questID) or 0
    local xp = shown and GetQuestLogRewardXP and GetQuestLogRewardXP(questID) or 0
    if shown then ArtifactSection(sections) end
    ChoiceSection(questID, numChoices, sections)
    local numSpells = SpellSections(questID, sections)
    local title = shown and GetQuestLogRewardTitle and GetQuestLogRewardTitle() or nil
    if title then
        sections[#sections + 1] = { header = REWARD_TITLE, entries = { { kind = "title", icon = TITLE_ICON, name = title } } }
    end

    local entries = {}
    if shown then SkillEntry(entries) end
    for i = 1, numItems do entries[#entries + 1] = Item("reward", i, i, questID) end
    FixedExtras(questID, shown, entries)
    if #entries > 0 or money > 0 then
        local also = numChoices > 0 or numSpells > 0 or title ~= nil
        sections[#sections + 1] = { entries = entries, coins = money > 0 and ns.CoinText(money) or nil,
            header = also and (REWARD_ITEMS or "You will also receive:") or (REWARD_ITEMS_ONLY or "You will receive:") }
    end
    if C_QuestLog.QuestHasQuestSessionBonus and C_QuestLog.QuestHasQuestSessionBonus(questID) then
        local name, icon = C_Item.GetItemNameByID(SESSION_BONUS_ITEM), C_Item.GetItemIconByID(SESSION_BONUS_ITEM)
        if not name then QL.WaitForItem(SESSION_BONUS_ITEM) end
        sections[#sections + 1] = { header = QUEST_SESSION_BONUS_LOOT_REWARD_FRAME_TITLE,
            entries = { { kind = "bonus", itemID = SESSION_BONUS_ITEM, icon = icon, name = name or "" } } }
    end
    return sections, xp
end

local function FactionTip(tip, entry)
    tip:SetText((QUEST_REPUTATION_REWARD_TITLE or "%s"):format(entry.faction or ""), 1, 1, 1)
    if C_Reputation and C_Reputation.IsAccountWideReputation and C_Reputation.IsAccountWideReputation(entry.id)
        and REPUTATION_TOOLTIP_ACCOUNT_WIDE_LABEL then
        local r, g, b = 0, 0.8, 1
        if ACCOUNT_WIDE_FONT_COLOR then r, g, b = ACCOUNT_WIDE_FONT_COLOR:GetRGB() end
        tip:AddLine(REPUTATION_TOOLTIP_ACCOUNT_WIDE_LABEL, r, g, b)
    end
    if QUEST_REPUTATION_REWARD_TOOLTIP then
        tip:AddLine(QUEST_REPUTATION_REWARD_TOOLTIP:format(entry.amount or 0, entry.faction or ""), nil, nil, nil, true)
    end
end

local function FollowerTip(self, entry)
    if not (GarrisonFollowerTooltip and GarrisonFollowerTooltipTemplate_BuildDefaultDataForID) then return end
    ns.SetPointOnce(GarrisonFollowerTooltip, "BOTTOMLEFT", self, "TOPRIGHT")
    local data = GarrisonFollowerTooltipTemplate_BuildDefaultDataForID(entry.id)
    if data then GarrisonFollowerTooltip_ShowWithData(data) end
end

-- The tooltip a reward button of the game's own shows for each kind; a title, as there, has none.
function QL.RewardTip(self)
    local entry = self.entry
    if not entry then return end
    local kind, tip = entry.kind, GameTooltip
    if kind == "follower" then return FollowerTip(self, entry) end
    if kind == "title" or ((kind == "skill" or kind == "artifact") and not entry.tip) then return end
    tip:SetOwner(self, "ANCHOR_RIGHT")
    if kind == "item" then
        pcall(tip.SetQuestLogItem, tip, entry.rewardType, entry.index, self.questID)
    elseif kind == "currency" then
        pcall(tip.SetQuestLogCurrency, tip, entry.rewardType, entry.index, self.questID)
    elseif kind == "spell" then
        tip:SetSpellByID(entry.spellID, nil, true)
    elseif kind == "bonus" then
        tip:SetItemByID(entry.itemID)
    elseif kind == "honor" then
        local id = Constants and Constants.CurrencyConsts and Constants.CurrencyConsts.HONOR_CURRENCY_ID
        if id then tip:SetCurrencyByID(id) else tip:SetText(entry.name, 1, 1, 1) end
    elseif kind == "faction" then
        FactionTip(tip, entry)
    elseif kind == "warmode" then
        tip:SetText(entry.name)
        if WAR_MODE_BONUS_QUEST then tip:AddLine(WAR_MODE_BONUS_QUEST, 1, 1, 1, true) end
    else
        tip:SetText(entry.tip, 1, 1, 1, nil, true)
    end
    tip:Show()
end

function QL.RewardLeft(self)
    ns.HideTip(self)
    if GarrisonFollowerTooltip then GarrisonFollowerTooltip:Hide() end
end

-- A modified click as the game's own reward buttons take it: an item's chat link, dressing room and the rest; a
-- spell's or follower's chat link.
function QL.RewardClicked(self)
    local entry = self.entry
    if not entry then return end
    local kind = entry.kind
    if kind == "item" then
        if not IsModifiedClick() then return end
        local ok, link = pcall(GetQuestLogItemLink, entry.rewardType, entry.index, self.questID)
        if not (ok and link) then return end
        if HandleModifiedItemClick then
            HandleModifiedItemClick(link)
        elseif IsModifiedClick("CHATLINK") and ChatFrameUtil and ChatFrameUtil.InsertLink then
            ChatFrameUtil.InsertLink(link)
        end
    elseif (kind == "spell" or kind == "follower") and IsModifiedClick("CHATLINK") then
        local link
        if kind == "spell" then
            link = C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(entry.spellID)
        else
            link = C_Garrison and C_Garrison.GetFollowerLinkByID and C_Garrison.GetFollowerLinkByID(entry.id)
        end
        if link and ChatFrameUtil and ChatFrameUtil.InsertLink then ChatFrameUtil.InsertLink(link) end
    end
end
