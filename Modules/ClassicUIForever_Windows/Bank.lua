local _, ns = ...

-- 1.x bank: gravel floor, gold slot titles, rings over dark holes, the old bag on
-- empty bag slots (red while unbought), Era's foot, no shadows or divider, banker in the ring.
-- The client resets its art on every refresh and show, so ours goes back after each.

local IsSecret, AnySecret = ns.IsSecret, ns.AnySecret
local FULL = { 0, 1, 0, 1 }
-- Raw path and full tint: the quickslot file, not the slotNormal key.
local QUICK_RING = { set = "raw", tint = true, coords = FULL, point = "CENTER", y = -1 }
local FLOOR_TILE = { tint = false, coords = FULL }

local Near = ns.Near

local ringFile   -- the ring's file as the client reports it once set

-- Our ring still intact (file, full coords, size, spot)? The client's refresh
-- lays its atlas back over it.
local function RingInPlace(normal, button, size)
    if ringFile == nil then return false end
    local atlas = normal:GetAtlas()
    if IsSecret(atlas) or (atlas ~= nil and atlas ~= "") then return false end
    local file = normal:GetTexture()
    if IsSecret(file) or file ~= ringFile then return false end
    local ulx, uly, llx, lly, urx, ury, lrx, lry = normal:GetTexCoord()
    if AnySecret(ulx, uly, llx, lly, urx, ury, lrx, lry) then return false end
    if not (ulx == 0 and uly == 0 and llx == 0 and lly == 1 and urx == 1 and ury == 0 and lrx == 1 and lry == 1) then return false end
    local w, h = normal:GetSize()
    if AnySecret(w, h) or type(w) ~= "number" or type(h) ~= "number" or not Near(w, size) or not Near(h, size) then return false end
    return ns.IsAt(normal, "CENTER", button, "CENTER", 0, -1) == true
end

-- Old ring over a near-black hole, as the 1.x sheet cut each slot.
local function SlotArt(button)
    if ns.QuestItemLook then ns.QuestItemLook(button) end   -- the Bags module's slot marks
    local normal = button:GetNormalTexture()
    if normal then
        local w = button:GetWidth()
        if not w or w < 1 then w = 37 end
        local size = w * 64 / 37
        if RingInPlace(normal, button, size) then
            ns.BronzeTint(normal)
        else
            ns.Dress(normal, ns.ART.QUICKSLOT, QUICK_RING, button, nil, nil, size, size)
            if ringFile == nil then
                local file = normal:GetTexture()
                if file ~= nil and not IsSecret(file) then ringFile = file end
            end
        end
    end
    local bg = button.Background
    if bg then
        bg:SetColorTexture(0.06, 0.06, 0.06, 1)
        bg:ClearAllPoints()
        bg:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
        bg:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
        bg:SetAlpha(1)
    end
end

local function SkinSlot(button)
    if not button then return end
    if not button.fcuiBankSlot then
        button.fcuiBankSlot = true
        -- After the client's refresh, which puts its atlases back.
        if type(button.Refresh) == "function" then
            hooksecurefunc(button, "Refresh", SlotArt)
        end
        if type(button.UpdateBackgroundForBankType) == "function" then
            hooksecurefunc(button, "UpdateBackgroundForBankType", SlotArt)
        end
    end
    SlotArt(button)
end

local function SkinSlots(panel)
    if not panel or not panel.itemButtonPool then return end
    for button in panel.itemButtonPool:EnumerateActive() do SkinSlot(button) end
end

-- Bag slot: old ring, no lock, old bag icon when empty, red while unbought.
local function BagArt(button)
    SlotArt(button)
    if button.DisabledOverlay then button.DisabledOverlay:Hide() end
    local icon = button.icon
    if not icon then return end
    local unbought = button.tooltipText == BANK_BAG_PURCHASE
    if unbought or not icon:GetTexture() then
        icon:SetTexture(ns.TexPath("bagSlotIcon"))
        icon:SetTexCoord(0, 1, 0, 1)
        icon:Show()
        if unbought then icon:SetVertexColor(1, 0.1, 0.1) else icon:SetVertexColor(1, 1, 1) end
    else
        icon:SetVertexColor(1, 1, 1)
    end
end

local function SkinBagSlot(button)
    if not button then return end
    if not button.fcuiBankBag then
        button.fcuiBankBag = true
        if type(button.SetItemButtonTexture) == "function" then
            hooksecurefunc(button, "SetItemButtonTexture", BagArt)
        end
    end
    BagArt(button)
end

local function SkinBagSlots(frame)
    if not frame.itemButtonBagPool then return end
    for button in frame.itemButtonBagPool:EnumerateActive() do SkinBagSlot(button) end
end

-- Banker portrait fallback: when the client skips it, the ring shows a hole.
local function FillPortrait(frame)
    local portrait = frame.PortraitContainer and frame.PortraitContainer.portrait
    if not portrait or portrait:GetTexture() then return end
    if UnitExists("npc") then
        SetPortraitTexture(portrait, "npc")
    else
        SetPortraitTexture(portrait, "player")
    end
end

-- Era's slots on Era's steel lattice, 12 across and 7 down between, in Forever's 8 columns; the window as wide as the
-- grid with Era's 20 each side. The client steps its rows 47; the bag label keeps 7 more under the grid's foot.
local COLUMNS, SLOT, GAP_X, GAP_Y, GRID_X, GRID_Y = 8, 37, 12, 7, 20, -63
local GRID_FOOT, CLIENT_ROW, CLIENT_ROWS = 7, 47, 6
local WIDTH = GRID_X * 2 + COLUMNS * SLOT + (COLUMNS - 1) * GAP_X
-- The lattice per slot from Forever's bank sheet (Era's lattice in 7 columns, slot 1 at 40,73, steps 49 and 44):
-- outer slots give the edge cells, its one-row bag lattice the bag row's. Cells meet mid gap, 6 and 6, 3 over 4.
local CELL_X = { 40, 138, 334 }        -- first, inner, last column
local CELL_Y = { 73, 117, 205, 274 }    -- first, inner, last row; the bag row
local SPLIT_X, SPLIT_UP, SPLIT_DOWN = 6, 3, 4
local EDGE_LEFT, EDGE_TOP, EDGE_RIGHT, EDGE_BOTTOM = 3, 3, 6, 6
local CELL = { set = "raw", tint = true }
local SHEET = 512

-- Era's bank under Forever's taller grid (eram bankframe): the bag row, the purchase line and the money strip spaced as
-- Era's from the grid's middle and the window's foot; the window grows FOOT_ROOM to hold Era's spacing.
local FOOT_ROOM = 49
local BAG_STEP, BAG_TOP, BAG_LABEL_TOP = 49, 142, 160
local GRID_MIDDLE = WIDTH / 2
local BUY_Y, BUY_TEXT_Y, BUY_TEXT_W = 45, 75, 280
local COST_X, BUY_RIGHT, BUY_TEXT_X = GRID_MIDDLE - 124, GRID_MIDDLE + 126, GRID_MIDDLE + 6
-- The money on the strip's floor, its copper 3 short of the gold rim (12 in): the client's display ends 13 past it.
local MONEY_X, MONEY_Y, MONEY_END = WIDTH - 177, 17.5, WIDTH - 12
-- The foot of Forever's own bank sheet (the same art as Era's): metal bar and gold-rimmed strip, rows 391-411, ends
-- kept and the middle stretched between the metal's inner edges; its foot 5 over the metal (seen in game).
local BANK_SHEET = "Interface\\BankFrame\\UI-BankFrame"
local FOOT_V0, FOOT_V1, FOOT_H, FOOT_IN, FOOT_Y = 391 / 512, 412 / 512, 21, 4, 9
local FOOT_LEFT = { set = "raw", tint = true, point = "BOTTOMLEFT", x = FOOT_IN, y = FOOT_Y, w = 24, h = FOOT_H,
    coords = { 20 / 512, 44 / 512, FOOT_V0, FOOT_V1 }, show = true }
local FOOT_RIGHT = { set = "raw", tint = true, point = "BOTTOMRIGHT", x = -FOOT_IN, y = FOOT_Y, w = 30, h = FOOT_H,
    coords = { 360 / 512, 390 / 512, FOOT_V0, FOOT_V1 }, show = true }
local FOOT_MIDDLE = { set = "raw", tint = true, coords = { 44 / 512, 360 / 512, FOOT_V0, FOOT_V1 }, show = true }
local GetContainerNumSlots = C_Container and C_Container.GetContainerNumSlots

local sized = setmetatable({}, { __mode = "k" })
local purchaseText = setmetatable({}, { __mode = "k" })
local gridRows = setmetatable({}, { __mode = "k" })
local stowed = setmetatable({}, { __mode = "k" })    -- the game's buttons and page tabs we faded
local eraSized = setmetatable({}, { __mode = "k" })  -- windows last sized for Era's bags
local pads = {}                                       -- bank bag slot number -> our click pad over it
-- The window's height for its rows, as the client sizes it (BankPanelMixin:GenerateItemSlotsForSelectedTab).
local CLIENT_H = 460

-- Era's bank bags (option, with the classic bags): the bank its own slots, each bag opened in its window (the Bags
-- module's BankBags.lua; without it the game's one grid), or with Classic Bank Bags installed, whichever bags are on.
-- EraBags: and the character bank is the one showing.
local function EraOn()
    if _G.ClassicBankBags then return true end
    return ns.ModuleSetting("bankBags") == true and ns.ModuleSetting("bags") == true and ns.ToggleBankBag ~= nil
end
local function EraBags(frame)
    return EraOn() and frame.GetActiveBankType ~= nil and frame:GetActiveBankType() == Enum.BankType.Character
end

-- A call on the bank bag windows: Classic Bank Bags' (it hands them to ours while the classic bags are on), else ours.
local function BankBags(theirs, ours)
    local other = _G.ClassicBankBags
    return other and other[theirs] or ns[ours]
end

-- Faded and deaf, never hidden: the client lays and pages them.
local function Stow(region, on)
    if not on and not stowed[region] then return end
    stowed[region] = on or nil
    ns.SetFrameAlphaIf(region, on and 0 or 1)
    if region:IsMouseEnabled() == on then region:EnableMouse(not on) end
end

-- After each client layout (it sizes the window to its rows, at the panel's width): the grid's width, and the room for
-- Era's foot less what Era's shorter rows free, keeping the bag label as far under the plates as it stood.
local function Fit(frame)
    local panel = frame and frame.BankPanel
    local w, fw = panel and panel:GetWidth(), frame and frame:GetWidth()
    if w and fw and not AnySecret(w, fw) and not (Near(w, WIDTH) and Near(fw, WIDTH)) then
        panel:SetWidth(WIDTH)
        frame:SetWidth(WIDTH)
    end
    local h = panel and panel:GetHeight()
    if not h or IsSecret(h) then return end
    local rows = math.max(gridRows[panel] or CLIENT_ROWS, CLIENT_ROWS)
    -- Era's bags lay fewer rows than the client sized for: its height for ours by its rule, and once more on the way back.
    local era = EraBags(frame)
    if era or eraSized[frame] then
        h = CLIENT_H + (rows - CLIENT_ROWS) * CLIENT_ROW
        eraSized[frame] = era or nil
    elseif Near(h, sized[frame] or -1) then
        return
    end
    local height = h + FOOT_ROOM - ((rows - 1) * (CLIENT_ROW - SLOT - GAP_Y) - GRID_FOOT)
    sized[frame] = height
    panel:SetHeight(height)
    frame:SetHeight(height)
end

-- One slot's lattice cell: edges where it ends the grid, a one-row cut for a row alone.
local cellCoords = {}
local function Cell(frame, key, button, first, last, top, bottom)
    local alone = top and bottom
    local sx = first and CELL_X[1] or last and CELL_X[3] or CELL_X[2]
    local sy = alone and CELL_Y[4] or top and CELL_Y[1] or bottom and CELL_Y[3] or CELL_Y[2]
    local l = first and EDGE_LEFT or SPLIT_X
    local r = (last and not first) and EDGE_RIGHT or SPLIT_X
    local t = top and EDGE_TOP or SPLIT_UP
    local b = bottom and EDGE_BOTTOM or SPLIT_DOWN
    cellCoords[1], cellCoords[2] = (sx - l) / SHEET, (sx + SLOT + r) / SHEET
    cellCoords[3], cellCoords[4] = (sy - t) / SHEET, (sy + SLOT + b) / SHEET
    local cell = ns.Dress(ns.OwnTexture(frame, key, "BORDER", -1), BANK_SHEET, CELL, nil, nil, nil, nil, nil, cellCoords)
    cell:ClearAllPoints()
    cell:SetPoint("TOPLEFT", button, "TOPLEFT", -l, t)
    cell:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", r, -b)
    cell:Show()
end

-- Our cells past the count hidden (a page with fewer slots).
local function HideFrom(frame, prefix, first)
    local own = frame.fcui
    local i = first
    while own[prefix .. i] do
        own[prefix .. i]:Hide()
        i = i + 1
    end
end

-- The slots in the client's order: its tabs as listed, each tab's slots in turn (it pages through them the same way);
-- with Era's bags the first tab's alone (the bank's own slots), the bags' stowed.
local order, byKey, laid = {}, {}, {}
local function SlotOrder(panel, era)
    wipe(order)
    wipe(byKey)
    wipe(laid)
    for button in panel.itemButtonPool:EnumerateActive() do
        local tab, slot = button:GetBankTabID(), button:GetContainerSlotID()
        if tab and slot then byKey[tab * 1000 + slot] = button end
    end
    for i, data in ipairs(panel.purchasedBankTabData or ns.EMPTY) do
        if i > 1 and era then break end
        for slot = 1, GetContainerNumSlots(data.ID) or 0 do
            local button = byKey[data.ID * 1000 + slot]
            if button then
                order[#order + 1] = button
                laid[button] = true
            end
        end
    end
    for button in panel.itemButtonPool:EnumerateActive() do Stow(button, not laid[button]) end
end

local function LayGrid(frame)
    local panel = frame.BankPanel
    if not (panel and panel.itemButtonPool and GetContainerNumSlots) then return end
    SlotOrder(panel, EraBags(frame))
    local count = #order
    for i, button in ipairs(order) do
        local column, row = (i - 1) % COLUMNS, math.floor((i - 1) / COLUMNS)
        ns.SetPointOnce(button, "TOPLEFT", panel, "TOPLEFT", GRID_X + column * (SLOT + GAP_X), GRID_Y - row * (SLOT + GAP_Y))
        Cell(frame, "bankCell" .. i, button, column == 0, column == COLUMNS - 1 or i == count, row == 0, i + COLUMNS > count)
    end
    HideFrom(frame, "bankCell", count + 1)
    gridRows[panel] = math.ceil(count / COLUMNS)
end

local function LayFoot(frame)
    local left = ns.Dress(ns.OwnTexture(frame, "bankFootLeft", "BACKGROUND", 3), BANK_SHEET, FOOT_LEFT, frame)
    local right = ns.Dress(ns.OwnTexture(frame, "bankFootRight", "BACKGROUND", 3), BANK_SHEET, FOOT_RIGHT, frame)
    local middle = ns.Dress(ns.OwnTexture(frame, "bankFootMiddle", "BACKGROUND", 3), BANK_SHEET, FOOT_MIDDLE)
    middle:ClearAllPoints()
    middle:SetPoint("BOTTOMLEFT", left, "BOTTOMRIGHT", 0, 0)
    middle:SetPoint("TOPRIGHT", right, "TOPLEFT", 0, 0)
end

-- Era's bag row, its label over it, the purchase line and the money on the strip.
local function PlaceFoot(frame)
    LayFoot(frame)
    if frame.BagText then frame.BagText:SetAlpha(0) end
    local label = ns.OwnFontString(frame, "bagSlotsTitle", "ARTWORK")
    label:SetFontObject(ns.FONT_GOLD)
    label:SetText(BAGSLOTTEXT or "Bag Slots")
    ns.SetPointOnce(label, "TOP", frame, "BOTTOMLEFT", GRID_MIDDLE, BAG_LABEL_TOP)
    label:Show()
    local cost = frame.BagCost
    if cost then ns.SetPointOnce(cost, "LEFT", frame, "BOTTOMLEFT", COST_X, BUY_Y) end
    local panel = frame.BankPanel
    if not panel then return end
    if panel.MoneyDisplay and cost then ns.SetPointOnce(panel.MoneyDisplay, "LEFT", cost, "RIGHT", 10, 0) end
    local buy = panel.PurchaseButton
    if buy then
        ns.SetPointOnce(buy, "RIGHT", frame, "BOTTOMLEFT", BUY_RIGHT, BUY_Y)
        -- Era's question over the line: on the button, so it shows only while a slot is for sale.
        local text = purchaseText[frame]
        if not text and BANKSLOTPURCHASE_LABEL then
            text = buy:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            text:SetWidth(BUY_TEXT_W)
            text:SetJustifyH("LEFT")
            text:SetText(BANKSLOTPURCHASE_LABEL)
            text:SetPoint("CENTER", frame, "BOTTOMLEFT", BUY_TEXT_X, BUY_TEXT_Y)
            purchaseText[frame] = text
        end
    end
    local money = panel.MoneyFrame
    if money then
        if money.Border then money.Border:SetAlpha(0) end
        -- With the transfer buttons right of it, the whole frame ends on the strip's floor instead.
        local transfer = money.WithdrawButton and money.WithdrawButton:IsShown()
        local x = transfer and (MONEY_END - (money:GetWidth() or 0)) or MONEY_X
        ns.SetPointOnce(money, "LEFT", frame, "BOTTOMLEFT", x, MONEY_Y)
    end
end

-- Era's bag slot (BankFrameItemButtonBag_OnClick): a click puts a held bag in, else opens or shuts its bag; a drag takes
-- the bag out. Our pad over the game's slot, whose own click only takes the bag.
local BAG_SLOTS = Enum.BagIndex.Characterbanktab
local function PadClick(pad)
    if CursorHasItem() then
        C_Container.PickupContainerItem(BAG_SLOTS, pad.slotIndex)
    elseif pad.bought then
        local toggle = BankBags("Toggle", "ToggleBankBag")
        if toggle then toggle(pad.slotIndex) end
    end
end
local function PadDrag(pad) C_Container.PickupContainerItem(BAG_SLOTS, pad.slotIndex) end
local function PadEnter(pad)
    GameTooltip:SetOwner(pad, "ANCHOR_RIGHT")
    if not (pad.bought and GameTooltip:SetBagItem(BAG_SLOTS, pad.slotIndex)) then
        GameTooltip:SetText(pad.bought and BANK_BAG or BANK_BAG_PURCHASE)
    end
    GameTooltip:Show()
end
local function Pad(frame, slotIndex)
    local pad = pads[slotIndex]
    if pad then return pad end
    pad = ns.NewFrame("Button", nil, frame)
    pad:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pad:RegisterForDrag("LeftButton")
    pad:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    pad:SetScript("OnClick", PadClick)
    pad:SetScript("OnDragStart", PadDrag)
    pad:SetScript("OnReceiveDrag", PadClick)
    pad:SetScript("OnEnter", PadEnter)
    pad:SetScript("OnLeave", ns.HideTip)
    pad.slotIndex = slotIndex
    pads[slotIndex] = pad
    return pad
end

-- An open bank bag lights its slot, as Era's (UpdateBagButtonHighlight).
local function Relight(frame)
    if not frame.itemButtonBagPool then return end
    local era, shown = EraBags(frame), BankBags("IsShown", "BankBagShown")
    for button in frame.itemButtonBagPool:EnumerateActive() do
        local lit = button.HighlightTexture
        if lit then lit:SetShown(era and shown ~= nil and shown(button.bagSlotID) == true) end
    end
end
function ns.BankBagsChanged()
    local frame = _G.BankFrame
    if frame and frame:IsShown() then Relight(frame) end
end

-- Full size under the item columns, from the first, on the bag row's lattice, as Era's; Era's clicks on them.
local function PlaceBagSlots(frame)
    if not frame.itemButtonBagPool then return end
    local count = 0
    for button in frame.itemButtonBagPool:EnumerateActive() do
        count = math.max(count, (tonumber(button.bagSlotID) or 2) - 1)
    end
    local era = EraBags(frame)
    for _, pad in pairs(pads) do pad:Hide() end
    for button in frame.itemButtonBagPool:EnumerateActive() do
        local i = (tonumber(button.bagSlotID) or 2) - 1
        button:SetScale(1)
        ns.SetPointOnce(button, "TOPLEFT", frame, "BOTTOMLEFT", GRID_X + (i - 1) * BAG_STEP, BAG_TOP)
        Cell(frame, "bankBagCell" .. i, button, i == 1, i == count, true, true)
        if era and button.bagSlotID then
            local pad = Pad(frame, button.bagSlotID)
            pad.bought = button.tooltipText ~= BANK_BAG_PURCHASE
            pad:SetAllPoints(button)
            pad:SetFrameLevel(button:GetFrameLevel() + 3)
            pad:Show()
        end
    end
    Relight(frame)
end

-- Era's bags: the bank's own slots fit its first page, so the character bank's later page tabs go, and its first too
-- with Hide bank side tabs (on by default).
local function AfterPageTabs(frame)
    if not frame.bankPageTabPool then return end
    local era, all = EraOn(), ns.ModuleSetting("hideBankTabs") == true
    for tab in frame.bankPageTabPool:EnumerateActive() do
        Stow(tab, era and tab.bankType == Enum.BankType.Character and (all or (tab.pageNumber or 1) > 1))
    end
end

-- The game's search box (110 wide, 56 in from the right) ran under a long "Item Slots" title (French): narrower and
-- further right, and narrower yet for a longer title. Era's bank has no box; the title keeps Era's place.
local SEARCH_W, SEARCH_MIN, SEARCH_END, SEARCH_Y, SEARCH_CLEAR = 88, 60, -50, -33, 9 -- clear: the box's left art (5) and 4
function ns.PlaceBankSearch(frame)
    local box, title = frame.BankItemSearchBox, frame.fcui and frame.fcui.itemSlotsTitle
    if not box then return end
    ns.OldInput(box)
    local w, wide, width = frame:GetWidth(), title and title:GetStringWidth(), SEARCH_W
    if w and wide and not AnySecret(w, wide) then
        width = math.max(SEARCH_MIN, math.min(SEARCH_W, w / 2 + SEARCH_END - wide / 2 - SEARCH_CLEAR))
    end
    ns.SetPointIf(box, "TOPRIGHT", frame, "TOPRIGHT", SEARCH_END, SEARCH_Y)
    local now = box:GetWidth()
    if not now or IsSecret(now) or not Near(now, width) then box:SetWidth(width) end
end

-- Everything the client may put back; on skin and every show.
local function DressWindow(frame)
    local panel = frame.BankPanel
    if frame.Background then frame.Background:SetAlpha(0) end
    ns.FadeAtlas(frame, "bank-divider", true)
    if frame.fcui and frame.fcui.insetFloor then frame.fcui.insetFloor:Hide() end
    if panel then
        ns.FadeTextures(panel.NineSlice)
        if panel.EdgeShadows then panel.EdgeShadows:Hide() end
        -- Gravel over the whole inside of the metal, above the client's stone (1.x), down to the border's solid line as
        -- the backing: below it the corner's bevel is open.
        local floor = ns.TileTex(ns.OwnTexture(frame, "bankFloor", "BACKGROUND", 1), "bankFloor", FLOOR_TILE)
        floor:ClearAllPoints()
        floor:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -20)
        floor:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 7)
        floor:Show()
        if panel.PurchaseButton then ns.SkinRedButton(panel.PurchaseButton) end
        local money = panel.MoneyFrame
        if money then
            if money.WithdrawButton then ns.SkinRedButton(money.WithdrawButton) end
            if money.DepositButton then ns.SkinRedButton(money.DepositButton) end
        end
        -- "Item Slots" over the grid, as in 1.x.
        local title = frame.fcui and frame.fcui.itemSlotsTitle
        if not title then
            title = frame:CreateFontString(nil, "ARTWORK")
            title:SetFontObject(ns.FONT_GOLD)
            title:SetText(ITEMSLOTTEXT or "Item Slots")
            frame.fcui.itemSlotsTitle = title
        end
        ns.SetPointOnce(title, "TOP", panel, "TOP", 0, -46)
        title:Show()
        SkinSlots(panel)
    end
    if frame.BagCost then frame.BagCost:SetFontObject(ns.FONT_GOLD) end
    SkinBagSlots(frame)
    -- Era's foot is for Forever's bank (its bag row and cost line); retail's tabbed bank keeps the game's layout.
    if ns.OnForever() then
        LayGrid(frame)
        Fit(frame)
        PlaceFoot(frame)
        PlaceBagSlots(frame)
        ns.PlaceBankSearch(frame)
    end
    FillPortrait(frame)
end

local function AfterLayout(panel)
    SkinSlots(panel)
    if not ns.OnForever() then return end
    LayGrid(panel:GetParent())
    Fit(panel:GetParent())
end

local function AfterBagButtons(frame)
    SkinBagSlots(frame)
    PlaceBagSlots(frame)
end

-- Open All Bags at the bank (ToggleAllBags, any key bound to it): the bank bags open and shut with the game's, as
-- Era's. The game's bags are only read here: an addon's open of one taints every later open.
local function GameBagShown()
    if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then return true end
    for i = 1, NUM_CONTAINER_FRAMES or 0 do
        local bag = _G["ContainerFrame" .. i]
        if bag and bag:IsShown() then return true end
    end
    return false
end
local function AfterAllBags()
    local frame = _G.BankFrame
    local open, close = BankBags("OpenAll", "OpenBankBags"), BankBags("CloseAll", "CloseBankBags")
    if not (frame and frame:IsShown() and EraBags(frame) and open) then return end
    if ContainerFrame_AllowedToOpenBags and not ContainerFrame_AllowedToOpenBags() then return end
    if GameBagShown() then open() else close() end
end

function ns.SkinBank(frame)
    frame.fcui = frame.fcui or {}
    DressWindow(frame)
    if frame.fcuiBank then return end
    frame.fcuiBank = true
    local panel = frame.BankPanel
    if panel then
        ns.HookMethod(panel, "GenerateItemSlotsForSelectedTab", AfterLayout)
        ns.HookMethod(panel, "RefreshBankPanel", SkinSlots)
    end
    ns.HookMethod(frame, "RefreshBagButtons", AfterBagButtons)
    if ns.OnForever() then ns.HookGlobal("ToggleAllBags", AfterAllBags) end
    if ns.OnForever() and frame.RefreshPageTabs then ns.HookMethod(frame, "RefreshPageTabs", AfterPageTabs) end
    frame:HookScript("OnShow", DressWindow)
end

-- Era's bags (or the classic bags) turned on or off with the bank open: laid again at once, their windows shut when off.
ns.OnToggle(function(key)
    if key ~= "bankBags" and key ~= "bags" and key ~= "hideBankTabs" then return end
    local close = BankBags("CloseAll", "CloseBankBags")
    if close and (key == "bags" or not EraOn()) then close() end
    local frame = _G.BankFrame
    if frame and frame.fcuiBank and frame:IsShown() then
        DressWindow(frame)
        AfterPageTabs(frame)
    end
end)

-- Classic Bank Bags' windows opened or shut light their slots here too.
ns.EventFrame({ "PLAYER_LOGIN" }, function()
    local other = _G.ClassicBankBags
    if other then other.OnChanged(ns.BankBagsChanged) end
end)
