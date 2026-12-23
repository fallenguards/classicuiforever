local _, ns = ...

-- Our drop downs under the gamepad interface. The game puts each open menu of its own on the pad's key stack in the name
-- of whoever opened it: once a menu of ours shut, its call for the interact icon (SetPreferredGamepadInteractTarget) was
-- refused. There the same picks open in our own list, read off the game's menu description, which opens nothing.

local ROWS, MARK_GAP, BAR_ROOM = 16, 4, 24
local list, area, bar, probe, inset
local buttons, picks = {}, {}      -- picks: the open menu's elements in order

local function Draw(offset)
    for i, button in ipairs(buttons) do
        local pick = picks[offset + i]
        button.pick = pick
        if pick then
            local on, usable = pick:IsSelected() and true or false, pick:IsEnabled() and true or false
            local radio = pick:IsRadio() and true or false
            button.radio:SetShown(radio)
            ns.IronRadioOn(button.radio, on)
            button.tick:SetShown(not radio and on)
            button.label:SetText(MenuUtil.GetElementText(pick))
            button.label:SetFontObject(usable and "GameFontHighlight" or "GameFontDisable")
            button:SetEnabled(usable)
        end
        button:SetShown(pick ~= nil)
    end
end

local function Offset() return math.floor(bar:GetValue() + 0.5) end

-- The owner's menu made anew: its picks, and its box's text with them.
local function Read(owner)
    owner:GenerateMenu()
    wipe(picks)
    local root = owner:GetMenuDescription()
    if not root then return end
    for _, pick in root:EnumerateElementDescriptions() do
        if MenuUtil.GetElementText(pick) then picks[#picks + 1] = pick end
    end
end

-- As the game's menu answers a pick: a radio shuts it, a box is drawn again.
local function OnClick(self)
    local pick, owner = self.pick, list.owner
    if not pick then return end
    PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
    local _, response = pick:Pick(MenuInputContext.MouseButton, "LeftButton")
    if response == nil or response == MenuResponse.CloseAll or response == MenuResponse.Close then list:Hide() end
    Read(owner)
    if list:IsShown() then Draw(Offset()) end
end

local function OnEnter(self) if self.pick then self.pick:HandleOnEnter(self) end end
local function OnLeave(self) if self.pick then self.pick:HandleOnLeave(self) end end

local function Row(i)
    local button = ns.NewFrame("Button", nil, area)
    button:SetHeight(ns.MENU_ROW)
    button:SetPoint("TOPLEFT", area, "TOPLEFT", 0, -(i - 1) * ns.MENU_ROW)
    button:SetPoint("TOPRIGHT", area, "TOPRIGHT", 0, -(i - 1) * ns.MENU_ROW)
    button:SetMotionScriptsWhileDisabled(true)
    button.radio, button.tick = button:CreateTexture(nil, "ARTWORK"), button:CreateTexture(nil, "ARTWORK")
    ns.IronRadio(button.radio)
    ns.IronTick(button.tick)
    button.radio:SetPoint("LEFT", button, "LEFT", 0, 0)
    button.tick:SetPoint("CENTER", button.radio, "CENTER", 0, 0)
    button.label = button:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    button.label:SetPoint("LEFT", button.radio, "RIGHT", MARK_GAP, 0)
    ns.MenuHighlight(button)
    button:SetScript("OnClick", OnClick)
    button:SetScript("OnEnter", OnEnter)
    button:SetScript("OnLeave", OnLeave)
    return button
end

-- The pointer starts on the pick in force; past the last row in sight the list scrolls under it.
local function FirstRow()
    for _, button in ipairs(buttons) do
        if button.pick and button.pick:IsSelected() then return button end
    end
end
local function PadScroll(button, dy)
    if button ~= buttons[dy > 0 and 1 or ROWS] then return false end
    local was = Offset()
    bar:SetValue(was - dy)
    return Offset() ~= was
end

local function Build()
    list, inset = ns.IronList()
    area = ns.NewFrame("Frame", nil, list)
    area:SetPoint("TOPLEFT", list, "TOPLEFT", inset[1], -inset[2])
    bar = ns.ClassicScrollBar(list, area, function(value) Draw(math.floor(value + 0.5)) end)
    bar.hideWhenIdle = true
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) bar:SetValue(bar:GetValue() - delta) end)
    probe = list:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    probe:Hide()
    for i = 1, ROWS do buttons[i] = Row(i) end
    ns.PadNav(list, { over = true, close = function() list:Hide() end, first = FirstRow, scroll = PadScroll })
end

local function Open(owner)
    Read(owner)
    if #picks == 0 then return end
    if not list then Build() end
    list:Hide()
    local wide, chosen = 0, 1
    for i, pick in ipairs(picks) do
        probe:SetText(MenuUtil.GetElementText(pick))
        wide = math.max(wide, probe:GetStringWidth() or 0)
        if pick:IsRadio() and pick:IsSelected() then chosen = i end
    end
    local rows = math.min(#picks, ROWS)
    local more = #picks > ROWS and BAR_ROOM or 0
    local w = math.max(math.ceil(wide) + ns.MENU_ROW + MARK_GAP, math.floor(owner:GetWidth()) - inset[1] - inset[3] - more)
    area:SetSize(w, rows * ns.MENU_ROW)
    list:SetSize(w + more + inset[1] + inset[3], rows * ns.MENU_ROW + inset[2] + inset[4])
    list.owner = owner
    bar:SetRange(#picks - ROWS)
    bar:SetValue(math.max(0, chosen - ROWS))
    Draw(Offset())
    ns.SetPointOnce(list, "TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    list:Show()
    list:Raise()
end

local function OpenFor(owner) return list ~= nil and list:IsShown() and list.owner == owner end

-- Every drop down of ours gets its menu here, never by SetupMenu itself (tools/check.py, PADMENU).
function ns.SetupMenu(dropdown, generator)
    local open, close, isOpen = dropdown.OpenMenu, dropdown.CloseMenu, dropdown.IsMenuOpen
    function dropdown:OpenMenu()
        if not ns.GamepadUI() then return open(self) end
        if self:IsEnabled() and not OpenFor(self) then Open(self) end
    end
    function dropdown:CloseMenu()
        if OpenFor(self) then list:Hide() end
        return close(self)
    end
    function dropdown:IsMenuOpen() return OpenFor(self) or isOpen(self) end
    ns.HookScriptOnce(dropdown, "OnHide", function(self) if OpenFor(self) then list:Hide() end end, "padMenu")
    dropdown:SetupMenu(generator)
end
