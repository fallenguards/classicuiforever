local _, ns = ...
local L = ns.L

-- 1.x spellbook: parchment book, 12 spells a page in two columns, school tabs
-- on the right, page arrows and book tabs at the foot. Geometry from Classic
-- Era's SpellBookFrame, data from C_SpellBook; secure buttons cast.
-- Replaces the client book (micro button, key, /spellbook); talents stay the client's.

local SPELLS_PER_PAGE = 12
local MAX_SKILL_TABS = 8
local BOOK_W, BOOK_H = 384, 512
-- The X: its centre from the book's top right.
local SPELLBOOK_CLOSE_X = -44
local SPELLBOOK_CLOSE_Y = -25
local SPELLBOOK_CLOSE_SIZE = 32
local BUTTON_SIZE, COLUMN_X, ROW_GAP = 37, 157, 14
local FIRST_X, FIRST_Y = 34, -85

local BANK_PLAYER = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
local BANK_PET = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet or 1
-- Skill tabs down the book's right edge: the first's top-left from the top-right corner, then one per 49 (32 + 17 gap).
local SKILL_TAB_X, SKILL_TAB_Y, SKILL_TAB_STEP = -32, -65, 49
local ITEM_FUTURE = Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell
local ITEM_FLYOUT = Enum.SpellBookItemType and Enum.SpellBookItemType.Flyout
local ITEM_SPELL = Enum.SpellBookItemType and Enum.SpellBookItemType.Spell or 1
local ITEM_NONE = Enum.SpellBookItemType and Enum.SpellBookItemType.None or 0
local GENERAL_LINE = Enum.SpellBookSkillLineIndex and Enum.SpellBookSkillLineIndex.General or 1

local IsSecret = ns.IsSecret
local EMPTY = ns.EMPTY

-- Art specs, built once.
local ADD_HL = { add = true }
local SB_QUARTERS = {   -- shared: the small professions book wears the same frame (Skills/ProfessionsBookFrame.lua)
    { key = "sbTopLeft", layer = "BACKGROUND", w = 256, h = 256, point = "TOPLEFT" },
    { key = "sbTopRight", layer = "BACKGROUND", w = 128, h = 256, point = "TOPRIGHT" },
    { key = "sbBotLeft", layer = "BACKGROUND", w = 256, h = 256, point = "BOTTOMLEFT" },
    { key = "sbBotRight", layer = "BACKGROUND", w = 128, h = 256, point = "BOTTOMRIGHT" },
}
ns.SPELLBOOK_QUARTERS = SB_QUARTERS

local active = false
local book
-- The book is its own under the gamepad too (UI/PadNav.lua); the game's spell window hosts nothing.
local function Hosted() return false end
-- A skill line hidden for a moment (a form change): its tab comes back once shown (UpdateSkillTabs).
local heldLine
-- Secure drag from our own casting buttons: the wrap hands the game "spell, id" and the game picks it up itself,
-- in a fight too (SecureHandlers PickupAny). Nothing of the client's spellbook is borrowed.
local dragWrap = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
-- A pet's entry is no "spell" to the game: in a fight it comes from the first of its copies still on the pool
-- (Spells/PetPool.lua), out of one from the book (the plain drag).
local DRAG_BODY = [[
    local id = self:GetAttribute("dragspell")
    if id then return "spell", id end
    if not PlayerInCombat() then return end
    local i, slot = 1, self:GetAttribute("pool1")
    while slot do
        if HasAction(slot) then return "action", slot end
        i = i + 1
        slot = self:GetAttribute("pool" .. i)
    end
]]

local pickCount = 0

-- The book's professions page: Forever's professions window; retail's professions book (its crafting window is no page
-- of the book and stays up beside it, #233).
local PAGE_WINDOW = ns.OnForever() and "ProfessionsFrame" or "ProfessionsBookFrame"
local function BookMacro()
    -- That page first: its close is the client's own, so it goes in a fight too (the book takes its slot).
    return "/click " .. PAGE_WINDOW .. "CloseButton\n/click ForeverClassicUISpellBookClicks"
end
-- One page of the book at a time, as the key's macro does: the professions page shut first.
local function ShutPage()
    local page = _G[PAGE_WINDOW]
    if page and page:IsShown() and not InCombatLockdown() then ns.HidePanel(page) end
end

local state = {
    bank = BANK_PLAYER,
    line = 1,           -- selected skill line index (player bank)
    pages = {},         -- current page per skill line, plus pages.pet
    slots = {},         -- spell book slot indices for the selected tab, future spells dropped
    search = "",        -- text in the search box; while set, the slots come from every tab
    lines = {},         -- scratch: the skill lines in tab order (Spells/BookLines.lua)
    training = false,   -- the trainer list's page is up (Spells/BookTraining.lua)
}

local function CurrentPageKey()
    if state.search ~= "" then return "search" end
    return state.bank == BANK_PET and "pet" or state.line
end

local function CurrentPage()
    return state.pages[CurrentPageKey()] or 1
end

local function SetPage(page)
    state.pages[CurrentPageKey()] = page
end

local function PetSpellCount()
    local ok, count, token = pcall(C_SpellBook.HasPetSpells)
    if not ok or not count or IsSecret(count) then return 0 end
    return count, token
end

-- Player item info; an entry listed without it is built from its spell, else it would draw blank.
local function ItemInfo(slot, bank)
    -- An entry of the Transmogrify tab is no book item (Spells/BookOutfits.lua).
    if ns.OutfitSlot(slot) then return ns.OutfitInfo(slot) end
    local info = C_SpellBook.GetSpellBookItemInfo(slot, bank)
    if info or bank ~= BANK_PLAYER then return info end
    local ok, kind, id = pcall(C_SpellBook.GetSpellBookItemType, slot, bank)
    if not ok or kind == nil or id == nil or IsSecret(kind) or IsSecret(id) or kind ~= ITEM_SPELL then return nil end
    local spell = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
    if not spell or spell.name == nil then return nil end
    local passive = C_Spell.IsSpellPassive and C_Spell.IsSpellPassive(id)
    return { name = spell.name, subName = C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(id) or "", iconID = spell.iconID,
        actionID = id, spellID = id, itemType = kind, isPassive = not IsSecret(passive) and passive or false, fromSpell = true }
end

-- True if the item's name or rank holds the query; an entry built from its spell matches by that.
local function SpellMatches(index, bank, query)
    local ok, name, sub = pcall(C_SpellBook.GetSpellBookItemName, index, bank)
    if not ok or type(name) ~= "string" or IsSecret(name) then
        local info = ItemInfo(index, bank)
        if not info then return false end
        name, sub = info.name, info.subName
        if type(name) ~= "string" or IsSecret(name) then return false end
    end
    if name:lower():find(query, 1, true) then return true end
    return type(sub) == "string" and not IsSecret(sub) and sub:lower():find(query, 1, true) ~= nil
end

-- A yes from one of the game's own book checks; a secret answer counts as no.
local function Says(check, slot)
    local yes = check and check(slot, BANK_PLAYER)
    return not IsSecret(yes) and yes == true
end

-- Known player items only, never future spells (1.x never listed them) nor empty entries. Grouped (spellBookFlyouts), a
-- flyout stands for the spells it holds; else they stand alone, as 1.x listed them. Out of a search, Hide Passives and
-- Top ranks only leave out what the game's own book does.
local function Listed(slot, searching)
    local info = ItemInfo(slot, BANK_PLAYER)
    if not info then return false end
    local kind, name = info.itemType, info.name
    if kind ~= nil and not IsSecret(kind) and (kind == ITEM_FUTURE or kind == ITEM_NONE) then return false end
    local db = ns.db or EMPTY
    if kind == ITEM_FLYOUT then
        if db.spellBookFlyouts ~= true then return false end
    elseif db.spellBookFlyouts == true and Says(C_SpellBook.IsSpellBookItemLooseFlyoutMember, slot) then
        return false
    end
    if not searching then
        if db.spellBookHidePassives == true and info.isPassive then return false end
        if db.spellBookTopRank == true and Says(C_SpellBook.IsSpellBookItemLowRank, slot) then return false end
    end
    return IsSecret(name) or (type(name) == "string" and name ~= "")
end

local function Pack(...) return select("#", ...), { ... } end

-- Slots of the last TradeSlots read; the client's book has no button for them.
-- Trade and profession spells (Poisons, Mining, Smelting...) sit outside every skill line here; 1.x listed them in General.
local function TradeSlots()
    local out, seen = {}, {}
    if not GetProfessions or not GetProfessionInfo then return out end
    local count, profs = Pack(GetProfessions())
    for i = 1, count do
        local prof = profs[i]
        local numSpells, offset
        if prof and not IsSecret(prof) then numSpells, offset = select(5, GetProfessionInfo(prof)) end
        if type(numSpells) == "number" and type(offset) == "number" and not IsSecret(numSpells) and not IsSecret(offset) then
            for slot = offset + 1, offset + math.max(numSpells, 1) do
                local info = Listed(slot) and ItemInfo(slot, BANK_PLAYER)
                if numSpells == 0 and not (ns.prof and ns.prof.OpensTrade and ns.prof.OpensTrade(info)) then info = nil end
                local id = info and info.actionID
                if id and not IsSecret(id) and not seen[id] then
                    seen[id] = true
                    out[#out + 1] = { slot = slot, id = id }
                end
            end
        end
    end
    return out
end

local function SortKey(slot)
    local ok, name = pcall(C_SpellBook.GetSpellBookItemName, slot, BANK_PLAYER)
    if not ok or IsSecret(name) or type(name) ~= "string" then
        local info = ItemInfo(slot, BANK_PLAYER)
        name = info and info.name
    end
    if IsSecret(name) or type(name) ~= "string" then return nil end
    return name:lower()
end

-- Trade slots into a list: by name among General's (1.x sorted it), else appended; none twice.
local function MergeTrade(slots, query, sorted)
    local trade = TradeSlots()
    if #trade == 0 then return end
    local have, keys = {}, {}
    for i, slot in ipairs(slots) do
        have["s" .. slot] = true
        local info = ItemInfo(slot, BANK_PLAYER)
        local id = info and info.actionID
        if id and not IsSecret(id) then have[id] = true end
        if sorted then keys[i] = SortKey(slot) end
    end
    for _, entry in ipairs(trade) do
        if not have[entry.id] and not have["s" .. entry.slot] and (not query or SpellMatches(entry.slot, BANK_PLAYER, query)) then
            have[entry.id] = true
            local at = #slots + 1
            local key = sorted and SortKey(entry.slot)
            if key then
                for i = 1, #slots do
                    if keys[i] and keys[i] > key then at = i break end
                end
            end
            table.insert(slots, at, entry.slot)
            if sorted then table.insert(keys, at, key or false) end
        end
    end
end

-- Signature of the trade slots, so a skill-up alone rebuilds nothing.
local function TradeSignature()
    local parts = {}
    for i, entry in ipairs(TradeSlots()) do parts[i] = entry.slot .. ":" .. entry.id end
    return table.concat(parts, ",")
end

-- Known items of the selected tab in order (1.x never listed future spells);
-- with a search, the matching known spells of every tab, in tab order.
local function CollectAllSlots()
    local slots = state.slots
    wipe(slots)
    local query = state.search:lower()
    if query ~= "" then
        if state.bank == BANK_PET then
            local count = PetSpellCount()
            for i = 1, count do
                if SpellMatches(i, BANK_PET, query) then slots[#slots + 1] = i end
            end
            return
        end
        for _, line in ipairs(ns.BookLines(state.lines)) do
            local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
            local first = (info.itemIndexOffset or 0) + 1
            local last = (info.itemIndexOffset or 0) + (info.numSpellBookItems or 0)
            for i = first, last do
                if Listed(i, true) and SpellMatches(i, BANK_PLAYER, query) then
                    slots[#slots + 1] = i
                end
            end
        end
        MergeTrade(slots, query, false)
        return
    end
    if state.bank == BANK_PET then
        local count = PetSpellCount()
        for i = 1, count do slots[#slots + 1] = i end
        return
    end
    if state.line == ns.OUTFIT_LINE then
        ns.OutfitSlots(slots)
        return
    end
    local info = C_SpellBook.GetSpellBookSkillLineInfo(state.line)
    if not info then return end
    local first = (info.itemIndexOffset or 0) + 1
    local last = (info.itemIndexOffset or 0) + (info.numSpellBookItems or 0)
    for i = first, last do
        if Listed(i) then slots[#slots + 1] = i end
    end
    if state.line == GENERAL_LINE then MergeTrade(slots, nil, true) end
end

local CollectSlots = CollectAllSlots

local function PageCount()
    return math.max(1, math.ceil(#state.slots / SPELLS_PER_PAGE))
end

-- CollectSlots for a tab other than the one on screen.
local function SlotsFor(bank, line, search)
    local keepBank, keepLine, keepSearch = state.bank, state.line, state.search
    state.bank, state.line, state.search = bank, line, search
    CollectSlots()
    local out = {}
    for i, index in ipairs(state.slots) do out[i] = index end
    state.bank, state.line, state.search = keepBank, keepLine, keepSearch
    return out
end

---------------------------------------------------------------------------
-- Spell buttons
---------------------------------------------------------------------------

local SUB_FONT = _G.SubSpellFont and "SubSpellFont" or "GameFontHighlightSmall"
local subColor, pageColor   -- the rank and page fonts' own colors, read once

-- Player: actionID (the entry's own spell), not the current override, which
-- changes in combat while a secure button keeps what it got out of combat;
-- the client swaps the override in at cast. Pet: actionID is a pet action.
local function CastID(info, bank)
    if (bank or state.bank) == BANK_PET then return info.spellID or info.actionID end
    return info.actionID or info.spellID
end

-- Professions window pads that turn the book to their tab (ns.SpellBookTurnPad): { pad, pet, wrapped }.
local turnPads = {}
function ns.SpellBookTurnPad(pad, pet)
    turnPads[#turnPads + 1] = { pad = pad, pet = pet }
    if book and book.ArmTurns then book.ArmTurns() end
end

-- Arms a casting button; out of combat only.
local function ArmSpell(btn, slot, bank)
    local info = slot and ItemInfo(slot, bank)
    btn.slot = info and slot or nil
    btn.bank = bank
    btn.isPassive = info and info.isPassive or nil
    btn.spellOnly = info and info.fromSpell and info.actionID or nil
    -- For a shift-click into a macro (the click lands on this button, not the slot under it).
    btn.macroName, btn.macroRank = info and info.name or nil, info and info.subName or nil
    -- A transmog outfit takes the game's own secure action in a spell's place.
    if ns.ArmOutfit(btn, info) then return end
    local id = info and not info.isPassive and info.itemType ~= ITEM_FLYOUT and CastID(info, bank) or nil
    if id and not IsSecret(id) then
        btn:SetAttribute("type1", "spell")
        btn:SetAttribute("spell", id)
    else
        btn:SetAttribute("type1", nil)
        btn:SetAttribute("spell", nil)
    end
    -- The secure drag takes our own spells by id, a pet's entries from their copies on the pool.
    btn:SetAttribute("dragspell", bank == BANK_PLAYER and btn:GetAttribute("spell") or nil)
    local pool = bank == BANK_PET and info and ns.PetPoolSlots(slot) or nil
    for i = 1, math.max(btn.poolCount or 0, pool and #pool or 0) do
        btn:SetAttribute("pool" .. i, pool and pool[i] or nil)
    end
    btn.poolCount = pool and #pool or 0
    -- A profession's spell opens its window: the book goes down with the cast, in a fight too (the click wrap).
    local trade = id ~= nil and ns.prof and ns.prof.OpensTrade and ns.prof.OpensTrade(info) or nil
    btn:SetAttribute("trade", trade and true or nil)
    -- A grouped flyout opens its row of spells instead (Spells/BookFlyouts.lua).
    ns.ArmBookFlyout(btn, bank == BANK_PLAYER and info and info.itemType == ITEM_FLYOUT and info.actionID or nil)
end

local function UpdateCooldown(btn)
    local cd = btn.cooldown
    if not btn.slot then cd:Clear(); return end
    if ns.OutfitCooldown(cd, btn.slot) then return end
    -- In combat the numbers are secret; the duration object goes to the swirl
    -- unread. The numeric path below is for clients without it.
    if C_SpellBook.GetSpellBookItemCooldownDuration and cd.SetCooldownFromDurationObject then
        local ok, duration = pcall(C_SpellBook.GetSpellBookItemCooldownDuration, btn.slot, state.bank)
        if ok and duration ~= nil then
            if pcall(cd.SetCooldownFromDurationObject, cd, duration, true) then return end
        end
    end
    local ok, info = pcall(C_SpellBook.GetSpellBookItemCooldown, btn.slot, state.bank)
    if not ok or not info then cd:Clear(); return end
    local enabled = info.isEnabled
    if not IsSecret(enabled) and enabled == false then cd:Clear(); return end
    -- Secret in combat, and passing them back errors: clear until combat ends.
    if IsSecret(info.startTime) or IsSecret(info.duration) or IsSecret(info.modRate) then
        cd:Clear()
        return
    end
    cd:SetCooldown(info.startTime, info.duration, info.modRate)
end

-- Action-bar tint (grey unusable, blue out of mana), in combat only: 1.x drew
-- spells plain out of combat, else a druid's bear spells sat dimmed all day.
local function UpdateUsable(btn)
    local icon = btn.Icon
    -- A grouped flyout is never usable to the game; its spells cast from its row, so it stays lit.
    if not btn.slot or btn.isPassive or btn.isFlyout or ns.OutfitSlot(btn.slot) or not C_SpellBook.IsSpellBookItemUsable
        or not InCombatLockdown() then
        icon:SetVertexColor(1, 1, 1)
        return
    end
    -- Pet commands and stances are no spells: the game calls them never usable.
    if (btn.bank or state.bank) == BANK_PET then
        local info = C_SpellBook.GetSpellBookItemInfo(btn.slot, BANK_PET)
        if not info or (not IsSecret(info.spellID) and not info.spellID) then
            icon:SetVertexColor(1, 1, 1)
            return
        end
    end
    local ok, usable, noPower = pcall(C_SpellBook.IsSpellBookItemUsable, btn.slot, state.bank)
    if not ok or IsSecret(usable) or IsSecret(noPower) or usable then
        icon:SetVertexColor(1, 1, 1)
    elseif noPower then
        icon:SetVertexColor(0.5, 0.5, 1)
    else
        icon:SetVertexColor(0.4, 0.4, 0.4)
    end
end

-- Dims a view with no casting buttons behind it (built or searched in combat).
local function DimButton(btn, on)
    local shade = btn.shade
    if not on then
        if shade then shade:Hide() end
        return
    end
    if not shade then
        shade = btn.slotFrame:CreateTexture(nil, "OVERLAY", nil, 7)
        shade:SetAllPoints(btn.slotFrame)
        shade:SetColorTexture(0, 0, 0, 0.55)
        btn.shade = shade
    end
    shade:Show()
end

local viewLive = true
local Button_OnEnter

local function UpdateButton(btn)
    local page = CurrentPage()
    local slot = state.slots[(page - 1) * SPELLS_PER_PAGE + btn:GetID()]
    local info = slot and ItemInfo(slot, state.bank)
    btn.slot = slot
    btn.spellOnly = info and info.fromSpell and info.actionID or nil
    if not info then
        btn.slot = nil
        btn.isPassive = nil
        btn.isFlyout = nil
        btn.Icon:Hide()
        btn.SpellName:Hide()
        btn.SpellSubName:Hide()
        btn.cooldown:Clear()
        btn.checkedTex:Hide()
        -- No Enable/Disable here: the client refuses it on casting buttons in combat.
        ns.RetintBronze(btn.normal)
        DimButton(btn, false)
        ns.BookFlyoutArrow(btn, false)
        return
    end
    btn.isPassive = info.isPassive
    btn.isFlyout = info.itemType == ITEM_FLYOUT
    ns.BookFlyoutArrow(btn, btn.isFlyout)
    btn.Icon:SetTexture(info.iconID)
    btn.Icon:SetDesaturated(info.isOffSpec and true or false)
    btn.Icon:Show()
    btn.SpellName:SetText(info.name)
    local sub = info.subName or ""
    if sub == "" and info.isPassive then sub = SPELL_PASSIVE end
    btn.SpellSubName:SetText(sub)
    subColor = subColor or { btn.SpellSubName:GetTextColor() }
    btn.SpellSubName:SetTextColor(ns.PageInk(unpack(subColor)))
    btn.SpellName:ClearAllPoints()
    btn.SpellName:SetPoint("LEFT", btn, "RIGHT", 5, sub == "" and 1 or 3)
    btn.SpellName:Show()
    btn.SpellSubName:Show()
    if info.isPassive then
        btn.normal:SetVertexColor(0, 0, 0)
        btn.SpellName:SetTextColor(PASSIVE_SPELL_FONT_COLOR:GetRGB())
    else
        ns.RetintBronze(btn.normal)
        btn.SpellName:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
    end
    btn.checkedTex:Hide()
    DimButton(btn, not viewLive and not info.isPassive)
    UpdateUsable(btn)
    UpdateCooldown(btn)
end

Button_OnEnter = function(self)
    if not self.slot or ns.OutfitTooltip(self, self.slot) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.spellOnly then
        GameTooltip:SetSpellByID(self.spellOnly)
    else
        GameTooltip:SetSpellBookItem(self.slot, state.bank)
    end
    GameTooltip:Show()
end

local function Button_OnDragStart(self)
    -- Pickup is protected in combat: there the secure drag takes it. The button's own bank covers pages armed ahead.
    if not self.slot or self.isPassive or InCombatLockdown() or ns.OutfitDrag(self.slot) then return end
    if self.spellOnly and C_Spell.PickupSpell then
        C_Spell.PickupSpell(self.spellOnly)
    else
        C_SpellBook.PickupSpellBookItem(self.slot, self.bank or state.bank)
    end
end

-- What a shift-click hands the macro box: the spell's name and rank as text, as the client's book writes them
-- ("Serpent Sting(Rank 2)"); a link there is no spell to /cast (#124). Nil for a passive.
local function MacroText(name, rank, passive)
    if passive or type(name) ~= "string" or IsSecret(name) then return nil end
    if type(rank) == "string" and not IsSecret(rank) and rank ~= "" then return name .. "(" .. rank .. ")" end
    return name
end

-- The right-click that opens a spell's EasyFind note: its own answer where it gives one (the click is a setting
-- there), else Ctrl alone, its only click before.
local function NoteClick(easyFind, button)
    if button ~= "RightButton" then return false end
    if easyFind and type(easyFind.IsNoteClick) == "function" then
        -- It goes by the button it is handed, so nothing rests on what the client says was clicked in a PostClick.
        local ok, yes = pcall(easyFind.IsNoteClick, easyFind, button)
        if ok then return yes == true end
    end
    return IsControlKeyDown() and not IsShiftKeyDown() and not IsAltKeyDown()
end

-- Fires on press and release; links on release. The note click, which
-- casts nothing here (left click only), opens the spell's EasyFind note.
local function Button_PostClick(self, button, down)
    -- An outfit is no spell to note or link.
    if down or not self.slot or ns.OutfitSlot(self.slot) then return end
    local easyFind = _G.EasyFind
    if NoteClick(easyFind, button) then
        local info = ItemInfo(self.slot, self.bank or state.bank)
        local id = info and (info.spellID or info.actionID)
        if easyFind and easyFind.OpenObjectNote and type(id) == "number" and not IsSecret(id) then
            easyFind:OpenObjectNote("spell", id, not IsSecret(info.name) and info.name or nil)
        end
        return
    end
    local linking = IsModifiedClick("CHATLINK")
    -- The wrap hid the layer for a profession cast; the book follows. Not on a link click: nothing was cast.
    if not linking and self:GetAttribute("trade") and ns.HideSpellBook then ns.HideSpellBook() end
    if linking then
        local macro = _G.MacroFrameText
        if macro and macro:HasFocus() then
            local text = MacroText(self.macroName, self.macroRank, self.isPassive)
            if text then ChatEdit_InsertLink(text) end
            return
        end
        -- Trade link first, as the client does: a profession links its recipe list.
        local bank = self.bank or state.bank
        local ok, link = pcall(C_SpellBook.GetSpellBookItemTradeSkillLink, self.slot, bank)
        if not ok or not link or IsSecret(link) then
            ok, link = pcall(C_SpellBook.GetSpellBookItemLink, self.slot, bank)
        end
        if (not ok or not link) and self.spellOnly then ok, link = pcall(C_Spell.GetSpellLink, self.spellOnly) end
        if ok and link and not IsSecret(link) then ChatEdit_InsertLink(link) end
    end
end

-- A spell is two frames: the visible slot in the book and a casting button on
-- a clear layer above, so the book holds nothing protected and opens in combat.
local function CreateSpellButton(parent, id, clicks)
    local slot = ns.NewFrame("Frame", nil, parent)
    slot:SetID(id)
    slot:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    local column = id > 6 and 1 or 0
    local row = (id - 1) % 6
    slot:SetPoint("TOPLEFT", parent, "TOPLEFT", FIRST_X + column * COLUMN_X, FIRST_Y - row * (BUTTON_SIZE + ROW_GAP))

    local empty = slot:CreateTexture(nil, "BACKGROUND")
    ns.SetTex(empty, "sbEmptySlot")
    empty:SetSize(64, 64)
    empty:SetPoint("TOPLEFT", slot, "TOPLEFT", -3, 3)

    local icon = slot:CreateTexture(nil, "BORDER")
    icon:SetAllPoints(slot)
    icon:Hide()

    local normal = slot:CreateTexture(nil, "ARTWORK")
    ns.SetTex(normal, "slotNormal")
    normal:SetSize(64, 64)
    normal:SetPoint("CENTER", slot, "CENTER", 0, 0)

    local checked = slot:CreateTexture(nil, "OVERLAY")
    ns.SetTex(checked, "checked")
    checked:SetAllPoints(slot)
    checked:SetBlendMode("ADD")
    checked:Hide()

    local name = slot:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    name:SetWidth(103)
    name:SetJustifyH("LEFT")
    name:SetMaxLines(3)
    name:SetPoint("LEFT", slot, "RIGHT", 5, 3)

    local sub = slot:CreateFontString(nil, "ARTWORK", SUB_FONT)
    sub:SetSize(79, 18)
    sub:SetJustifyH("LEFT")
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)

    local cooldown = ns.NewFrame("Cooldown", nil, slot, "CooldownFrameTemplate")
    cooldown:SetAllPoints(slot)

    -- Click target on the layer above its slot.
    local btn = ns.NewFrame("CheckButton", "ForeverClassicUISpellButton" .. id, clicks, "SecureActionButtonTemplate")
    btn:SetID(id)
    -- Placed by offsets, never anchored to the slot: that protects the slot, and
    -- a book built before combat then could not show during it.
    btn:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    btn:SetPoint("TOPLEFT", clicks, "TOPLEFT", FIRST_X + column * COLUMN_X, FIRST_Y - row * (BUTTON_SIZE + ROW_GAP))
    btn.slotFrame = slot
    btn.Icon = icon
    btn.SpellName = name
    btn.SpellSubName = sub
    btn.cooldown = cooldown
    btn.normal = normal
    btn.checkedTex = checked

    ns.DressStates(btn, nil, "slotPushed", nil, "highlight", ADD_HL)

    return btn
end

-- One page's casting button over a book slot (see the pages). Named: the pad's A binds to it by name (UI/PadNav.lua).
local function CreatePageButton12(layer, id)
    pickCount = pickCount + 1
    local btn = ns.NewFrame("Button", "ForeverClassicUIPagePick" .. pickCount, layer, "SecureActionButtonTemplate")
    local column = id > 6 and 1 or 0
    local row = (id - 1) % 6
    btn:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    btn:SetPoint("TOPLEFT", layer, "TOPLEFT", FIRST_X + column * COLUMN_X, FIRST_Y - row * (BUTTON_SIZE + ROW_GAP))
    ns.DressStates(btn, nil, "slotPushed", nil, "highlight", ADD_HL)
    -- Secure buttons fire on down or up per the key-down cast setting: register both.
    btn:RegisterForClicks("AnyDown", "AnyUp")
    btn:RegisterForDrag("LeftButton")
    -- Cast on release: a press also starts a drag, and key-down cast fired the
    -- spell being picked up. The client reads this ahead of that setting.
    btn:SetAttribute("useOnKeyDown", false)
    btn:SetAttribute("shift-type1", "")
    btn:SetScript("OnEnter", Button_OnEnter)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    -- Flyouts carry no spell attribute: the wrap returns nothing and the plain drag below runs, out of combat.
    btn:SetScript("OnDragStart", Button_OnDragStart)
    SecureHandlerWrapScript(btn, "OnDragStart", dragWrap, DRAG_BODY)
    btn:SetScript("PostClick", Button_PostClick)
    return btn
end

---------------------------------------------------------------------------
-- Skill line tabs (right edge) and book tabs (bottom edge)
---------------------------------------------------------------------------

local function SkillTab_OnClick(self)
    if InCombatLockdown() then
        self:SetChecked(state.line == self.line)
        return
    end
    state.bank = BANK_PLAYER
    state.line = self.line
    state.training = false
    heldLine = nil
    PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
    book:Refresh()
end

-- The trainer list's tab. In a fight its page needs the casting layer down (the layer's buttons lie over the page's
-- rows and would cast), which only a secure click can do: the pad over the tab does it and then runs this (LinkLayer).
-- Pressed itself with the layer still up, it does nothing. The list is built at the first press, in a fight too.
local function TrainTab_OnClick(self)
    -- Its own window (the option), unless its page is already in the book until the interface reloads.
    if ns.TrainingOwnWindow and ns.TrainingOwnWindow() and not ns.TrainingAttached() then
        self:SetChecked(false)
        ns.ToggleTrainingWindow(book)
        return
    end
    if (InCombatLockdown() and book:LayerUp()) or not (ns.TrainingList and ns.TrainingList(book)) then
        self:SetChecked(state.training)
        return
    end
    state.training = true
    PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
    book:Refresh()
end

-- The side tabs' first spot from the book's top right, and the gap between two (UI/SkillLineTab.lua's).
local TRAIN_TAB_X, TRAIN_TAB_Y, TRAIN_TAB_GAP = -32, -65, 17
-- The pad over that tab is the layer's child: on the tab's spot from the book's corner, standing with the tab up
-- unless the tab shows the list's own window (the option), which needs no layer down. Placed out of a fight (the pad
-- is a protected frame), the book shown or not: a book first opened in a fight has it ready.
local function PlaceTrainPad(f, there, above)
    local pad, tab = f.TrainPad, f.TrainTab
    if not pad or InCombatLockdown() then return end
    local left, top, bookLeft, bookTop = tab:GetLeft(), tab:GetTop(), f:GetLeft(), f:GetTop()
    local x, y
    if left and top and bookLeft and bookTop then
        x, y = left - bookLeft, top - bookTop
    else
        -- A book not yet drawn has no place to read: the tab's own spot, under the skill tabs above it.
        x, y = f:GetWidth() + TRAIN_TAB_X, TRAIN_TAB_Y - (above or 0) * (tab:GetHeight() + TRAIN_TAB_GAP)
    end
    local ownWindow = ns.TrainingOwnWindow ~= nil and ns.TrainingOwnWindow() and not ns.TrainingAttached()
    local on = there and not ownWindow
    if on then ns.SetPointOnce(pad, "TOPLEFT", f.Clicks, "TOPLEFT", x, y) end
    pad:SetShown(on and true or false)
    -- The gamepad's A presses the pad only while it stands; else the tab itself (UI/PadNav.lua).
    tab.padPress = on and pad or nil
end

local function SkillTab_OnEnter(self)
    if not self.tooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.tooltip)
    GameTooltip:Show()
end

local function CreateSkillTab(parent, i, prev)
    local tab = ns.SkillLineTab(parent, prev)
    tab:SetID(i)
    tab:SetScript("OnClick", SkillTab_OnClick)
    tab:SetScript("OnEnter", SkillTab_OnEnter)
    tab:SetScript("OnLeave", GameTooltip_Hide)
    return tab
end

local function BookTab_OnClick(self)
    -- The pad usually takes it (secure, in a fight too); the client's button, hidden, still opens its window.
    if self.collections then
        if _G.CollectionsMicroButton then _G.CollectionsMicroButton:Click() end
        return
    end
    -- Opens the professions window, as 1.x's professions page did.
    if self.professions then
        if ns.OpenProfessionsBook and ns.OpenProfessionsBook() then
            PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
            if ns.HideSpellBook then ns.HideSpellBook() end
        end
        return
    end
    if InCombatLockdown() then return end
    state.bank = self.bank
    state.training = false
    PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
    book:Refresh()
end

-- The drawn tab inside the 128 x 64 sheet: 100 x 30, 3 px above the middle. Mouse and pads take only that.
local BOOK_TAB_HIT = { left = 14, right = 14, top = 14, bottom = 20 }
ns.BOOK_TAB_HIT = BOOK_TAB_HIT

-- The first foot tab's centre: as given, or the row centred between left and right when its right margin comes out
-- under its left (n tabs, drawn wide, step apart).
function ns.BalancedTabX(first, drawn, step, n, left, right)
    local total = drawn + (n - 1) * step
    local leftGap = first - drawn / 2 - left
    local rightGap = right - (first + (n - 1) * step + drawn / 2)
    if rightGap < leftGap then return left + (right - left - total) / 2 + drawn / 2 end
    return first
end

-- A foot tab's art and hit area, wide (1.x) or narrow (the Collections tab with it); shared with the professions page.
local NARROW_HIT = 27
function ns.DressBookTab(tab, narrow)
    local side = narrow and NARROW_HIT or BOOK_TAB_HIT.left
    tab:SetHitRectInsets(side, side, BOOK_TAB_HIT.top, BOOK_TAB_HIT.bottom)
    local sfx = narrow and "Narrow" or ""
    ns.DressStates(tab, "sbTabUnselected" .. sfx, nil, tab.picked .. sfx, "sbTabHighlight" .. sfx, ADD_HL)
end

local function CreateBookTab(parent, i, prev)
    local tab = ns.NewFrame("Button", nil, parent)
    tab:SetSize(128, 64)
    tab:SetHitRectInsets(BOOK_TAB_HIT.left, BOOK_TAB_HIT.right, BOOK_TAB_HIT.top, BOOK_TAB_HIT.bottom)
    if prev then
        tab:SetPoint("LEFT", prev, "RIGHT", -20, 0)
    else
        tab:SetPoint("CENTER", parent, "BOTTOMLEFT", 79, 61)
    end
    tab.Text = tab:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    tab.Text:SetHeight(13)
    -- The face's body sits a pixel right of the sheet's middle (a soft shadow on its left).
    tab.Text:SetPoint("CENTER", tab, "CENTER", 2, 3)
    tab:SetFontString(tab.Text)
    -- Gold unpicked, white hovered and picked (disabled); without the normal font a tab picked once stayed white.
    tab:SetNormalFontObject(GameFontNormalSmall)
    tab:SetHighlightFontObject(GameFontHighlightSmall)
    tab:SetDisabledFontObject(GameFontHighlightSmall)
    tab.picked = i >= 3 and "sbTab3Selected" or "sbTab1Selected"
    ns.DressStates(tab, "sbTabUnselected", nil, tab.picked, "sbTabHighlight", ADD_HL)
    tab:SetScript("OnClick", BookTab_OnClick)
    tab:Hide()
    return tab
end

---------------------------------------------------------------------------
-- The book
---------------------------------------------------------------------------

local function Page_OnClick(self)
    if InCombatLockdown() then return end
    local page = CurrentPage() + self.step
    if page < 1 or page > PageCount() then return end
    SetPage(page)
    PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
    book:Refresh()
end

local function CreatePageButton(parent, key, step, x)
    local btn = ns.NewFrame("Button", nil, parent)
    btn:SetSize(32, 32)
    btn:SetPoint("CENTER", parent, "BOTTOMLEFT", x, 105)
    ns.DressStates(btn, key .. "Up", key .. "Down", key .. "Disabled", "mouseHighlight", ADD_HL)
    btn.step = step
    btn:SetScript("OnClick", Page_OnClick)
    return btn
end

local function Book_OnMouseWheel(_, delta)
    Page_OnClick({ step = delta > 0 and -1 or 1 })
end

-- The options arrow beside the search box, or at its right end while the search is hidden (it floated mid-page there).
local OPTIONS_GAP = -9
function ns.SpellBookOptionsSpot(options, search)
    if search:IsShown() then
        ns.SetPointOnce(options, "RIGHT", search, "LEFT", OPTIONS_GAP, 0)
    else
        ns.SetPointOnce(options, "RIGHT", search, "RIGHT", 0, 0)
    end
end

local function CreateBook()
    local f = CreateFrame("Frame", "ForeverClassicUISpellBook", UIParent)
    f:SetSize(BOOK_W, BOOK_H)
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:EnableMouse(true)
    -- Only the painted book takes the mouse: under its foot tabs and past its border the world does.
    f:SetHitRectInsets(0, 34, 0, 79)
    f:EnableMouseWheel(true)
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", ns.ClassicSlot())
    f:Hide()
    -- Not a UIPanel: the panel manager refuses addon show/hide in combat (the
    -- book stuck open). Escape and placement are ours: the left window slot,
    -- like the classic quest log.
    ns.SetSlotWidth(f, ns.SIDE_TAB_SLOT)
    -- Its professions tab is the game's window, closed by the book's key in a fight too: a fight begun with it open
    -- homed the book beside it, where its casting layer then held it. Forever's only: retail's is the crafting window,
    -- which the book stands beside.
    if ns.OnForever() then ns.SetSlotShares(f, { ProfessionsFrame = true }) end
    -- Era's spellbook's pushable (0): the quest log and social window replace it, as there.
    if not Hosted() then ns.RegisterClassicWindow(f, 0) end
    ns.db.spellBookPos = nil
    -- Our Escape out of combat: the client's clears the target first, 1.x closed
    -- windows first. Closes like the X: a bare hide in combat leaves the layer up
    -- and the book reopens.
    if ns.CloseOnEscape and not Hosted() then ns.CloseOnEscape(f, function() ns.HideSpellBook() end) end
    if GameMenuFrame and not Hosted() then
        -- The menu stays open: in combat Escape cannot be taken, so it must still open.
        GameMenuFrame:HookScript("OnShow", function()
            -- Not in combat: the layer is still up there, so the book reopens and flaps.
            if InCombatLockdown() then return end
            if f:IsShown() then
                f:Hide()
            end
        end)
    end

    ns.DressPieces(f, SB_QUARTERS)

    -- Under the frame art, as Era: the ring covers its edge and its black fills the whole hole.
    local icon = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    ns.SetTex(icon, "sbIcon")
    icon:SetSize(58, 58)
    icon:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -8)
    -- The trainer list's page puts its tab's icon here (Skills/BookTraining.lua).
    f.PortraitIcon = icon

    f.Title = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    f.Title:SetPoint("CENTER", f, "CENTER", 6, 230)
    f.Title:SetText(SPELLBOOK)

    f.PageText = f:CreateFontString(nil, "ARTWORK", "GameFontBlack")
    f.PageText:SetWidth(102)
    f.PageText:SetJustifyH("RIGHT")
    f.PageText:SetPoint("CENTER", f, "BOTTOMLEFT", 182, 105)

    f.PrevPage = CreatePageButton(f, "sbPrev", -1, 50)
    f.NextPage = CreatePageButton(f, "sbNext", 1, 314)

    f.Close = ns.NewFrame("Button", nil, f)
    -- Sized after the skin, which sets the stock 32.
    ns.SkinCloseButton(f.Close, true)
    f.Close:SetSize(SPELLBOOK_CLOSE_SIZE, SPELLBOOK_CLOSE_SIZE)
    f.Close:SetPoint("CENTER", f, "TOPRIGHT", SPELLBOOK_CLOSE_X, SPELLBOOK_CLOSE_Y)
    f.Close:SetScript("OnClick", function() ns.HidePanel(f) end)

    -- Search over the right page, across every tab; the X clears it.
    local search = ns.NewFrame("EditBox", nil, f, "InputBoxTemplate")
    search:SetSize(130, 20)
    search:SetPoint("TOPRIGHT", f, "TOPRIGHT", -42, -47)
    search:SetAutoFocus(false)
    search:SetMaxLetters(40)
    ns.DrainInput(search)
    local hint = search:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    hint:SetPoint("LEFT", search, "LEFT", 2, 0)
    hint:SetText(SEARCH or "Search")
    local clear = ns.NewFrame("Button", nil, search)
    clear:SetSize(17, 17)
    clear:SetPoint("RIGHT", search, "RIGHT", -3, 0)
    clear:SetNormalTexture("Interface\\FriendsFrame\\ClearBroadcastIcon")
    clear:SetHighlightTexture("Interface\\FriendsFrame\\ClearBroadcastIcon", "ADD")
    clear:GetNormalTexture():SetAlpha(0.6)
    clear:SetScript("OnClick", function() search:SetText("") search:ClearFocus() end)
    clear:Hide()
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    search:SetScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        hint:SetShown(text == "")
        clear:SetShown(text ~= "")
        if text ~= state.search then
            state.search = text
            if f:IsShown() then f:Refresh() end
        end
    end)
    search:SetShown(ns.db.spellBookSearch ~= false)
    f.Search = search

    -- The game's own book options under the old gold arrow, beside the search: our settings, so the game's book and its
    -- listeners are never written to. A search shows passives and every rank, as the game's book does.
    local options = ns.NewFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
    options:SetSize(22, 22)
    ns.SpellBookOptionsSpot(options, search)
    search:HookScript("OnShow", function() ns.SpellBookOptionsSpot(options, search) end)
    search:HookScript("OnHide", function() ns.SpellBookOptionsSpot(options, search) end)
    for _, key in ipairs({ "Background", "Arrow", "Text" }) do
        if options[key] then options[key]:Hide() end
    end
    if options:GetHighlightTexture() then options:GetHighlightTexture():SetAlpha(0) end
    ns.DressDropArrow(options)
    ns.SetupMenu(options, function(_, root)
        local searching = state.search ~= ""
        local function Box(label, key, shownWhenOff, usable)
            local box = root:CreateCheckbox(label, function() return (ns.db[key] == true) ~= shownWhenOff end,
                function() ns.db[key] = ns.db[key] ~= true ns.ToggleChanged(key) end)
            box:SetEnabled(usable ~= false)
        end
        Box(_G.SPELLBOOK_FILTER_PASSIVES or L["OPT_spellBookHidePassives"], "spellBookHidePassives", false, not searching)
        Box(_G.SPELLBOOK_USE_FLYOUTS or L["OPT_spellBookFlyouts"], "spellBookFlyouts", false)
        -- The game's book offers no ranks to rogues and warriors.
        local _, class = UnitClass("player")
        if class ~= "ROGUE" and class ~= "WARRIOR" then
            Box(_G.SHOW_ALL_SPELL_RANKS or L["OPT_spellBookTopRank"], "spellBookTopRank", true, not searching)
        end
    end)
    f.Options = options

    -- Casting buttons sit on their own layer so the book shows in combat. There
    -- we may not show or hide the layer and secure snippets do not compile here,
    -- so: RegisterUnitWatch shows it for unit "player" and hides it for "none";
    -- its click is the "attribute" action writing "player", and helpbutton
    -- remaps the click to "close" (writes "none") while the unit is friendly.
    -- One click on, the next off. The key and the micro pad click it; the X and
    -- Professions pads write "none"; the book follows. The watch polls at 5 Hz,
    -- so in combat the layer lags up to 0.2 s.
    local clicks = CreateFrame("Button", "ForeverClassicUISpellBookClicks", UIParent, "SecureActionButtonTemplate")
    clicks:EnableMouse(false)
    -- Anchored to UIParent: anchoring to the book would protect the book.
    clicks:SetSize(BOOK_W, BOOK_H)
    clicks:SetPoint("TOPLEFT", UIParent, "TOPLEFT", ns.ClassicSlot())
    ns.StackOver(f, clicks, true)
    clicks:Hide()
    f.Clicks = clicks
    -- Follows the book's place and size (slot or edit mode); moved out of combat only, re-placed at combat end.
    local function FollowBook()
        if Hosted() or (InCombatLockdown() and clicks:IsProtected()) then return end
        local left, top = f:GetLeft(), f:GetTop()
        ns.SetScaleIf(clicks, f:GetScale())
        clicks:ClearAllPoints()
        if left and top then
            clicks:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        else
            local x, y = ns.ClassicSlot()
            clicks:SetPoint("TOPLEFT", UIParent, "TOPLEFT", f.fcuiSlotX or x, y)
        end
    end
    f.OnClassicPlaced = function() FollowBook() end
    ns.HookMethod(f, "SetPoint", FollowBook)
    ns.HookMethod(f, "SetScale", FollowBook)
    -- An edit mode place was set as the book registered, before the layer existed.
    FollowBook()
    -- The layer cannot move in combat: while up, the book keeps its slot and new
    -- windows lay out around it.
    f.LayerUp = function()
        return clicks:GetAttribute("unit") == "player"
    end
    f.fcuiHoldX = function(self)
        if InCombatLockdown() and self:LayerUp() then return self.fcuiSlotX or 0 end
    end
    -- The side bars' empty slots while the layer is up, as Era's open book; hosted, the game's window shows them.
    local gatherGrid = not Hosted() and ns.BookGrid(clicks)
    -- Out of combat: write the attribute and show the layer now, not at the next poll.
    f.SetLayer = function(_, on)
        -- Hosted, the layer shows and hides with the game's window.
        if InCombatLockdown() or Hosted() then return end
        on = on and true or false
        if clicks.fcuiLinked then clicks:SetAttribute("unit", on and "player" or "none") end
        if on and gatherGrid then gatherGrid() end
        clicks:SetShown(on)
    end

    -- Named "none" writer for Escape's macro (ns.SpellBookEscText); writes only our layer.
    local layerOff = CreateFrame("Button", "ForeverClassicUISpellBookLayerOff", UIParent, "SecureActionButtonTemplate")
    layerOff:SetSize(1, 1)
    layerOff:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -500, 500)
    layerOff:EnableMouse(false)
    layerOff:RegisterForClicks("AnyUp", "AnyDown")
    layerOff:SetAttribute("useOnKeyDown", false)
    layerOff:SetAttribute("type", "attribute")
    layerOff:SetAttribute("attribute-frame", clicks)
    layerOff:SetAttribute("attribute-name", "unit")
    layerOff:SetAttribute("attribute-value", "none")
    -- Escape in a fight binds to its key proxy, so the book shuts on the press.
    ns.KeyProxy("ForeverClassicUISpellBookLayerOff")

    -- The layer's own click toggles it and the "none" writers hide it on the spot; the unit watch (0.2 s poll) then agrees.
    -- Opened in a fight, the layer binds Escape to the "none" writer itself: our Escape binding is set out of combat only.
    local layerWrap = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
    layerWrap:SetFrameRef("clicks", clicks)
    SecureHandlerWrapScript(clicks, "OnClick", layerWrap, [[
        if down then return end
        if self:GetAttribute("unit") == "player" then
            self:Hide()
            self:ClearBindings()
        else
            self:Show()
            if PlayerInCombat() then self:SetBindingClick(true, "ESCAPE", "ForeverClassicUISpellBookLayerOffKey") end
        end
    ]])
    local LAYER_OFF = [[
        if down then return end
        local layer = control:GetFrameRef("clicks")
        layer:Hide()
        layer:ClearBindings()
    ]]
    SecureHandlerWrapScript(layerOff, "OnClick", layerWrap, LAYER_OFF)
    -- A profession's spell button: after its cast, the layer goes as the "none" writers take it. A link click casts
    -- nothing, so the book stays.
    local TRADE_PRE = [[
        if not down and self:GetAttribute("trade") and not IsModifiedClick("CHATLINK") then return nil, "trade" end
    ]]
    local TRADE_POST = [[
        local layer = control:GetFrameRef("clicks")
        layer:SetAttribute("unit", "none")
        layer:Hide()
        layer:ClearBindings()
    ]]
    f.WrapTradeCast = function(btn)
        if not Hosted() then SecureHandlerWrapScript(btn, "OnClick", layerWrap, TRADE_PRE, TRADE_POST) end
    end
    -- The book follows its layer down (Escape's key press in a fight, the quest log's openers).
    layerOff:SetScript("PostClick", function(_, _, down)
        if not down and ns.HideSpellBook then ns.HideSpellBook() end
    end)

    -- Secure pad over a closing control: writes "none" (the control cannot in combat), then runs the control's work.
    f.LayerPads = {}
    local function LayerPad(over, width, height, point, x, y, after)
        local pad = ns.NewFrame("Button", "ForeverClassicUIBookPad" .. (#f.LayerPads + 1), clicks, "SecureActionButtonTemplate")
        f.LayerPads[#f.LayerPads + 1] = pad
        -- The gamepad's pointer lands on the control under it; its A presses the pad by name (UI/PadNav.lua).
        pad.padSkip = true
        over.padPress = pad
        pad:SetSize(width, height)
        pad:SetPoint("CENTER", clicks, point, x, y)
        pad:RegisterForClicks("AnyUp", "AnyDown")
        pad:SetAttribute("useOnKeyDown", false)
        pad:SetAttribute("type", "attribute")
        pad:SetAttribute("attribute-frame", clicks)
        pad:SetAttribute("attribute-name", "unit")
        pad:SetAttribute("attribute-value", "none")
        SecureHandlerWrapScript(pad, "OnClick", layerWrap, LAYER_OFF)
        pad:SetScript("PostClick", function(_, _, down)
            if not down then after() end
        end)
        -- No art: the control under it shows the press and glow.
        pad:SetScript("OnMouseDown", function() over:SetButtonState("PUSHED") end)
        pad:SetScript("OnMouseUp", function() over:SetButtonState("NORMAL") end)
        pad:SetScript("OnEnter", function() over:LockHighlight() end)
        pad:SetScript("OnLeave", function() over:UnlockHighlight() end)
        -- Hidden under the cursor (its click shut the page): no OnLeave comes, so the glow goes here.
        pad:SetScript("OnHide", function()
            over:UnlockHighlight()
            over:SetButtonState("NORMAL")
        end)
        return pad
    end

    -- Hosted: the Professions tab is a secure twin in the drawn one's spot. Its macro shuts the game's spell window and
    -- presses the game's own button, as our code may not open a window the gamepad holds.
    local function SecureProfTab()
        local pad = ns.NewFrame("Button", "ForeverClassicUIBookProfTab", clicks, "SecureActionButtonTemplate")
        pad:SetSize(128, 64)
        pad:SetHitRectInsets(BOOK_TAB_HIT.left, BOOK_TAB_HIT.right, BOOK_TAB_HIT.top, BOOK_TAB_HIT.bottom)
        pad:SetPoint("CENTER", clicks, "BOTTOMLEFT", 187, 61)
        pad.Text = pad:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        pad.Text:SetHeight(13)
        pad.Text:SetPoint("CENTER", pad, "CENTER", 0, 3)
        pad:SetFontString(pad.Text)
        pad:SetNormalFontObject(GameFontNormalSmall)
        pad:SetText(TRADE_SKILLS or "Professions")
        pad.picked = "sbTab1Selected"
        ns.DressBookTab(pad, false)
        pad:RegisterForClicks("AnyUp", "AnyDown")
        pad:SetAttribute("useOnKeyDown", false)
        pad:SetAttribute("type1", "macro")
        pad:SetAttribute("macrotext", "/click PlayerSpellsFrameCloseButton\n/click ProfessionMicroButton")
        if ns.ProfessionsSizeWrap then ns.ProfessionsSizeWrap(pad) end
        f.ProfPad = pad
    end

    -- Attribute writes, so out of combat: once at build or when combat ends.
    local function LinkLayer()
        if clicks.fcuiLinked or InCombatLockdown() then return end
        local toggle = _G["ForeverClassicUISpellBookBind"]
        if not toggle then return end
        clicks.fcuiLinked = true
        for _, btn in ipairs(f.Buttons or {}) do btn:EnableMouse(false) end
        if Hosted() then
            -- No unit watch: the layer is up whenever the window is. The pages' buttons alone are the gamepad's.
            for _, btn in ipairs(f.Buttons or {}) do btn:Hide() end
            clicks:SetAttribute("unit", "player")
            toggle:SetAttribute("type", "macro")
            toggle:SetAttribute("macrotext", "/click ProfessionsFrameCloseButton\n/click SpellbookMicroButton")
            SecureProfTab()
            return
        end
        clicks:RegisterForClicks("AnyUp", "AnyDown")
        clicks:SetAttribute("useOnKeyDown", false)
        clicks:SetAttribute("type", "attribute")
        clicks:SetAttribute("attribute-name", "unit")
        clicks:SetAttribute("attribute-value", "player")
        clicks:SetAttribute("helpbutton", "close")
        clicks:SetAttribute("attribute-value-close", "none")
        clicks:SetAttribute("unit", f:IsShown() and "player" or "none")
        RegisterUnitWatch(clicks)
        toggle:SetAttribute("type", "macro")
        toggle:SetAttribute("macrotext", BookMacro())
        LayerPad(f.Close, 24, 24, "TOPRIGHT", -44, -25, function()
            if ns.HideSpellBook then ns.HideSpellBook() end
        end)
        local profTab = f.BookTabs and f.BookTabs[2]
        if profTab then
            -- The client's own micro button opens its window, in a fight too (our open is refused there); the layer
            -- and the book go first.
            local pad = LayerPad(profTab, 100, 30, "BOTTOMLEFT", 187, 64, function() end)
            pad:SetAttribute("type", "macro")
            pad:SetAttribute("macrotext", "/click ForeverClassicUISpellBookLayerOff\n/click ProfessionMicroButton")
            if ns.ProfessionsSizeWrap then ns.ProfessionsSizeWrap(pad) end
            f.FootPads.prof = pad
        end
        local collTab = f.BookTabs and f.BookTabs[4]
        if collTab then
            local pad = LayerPad(collTab, 100, 30, "BOTTOMLEFT", 187, 64, function() end)
            pad:SetAttribute("type", "macro")
            pad:SetAttribute("macrotext", "/click ForeverClassicUISpellBookLayerOff\n/click CollectionsMicroButton")
            pad:Hide()
            f.FootPads.coll = pad
        end
        -- The trainer list's tab: the layer down first, then the tab's own work (PlaceTrainPad stands it up).
        if f.TrainTab then
            local w, h = f.TrainTab:GetSize()
            f.TrainPad = LayerPad(f.TrainTab, w, h, "TOPLEFT", 0, 0, function() TrainTab_OnClick(f.TrainTab) end)
            f.TrainPad:Hide()
        end
    end
    f.LinkLayer = LinkLayer

    local follow = CreateFrame("Frame")
    follow:RegisterEvent("PLAYER_REGEN_ENABLED")
    follow:SetScript("OnEvent", function()
        -- Wiring and pages deferred by a load in combat happen here.
        LinkLayer()
        if f.Pages and f.Pages.dirty and f.BuildPages then f.BuildPages() end
        FollowBook()
        if f:IsShown() then f:Refresh() end
    end)

    -- Any hide drops the layer: left up, a click on empty ground would cast. The trainer list's page has no layer.
    f:HookScript("OnShow", function(self) self:SetLayer(not state.training) end)
    f:HookScript("OnHide", function(self)
        if not InCombatLockdown() then
            self:SetLayer(false)
        elseif self:LayerUp() and clicks:IsVisible() then
            -- Hidden in combat with the layer live: reshow rather than leave unseen live
            -- buttons (close via key, micro button or X). A layer already out of sight
            -- (client window closed) is harmless; fixed at combat end.
            C_Timer.After(0, function()
                if InCombatLockdown() and self:LayerUp() and clicks:IsVisible() and not self:IsShown() then self:Show() end
            end)
        end
    end)

    f.Buttons = {}
    for id = 1, SPELLS_PER_PAGE do
        f.Buttons[id] = CreateSpellButton(f, id, clicks)
    end

    f.SkillTabs = {}
    for i = 1, MAX_SKILL_TABS do
        f.SkillTabs[i] = CreateSkillTab(f, i, f.SkillTabs[i - 1])
    end

    -- What's Training tab: that addon's list on a page of this book, as its own tab shows it (Spells/BookTraining.lua).
    f.TrainTab = CreateSkillTab(f, MAX_SKILL_TABS + 1, nil)
    ns.WearTrainingIcon(f.TrainTab, false)
    f.TrainTab.tooltip = L["SPELL_WHAT_CAN_I_TRAIN"]
    f.TrainTab:SetScript("OnClick", TrainTab_OnClick)

    f.BookTabs, f.FootPads = {}, {}
    for i = 1, 4 do
        f.BookTabs[i] = CreateBookTab(f, i, f.BookTabs[i - 1])
    end
    LinkLayer()

    ------------------------------------------------------------ the pages
    -- Secure buttons keep their spell through combat, so every page of every tab
    -- gets its own twelve, armed out of combat; a combat page turn only changes
    -- which are shown, again via unit watch and "attribute" clicks, one write each:
    --   each tab container watches the holder's "unit" plus its own suffix; the
    --   holder holds "p", "pl", ... and exactly one suffix completes "player",
    --   so one write shows one tab and hides the rest;
    --   a tab's pages stack upward: pages 1..n shown means page n; next shows
    --   n+1, previous hides n.
    -- The book draws whatever is shown, so view and casts never differ. Combat
    -- turns lag up to 0.2 s.
    local SELECTORS = { { "p", "layer" }, { "pl", "ayer" }, { "pla", "yer" }, { "play", "er" }, { "playe", "r" }, { "player" } }
    local DYNAMIC = #SELECTORS
    local holder = ns.NewFrame("Frame", nil, clicks)
    holder:SetAllPoints(clicks)
    local containers, lineContainer = {}, {}
    local petContainer
    local pages = { dirty = true, built = false }
    f.Pages = pages

    local refreshQueued = false
    local function QueueRefresh()
        if refreshQueued then return end
        refreshQueued = true
        C_Timer.After(0, function()
            refreshQueued = false
            if f:IsShown() then f:Refresh() end
        end)
    end

    -- The pads' secure click shows and hides the page frames on the spot; the unit watch (0.2 s poll) then agrees.
    -- A tab pad names the container to show (showc); a page pad carries show and hide frame refs.
    local pageWrap = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
    pageWrap:SetAttribute("count", DYNAMIC)
    local PAD_BODY = [[
        if down then return end
        local want = self:GetAttribute("showc")
        if want then
            for i = 1, control:GetAttribute("count") do
                local c = control:GetFrameRef("c" .. i)
                if c then
                    if i == want then c:Show() else c:Hide() end
                end
            end
        end
        local hide = self:GetFrameRef("hide")
        if hide then hide:Hide() end
        local show = self:GetFrameRef("show")
        if show then show:Show() end
    ]]

    -- The professions window's book tabs: their own click turns the book to their tab, then presses the key (a macro
    -- pressing the key's macro never runs: macros do not nest).
    local TURN_BODY = [[
        if down then return end
        local want, holder = self:GetAttribute("turnc"), self:GetFrameRef("holder")
        if not want or not holder then return end
        holder:SetAttribute("unit", self:GetAttribute("turnunit"))
        for i = 1, control:GetAttribute("count") do
            local c = control:GetFrameRef("c" .. i)
            if c then
                if i == want then c:Show() else c:Hide() end
            end
        end
    ]]
    -- Out of combat: wraps new pads and arms every pad with its tab's container.
    function f.ArmTurns()
        if InCombatLockdown() then return end
        for _, turn in ipairs(turnPads) do
            local pad = turn.pad
            if not turn.wrapped then
                turn.wrapped = true
                SecureHandlerSetFrameRef(pad, "holder", holder)
                SecureHandlerWrapScript(pad, "OnClick", pageWrap, TURN_BODY)
            end
            local lines = pages.lines or {}
            local c = turn.pet and petContainer or (lines[1] and lineContainer[lines[1]])
            pad:SetAttribute("turnc", c and c.index or nil)
            pad:SetAttribute("turnunit", c and c.selector or nil)
        end
    end

    -- Secure pad over a book control: the write, then (out of combat) the control's own click. The write sits on a
    -- named twin, pressed by the pad's macro.
    local padCount = 0
    local function NewPad(parent, over, width, height, enter)
        local pad = ns.NewFrame("Button", nil, parent, "SecureActionButtonTemplate")
        SecureHandlerWrapScript(pad, "OnClick", pageWrap, PAD_BODY)
        pad.padSkip = true
        padCount = padCount + 1
        pad.twinName = "ForeverClassicUIBookAct" .. padCount
        pad.twin = CreateFrame("Button", pad.twinName, UIParent, "SecureActionButtonTemplate")
        pad.twin:SetSize(1, 1)
        pad.twin:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -500, 500)
        pad.twin:EnableMouse(false)
        pad.twin:RegisterForClicks("AnyUp", "AnyDown")
        pad.twin:SetAttribute("useOnKeyDown", false)
        pad.twin:SetAttribute("attribute-name", "unit")
        pad:SetSize(width, height)
        pad:RegisterForClicks("AnyUp", "AnyDown")
        pad:SetAttribute("useOnKeyDown", false)
        pad:SetAttribute("attribute-name", "unit")
        pad:SetScript("OnMouseDown", function() if over:IsEnabled() then over:SetButtonState("PUSHED") end end)
        pad:SetScript("OnMouseUp", function() if over:IsEnabled() then over:SetButtonState("NORMAL") end end)
        pad:SetScript("OnEnter", function()
            over:LockHighlight()
            if enter then enter(over) end
        end)
        pad:SetScript("OnLeave", function()
            over:UnlockHighlight()
            GameTooltip:Hide()
        end)
        -- Hidden under the cursor (a tab turned its page away): no OnLeave comes, so the glow goes here.
        pad:SetScript("OnHide", function()
            over:UnlockHighlight()
            if over:IsEnabled() then over:SetButtonState("NORMAL") end
        end)
        pad:SetScript("PostClick", function(self, _, down)
            if down then return end
            if InCombatLockdown() then
                if self.live then PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN) end
                return
            end
            local click = over:GetScript("OnClick")
            if click and over:IsEnabled() then click(over) end
        end)
        return pad
    end
    local function ArmPad(pad, frame, value, showc, show, hide)
        pad.live = frame ~= nil
        pad:SetAttribute("showc", showc)
        pad:SetAttribute("frameref-show", nil)
        pad:SetAttribute("frameref-hide", nil)
        if show then SecureHandlerSetFrameRef(pad, "show", show) end
        if hide then SecureHandlerSetFrameRef(pad, "hide", hide) end
        pad.twin:SetAttribute("type", frame and "attribute" or nil)
        pad.twin:SetAttribute("attribute-frame", frame)
        pad.twin:SetAttribute("attribute-value", value)
        if frame then
            pad:SetAttribute("type", "macro")
            pad:SetAttribute("macrotext", "/click " .. pad.twinName)
        else
            pad:SetAttribute("type", nil)
            pad:SetAttribute("macrotext", nil)
        end
    end

    local function NewLayer(c, page)
        local layer = ns.NewFrame("Frame", nil, c.frame)
        layer:SetAllPoints(clicks)
        layer:SetFrameLevel(clicks:GetFrameLevel() + 10 + page * 12)
        layer.buttons = {}
        for id = 1, SPELLS_PER_PAGE do
            layer.buttons[id] = CreatePageButton12(layer, id)
            f.WrapTradeCast(layer.buttons[id])
        end
        layer.prev = NewPad(layer, f.PrevPage, 32, 32)
        layer.prev:SetPoint("CENTER", layer, "BOTTOMLEFT", 50, 105)
        layer.next = NewPad(layer, f.NextPage, 32, 32)
        layer.next:SetPoint("CENTER", layer, "BOTTOMLEFT", 314, 105)
        layer:SetAttribute("unit", page == 1 and "player" or "none")
        RegisterUnitWatch(layer)
        layer:HookScript("OnShow", QueueRefresh)
        layer:HookScript("OnHide", QueueRefresh)
        c.layers[page] = layer
        return layer
    end

    local function NewContainer(index)
        local c = { index = index, selector = SELECTORS[index][1], layers = {}, skillPads = {} }
        c.frame = ns.NewFrame("Frame", nil, holder)
        c.frame:SetAllPoints(clicks)
        c.frame:SetAttribute("useparent-unit", true)
        if SELECTORS[index][2] then c.frame:SetAttribute("unitsuffix", SELECTORS[index][2]) end
        RegisterUnitWatch(c.frame)
        pageWrap:SetFrameRef("c" .. index, c.frame)
        c.frame:HookScript("OnShow", QueueRefresh)
        c.frame:HookScript("OnHide", QueueRefresh)
        -- The skill tabs down the right edge, and the two tabs at the foot.
        for i = 1, MAX_SKILL_TABS do
            local pad = NewPad(c.frame, f.SkillTabs[i], 32, 32, SkillTab_OnEnter)
            pad:SetPoint("TOPLEFT", c.frame, "TOPRIGHT", SKILL_TAB_X, SKILL_TAB_Y - (i - 1) * SKILL_TAB_STEP)
            c.skillPads[i] = pad
        end
        c.bookPad = NewPad(c.frame, f.BookTabs[1], 100, 30)
        c.bookPad:SetPoint("CENTER", c.frame, "BOTTOMLEFT", 79, 64)
        c.petPad = NewPad(c.frame, f.BookTabs[3], 100, 30)
        c.petPad:SetPoint("CENTER", c.frame, "BOTTOMLEFT", 295, 64)
        containers[index] = c
        if f.LayContainer and not InCombatLockdown() then f.LayContainer(c) end
        return c
    end

    local function Fill(c, slots, bank)
        c.slots, c.bank = slots, bank
        c.pages = math.max(1, math.ceil(#slots / SPELLS_PER_PAGE))
        for page = 1, c.pages do
            local layer = c.layers[page] or NewLayer(c, page)
            for id = 1, SPELLS_PER_PAGE do
                ArmSpell(layer.buttons[id], slots[(page - 1) * SPELLS_PER_PAGE + id], bank)
            end
        end
        for page, layer in ipairs(c.layers) do
            local prevOn = page > 1 and page <= c.pages
            local nextTo = page < c.pages and c.layers[page + 1] or nil
            ArmPad(layer.prev, prevOn and layer or nil, "none", nil, nil, prevOn and layer or nil)
            ArmPad(layer.next, nextTo, "player", nil, nextTo, nil)
            if page > c.pages then
                layer:SetAttribute("unit", "none")
                layer:Hide()
            end
        end
    end

    -- Arms a container's tab pads to reach every other container.
    local function ArmTabs(c, lines)
        local player = c.kind ~= "pet"
        for i = 1, MAX_SKILL_TABS do
            local target = player and lines[i] and lineContainer[lines[i]]
            local pad = c.skillPads[i]
            ArmPad(pad, target and holder or nil, target and target.selector or nil, target and target.index or nil)
            pad:EnableMouse(true)
            if f.SkillTabs[i] then f.SkillTabs[i]:EnableMouse(true) end
            pad:SetShown(target and true or false)
        end
        local first = lines[1] and lineContainer[lines[1]]
        ArmPad(c.bookPad, not player and first and holder or nil, first and first.selector or nil,
            (not player and first) and first.index or nil)
        c.bookPad:SetShown(not player and first ~= nil)
        ArmPad(c.petPad, player and petContainer and holder or nil, petContainer and petContainer.selector or nil,
            (player and petContainer) and petContainer.index or nil)
        c.petPad:SetShown(player and petContainer ~= nil)
    end

    function f.BuildPages()
        if InCombatLockdown() or not clicks.fcuiLinked then
            pages.dirty = true
            return
        end
        pages.dirty = false
        f.tradeSig = TradeSignature()
        local lines = ns.BookTabLines({}, MAX_SKILL_TABS)
        local hasPet = PetSpellCount() > 0
        local room = DYNAMIC - 1 - (hasPet and 1 or 0)
        wipe(lineContainer)
        petContainer = nil
        local index = 0
        for i, line in ipairs(lines) do
            if i <= room then
                index = index + 1
                local c = containers[index] or NewContainer(index)
                c.kind, c.line, c.content = "line", line, nil
                Fill(c, SlotsFor(BANK_PLAYER, line, ""), BANK_PLAYER)
                lineContainer[line] = c
            end
        end
        if hasPet then
            index = index + 1
            local c = containers[index] or NewContainer(index)
            c.kind, c.line, c.content = "pet", nil, nil
            -- The pool first: the pet pages arm with its slots.
            ns.SyncPetPool()
            Fill(c, SlotsFor(BANK_PET, state.line, ""), BANK_PET)
            petContainer = c
        end
        for i = index + 1, DYNAMIC - 1 do
            if containers[i] then containers[i].kind = nil end
        end
        -- Last container is dynamic: a search or a tab past the room, filled on demand.
        local dyn = containers[DYNAMIC] or NewContainer(DYNAMIC)
        dyn.kind, dyn.content = "dyn", nil
        pages.lines = lines
        for _, c in pairs(containers) do
            if c.kind then ArmTabs(c, lines) end
        end
        f.ArmTurns()
        pages.built = true
        -- Match the frames to the book now, so a first open in combat is already right.
        if f.ApplyPages then f.ApplyPages() end
    end

    -- Container for the current state, plus a content key for the dynamic one.
    local function ContainerFor()
        if not pages.built then return nil end
        if state.search ~= "" then return containers[DYNAMIC], "search:" .. tostring(state.bank) .. ":" .. state.search:lower() end
        if state.bank == BANK_PET then return petContainer end
        if lineContainer[state.line] then return lineContainer[state.line] end
        return containers[DYNAMIC], "line:" .. tostring(state.line)
    end

    -- In combat the shown frames drive the book state.
    local function ReadPages()
        if not pages.built then return end
        local current
        for _, c in pairs(containers) do
            if c.kind and c.frame:IsShown() then current = c end
        end
        if not current then return end
        local page = 1
        for i = 1, current.pages or 1 do
            if current.layers[i] and current.layers[i]:IsShown() then page = i end
        end
        if current.kind == "line" then
            state.bank, state.line, state.search = BANK_PLAYER, current.line, ""
        elseif current.kind == "pet" then
            state.bank, state.search = BANK_PET, ""
        end
        SetPage(page)
    end

    -- Hosted, the book's own controls take the gamepad: a pad over each was a twin it bounced between.
    local function HidePads()
        for _, c in pairs(containers) do
            for _, pad in pairs(c.skillPads) do pad:Hide() end
            c.bookPad:Hide()
            c.petPad:Hide()
            for _, layer in ipairs(c.layers) do
                layer.prev:Hide()
                layer.next:Hide()
            end
        end
    end

    -- Out of combat the book state drives the frames.
    local function ApplyPages()
        local c, content = ContainerFor()
        if not c then return nil end
        if c.kind == "dyn" and c.content ~= content then
            c.content = content
            c.line = state.line
            Fill(c, SlotsFor(state.bank, state.line, state.search), state.bank)
            ArmTabs(c, pages.lines or {})
        end
        holder:SetAttribute("unit", c.selector)
        for _, other in pairs(containers) do other.frame:SetShown(other == c) end
        local page = math.min(CurrentPage(), c.pages)
        for i, layer in ipairs(c.layers) do
            local up = i <= page
            layer:SetAttribute("unit", up and "player" or "none")
            layer:SetShown(up)
        end
        if Hosted() then HidePads() end
        return c
    end
    f.ReadPages, f.ApplyPages, f.ContainerFor = ReadPages, ApplyPages, ContainerFor

    f:BuildPages()

    f:SetScript("OnMouseWheel", Book_OnMouseWheel)
    -- HookScript: SetScript would wipe the earlier hooks (layer show/hide, the
    -- one-window rule) and the layer stayed up after the book closed.
    -- Hosted, the game's window plays its own sounds and lights its own micro button.
    f:HookScript("OnShow", function(self)
        if not Hosted() then PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN) end
        self:Refresh()
        if ns.RefreshMicroButtons then ns.RefreshMicroButtons() end
    end)
    f:HookScript("OnHide", function()
        if not Hosted() then PlaySound(SOUNDKIT.IG_SPELLBOOK_CLOSE) end
        if ns.RefreshMicroButtons then ns.RefreshMicroButtons() end
    end)
    if ns.MicroButtonFollows and not Hosted() then
        local function Up() return f:IsShown() or ns.BookPageUp() end
        if ns.MicroButtonFollows then ns.MicroButtonFollows(_G.SpellbookMicroButton, Up, f) end
        -- The spells and talents button is the book's only while the band has no spellbook button of ours; beside
        -- ours it is the talents button.
        if ns.MicroButtonFollows then ns.MicroButtonFollows(_G.PlayerSpellsMicroButton, function() return not ns.SpellbookMicroButton and Up() end, f) end
    end
    -- Event names differ between clients; a missing one is skipped.
    for _, event in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "LEARNED_SPELL_IN_SKILL_LINE", "SPELL_UPDATE_COOLDOWN", "PLAYER_REGEN_ENABLED", "PET_BAR_UPDATE", "PLAYER_ENTERING_WORLD", "SKILL_LINES_CHANGED", "TRANSMOG_OUTFITS_CHANGED" }) do
        pcall(f.RegisterEvent, f, event)
    end
    pcall(f.RegisterUnitEvent, f, "UNIT_PET", "player")
    pcall(f.RegisterEvent, f, "PLAYER_REGEN_DISABLED")
    pcall(f.RegisterEvent, f, "SPELL_UPDATE_USABLE")
    local rebuildQueued = false
    f:SetScript("OnEvent", function(self, event)
        if event == "SPELL_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_USABLE" then
            if self:IsShown() then
                for _, btn in ipairs(self.Buttons) do
                    UpdateCooldown(btn)
                    UpdateUsable(btn)
                end
            end
            return
        end
        if event == "PLAYER_REGEN_DISABLED" then
            if self:IsShown() then self:Refresh() end
            return
        end
        -- Skill lines change on every skill-up; rebuild only when the trade spells in General do.
        if event == "SKILL_LINES_CHANGED" then
            local sig = TradeSignature()
            if sig == self.tradeSig then return end
            self.tradeSig = sig
        end
        -- Spells changed or combat ended: rebuild, debounced, even when closed so the
        -- buttons are armed before the next combat open.
        if event ~= "PLAYER_REGEN_ENABLED" then self.Pages.dirty = true end
        if rebuildQueued then return end
        rebuildQueued = true
        C_Timer.After(0.1, function()
            rebuildQueued = false
            -- A fight's drags took pool copies: put back at its end.
            if self.Pages.dirty and not InCombatLockdown() then self:BuildPages() else ns.SyncPetPool() end
            if self:IsShown() then self:Refresh() end
        end)
    end)

    function f:UpdateSkillTabs()
        local shown = 0
        local selectedVisible, heldBack = false, false
        local firstLine
        if state.bank == BANK_PLAYER then
            for _, i in ipairs(ns.BookTabLines(state.lines, MAX_SKILL_TABS)) do
                local info = i == ns.OUTFIT_LINE and ns.OutfitTabInfo() or C_SpellBook.GetSpellBookSkillLineInfo(i)
                shown = shown + 1
                local tab = self.SkillTabs[shown]
                tab.line = i
                tab.tooltip = info.name
                tab:SetNormalTexture(info.iconID or "")
                tab:SetChecked(not state.training and state.line == i)
                tab:Show()
                firstLine = firstLine or i
                if state.line == i then selectedVisible = true end
                if heldLine == i then heldBack = true end
            end
        end
        for i = shown + 1, MAX_SKILL_TABS do self.SkillTabs[i]:Hide() end
        -- The trainer list's tab, under the last skill tab that is up.
        local train = self.TrainTab
        if train then
            local there = state.bank == BANK_PLAYER and SlashCmdList and type(SlashCmdList.WHATSTRAINING) == "function"
            train:SetShown(there and true or false)
            train:SetChecked(state.training)
            if there then
                ns.WearTrainingIcon(train, false)
                train:ClearAllPoints()
                if shown > 0 then
                    train:SetPoint("TOPLEFT", self.SkillTabs[shown], "BOTTOMLEFT", 0, -TRAIN_TAB_GAP)
                else
                    train:SetPoint("TOPLEFT", self, "TOPRIGHT", TRAIN_TAB_X, TRAIN_TAB_Y)
                end
            end
            PlaceTrainPad(self, there, shown)
        end
        -- A line hidden for a moment (a form or stance change) is held and comes back once shown; never in a fight,
        -- where the casting frames alone say which line is up.
        if state.bank == BANK_PLAYER and not InCombatLockdown() then
            local want
            if heldBack and heldLine ~= state.line then
                want, heldLine = heldLine, nil
            elseif not selectedVisible and firstLine then
                heldLine = heldLine or state.line
                want = firstLine
            end
            if want then
                state.line = want
                for i = 1, shown do self.SkillTabs[i]:SetChecked(not state.training and self.SkillTabs[i].line == want) end
            end
        end
    end

    -- Foot tab spots: wide 1.x tabs, or narrow ones with Collections third and the pet last (a pet summoned in a
    -- fight adds a tab at the end and moves no pad).
    local WIDE = { first = 79, step = 108, drawn = 100, overlap = -20, hit = 14 }
    local NARROW = { first = 66, step = 80, drawn = 74, overlap = -48, hit = 27 }
    local TAB_Y, PAD_Y = 61, 64
    -- The book's drawn border (its art runs x 12-350).
    local ART_LEFT, ART_RIGHT = 12, 350
    local laidNarrow, laidKey, laidFirst

    -- Hosted, the Professions tab's secure twin (SecureProfTab) stands where the drawn one goes, dressed like it.
    local function LayProfTwin()
        local pad = f.ProfPad
        if not pad or not laidFirst or InCombatLockdown() then return end
        local spec = laidNarrow and NARROW or WIDE
        ns.SetPointOnce(pad, "CENTER", pad:GetParent(), "BOTTOMLEFT", laidFirst + spec.step, TAB_Y)
        if pad.laidNarrow ~= laidNarrow then
            pad.laidNarrow = laidNarrow
            ns.DressBookTab(pad, laidNarrow)
        end
    end

    local function LayTabs(narrow, pet)
        local key = tostring(narrow) .. tostring(pet)
        if laidKey == key or InCombatLockdown() then return end
        laidKey, laidNarrow = key, narrow
        local spec = narrow and NARROW or WIDE
        local count = (narrow and 3 or 2) + (pet and 1 or 0)
        laidFirst = ns.BalancedTabX(spec.first, spec.drawn, spec.step, count, ART_LEFT, ART_RIGHT)
        local tab1, profTab, petTab, collTab = f.BookTabs[1], f.BookTabs[2], f.BookTabs[3], f.BookTabs[4]
        local order = narrow and { tab1, profTab, collTab, petTab } or { tab1, profTab, petTab }
        for i, tab in ipairs(order) do
            tab:ClearAllPoints()
            if i == 1 then
                tab:SetPoint("CENTER", f, "BOTTOMLEFT", laidFirst, TAB_Y)
            else
                tab:SetPoint("LEFT", order[i - 1], "RIGHT", spec.overlap, 0)
            end
            ns.DressBookTab(tab, narrow)
        end
        for _, c in pairs(containers) do f.LayContainer(c) end
        local foot = f.FootPads
        if foot.prof then
            foot.prof:SetWidth(spec.drawn)
            foot.prof:SetPoint("CENTER", foot.prof:GetParent(), "BOTTOMLEFT", laidFirst + spec.step, PAD_Y)
        end
        if foot.coll then
            foot.coll:SetWidth(spec.drawn)
            foot.coll:SetPoint("CENTER", foot.coll:GetParent(), "BOTTOMLEFT", laidFirst + 2 * spec.step, PAD_Y)
            foot.coll:SetShown(narrow)
        end
        collTab:SetShown(narrow)
    end

    -- A container's spellbook and pet pads on the foot's current spots (out of combat).
    function f.LayContainer(c)
        local narrow = laidNarrow == true
        local spec = narrow and NARROW or WIDE
        local first = laidFirst or spec.first
        c.bookPad:SetWidth(spec.drawn)
        c.bookPad:SetPoint("CENTER", c.frame, "BOTTOMLEFT", first, PAD_Y)
        c.petPad:SetWidth(spec.drawn)
        c.petPad:SetPoint("CENTER", c.frame, "BOTTOMLEFT", first + (narrow and 3 or 2) * spec.step, PAD_Y)
    end

    function f:UpdateBookTabs()
        local narrow = ns.BookCollectionsTab and ns.BookCollectionsTab() or false
        local petCount, token = PetSpellCount()
        LayTabs(narrow, petCount > 0)
        narrow = laidNarrow
        -- Spellbook, Professions, then the optional pet tab, so the fixed two keep
        -- their places, as at the professions window's foot.
        local tab1, profTab, tab2 = self.BookTabs[1], self.BookTabs[2], self.BookTabs[3]
        tab1.bank = BANK_PLAYER
        tab1:SetText(SPELLBOOK)
        tab1:Show()
        profTab.professions = true
        profTab:SetText(TRADE_SKILLS or "Professions")
        -- Hosted, its secure twin stands in its spot (SecureProfTab); two there, the gamepad stepped between them.
        profTab:SetShown(self.ProfPad == nil)
        LayProfTwin()
        local petTitle
        if petCount > 0 then
            petTitle = (token and _G["PET_TYPE_" .. token]) or PET
            tab2.bank = BANK_PET
            tab2:SetText(narrow and PET or petTitle)
            tab2:Show()
        else
            tab2:Hide()
            if state.bank == BANK_PET then state.bank = BANK_PLAYER end
        end
        local collTab = self.BookTabs[4]
        collTab.collections = true
        collTab:SetText(L["SKILL_COLLECTIONS"])
        collTab:SetShown(narrow == true)
        tab1:SetEnabled(state.bank ~= BANK_PLAYER)
        tab2:SetEnabled(state.bank ~= BANK_PET)
        self.Title:SetText(state.bank == BANK_PET and petTitle or SPELLBOOK)
    end

    function f:UpdatePages()
        local pages = PageCount()
        local page = math.min(CurrentPage(), pages)
        SetPage(page)
        self.PageText:SetFormattedText(PAGE_NUMBER, page)
        pageColor = pageColor or { self.PageText:GetTextColor() }
        self.PageText:SetTextColor(ns.PageInk(unpack(pageColor)))
        self.PrevPage:SetEnabled(page > 1)
        self.NextPage:SetEnabled(page < pages)
    end

    function f:Refresh()
        if not active then return end
        ns.PadNavRefresh(self)
        -- The options sort the player's book; the pet's has nothing they change.
        if self.Options then self.Options:SetShown(state.bank ~= BANK_PET) end
        local fight = InCombatLockdown()
        if fight then
            -- The shown frames say which page is up.
            self.ReadPages()
        else
            if self.Pages.dirty then self:BuildPages() end
        end
        if self.Search then
            -- A search needs pages of its own, which combat forbids.
            pcall(self.Search.SetEnabled, self.Search, not fight)
            if fight and self.Search:HasFocus() then self.Search:ClearFocus() end
        end
        -- The trainer list's page yields to a layer a fight holds up (a secure open): its unseen buttons would cast.
        if fight and state.training and self:LayerUp() then state.training = false end
        -- And to no list in the book: the page without one is the spells' slots with their buttons put away.
        if state.training and ns.TrainingAttached and not ns.TrainingAttached() then state.training = false end
        self:UpdateBookTabs()
        self:UpdateSkillTabs()
        if not fight and self:IsShown() and self:LayerUp() == state.training then self:SetLayer(not state.training) end
        if ns.ShowTrainingPage then ns.ShowTrainingPage(self, state.training) end
        if state.training then
            wipe(state.slots)
            for _, btn in ipairs(self.Buttons) do UpdateButton(btn) end
            return
        end
        -- Show the list the casting buttons were armed from, where there is one.
        local c, content = self.ContainerFor()
        local usable = c and (not fight or (c.slots and (c.kind ~= "dyn" or c.content == content)))
        if usable then
            if not fight then
                self:UpdatePagesFor(c, content)
                c = self.ApplyPages() or c
            end
            wipe(state.slots)
            for i, index in ipairs(c.slots) do state.slots[i] = index end
            viewLive = true
        else
            CollectSlots()
            viewLive = not fight
        end
        self:UpdatePages()
        for _, btn in ipairs(self.Buttons) do UpdateButton(btn) end
    end

    -- Clamp the page to the pages the list will have.
    function f.UpdatePagesFor(_, c, content)
        local slots = c.slots
        if c.kind == "dyn" and c.content ~= content then slots = SlotsFor(state.bank, state.line, state.search) end
        local most = math.max(1, math.ceil(#slots / SPELLS_PER_PAGE))
        if CurrentPage() > most then SetPage(most) end
    end

    -- The pad: the book's own controls and the casting layer's buttons (a layer of its own, off the book), the pointer
    -- starting on the page's first spell; X binds the spell under the pointer to the console bar (UI/PadBind.lua), Y
    -- presses the game's own button into its console bar editor, natively.
    local function FirstSpell(buttons)
        for _, button in ipairs(buttons) do
            if rawget(button, "slot") then return button end
        end
    end
    ns.PadNav(f, { roots = { f, clicks }, close = function() ns.HideSpellBook() end, first = FirstSpell,
        foot = TAB_Y - 15, footX = ART_LEFT, prompts = {
        { key = GAMEPAD_FACE_LEFT or "PAD3", text = CONTEXT_ACTION_LABEL_BIND_TO_GAMEPAD_ACTION_BAR,
            fn = function(_, button) if ns.PadBindSpell then ns.PadBindSpell(button) end end },
        { key = GAMEPAD_FACE_TOP or "PAD4", text = FRAME_ACTION_EDIT_ACTION_BAR, click = "GamepadActionBarEditFrameEnterEditMode" } } })
    return f
end

---------------------------------------------------------------------------
-- Opening: take over the spellbook entry points, leave talents alone
---------------------------------------------------------------------------

-- Opens in combat like 1.x: the panel manager refuses addons there, so the
-- book shows without it.
local wanted = false
local closedInFight = false
-- The layer follows the book, out of combat only (it holds casting buttons); never under the trainer list's page.
local function ShowClicks(on)
    if not book then return end
    book:SetLayer(on and book:IsShown() and not state.training)
end

local function Show()
    if Hosted() then return end
    -- May build in combat: its frames are plain; casting-layer writes wait for combat end.
    if not book then book = CreateBook() end
    -- Leave the client's talents window open: closed from here its close code runs
    -- tainted (see Init). A book faded in combat is restored rather than reopened.
    closedInFight = false
    book:SetAlpha(1)
    -- Nothing protected inside; should that change, defer the open to combat end
    -- instead of a blocked-action error.
    if InCombatLockdown() and not book:IsShown() and book:IsProtected() then
        wanted = true
        return
    end
    book:Show()
    ShowClicks(true)
    wanted = false
end

local function Hide()
    wanted = false
    if not book or Hosted() then return end
    -- A tip one of its pieces owns goes now: a book faded in a fight stays shown, so no watch sees it go.
    local ok, owner = pcall(GameTooltip.GetOwner, GameTooltip)
    while ok and type(owner) == "table" do
        if owner == book then
            GameTooltip:Hide()
            break
        end
        ok, owner = pcall(owner.GetParent, owner)
    end
    -- In combat only a secure click can drop the layer, so the book stays over live buttons (close by key, Escape or X).
    if InCombatLockdown() and book:LayerUp() and book:IsShown()
        and book.Clicks and book.Clicks:IsVisible() then return end
    ShowClicks(false)
    -- If protected in combat, fade now and hide at combat end (a Hide would be refused).
    if InCombatLockdown() and book:IsProtected() then
        closedInFight = true
        book:SetAlpha(0)
        return
    end
    closedInFight = false
    book:SetAlpha(1)
    book:Hide()
end

local waiting = CreateFrame("Frame")
waiting:RegisterEvent("PLAYER_REGEN_ENABLED")
waiting:RegisterEvent("PLAYER_REGEN_DISABLED")
waiting:SetScript("OnEvent", function(_, event)
    if not active then return end
    -- Last chance to drop the layer: left up without a book, its unseen buttons
    -- covered the party frames and clicks there cast. Under an open book it stays
    -- and comes down with the book.
    if event == "PLAYER_REGEN_DISABLED" then
        local open = book and book:IsShown() and book:GetAlpha() > 0
        if book and not open then book:SetLayer(false) end
        return
    end
    -- The layer's own Escape binding was for the fight; ours takes over (UI/Escape.lua).
    if book and book.Clicks then ClearOverrideBindings(book.Clicks) end
    -- Held back by combat: a close that could only fade, and an open book's layer.
    if closedInFight and book then
        closedInFight = false
        book:SetAlpha(1)
        book:Hide()
        ShowClicks(false)
        return
    end
    if wanted then
        Show()
    elseif book then
        -- Sync the layer: a book closed in combat left it up, catching clicks where
        -- the vendor window opens.
        ShowClicks(book:IsShown())
    end
end)

local function Toggle()
    if book and book:IsShown() and not closedInFight then
        Hide()
    else
        Show()
    end
end

local originals = {}

-- Called from the client's pass, where a combat show is refused; a frame
-- later the call is plainly ours, allowed for a window the client does not own.
local function Step(fn)
    if InCombatLockdown() and C_Timer and C_Timer.After then
        C_Timer.After(0, fn)
    else
        fn()
    end
end

-- Swap the PlayerSpellsUtil entries only while on, originals back when off:
-- even a pass-through left in the client's call taints all after it, which
-- combat refuses (the key raised a blocked action).
local wrapped = {}
local function Wrap(key, replacement)
    if not PlayerSpellsUtil or type(PlayerSpellsUtil[key]) ~= "function" or originals[key] then return end
    local orig = PlayerSpellsUtil[key]
    originals[key] = orig
    wrapped[key] = function(...)
        local handled = replacement(...)
        if handled then return end
        return orig(...)
    end
end

-- Off from the start: write nothing. Restoring the original is still our
-- write, after which the client spellbook ran tainted (spell clicks blocked,
-- no empty slots on bars 2-5 when dragging).
local tookOver = false
local function TakeOver(on)
    if not PlayerSpellsUtil then return end
    if on == tookOver then return end
    tookOver = on
    for key, orig in pairs(originals) do
        PlayerSpellsUtil[key] = on and wrapped[key] or orig
    end
end

-- The micro button's own click opens the client's book (TogglePlayerSpellsFrame, never wrapped): ours stands in
-- wherever the pad is not over it (a fight moves the micro row and the pad cannot follow there).
local TakeButton = ns.WindowMicro({ "SpellbookMicroButton" }, function() Step(Toggle) end)

local BIND_NAME = "ForeverClassicUISpellBookBind"
local CLICK_NAME = "ForeverClassicUISpellBookClick"
local bindButton
local clickProxy
-- After the layer's click the book follows it. Fires on press and release; acts on release.
local function FollowLayer(_, _, down)
    if not active or down then return end
    local layer = book and book.Clicks
    if layer and layer.fcuiLinked then
        -- The trainer list's page keeps the layer down, so the macro's click raised it: that press closes the book;
        -- hidden, the book opens on that page again.
        if book:LayerUp() and not (state.training and book:IsShown()) then
            Show()
        elseif book:IsShown() then
            Hide()
            -- In a fight the book stays over a layer only a secure click drops: the trainer list's page yields to it.
            if state.training and InCombatLockdown() and book:IsShown() and book:LayerUp() then book:Refresh() end
        end
    else
        Toggle()
    end
end

-- A pad's macro for the book (retail's spellbook micro button); nil while the book is off. The layer's click, then a
-- sized button that lets the book follow: never the bind button, whose own macro, pressed from a macro, never reached
-- the layer on retail. Out of combat.
function ns.BookPadMacro()
    if not active or not bindButton then return nil end
    if not clickProxy then
        clickProxy = ns.ClickProxy(CLICK_NAME)
        clickProxy:SetScript("PostClick", FollowLayer)
    end
    local layer = book and book.Clicks
    local first = ns.GameSpellsCloseLine(book)
    if layer and layer.fcuiLinked then return first .. "/click ForeverClassicUISpellBookClicks\n/click " .. CLICK_NAME end
    return first .. "/click " .. CLICK_NAME
end

-- While the game's spell window leaves the book no room, the key's macro closes it first, in the player's name
-- (UI/WindowCloser.lua); the micro pad presses the key.
ns.OnGameSpellsRoom(function()
    local layer = book and book.Clicks
    if not (active and bindButton and layer and layer.fcuiLinked) or Hosted() then return end
    ns.SetAttributeIf(bindButton, "macrotext", ns.GameSpellsCloseLine(book) .. BookMacro())
end)
-- The professions key and micro button: our layer down first (our code cannot in a fight), then the client's opener; the
-- book then goes as a client window replaces ours.
local PROF_BIND_NAME = "ForeverClassicUIProfessionsBind"
local PROF_MACRO = "/click ForeverClassicUISpellBookLayerOff\n/click ProfessionMicroButton"
local profBind

-- Spellbook keys override-bound to our button (the client handler can refuse);
-- set out of combat, they hold in it.
local boundKeys = {}
local function UpdateBinding()
    if not bindButton or InCombatLockdown() then return end
    ClearOverrideBindings(bindButton)
    if profBind then ClearOverrideBindings(profBind) end
    wipe(boundKeys)
    -- Hosted, the keys stay the game's: they open the window that holds the book.
    if not active or Hosted() then return end
    if profBind then
        for _, k in ipairs({ GetBindingKey("TOGGLEPROFESSIONBOOK") }) do
            SetOverrideBindingClick(profBind, true, k, ns.KeyProxy(PROF_BIND_NAME), "LeftButton")
        end
    end
    -- The spellbook's own keys only; the talents key stays the client's.
    for _, binding in ipairs({ "TOGGLESPELLBOOK", "TOGGLEPLAYERSPELLS" }) do
        local key, second = GetBindingKey(binding)
        for _, k in ipairs({ key, second }) do
            if k then
                SetOverrideBindingClick(bindButton, true, k, ns.KeyProxy(BIND_NAME), "LeftButton")
                boundKeys[#boundKeys + 1] = binding .. "=" .. k
            end
        end
    end
end

-- Macro for Escape's secure click (Widgets): drops the layer, which our code
-- cannot in combat; Escape's code then hides the book.
function ns.SpellBookEscText()
    if Hosted() or not book or not book.Clicks or not book.Clicks.fcuiLinked then return nil end
    if not book:LayerUp() then return nil end
    return "/click ForeverClassicUISpellBookLayerOff"
end

-- For the debug print about opening the book in a fight.
function ns.SpellBookBindInfo()
    return string.format("keys %s; book built %s; book protected %s",
        (#boundKeys > 0 and table.concat(boundKeys, ", ") or "none"),
        tostring(book ~= nil),
        tostring(book and book.IsProtected and book:IsProtected()))
end


-- Build before the first open, out of combat (casting buttons made in combat
-- are refused): at world entry, or when a combat that missed it ends.
local function Prebuild()
    if not active or InCombatLockdown() then return end
    if not book then book = CreateBook() end
    ns.SafeCall(book.Refresh, book)
end

local function Init()
    -- Key and micro pad click this; it clicks the layer and PostClick follows the
    -- resulting attribute.
    profBind = CreateFrame("Button", PROF_BIND_NAME, UIParent, "SecureActionButtonTemplate")
    profBind:RegisterForClicks("AnyDown", "AnyUp")
    profBind:SetAttribute("useOnKeyDown", false)
    profBind:SetAttribute("type", "macro")
    profBind:SetAttribute("macrotext", PROF_MACRO)
    -- The window's saved size back after the client's show, in the same click (Skills/ProfessionsWindow.lua).
    if ns.ProfessionsSizeWrap then ns.ProfessionsSizeWrap(profBind) end
    bindButton = CreateFrame("Button", BIND_NAME, UIParent, "SecureActionButtonTemplate")
    -- The book's own layer binds Escape; the key only lets go of another window's fight binding (UI/Escape.lua).
    if ns.EscDisarmOnClick then ns.EscDisarmOnClick(bindButton) end
    bindButton:RegisterForClicks("AnyDown", "AnyUp")
    bindButton:SetAttribute("useOnKeyDown", false)
    bindButton:SetScript("PostClick", FollowLayer)
    bindButton:RegisterEvent("UPDATE_BINDINGS")
    bindButton:RegisterEvent("PLAYER_REGEN_ENABLED")
    bindButton:RegisterEvent("PLAYER_ENTERING_WORLD")
    bindButton:SetScript("OnEvent", function(_, event)
        UpdateBinding()
        if event ~= "UPDATE_BINDINGS" then ns.SafeCall(Prebuild) end
    end)
    Wrap("ToggleSpellBookFrame", function() Step(Toggle); return true end)
    Wrap("OpenToSpellBookTab", function() Step(Show); return true end)
    Wrap("OpenToSpellBookTabAtSpell", function() Step(Show); return true end)
    Wrap("OpenToSpellBookTabAtCategory", function() Step(Show); return true end)
    -- Never wrap TogglePlayerSpellsFrame: talents open through it too and ran
    -- tainted (refused in combat; their empty-slot note ignored, so dragged spells
    -- raised no empty slots on bars 2-5). The spellbook has its own entries and key.
end

local function Apply()
    active = true
    TakeOver(true)
    TakeButton(true)
    UpdateBinding()
    -- The micro button's click cannot raise the layer in combat; a secure pad
    -- over it presses the bind button.
    if ns.MapPad and bindButton then
        ns.MapPad(_G["SpellbookMicroButton"], nil, nil, bindButton, function() return active end)
        ns.MapPad(_G["ProfessionMicroButton"], nil, nil, profBind, function() return active end)
    end
    -- Enabled mid-session: world entry has passed.
    if IsLoggedIn and IsLoggedIn() then ns.SafeCall(Prebuild) end
    ns.GameBookTab()
end

local function Restore()
    active = false
    TakeOver(false)
    TakeButton(false)
    UpdateBinding()
    ns.GameBookTab()
    if book and book:IsShown() then Hide() end
end

-- For the professions window, which carries the same tabs at its foot.
ns.NewBookTab = CreateBookTab
ns.NewSideTab = CreateSkillTab
function ns.SpellBookActive() return active end
function ns.HideSpellBook() Hide() end
-- The professions window's book tabs press the key: it opens in a fight too.
function ns.SpellBookBindButton() return bindButton end
-- After that press: the bank on the book it opened; false if none opened.
function ns.SpellBookTurnTo(pet)
    if not (active and book and book:IsShown()) or InCombatLockdown() then return false end
    state.bank = pet and BANK_PET or BANK_PLAYER
    state.training = false
    book:Refresh()
    return true
end
function ns.SpellBookPetTitle()
    local petCount, token = PetSpellCount()
    if petCount > 0 then return (token and _G["PET_TYPE_" .. token]) or PET end
end
function ns.ShowSpellBookBank(pet)
    if not active then return false end
    ShutPage()
    state.bank = pet and BANK_PET or BANK_PLAYER
    state.training = false
    Show()
    if book and book:IsShown() then book:Refresh() end
    return true
end

-- The trainer list's page, from its own openers (its slash command, its minimap button). A fight that holds the
-- layer up refuses it: nothing can drop the layer there.
function ns.SpellBookTrainingUp() return state.training end
function ns.ShowSpellBookTraining()
    if not active then return false end
    if InCombatLockdown() and book and book:IsShown() and book:LayerUp() then
        ns.SayNotInCombat()
        return false
    end
    ShutPage()
    state.bank = BANK_PLAYER
    -- Its list carried into the book first, as the tab's press does: turned to without it, the book showed its slots
    -- empty, on every open after.
    if not book then book = CreateBook() end
    state.training = ns.TrainingList ~= nil and ns.TrainingList(book) ~= nil
    Show()
    if book:IsShown() then book:Refresh() end
    return state.training
end

-- Public API (Core/API.lua): the shown page's button for a spell; out of combat the book's search brings it up first.
local function PageButtonFor(spellID)
    for _, btn in ipairs(book.Buttons) do
        if btn.slot and btn:IsVisible() then
            local info = ItemInfo(btn.slot, state.bank)
            if info and (info.spellID == spellID or info.actionID == spellID) then return btn end
        end
    end
end

-- Public API: the spell a page button shows now, or nil (another frame, an empty slot, the book shut).
function ns.SpellBookButtonSpell(btn)
    if not (active and book and book:IsShown()) or type(btn) ~= "table" or not btn.slot or not btn:IsVisible() then return nil end
    for _, own in ipairs(book.Buttons) do
        if own == btn then
            local info = ItemInfo(btn.slot, state.bank)
            return info and (info.spellID or info.actionID) or nil
        end
    end
    return nil
end

function ns.SpellBookButtonFor(spellID)
    if not (active and book and book:IsShown()) or type(spellID) ~= "number" then return nil end
    local btn = PageButtonFor(spellID)
    if btn or InCombatLockdown() or not book.Search:IsShown() then return btn end
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
    if not name then return nil end
    book.Search:SetText(name)
    return PageButtonFor(spellID)
end

-- Public API: the book opened on the tab and page that show a spell (the player's, else the pet's), out of a fight; false
-- when no tab lists it.
function ns.SpellBookShowSpell(spellID)
    if not active or InCombatLockdown() or type(spellID) ~= "number" then return false end
    local function PageIn(bank, line)
        for i, slot in ipairs(SlotsFor(bank, line, "")) do
            local info = ItemInfo(slot, bank)
            if info and (info.spellID == spellID or info.actionID == spellID) then return math.ceil(i / SPELLS_PER_PAGE) end
        end
    end
    local bank, line, page = BANK_PLAYER, nil, nil
    for l = 1, C_SpellBook.GetNumSpellBookSkillLines() or 0 do
        page = PageIn(BANK_PLAYER, l)
        if page then
            line = l
            break
        end
    end
    if not page then
        page = PageIn(BANK_PET, state.line)
        if not page then return false end
        bank = BANK_PET
    end
    if book and book.Search then book.Search:SetText("") end
    state.bank, state.search = bank, ""
    if line then
        state.line = line
        heldLine = nil
    end
    state.pages[line or "pet"] = page
    Show()
    if book and book:IsShown() then book:Refresh() end
    return book ~= nil and book:IsShown()
end

function ns.ToggleSpellBook()
    if not active then return false end
    Toggle()
    return true
end

ns.RegisterModule("spellBook", { init = Init, apply = Apply, restore = Restore })

-- The book's options (ranks, passives, flyouts): recollect.
local function RelistBook()
    if not book then return end
    book.Pages.dirty = true
    if not InCombatLockdown() then book:BuildPages() end
    if book:IsShown() and book.Refresh then book:Refresh() end
end
ns.RelistSpellBook = RelistBook
ns.RegisterModule("spellBookTopRank", { apply = RelistBook, restore = RelistBook })
ns.RegisterModule("spellBookHidePassives", { apply = RelistBook, restore = RelistBook })
ns.RegisterModule("spellBookFlyouts", { apply = RelistBook, restore = RelistBook })

-- Search toggle; off clears any search.
ns.RegisterModule("spellBookSearch", {
    apply = function() if book and book.Search and not state.training then book.Search:Show() end end,
    restore = function()
        if book and book.Search then
            book.Search:SetText("")
            book.Search:Hide()
        end
    end,
})

-- The Collections tab comes and goes with its micro button and its own option.
local COLLECTIONS_TAB_KEYS = { hideMicroCollections = true, hideMicroButtons = true, spellBookCollectionsTab = true }
ns.OnToggle(function(key)
    if (COLLECTIONS_TAB_KEYS[key] or ns.ThemeKey(key)) and book and book.Refresh then book:Refresh() end
end)
