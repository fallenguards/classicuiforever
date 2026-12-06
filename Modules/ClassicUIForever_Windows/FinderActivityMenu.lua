local _, ns = ...

-- The finder's activity menu (40 dungeons ran off the screen) scrolls past this height. A checkbox another addon puts
-- last under a divider (LFG - How It Should Be's level ranges) leaves the list for our row under it, which picks it.

local ACTIVITY_MENU_H = 400
local DIVIDER_H = 13                       -- MenuVariants.CreateDivider
local TICK, MARK = "common-dropdown-ticksquare", "common-dropdown-icon-checkmark-yellow"
local MARK_X, MARK_Y, LABEL_X, LABEL_Y = 2, 1, 7, 1   -- MenuVariants.CreateCheckbox
local ROW_GLOW = "Interface\\QuestFrame\\UI-QuestTitleHighlight"
local DIVIDER = "Interface\\Common\\UI-TooltipDivider-Transparent"
local pin = {}                             -- this open: menu, desc, first and own row frames, out, boxY
local foot

local function PickPinned(_, button)
    local desc = pin.desc
    if not desc then return end
    PlaySound(desc:GetSoundKit())
    desc:Pick(MenuInputContext.MouseButton, button)
end

-- starts shown: hidden at once, shown by LayPin.
local function Foot()
    if foot then return foot end
    foot = CreateFrame("Frame", nil, UIParent)
    foot:Hide()
    local line = foot:CreateTexture(nil, "ARTWORK")
    line:SetTexture(DIVIDER)
    line:SetHeight(DIVIDER_H)
    line:SetPoint("TOPLEFT")
    line:SetPoint("TOPRIGHT")
    local row = ns.NewFrame("Button", nil, foot)
    row:SetPoint("TOPLEFT", line, "BOTTOMLEFT")
    row:SetPoint("BOTTOMRIGHT")
    local glow = row:CreateTexture(nil, "HIGHLIGHT")
    glow:SetTexture(ROW_GLOW)
    glow:SetBlendMode("ADD")
    glow:SetAllPoints(row)
    local box = row:CreateTexture(nil, "ARTWORK")
    box:SetAtlas(TICK, true)
    box:SetPoint("LEFT")
    local mark = row:CreateTexture(nil, "ARTWORK", nil, 1)
    mark:SetAtlas(MARK, true)
    mark:SetPoint("CENTER", box, "CENTER", MARK_X, MARK_Y)
    local label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("LEFT", box, "RIGHT", LABEL_X, LABEL_Y)
    row:SetScript("OnClick", PickPinned)
    foot.mark, foot.label = mark, label
    return foot
end

-- The client lays the menu's scroll box at each open and each pick's refresh: its bottom raised by our row's height
-- once per layout, our row under it. Widget calls only; rawget, the menu frame's own keys.
local function LayPin()
    local menu, first, own = pin.menu, pin.first, pin.own
    if not (menu and pin.out and first and own and menu:IsShown()) then return end
    local box, bar = rawget(menu, "ScrollBox"), rawget(menu, "ScrollBar")
    if not (box and bar and box:IsShown()) then return end
    local height = DIVIDER_H + first:GetHeight()
    for i = 1, box:GetNumPoints() do
        local point, rel, relPoint, x, y = box:GetPoint(i)
        if point == "BOTTOMRIGHT" and not ns.AnySecret(x, y) and not (pin.boxY and ns.Near(y, pin.boxY, 0.5)) then
            pin.boxY = y + height
            box:SetPoint(point, rel, relPoint, x, pin.boxY)
        end
    end
    local f = Foot()
    f:SetParent(menu)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", box, "BOTTOMLEFT")
    f:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT")
    f:SetHeight(height)
    f:SetFrameLevel(menu:GetFrameLevel() + 30)
    local text = own.fontString
    if text then
        f.label:SetFontObject(text:GetFontObject() or "GameFontHighlight")
        f.label:SetText(text:GetText())
    end
    f.mark:SetShown(pin.desc:IsSelected())
    f:Show()
end

-- Off the list: no room, unseen; the client sizes a row by what its initializer returns.
local function OutOfList(frame)
    frame:SetAlpha(0)
    return 1, 1
end

local function PinLast(root)
    root:AddMenuAcquiredCallback(function(menu)
        -- Its submenus come through here too: the root comes first.
        if pin.menu then return end
        local list = {}
        for _, desc in root:EnumerateElementDescriptions() do list[#list + 1] = desc end
        local n = #list
        local last, above = list[n], list[n - 1]
        if n < 3 or not last:IsCheckbox() or not last:IsSelectionIgnored() or above:IsCheckbox() then return end
        pin.menu, pin.desc, pin.out = menu, last, false
        list[1]:AddInitializer(function(frame) pin.first = frame end)
        -- Every row before is laid by now; the client scrolls past the height its rows reach, each the tallest so far.
        above:AddInitializer(function(frame)
            pin.out = pin.first ~= nil and n * pin.first:GetHeight() > ACTIVITY_MENU_H
            if pin.out then return OutOfList(frame) end
        end)
        last:AddInitializer(function(frame)
            pin.own = frame
            if not pin.out then return end
            ns.Sched.NextFrame("finder.activityPin", LayPin)
            return OutOfList(frame)
        end)
    end)
    root:AddMenuReleasedCallback(function(menu)
        if menu ~= pin.menu then return end
        wipe(pin)
        if foot then foot:Hide() end
    end)
end

if Menu and Menu.ModifyMenu then
    Menu.ModifyMenu("MENU_LFG_BROWSE_ACTIVITY", function(_, root)
        if not (ns.GroupFinderActive and ns.GroupFinderActive()) then return end
        root:SetScrollMode(ACTIVITY_MENU_H)
        PinLast(root)
    end)
end
if ns.OnMenuShown then
    ns.OnMenuShown("finder.activityPin", function(frame)
        if frame == pin.menu then LayPin() end
    end)
end
