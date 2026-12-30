local _, ns = ...

-- Era's bank bags (BankFrameItemButtonBag_OnClick): a bank bag slot opens its bag in a window of ours on the bag sheet,
-- next in the bag stack, all shut with the bank. Slots from the game's item button template on a holder carrying the bag
-- number (BagReagent.lua), so a right-click moves the item as the game's own bag does; made out of combat.

local B = ns.bags
local GetNumSlots = C_Container.GetContainerNumSlots
local GetSlotInfo = C_Container.GetContainerItemInfo
local BAG_SLOTS = Enum.BagIndex.Characterbanktab
local FIRST_TAB = Enum.BagIndex.CharacterBankTab_1
local EVENTS = { "BAG_UPDATE", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "INVENTORY_SEARCH_UPDATE",
    "BAG_NEW_ITEMS_UPDATED", "BAG_CONTAINER_UPDATE" }
-- The game's stack (UpdateContainerFrameAnchors): 11 between columns, CONTAINER_SPACING up one; the first bag's spot.
local COLUMN_GAP, FIRST_X = 11, 10
local BAG_ICON = 134400

local windows, order = {}, {}   -- bag number -> window; the open ones, first opened first
local made = 0

local function BagOf(slotIndex) return FIRST_TAB + slotIndex - 1 end

local function Fill(win)
    local owner = GameTooltip:GetOwner()
    for i = 1, win.count do ns.FillOwnSlot(win.slots[i], win.bag, owner) end
end

-- The bag item in its bank bag slot: its name over the sheet, its icon in the ring.
local function Header(win)
    local info = GetSlotInfo(BAG_SLOTS, win.slotIndex)
    local name = info and (info.itemName or (info.itemID and C_Item.GetItemNameByID(info.itemID)))
    win.title:SetText(name or "")
    local icon = info and info.iconFileID or BAG_ICON
    if SetPortraitToTexture then
        SetPortraitToTexture(win.portrait, icon)
    else
        win.portrait:SetTexture(icon)
        ns.RoundIcon(win.portrait)
    end
end

-- Slots for the bag's size; false in a fight while some are still to make (one made there refuses its right-click).
local function MakeSlots(win)
    local size = GetNumSlots(win.bag) or 0
    if size <= #win.slots then return true end
    if InCombatLockdown() then return false end
    for i = #win.slots + 1, size do
        local button = ns.NewFrame("ItemButton", win:GetName() .. "Slot" .. i, win.holder, "ContainerFrameItemButtonTemplate")
        button:SetID(i)
        -- Off the game's item context and craft quality lists, which register in the name of whoever shows the button.
        button.GetItemContextMatchResult = nil
        button.noProfessionQualityOverlay = true
        win.slots[i] = button
    end
    return true
end

-- The sheet for its size and its slots foot to top, last slot first, as the game lays a bag's.
local function Lay(win)
    local size = math.min(GetNumSlots(win.bag) or 0, #win.slots)
    win.count = size
    -- Era's bank bags are drawn on the bank's own sheet (grey stone, ContainerFrame's UI-Bag-Components-Bank).
    local plusTwo = B.DrawOwnBag(win, size, "bagComponentsBank")
    local list = {}
    for i = 1, size do list[i] = win.slots[size - i + 1] end
    for i, button in ipairs(win.slots) do ns.SetShownIf(button, i <= size) end
    B.LayOwnSlots(win, list, size, plusTwo)
    Header(win)
    Fill(win)
end

-- Screen edges of a region, in pixels.
local function Edges(region)
    local k = region:GetEffectiveScale()
    return (region:GetRight() or 0) * k, (region:GetTop() or 0) * k, (region:GetBottom() or 0) * k, (region:GetLeft() or 0) * k
end

-- The game's open bags: its newest column (the leftmost), that column's top bag and its foot bag.
local function GameColumn()
    local column = {}
    local left
    for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
        if frame:IsShown() and not (ns.BagIsParked and ns.BagIsParked(frame)) then
            local right = Edges(frame)
            if not left or right < left - 2 then
                left, column = right, { frame }
            elseif right <= left + 2 then
                column[#column + 1] = frame
            end
        end
    end
    local top, foot
    for _, frame in ipairs(column) do
        local _, t, b = Edges(frame)
        if not top or t > select(2, Edges(top)) then top = frame end
        if not foot or b < select(3, Edges(foot)) then foot = frame end
    end
    return top, foot
end

-- Ours after the game's, by its rule: up the column while they fit under the screen's top, else a new column left of
-- the column's foot; after a combined bag always a new column. Placed on the screen, never on a bag that can move.
local function Restack()
    if #order == 0 then return end
    -- Placed or sized in ClassicUI Forever Windows: the whole stack is BagStack.lua's.
    if B.StackOwned and B.StackOwned() then
        B.LayStack()
        return
    end
    local top, foot = GameColumn()
    local screenTop = UIParent:GetTop() * UIParent:GetEffectiveScale()
    local scale = top and top:GetScale() or 1
    local spacing = CONTAINER_SPACING or 0
    -- right, bottom: where the next one stands (the column's right edge, the top of the last in it).
    local right, bottom, footLeft, footBottom, fresh
    if top then
        right, bottom = Edges(top)
        footBottom, footLeft = select(3, Edges(foot))
        fresh = top.IsCombinedBagContainer and top:IsCombinedBagContainer()
    end
    for _, win in ipairs(order) do
        win:SetScale(scale)
        local k = win:GetEffectiveScale()
        local h = win:GetHeight() * k
        if not right then
            local bars = EditModeUtil and EditModeUtil.GetRightActionBarWidth and EditModeUtil:GetRightActionBarWidth() or 0
            right = UIParent:GetRight() * UIParent:GetEffectiveScale() - (bars + FIRST_X) * k
            bottom = (CONTAINER_OFFSET_Y or 70) * k
            footLeft, footBottom = right - win:GetWidth() * k, bottom
        elseif fresh or bottom + spacing * k + h > screenTop then
            right, bottom = footLeft - COLUMN_GAP * k, footBottom
            footLeft = right - win:GetWidth() * k
        else
            bottom = bottom + spacing * k
        end
        ns.SetPointOnce(win, "BOTTOMRIGHT", UIParent, "BOTTOMLEFT", right / k, bottom / k)
        bottom, fresh = bottom + h, false
    end
end

local function RestackSoon() ns.Sched.NextFrame("bankBags.restack", Restack) end
-- The open bank bag windows, first opened first: after the game's in a placed stack; laid again after it hands the
-- stack back (BagStack.lua).
function B.BankBagOrder() return order end
B.RestackBankBags = RestackSoon

local function Changed()
    local other = _G.ClassicBankBags
    if other then return other.Changed() end
    if ns.BankBagsChanged then ns.BankBagsChanged() end
end

local function Shown(win)
    ns.RegisterEvents(win.events, EVENTS)
    order[#order + 1] = win
    Restack()
    Changed()
end

local function Hidden(win)
    win.events:UnregisterAllEvents()
    for i = #order, 1, -1 do
        if order[i] == win then table.remove(order, i) end
    end
    Restack()
    Changed()
end

local function OnEvent(win, event, changed)
    if event == "BAG_UPDATE" and changed ~= win.bag then return end
    if event == "BAG_CONTAINER_UPDATE" then
        -- Its bag taken out, or another put in its slot.
        if (GetNumSlots(win.bag) or 0) == 0 or not MakeSlots(win) then return win:Hide() end
        Lay(win)
        return Restack()
    end
    ns.Sched.NextFrame("bankBags.fill." .. win.bag, win.FillNow)
end

local function Build(bag, slotIndex)
    made = made + 1
    local win = ns.NewFrame("Frame", "ForeverClassicUIBankBag" .. made, UIParent)
    win:Hide()
    win:SetFrameStrata("MEDIUM")
    win:SetToplevel(true)
    win:EnableMouse(true)
    win.bag, win.slotIndex, win.slots, win.count = bag, slotIndex, {}, 0
    win.FillNow = function() Fill(win) end
    -- The bag number the template reads off its parent (never a field on the button: the click would read it as ours).
    win.holder = ns.NewFrame("Frame", nil, win)
    win.holder:SetID(bag)
    win.holder:SetAllPoints()
    win.portrait = win:CreateTexture(nil, "BACKGROUND", nil, -8)
    win.portrait:SetSize(40, 40)
    win.portrait:SetPoint("TOPLEFT", win, "TOPLEFT", 4, -4)
    win.title = win:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    win.title:SetPoint("TOPLEFT", win, "TOPLEFT", 47, -10)
    win.title:SetWidth(112)
    win.title:SetJustifyH("CENTER")
    local close = ns.NewFrame("Button", nil, win, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", win, "TOPRIGHT", 0, 0)
    close:SetScript("OnClick", function() win:Hide() end)
    ns.SkinCloseButton(close, true)
    win.events = ns.EventFrame({}, function(_, event, changed) OnEvent(win, event, changed) end)
    win:SetScript("OnShow", Shown)
    win:SetScript("OnHide", Hidden)
    ns.CloseOnEscape(win, function() win:Hide() end)
    windows[bag] = win
    return win
end

local function Window(slotIndex)
    local bag = BagOf(slotIndex)
    return windows[bag] or Build(bag, slotIndex)
end

-- The bank bag in that slot (2 on: the bank's own slots are the first); a fight opens it once over if its slots are
-- still to make.
local function Open(slotIndex)
    local bag = BagOf(slotIndex)
    if (GetNumSlots(bag) or 0) == 0 then return end
    local win = windows[bag] or Build(bag, slotIndex)
    if win:IsShown() then return end
    if not MakeSlots(win) then
        return ns.WhenCalm("bankBags.open." .. bag, function() Open(slotIndex) end)
    end
    Lay(win)
    win:Show()
end

function ns.ToggleBankBag(slotIndex)
    local win = windows[BagOf(slotIndex)]
    if win and win:IsShown() then return win:Hide() end
    Open(slotIndex)
end

-- Every bought bank bag, in slot order (Open All Bags at the bank, Bank.lua).
function ns.OpenBankBags()
    if not (C_Bank and C_Bank.FetchPurchasedBankTabData) then return end
    for _, tab in ipairs(C_Bank.FetchPurchasedBankTabData(Enum.BankType.Character) or ns.EMPTY) do
        if tab.ID and tab.ID ~= FIRST_TAB then Open(tab.ID - FIRST_TAB + 1) end
    end
end

function ns.BankBagShown(slotIndex)
    local win = windows[BagOf(slotIndex)]
    return win ~= nil and win:IsShown()
end

function ns.CloseBankBags()
    for _, win in pairs(windows) do win:Hide() end
end

-- Each bought bank bag's window and slots made as the bank opens, so one opened in a fight there has them.
local function MakeAhead()
    if InCombatLockdown() or not (C_Bank and C_Bank.FetchPurchasedBankTabData) then return end
    for _, tab in ipairs(C_Bank.FetchPurchasedBankTabData(Enum.BankType.Character) or ns.EMPTY) do
        if tab.ID and tab.ID ~= FIRST_TAB then MakeSlots(Window(tab.ID - FIRST_TAB + 1)) end
    end
end

-- Classic Bank Bags opens these windows in place of its own while the classic bags are on.
ns.EventFrame({ "PLAYER_LOGIN" }, function()
    local other = _G.ClassicBankBags
    if not other then return end
    other.SetClassicWindows({ On = function() return ns.ModuleSetting("bags") == true end, IsShown = ns.BankBagShown,
        Toggle = ns.ToggleBankBag, OpenAll = ns.OpenBankBags, CloseAll = ns.CloseBankBags })
end)

ns.EventFrame({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED" }, function(_, event)
    if event == "BANKFRAME_OPENED" then MakeAhead() else ns.CloseBankBags() end
end)
-- The game's bags laid again (one opened or shut): ours follow, once its pass is done; the bag window's frame and a placed
-- stack wake (BagStack.lua). The module's only hook on it: a second ns.HookGlobal of a name is dropped.
ns.HookGlobal("UpdateContainerFrameAnchors", function()
    RestackSoon()
    if B.WakeStack then B.WakeStack() end
end)
