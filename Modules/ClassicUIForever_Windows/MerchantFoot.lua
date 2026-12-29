local _, ns = ...

-- The vendor window's foot, right of the divider at x 165: Forever's Sell Junk button and the buyback slot, each as an
-- Era slot. Era has no junk button (Hide Sell Junk button takes it away) and nothing drawn over its buyback slot (Hide
-- buyback arrow, on by default).

local P = ns.panels

-- An Era slot: a 37 button, the client's 64 socket 13 out from its top left (the junk button is 36 with it 14 up).
local SLOT, SOCKET_OUT = 37, 13
-- The junk button's bottom left from the window's.
local JUNK_X, JUNK_Y = 176, 33
-- Buyback slot's x from item10's left: Era's, or clear of the junk button (client 30).
local BUYBACK_X, BUYBACK_PAST_JUNK = 0, 44
-- Buyback name's left from the slot's: client 64 wide slot art at -13, name anchored 5 back into it.
local BUYBACK_NAME_X = -13 + 64 - 5
-- Era's name line, 10 over the slot art's middle with the price under it (the client's name sits 2 over, no price).
local BUYBACK_NAME_Y = 10

local vendor       -- the dressed window
local junkSocket   -- the client's socket behind the junk button

local function NoteSocket(region)
    if junkSocket or not region:IsObjectType("Texture") then return end
    local layer = region:GetDrawLayer()
    if not ns.AnySecret(layer) and layer == "BACKGROUND" then junkSocket = region end
end

local function JunkHidden() return ns.db ~= nil and ns.db.hideSellJunk == true end
local function ArrowHidden() return not (ns.db ~= nil and ns.db.hideBuybackArrow == false) end

-- The client's own rule for the junk button: on the wares tab, where the game allows selling it all.
local function JunkAllowed(frame)
    local api = _G.C_MerchantFrame
    return (frame.selectedTab or 1) == 1 and api ~= nil and api.IsSellAllJunkEnabled ~= nil and api.IsSellAllJunkEnabled() == true
end

-- The client re-anchors junk on every repair update and shows it on every wares fill.
local function Lay(frame)
    local junk, hidden = _G["MerchantSellAllJunkButton"], JunkHidden()
    if junk then
        if hidden then ns.SetShownIf(junk, false) end
        ns.SetSizeIf(junk, SLOT, SLOT)
        ns.SetPointOnce(junk, "BOTTOMLEFT", frame, "BOTTOMLEFT", JUNK_X, JUNK_Y)
        if not junkSocket then ns.EachRegion(junk, NoteSocket) end
        if junkSocket then ns.SetPointOnce(junkSocket, "TOPLEFT", junk, "TOPLEFT", -SOCKET_OUT, SOCKET_OUT) end
    end
    local x = (hidden or not junk) and BUYBACK_X or BUYBACK_PAST_JUNK
    local buyback, item10 = _G["MerchantBuyBackItem"], _G["MerchantItem10"]
    if buyback and item10 then ns.SetPointOnce(buyback, "TOPLEFT", item10, "BOTTOMLEFT", x, -53) end
    -- Buyback name: one line cut with "...", ending 3 inside the right column's edge (the stone field's).
    local name = _G["MerchantBuyBackItemName"]
    if name and item10 then
        name:SetWordWrap(false)
        name:SetMaxLines(1)
        name:SetWidth(item10:GetWidth() - x - BUYBACK_NAME_X - 3)
    end
    -- Era's price under the name: the client fills this line with the last sold item's price and never shows it.
    local money, art = _G["MerchantBuyBackItemMoneyFrame"], _G["MerchantBuyBackItemSlotTexture"]
    local sold = GetNumBuybackItems and GetNumBuybackItems() or 0
    if name and art then ns.SetPointOnce(name, "LEFT", art, "RIGHT", -5, BUYBACK_NAME_Y) end
    if money then
        ns.SetShownIf(money, sold > 0)
        local _, _, price = GetBuybackItemInfo(sold)
        if sold > 0 and name and price then
            MoneyFrame_SetMaxDisplayWidth(money, name:GetWidth() + 4)
            MoneyFrame_Update("MerchantBuyBackItemMoneyFrame", price)
        end
    end
    -- Forever's undo arrow over the slot, lit over the item's icon too.
    local slot = _G["MerchantBuyBackItemItemButton"]
    if slot and slot.UndoFrame then ns.SetAlphaIf(slot.UndoFrame, ArrowHidden() and 0 or 1) end
end

local function Again()
    if vendor then Lay(vendor) end
end

function P.MerchantFoot(frame)
    vendor = frame
    Lay(frame)
    ns.HookGlobal("MerchantFrame_UpdateRepairButtons", Again)
    ns.HookGlobal("MerchantFrame_UpdateMerchantInfo", Again)
end

-- Either setting ticked with the window up: the junk button gone or back at once, the buyback slot and its arrow with it.
ns.OnToggle(function(key)
    if (key ~= "hideSellJunk" and key ~= "hideBuybackArrow") or not vendor then return end
    local junk = _G["MerchantSellAllJunkButton"]
    if key == "hideSellJunk" and junk and not JunkHidden() then ns.SetShownIf(junk, JunkAllowed(vendor)) end
    Lay(vendor)
end)
