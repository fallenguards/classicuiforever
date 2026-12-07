local _, ns = ...

-- The spellbook's Transmogrify tab: Show Equipped Gear, then each transmog outfit. The game's own spellbook has it in
-- gamepad mode alone (SpellBookTransmogCategoryMixin); ours with or without a gamepad, a side tab after the skill lines,
-- unless its option hides it. An entry is a slot past every real one: the book's spell reads ask here first.

local IsSecret = ns.IsSecret
-- The tab's place among the skill lines (no real line has this index) and an entry's slot: BASE + the outfit's id,
-- 0 for Show Equipped Gear (the game's own offset for these).
local LINE, BASE = 1000, 100000
ns.OUTFIT_LINE = LINE
-- As our Collections window's Appearances page.
local TAB_ICON = "Interface\\Icons\\INV_Chest_Cloth_17"

local function Consts() return Constants and Constants.TransmogOutfitDataConsts or ns.EMPTY end

function ns.OutfitSlot(slot) return type(slot) == "number" and not IsSecret(slot) and slot >= BASE end

-- The game's list of outfits; empty where the client has none or holds it back.
local function Outfits()
    local api = _G.C_TransmogOutfitInfo
    if not (api and api.GetOutfitsInfo) then return ns.EMPTY end
    local ok, list = pcall(api.GetOutfitsInfo)
    if not ok or IsSecret(list) or type(list) ~= "table" then return ns.EMPTY end
    return list
end

-- The tab stands as the game's own does, bar its gamepad rule: transmog on and an outfit made. And our option. Transmog
-- on is ours to tell (Core/TransmogOff.lua): the game's own answer misses the transmogrifier's switch.
function ns.OutfitsListed()
    if ns.ModuleSetting("spellBookOutfitsTab") == false or ns.TransmogOff() then return false end
    return #Outfits() > 0
end

-- The book's side tabs: its skill lines, then this tab while it stands and a tab is free.
function ns.BookTabLines(out, max)
    ns.BookLines(out, max)
    if #out < (max or math.huge) and ns.OutfitsListed() then out[#out + 1] = LINE end
    return out
end

-- What the side tab wears, in a skill line's shape.
local tabInfo
function ns.OutfitTabInfo()
    tabInfo = tabInfo or { name = _G.TRANSMOGRIFY or "Transmogrify", iconID = TAB_ICON }
    return tabInfo
end

-- The tab's entries as slots, in the game's order.
function ns.OutfitSlots(out)
    out[#out + 1] = BASE
    for _, info in ipairs(Outfits()) do
        local id = type(info) == "table" and info.outfitID
        if type(id) == "number" and not IsSecret(id) and id > 0 then out[#out + 1] = BASE + id end
    end
    return out
end

-- An entry in the shape the book draws a spell from. outfit: its id; index: what the game's secure action goes by.
function ns.OutfitInfo(slot)
    local id = slot - BASE
    if id == 0 then
        local spellID = Consts().CLEAR_TRANSMOG_OUTFIT_MANUAL_SPELL_ID
        local spell = spellID and C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(spellID)
        return { name = _G.TRANSMOG_SHOW_EQUIPPED_GEAR or (spell and spell.name) or "", subName = "", iconID = spell and spell.iconID,
            isPassive = false, outfit = 0 }
    end
    for _, info in ipairs(Outfits()) do
        if type(info) == "table" and info.outfitID == id then
            return { name = info.name, subName = "", iconID = info.icon, isPassive = false, outfit = id, index = info.playerFacingOutfitIndex }
        end
    end
    return nil
end

-- A casting button armed for an entry, out of combat (the book's ArmSpell asks first): the game's own secure outfit
-- action, a press wearing the outfit or taking the worn one off, as the game's entry does. True when info is an entry;
-- else a button that held one is cleared of it for the spell to come.
function ns.ArmOutfit(btn, info)
    local id = info and info.outfit
    if id == nil then
        if btn.outfit ~= nil then
            btn.outfit = nil
            btn:SetAttribute("action1", nil)
            btn:SetAttribute("outfit-index1", nil)
        end
        return false
    end
    btn.outfit = id
    -- No spell, so nothing for the secure drag, the pet pool, a profession's cast or a flyout; and no macro text.
    btn.isPassive, btn.spellOnly, btn.macroName, btn.macroRank = nil, nil, nil, nil
    btn:SetAttribute("spell", nil)
    btn:SetAttribute("dragspell", nil)
    for i = 1, btn.poolCount or 0 do btn:SetAttribute("pool" .. i, nil) end
    btn.poolCount = 0
    btn:SetAttribute("trade", nil)
    ns.ArmBookFlyout(btn, nil)
    local index = info.index
    local ready = id == 0 or (type(index) == "number" and not IsSecret(index))
    btn:SetAttribute("type1", ready and "outfit" or nil)
    btn:SetAttribute("action1", ready and (id == 0 and "clear" or "toggle") or nil)
    btn:SetAttribute("outfit-index1", ready and id ~= 0 and index or nil)
    return true
end

-- The entry's tooltip, the game's own. True when slot is an entry.
function ns.OutfitTooltip(owner, slot)
    if not ns.OutfitSlot(slot) then return false end
    local id = slot - BASE
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if id == 0 then
        local spellID = Consts().CLEAR_TRANSMOG_OUTFIT_MANUAL_SPELL_ID
        if spellID then GameTooltip:SetSpellByID(spellID) end
    elseif GameTooltip.SetOutfit then
        GameTooltip:SetOutfit(id)
    end
    GameTooltip:Show()
    return true
end

-- An entry dragged off the book: picked up for a bar, out of a fight. True when slot is an entry.
function ns.OutfitDrag(slot)
    if not ns.OutfitSlot(slot) then return false end
    local api = _G.C_TransmogOutfitInfo
    if not InCombatLockdown() and api and api.PickupOutfit then pcall(api.PickupOutfit, slot - BASE) end
    return true
end

-- The outfit change's own cooldown on an entry's swirl. True when slot is an entry.
function ns.OutfitCooldown(cd, slot)
    if not ns.OutfitSlot(slot) then return false end
    local spellID = Consts().EQUIP_TRANSMOG_OUTFIT_MANUAL_SPELL_ID
    local ok, info = pcall(function() return spellID and C_Spell.GetSpellCooldown(spellID) end)
    if not ok or type(info) ~= "table" or IsSecret(info.startTime) or IsSecret(info.duration) or IsSecret(info.modRate)
        or (not IsSecret(info.isEnabled) and info.isEnabled == false) then
        cd:Clear()
        return true
    end
    cd:SetCooldown(info.startTime, info.duration, info.modRate)
    return true
end

-- The option, transmog switched off or on at a transmogrifier, and an outfit made or removed (the book's own events
-- relist on TRANSMOG_OUTFITS_CHANGED): the tab comes and goes with its pages.
ns.OnToggle(function(key)
    if key == "spellBookOutfitsTab" and ns.RelistSpellBook then ns.RelistSpellBook() end
end)
ns.OnTransmogOff(function()
    if ns.RelistSpellBook then ns.RelistSpellBook() end
end)
