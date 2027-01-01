local _, ns = ...
local L = ns.L

-- The options window's rows (ticked is the classic look): boxes, drop downs, number rows, and every row of ns.TOGGLES
-- built once with its page (its group's title) for OptionsWindow.lua to lay out.

local O = ns.options
local EMPTY = ns.EMPTY
local ROW, INDENT = 24, 22
local C = ns.ART.CHECK
local BTN = "Interface\\Buttons\\UI-"
-- Raw paths: no bronze swap.
local OPTION_BOX = { set = "raw", checked = C .. "Check", disabledChecked = C .. "Check-Disabled", add = true }
-- UI-RadioButton's cells: ring, gold dot, glow, grey dot; 16 across in the 24 row.
local RADIO = BTN .. "RadioButton"
local OPTION_RADIO = { set = "raw", checked = RADIO, disabledChecked = RADIO, add = true, center = { 16, 16 },
    states = { "Normal", "Highlight", "Checked", "DisabledChecked" },
    coords = { Normal = { 0, 0.25, 0, 1 }, Checked = { 0.25, 0.5, 0, 1 }, Highlight = { 0.5, 0.75, 0, 1 },
        DisabledChecked = { 0.75, 1, 0, 1 } } }
O.RADIO, O.OPTION_RADIO = RADIO, OPTION_RADIO
O.ROW, O.INDENT = ROW, INDENT
local RAW_ADD = { set = "raw", add = true }

local function TipLabel(self) return self.label end
local function TipBody(self) return self.tooltip end
local function TipHeld(self)
    local key = self.setting or self.key
    return key and ns.BarRowHeld and ns.BarRowHeld(key) and L["BARS_TAKEN_TIP"] or nil
end
-- Held off while something else stands in its place (ns.HoldOffWhile): its reason, in the red of the login lines
-- about another author's addon (no standard text of the row: it is there for want of our skin).
local HELD_OFF_RED = { 1, 0.25, 0.25 }
local function TipHeldOff(self)
    local key = self.setting or self.key
    return key and ns.KeyHeldOffReason and ns.KeyHeldOffReason(key) or nil
end
-- Grayed for a toggle on another page (needs): which one turns it back on.
local function TipNeeds(self)
    local need = self.needs
    if not (need and ns.db[need] == false) then return nil end
    for _, entry in ipairs(ns.TOGGLES) do
        if entry[1] == need then return L["OPT_NEEDS_TIP"]:format(entry[2]) end
    end
end
-- Grayed while another pick makes it moot (grayWhen): which one.
local function TipGrayWhen(self)
    local key = self.grayWhen
    if not (key and ns.db[key] == true) then return nil end
    for _, entry in ipairs(ns.TOGGLES) do
        if entry[1] == key then return L["OPT_GRAY_WHEN_TIP"]:format(entry[2]) end
    end
end
-- Grayed while a game setting makes it moot (grayIf): grayTip says which.
local function TipGrayIf(self)
    if self.grayIf and self.grayIf() then return self.grayTip end
end
-- Grayed while another toggle does it for it (offBy, in force with its parent on).
local function TipOffBy(self)
    if not O.OffByOn(self.offBy) then return nil end
    for _, entry in ipairs(ns.TOGGLES) do
        if entry[1] == self.offBy then return L["OPT_OFF_BY_TIP"]:format(entry[2]) end
    end
end
function O.OffByOn(key)
    if not key or ns.db[key] == false then return false end
    for _, entry in ipairs(ns.TOGGLES) do
        if entry[1] == key then return not entry.parent or ns.db[entry.parent] == true end
    end
    return true
end
-- White title, wrapped body, and why it is grayed (another addon holds the bars, a toggle it needs is off, or one does it).
local OPTION_TIP = { when = TipBody, text = TipLabel, r = 1, g = 1, b = 1,
    lines = { { TipBody, nil, nil, nil, true }, { TipHeld, 1, 0.82, 0, true }, { TipHeldOff, HELD_OFF_RED[1], HELD_OFF_RED[2], HELD_OFF_RED[3], true },
        { TipNeeds, 1, 0.82, 0, true },
        { TipGrayWhen, 1, 0.82, 0, true }, { TipGrayIf, 1, 0.82, 0, true }, { TipOffBy, 1, 0.82, 0, true } } }
O.OPTION_TIP = OPTION_TIP

-- Not part of the classic look, so Toggle none leaves them (the minimap button leads back here), nor the radio picks.
-- A parent's picked boxes (its windows, its frames) go off with it: none is none.
local NOT_IN_NONE = { minimapButton = true, welcomeNote = true, foreverWelcome = true, barsTakenNote = true,
    questLevels = true, questColors = true, questColorsNote = true, questAutoTrack = true, mapPlayerCoords = true,
    mapCursorCoords = true, hideHelpTips = true }
function O.InNone(key)
    return not NOT_IN_NONE[key] and not ns.TOGGLE_RADIO[key]
end
-- A radio pick that is a classic piece: Toggle none picks the game's own choice instead.
O.NONE_PICKS = { "gameObjectiveTracker", "buffArrowShown" }

-- Our standalone dialog shell, hidden: strata nil is DIALOG; opts.toplevel. Welcome and Status share it.
-- Deliberately silver, not bronzed.
local TEXT_BOX = { bronze = false, bg = { 0, 0, 0, 0.7 }, border = { 0.6, 0.6, 0.6 } }

-- A scrolling text box from under how (a line of text) to the window's foot; its edit box is read-only while
-- frame.text is set (typed text reverted), open otherwise.
function O.TextBox(frame, how, width)
    local box = ns.NewFrame("Frame", nil, frame, "BackdropTemplate")
    ns.Backdrop(box, ns.BACKDROP.TIP14, TEXT_BOX)
    box:SetPoint("TOPLEFT", how, "BOTTOMLEFT", -4, -8)
    box:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -20, 52)
    local scroll = ns.NewFrame("ScrollFrame", nil, box)
    scroll:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -8, 8)
    scroll:EnableMouseWheel(true)
    local edit = ns.NewFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(GameFontHighlightSmall)
    edit:SetWidth(width)
    scroll:SetScrollChild(edit)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local most = math.max(0, edit:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.min(most, math.max(0, self:GetVerticalScroll() - delta * 28)))
    end)
    edit:SetScript("OnTextChanged", function(self, user)
        if user and frame.text then self:SetText(frame.text) self:HighlightText() end
    end)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
    return edit, scroll
end

function O.DialogWindow(name, y, strata, opts)
    local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    ns.Backdrop(frame, ns.BACKDROP.DIALOG)
    frame:SetFrameStrata(strata or "DIALOG")
    if opts and opts.toplevel then frame:SetToplevel(true) end
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, y or 0)
    ns.MakeDraggable(frame)
    frame:Hide()
    return frame
end

-- Lowercased once for the search: the name side (label, keywords, its section's title), the label alone, the tooltip.
local function Describe(row, key, label, tooltip)
    row.key, row.label, row.tooltip = key, label, tooltip
    row.keyLow, row.nameLow, row.tipLow = label:lower(), label:lower(), (tooltip or ""):lower()
    ns.AttachTip(row, OPTION_TIP)
end
O.Describe = Describe

-- A soft gold bar behind a matching row's label; the rest of its section is dimmed.
local matchBar = setmetatable({}, { __mode = "k" })
function O.ShowMatch(box, on)
    local bar = matchBar[box]
    if not bar and on then
        bar = box:CreateTexture(nil, "BACKGROUND")
        bar:SetColorTexture(1, 0.82, 0, 0.16)
        bar:SetPoint("TOPLEFT", box, "TOPLEFT", -2, -2)
        bar:SetPoint("BOTTOMRIGHT", box.text, "BOTTOMRIGHT", 4, -4)
        matchBar[box] = bar
    end
    if bar then bar:SetShown(on) end
end

local function Arrow(row, kind, x)
    local button = ns.NewFrame("Button", nil, row)
    button:SetSize(16, 16)
    button:SetPoint("LEFT", row, "LEFT", x, 0)
    ns.DressStates(button, BTN .. kind .. "Button-Up", BTN .. kind .. "Button-Down", BTN .. kind .. "Button-Disabled", ns.ART.PLUS_GLOW, RAW_ADD)
    return button
end

-- Number row (minus, value, plus, label) with the checkbox methods, so the list treats it alike.
local function Stepper(parent, key, label, tooltip, low, high, apply, get)
    local row = ns.NewFrame("Frame", nil, parent)
    row:SetSize(24, 24)
    row.minus = Arrow(row, "Minus", 4)
    row.value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.value:SetPoint("LEFT", row.minus, "RIGHT", 2, 0)
    row.value:SetWidth(20)
    row.value:SetJustifyH("CENTER")
    row.plus = Arrow(row, "Plus", 42)
    local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", row.plus, "RIGHT", 4, 1)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    text:SetText(label)
    row.text = text
    local function Value() return get and get() or tonumber(ns.db[key]) or low end
    function row:Sync()
        local value = Value()
        self.value:SetText(value)
        self.minus:SetEnabled(self.on ~= false and value > low)
        self.plus:SetEnabled(self.on ~= false and value < high)
    end
    function row:SetChecked() self:Sync() end
    function row:SetEnabled(on)
        self.on = on and true or false
        self:Sync()
    end
    local function Step(by)
        return function()
            apply(math.max(low, math.min(high, Value() + by)))
            row:Sync()
        end
    end
    row.minus:SetScript("OnClick", Step(-1))
    row.plus:SetScript("OnClick", Step(1))
    row:EnableMouse(true)
    -- Its page's Reset toggles puts it back through the same setter; EasyFind's inline slider steps through it too.
    row.reset = function() apply(ns.DB_DEFAULTS[key] or low) end
    if get then
        local reset = ns.NewFrame("Button", nil, row)
        reset:SetAllPoints(row.value)
        reset:SetScript("OnClick", function() if row.on ~= false then row.reset() row:Sync() end end)
    end
    row.step = { low = low, high = high, set = apply, get = get }
    Describe(row, key, label, tooltip)
    return row
end

-- A button for a mode that lasts while the options are open, not a saved setting; Done while on.
-- check: { key, label, tooltip, set } for a saved box beside it.
local function ButtonRow(parent, key, label, tooltip, press, isOn, check)
    local row = ns.NewFrame("Frame", nil, parent)
    row:SetSize(24, 24)
    local button = ns.PanelButton(row, label, check and 130 or 150)
    button:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.button, row.text = button, button:GetFontString()
    local box
    if check then
        box = ns.NewFrame("CheckButton", nil, row)
        box:SetSize(24, 24)
        box:SetPoint("LEFT", button, "RIGHT", 4, 0)
        ns.DressStates(box, C .. "Up", C .. "Down", nil, C .. "Highlight", OPTION_BOX)
        box.label, box.tooltip = check[2], check[3]
        box:SetMotionScriptsWhileDisabled(true)
        ns.AttachTip(box, OPTION_TIP)
        box:SetScript("OnClick", function(self) check[4](check[1], self:GetChecked() and true or false) end)
    end
    function row.SetChecked()
        local on = isOn()
        button:SetText(on and (DONE or "Done") or label)
        button:SetButtonState(on and "PUSHED" or "NORMAL", on)
        if box then box:SetChecked(ns.db[check[1]] ~= false) end
    end
    function row.SetEnabled(_, on)
        button:SetEnabled(on)
        if box then box:SetEnabled(on) end
    end
    button:SetScript("OnClick", function() press() row:SetChecked() end)
    Describe(row, key, label, tooltip)
    return row
end

-- ToggleChanged refreshes the window; a radio row only turns on. setting: a row standing for a toggle of another page.
local function BoxClick(self)
    local key = self.setting or self.key
    ns.db[key] = (self.radio or self:GetChecked()) and true or false
    ns.ToggleChanged(key)
end

local function Checkbox(parent, key, label, tooltip, radio)
    local box = ns.NewFrame("CheckButton", nil, parent)
    box:SetSize(24, 24)
    if radio then
        box.radio = true
        ns.DressStates(box, RADIO, nil, nil, RADIO, OPTION_RADIO)
    else
        ns.DressStates(box, C .. "Up", C .. "Down", nil, C .. "Highlight", OPTION_BOX)
    end
    local text = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", box, "RIGHT", 2, 1)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    text:SetText(label)
    box.text = text
    box.toggle = true
    -- Grayed boxes still show their tip, which says why.
    box:SetMotionScriptsWhileDisabled(true)
    Describe(box, key, label, tooltip)
    box:SetScript("OnClick", BoxClick)
    return box
end

local DROP_W = 112
local SWING_HANDS = { { "swingColorMain", L["OPTWIN_MAIN_HAND"] }, { "swingColorOff", L["OPTWIN_OFF_HAND"] }, { "swingColorRanged", L["OPTWIN_RANGED"] } }

-- Label, then the old drop down box; items(root) fills its menu.
local function DropShell(parent, label, items)
    local row = ns.NewFrame("Frame", nil, parent)
    row:SetSize(24, 24)
    local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", row, "LEFT", 4, 1)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    text:SetText(label)
    row.text = text
    local dropdown = ns.NewFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
    dropdown:SetWidth(DROP_W)
    dropdown:SetPoint("LEFT", text, "RIGHT", 4, -1)
    ns.SkinDropdown(dropdown)
    if items then ns.SetupMenu(dropdown, function(_, root) items(root) end) end
    row.dropdown = dropdown
    function row:SetChecked() self.dropdown:GenerateMenu() end
    function row:SetEnabled(on) self.dropdown:SetEnabled(on) end
    return row
end

local function PickToggle(key)
    ns.db[key] = true
    ns.ToggleChanged(key)
end

local function ToggleOn(key) return ns.db[key] == true end

local function ChoiceTip(tip, choice)
    GameTooltip_SetTitle(tip, choice.label)
    if choice.tip then GameTooltip_AddNormalLine(tip, choice.tip, true) end
    if choice.grayIf and choice.grayIf() then GameTooltip_AddNormalLine(tip, choice.grayTip, true) end
end

-- A drop group's rows, label and tooltip. A row's "Label: item" names the group and the item; the first entry's dropLabel
-- and dropTip name and describe a group of plain labels. An item with words of its own shows them as its tooltip.
local function DropGroup(field, group)
    local rows, words, keys, first = {}, {}, {}, nil
    for _, entry in ipairs(ns.TOGGLES) do
        if entry[field] == group and not (entry.hideIf and entry.hideIf()) then
            first = first or entry
            local item = entry[2]:match(":%s*(.+)$") or entry[2]
            rows[#rows + 1] = { key = entry[1], label = (item:gsub("^%l", string.upper)), tip = entry[3],
                grayIf = entry.pickGrayIf, grayTip = entry.pickGrayTip }
            words[#words + 1] = item .. " " .. (entry.search or "")
            keys[#keys + 1] = entry[1]
        end
    end
    local label = first and (first.dropLabel or first[2]:match("^(.-):")) or group
    local tip = first and (first.dropTip or first[3])
    for _, choice in ipairs(rows) do
        if choice.tip == tip then choice.tip = nil end
    end
    return rows, label, tip, table.concat(words, " "):lower(), keys
end

local function ItemTip(item, choice)
    if not ((choice.tip or choice.grayIf) and item and item.SetOnEnter) then return end
    item:SetOnEnter(function(button) MenuUtil.ShowTooltipEx(button, item:GetTooltipFrame(), ChoiceTip, choice) end)
end

-- A group whose drop down opens a panel of ours (panel(rows, pick, isOn) makes it) in place of the game's menu.
local function PanelDrop(row, rows, panel)
    local dropdown, list = row.dropdown, nil
    function row.SetChecked()
        for _, choice in ipairs(rows) do
            if ToggleOn(choice.key) then dropdown:OverrideText(choice.label) end
        end
    end
    dropdown:HookScript("OnMouseDown", function(self)
        if not self:IsEnabled() then return end
        if not list then
            list = panel(rows, PickToggle, ToggleOn)
            list:Follow(row)
        end
        list:Toggle(self)
    end)
    row.SetChecked()
end

-- A drop radio group as one row; keys: the toggles it holds (a page's Toggle none and Reset toggles reach them).
local function DropRow(parent, group, panel)
    local rows, label, tip, words, keys = DropGroup("radio", group)
    local row = DropShell(parent, label, not panel and function(root)
        for _, choice in ipairs(rows) do
            local item = root:CreateRadio(choice.label, ToggleOn, PickToggle, choice.key)
            -- A pick moot in this state (pickGrayIf) stays listed, grayed, its tip saying why.
            if choice.grayIf then item:SetEnabled(function() return not choice.grayIf() end) end
            ItemTip(item, choice)
        end
    end)
    if panel then PanelDrop(row, rows, panel) end
    Describe(row, group, label, tip)
    row.keyLow = row.keyLow .. " " .. words
    row.keys, row.choices = keys, rows
    return row
end

local function FlipToggle(key)
    ns.db[key] = ns.db[key] ~= true
    ns.ToggleChanged(key)
end

-- Past this many boxes a group opens our scrolling list with a search (UI/CheckList.lua) in place of the game's menu:
-- the game's scrolling menu stacked its rows at its top on a tick, and columns made a wall.
local DROP_LIST_ROWS = 17

-- The long group's row: the same drop down box, its count of ticks, our list under it.
local function CheckListRow(parent, rows, label)
    local row = DropShell(parent, label)
    local dropdown = row.dropdown
    local function Count()
        local on = 0
        for _, choice in ipairs(rows) do
            if ToggleOn(choice.key) then on = on + 1 end
        end
        dropdown:OverrideText(L["OPTWIN_N_OF_N"]:format(on, #rows))
    end
    local list
    dropdown:HookScript("OnMouseDown", function(self)
        if not self:IsEnabled() then return end
        if not list then
            list = ns.CheckList(rows, ToggleOn, function(key)
                FlipToggle(key)
                Count()
            end)
            list:Follow(row)
        end
        list:Toggle(self)
    end)
    row.SetChecked = Count
    Count()
    return row
end

-- Several toggles picked in one drop down, as checks (entries with checks = group).
local function DropCheckRow(parent, group)
    local rows, label, tip, words, keys = DropGroup("checks", group)
    if #rows > DROP_LIST_ROWS then
        local row = CheckListRow(parent, rows, label)
        Describe(row, group, label, tip)
        row.keyLow = row.keyLow .. " " .. words
        row.keys = keys
        return row
    end
    local row = DropShell(parent, label, function(root)
        for _, choice in ipairs(rows) do ItemTip(root:CreateCheckbox(choice.label, ToggleOn, FlipToggle, choice.key), choice) end
    end)
    Describe(row, group, label, tip)
    row.keyLow = row.keyLow .. " " .. words
    row.keys = keys
    return row
end

-- A setting holding one of a list's keys (choices: { key, label, tip }); apply(key, pick) saves and shows it.
-- preview(key) shows a choice while it is hovered, preview(nil) the setting again once the menu shuts.
local function ValueDropRow(parent, key, label, tooltip, choices, apply, preview)
    local row, shut
    local function Hover(choice)
        preview(choice)
        shut = shut or ns.Sched.Job({ name = "options.preview." .. key, every = 0.2, awake = false, fn = function()
            if row.dropdown:IsMenuOpen() then return end
            preview(nil)
            shut:Sleep()
        end })
        shut:Wake()
    end
    row = DropShell(parent, label, function(root)
        if choices.relabel then choices.relabel() end
        for _, choice in ipairs(choices) do
            local item = root:CreateRadio(choice.label, function(pick) return ns.db[key] == pick end,
                function(pick) apply(key, pick) end, choice.key)
            if (preview or choice.tip) and item and item.SetOnEnter then
                item:SetOnEnter(function(button)
                    if preview then Hover(choice.key) end
                    if choice.tip then MenuUtil.ShowTooltipEx(button, item:GetTooltipFrame(), ChoiceTip, choice) end
                end)
                if preview then item:SetOnLeave(function() preview(nil) end) end
            end
        end
    end)
    Describe(row, key, label, tooltip)
    row.choices, row.apply = choices, apply
    return row
end

-- A page's title over its rows in search results, in the old gold.
local function GroupHead(parent, title, width)
    local head = ns.NewFrame("Frame", nil, parent)
    head:SetSize(width, ROW)
    local text = head:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", 2, 4)
    text:SetText(title)
    head:Hide()
    return head
end

-- A sub-heading inside a page (an entry's sub): a gold label row over its run of rows, never a search match itself.
local function SubHead(parent, title)
    local row = ns.NewFrame("Frame", nil, parent)
    row:SetSize(24, 24)
    local text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("LEFT", row, "LEFT", 4, 1)
    text:SetText(title)
    row.text, row.font, row.sub = text, "GameFontNormal", true
    row.key, row.label, row.keyLow, row.tipLow = "sub:" .. title, title, "", ""
    function row.SetChecked() end
    function row.SetEnabled() end
    return row
end

-- One bar's pairings under it, each the same setting as its own row elsewhere: key, the setting it needs. The pieces'
-- own Show, Hide and Hide Bar Art are in their edit mode boxes, with the layout (the key ring with the bags too).
local ONE_BAR_PAIRS = { { "bagsTight", "hideBagsArt" } }

-- A box for a toggle laid in its own place too (also:key): the same setting; a search finds that row, not this one.
local function AlsoRow(child, key, colW, add, parent)
    for _, entry in ipairs(ns.TOGGLES) do
        if entry[1] == key and not entry.layout then
            local box = Checkbox(child, key, entry[2], entry[3])
            box.setting, box.key = key, "also:" .. key
            add(box, parent)
            box.keyLow, box.tipLow = "", ""
            box.text:SetWidth(colW - 30 - box.depth * INDENT)
            return box
        end
    end
end

-- Rows that are not toggles hang under their toggle; colW: a column's width, for the labels.
-- A setting holding a set of keys (db[key][item] = true, none: nil) ticked in our list, filled as it opens (fill gives
-- the rows); the drop down counts the ticks.
local function SetListRow(parent, key, label, tooltip, fill)
    local row = DropShell(parent, label)
    local function IsOn(item)
        local set = ns.db[key]
        return type(set) == "table" and set[item] == true
    end
    local function Count()
        local on, items = 0, fill()
        for _, item in ipairs(items) do
            if IsOn(item.key) then on = on + 1 end
        end
        row.dropdown:OverrideText(L["OPTWIN_N_OF_N"]:format(on, #items))
    end
    local function Flip(item)
        local set = type(ns.db[key]) == "table" and ns.db[key] or {}
        if set[item] then set[item] = nil else set[item] = true end
        ns.db[key] = next(set) ~= nil and set or nil
        ns.ToggleChanged(key)
        Count()
    end
    local function Fill(rows)
        wipe(rows)
        for _, item in ipairs(fill()) do rows[#rows + 1] = item end
    end
    local list
    row.dropdown:HookScript("OnMouseDown", function(self)
        if not self:IsEnabled() then return end
        if not list then
            list = ns.CheckList({}, IsOn, Flip, Fill)
            list:Follow(row)
        end
        list:Toggle(self)
    end)
    row.SetChecked = Count
    Describe(row, key, label, tooltip)
    return row
end

local function UnitFrameRows(Step, Drop)
    if not ns.SetUnitNameSize then return end
    Step("unitFrames", "unitNameSize", L["OPTWIN_NAME_SIZE"], L["OPTWIN_TEXT_SIZE_OF_THE_PLAYER"],
        ns.UNIT_NAME_MIN or 8, ns.UNIT_NAME_MAX or 16, ns.SetUnitNameSize, "font unit frame name text")
    local party = Step("unitFrames", "partyNameSize", L["OPTWIN_PARTY_NAME_SIZE"], L["OPTWIN_PARTY_NAME_SIZE_TIP"],
        ns.PARTY_NAME_MIN, ns.PARTY_NAME_MAX, ns.SetPartyNameSize, "font party member group name text", ns.PartyNameSize)
    party.needs = "unitFrameParty"
    Step("unitFrames", "partyValueSize", L["OPTWIN_PARTY_VALUE_SIZE"], L["OPTWIN_PARTY_VALUE_SIZE_TIP"],
        ns.PARTY_VALUE_MIN, ns.PARTY_VALUE_MAX, ns.SetPartyValueSize, "font party pet health mana power numbers", ns.PartyValueSize)
    Drop("unitFrames", "unitBarTexture", L["OPTWIN_BAR_TEXTURE"], L["OPTWIN_BAR_TEXTURE_TIP"], ns.UNIT_BAR_TEXTURES,
        ns.SetUnitBarTexture, "health mana bar texture fill style solid flat raid statusbar")
end

local function Extras(entry, child, colW, add)
    local function Step(parent, key, label, tip, low, high, apply, words, get)
        local row = Stepper(child, key, label, tip, low, high, apply, get)
        row.text:SetWidth(colW - 70 - INDENT)
        if words then row.keyLow = row.keyLow .. " " .. words end
        add(row, parent)
        return row
    end
    local function Drop(parent, key, label, tip, choices, apply, words, depth, preview)
        local row = ValueDropRow(child, key, label, tip, choices, apply, preview)
        row.text:SetWidth(colW - 14 - DROP_W - (depth or 1) * INDENT)
        row.keyLow = row.keyLow .. " " .. words
        add(row, parent)
    end
    local key = entry[1]
    if key == "oneBag" then
        local columns = Step("oneBag", "oneBagColumns", L["OPTWIN_COLUMNS"], L["OPTWIN_HOW_MANY_SLOTS_ACROSS_THE"],
            ns.ONE_BAG_COLUMNS_MIN or 4, ns.ONE_BAG_COLUMNS_MAX or 16,
            function(value) if ns.SetOneBagColumns then ns.SetOneBagColumns(value) end end)
        columns.needs = "bags"
    elseif key == "hideKeyText" then
        Step("buttons", "keyTextSize", L["OPTWIN_KEY_TEXT_SIZE"], L["OPTWIN_HOW_BIG_THE_KEY_NAMES"],
            ns.KEY_TEXT_MIN or 8, ns.KEY_TEXT_MAX or 20,
            function(value) if ns.SetKeyTextSize then ns.SetKeyTextSize(value) end end, "keybind font hotkey")
    elseif key == "padGroupsCustom" and ns.PadPlace then
        -- Each trigger's bar and first button, after the Trigger groups pick.
        local bars, starts = {}, {}
        for n = 1, 5 do bars[n] = { key = n, label = L["PAD_BAR_N"]:format(n) } end
        for n, start in ipairs({ 1, 5, 9 }) do starts[n] = { key = start, label = L["PAD_BUTTON_N"]:format(start) } end
        for _, trigger in ipairs({ "None", "LT", "RT", "Both" }) do
            local name = L["PAD_TRIGGER_" .. trigger]
            Drop("padClassic", "padBar" .. trigger, L["OPT_padBar"]:format(name), L["OPT_padPlace_TIP"], bars, ns.PadPlace,
                "gamepad trigger bar group custom")
            Drop("padClassic", "padStart" .. trigger, L["OPT_padStart"]:format(name), L["OPT_padPlace_TIP"], starts,
                ns.PadPlace, "gamepad trigger first button custom")
        end
    elseif key == "padCursorMenu" and ns.PadPick then
        -- The buttons for autorun and chat, after the cursor's clicks.
        local runs = { { key = "", label = L["PAD_KEY_NONE"] } }
        for _, pad in ipairs({ "PADBACK", "PADFORWARD", "PADLSTICK", "PADRSTICK" }) do runs[#runs + 1] = { key = pad } end
        -- Read as each list is drawn: the icons are the connected controller's.
        function runs.relabel()
            for i = 2, #runs do runs[i].label = ns.PadGlyph(runs[i].key) end
        end
        runs.relabel()
        Drop("padClassic", "padAutorunKey", L["OPT_padAutorun"], L["OPT_padAutorun_TIP"], runs, ns.PadPick, "autorun run walk")
        Drop("padClassic", "padChatKey", L["OPT_padChat"], L["OPT_padChat_TIP"], runs, ns.PadPick, "chat open type talk")
    elseif key == "hoverAddonBag" then
        -- Under Collect addon buttons, after its Show row: the buttons left on the ring.
        local row = SetListRow(child, "minimapCollectorKeep", L["OPT_minimapCollectorKeep"], L["OPT_minimapCollectorKeep_TIP"],
            function() return ns.AddonBagButtons and ns.AddonBagButtons() or {} end)
        row.text:SetWidth(colW - 14 - DROP_W - INDENT)
        row.keyLow = row.keyLow .. " exset exclude keep ring bag some"
        add(row, "minimapCollector")
    elseif key == "themeDark" then
        add(O.DarknessRow(child, colW - 2 * INDENT - 14), "themeDark")
        -- Broad mode's panes take their own shade under any theme.
        if ns.PACKAGE and ns.PACKAGE.broad then
            local head, shade = O.PaneRow(child, colW - 2 * INDENT - 14)
            head.text:SetWidth(colW - 30)
            add(head, "bronzeTheme")
            add(shade, head.key)
        end
    -- One bar's last row: the pieces that go well with it, after it.
    elseif key == "modernPageArrows" then
        add(SubHead(child, L["SUB_ONE_BAR_PAIRS"]), "oneBar")
        for _, pair in ipairs(ONE_BAR_PAIRS) do
            local box = AlsoRow(child, pair[1], colW, add, "oneBar")
            if box then box.needs = pair[2] end
        end
    -- The Other page's last row: the camera block after it.
    elseif key == "leaveGameWindows" then
        add(SubHead(child, L["SUB_CAMERA"]))
        local head, camera = O.CameraRow(child, colW - 2 * INDENT - 14)
        head.text:SetWidth(colW - 30)
        add(head)
        add(camera, head.key)
    elseif key == "themeCustom" then
        local color = O.ColorRow(child, "themeColor", L["OPTWIN_COLOUR"], L["OPTWIN_THE_CUSTOM_THEME_S_COLOUR"])
        color.text:SetWidth(colW - 40 - INDENT)
        color.keyLow = color.keyLow .. " rgb hex color theme"
        add(color, "themeCustom")
    elseif key == "damageMeter" and ns.METER_BACKGROUNDS then
        Drop("damageMeter", "meterBackground", L["OPTWIN_BACKGROUND"], L["OPTWIN_THE_METER_S_BACK_THE"],
            ns.METER_BACKGROUNDS, ns.SetMeterBackground, "talent tree damage meter", nil, ns.PreviewMeterBackground)
        Step("damageMeter", "meterHeader", L["OPTWIN_HEADER_HEIGHT"], L["OPTWIN_EXTRA_HEIGHT_OVER_THE_METER"],
            ns.METER_HEADER_MIN or 0, ns.METER_HEADER_MAX or 16, ns.SetMeterHeader, "damage meter title")
        local pan = ButtonRow(child, "meterPanArt", L["OPT_meterPanArt"], L["OPT_meterPanArt_TIP"],
            function() ns.SetMeterPanning(not ns.MeterPanning()) end, ns.MeterPanning,
            { "meterPanPreview", L["OPT_meterPanPreview"], L["OPT_meterPanPreview_TIP"], ns.SetMeterBackground })
        pan.keyLow = pan.keyLow .. " drag align background art whole preview"
        add(pan, "damageMeter")
    elseif key == "thickHealthMana" and ns.ENEMY_HEALTH_COLORS and ns.SetEnemyHealthColor then
        Drop("thickHealth", "thickEnemyColor", L["OPTWIN_ENEMY_HEALTH"], L["OPTWIN_THE_COLOUR_OF_AN_ENEMY"],
            ns.ENEMY_HEALTH_COLORS, ns.SetEnemyHealthColor, "colour color hostile red neutral yellow reaction aggro", 2)
    elseif key == "unitFrames" then
        UnitFrameRows(Step, Drop)
    elseif key == "resourceDisplay" and ns.SetPrdGap then
        Step("resourceDisplay", "prdGap", L["OPTWIN_BAR_GAP"], L["OPTWIN_SPACE_BETWEEN_THE_HEALTH_AND"],
            ns.PRD_GAP_MIN or 0, ns.PRD_GAP_MAX or 20, ns.SetPrdGap, "personal resource padding spacing")
    elseif key == "swingTimers" and ns.SWING_COLORS then
        for _, hand in ipairs(SWING_HANDS) do
            Drop("swingTimers", hand[1], hand[2], L["OPTWIN_THE_SWING_BAR_S_COLOUR"], ns.SWING_COLORS,
                ns.SetSwingLook, "swing colour color")
        end
        Step("swingTimers", "swingBorder", L["OPTWIN_BORDER_THICKNESS"], L["OPTWIN_HOW_THICK_THE_SWING_BARS"],
            ns.SWING_BORDER_MIN or -1, ns.SWING_BORDER_MAX or 5, ns.SetSwingBorder, "swing")
    elseif key == "classColorPlates" and ns.SetPlateNameSize then
        Step("namePlates", "plateNameSize", L["OPTWIN_NAME_TEXT_SIZE"], L["OPTWIN_POINTS_BIGGER_OR_SMALLER_THAN"],
            ns.PLATE_NAME_MIN or -6, ns.PLATE_NAME_MAX or 6, ns.SetPlateNameSize, "font")
    elseif key == "questMapPane" and ns.SetQuestListFontSize then
        Step("questMapPane", "questListFontSize", L["OPT_questListFontSize"], L["OPT_questListFontSize_TIP"],
            ns.QUEST_FONT_MIN or -3, ns.QUEST_FONT_MAX or 8, ns.SetQuestListFontSize, "font text size quest list map")
        Step("questMapPane", "questTextFontSize", L["OPT_questTextFontSize"], L["OPT_questTextFontSize_TIP"],
            ns.QUEST_FONT_MIN or -3, ns.QUEST_FONT_MAX or 8, ns.SetQuestTextFontSize, "font text size quest description rewards map")
    end
end

-- A window's box on All windows. jump: the window's own page, which holds its box too; then the row is that same setting,
-- left to the page's row in a search, with an arrow to the page.
local JUMP = 20
local JUMP_LOOK = { add = true }
local function WindowRow(child, entry, jump, colW)
    local box = Checkbox(child, entry[1], entry[2], entry[3])
    box.needs, box.hideIf = entry.needs or entry.parent, entry.hideIf
    if entry.search then box.keyLow = box.keyLow .. " " .. entry.search:lower() end
    if not jump then
        box.text:SetWidth(colW - 30)
        return box
    end
    box.setting, box.key = entry[1], "also:" .. entry[1]
    local room = colW - 30 - JUMP
    box.text:SetWidth(room)
    local arrow = ns.NewFrame("Button", nil, box)
    arrow:SetSize(JUMP, JUMP)
    arrow:SetPoint("LEFT", box.text, "LEFT", math.min(math.ceil(box.text:GetStringWidth() or 0), room) + 2, 0)
    ns.DressStates(arrow, "sbNextUp", "sbNextDown", "sbNextDisabled", "highlight", JUMP_LOOK)
    arrow.label, arrow.tooltip = jump, L["OPTWIN_OPEN_PAGE"]:format(jump)
    ns.AttachTip(arrow, OPTION_TIP)
    arrow:SetScript("OnClick", function() if O.ShowPage then O.ShowPage(jump) end end)
    return box
end

local function ByLabel(a, b) return a[2] < b[2] end

-- The options window's build (O.building, Options/OptionsWindow.lua) pauses here; any other run goes straight on.
function O.BuildPause()
    if O.building and coroutine.running() == O.building then coroutine.yield() end
end

-- Every row of ns.TOGGLES on child, in list order. Returns the rows and their tree: rows[i], kids[key] (rows under that
-- key), parentOf[key], heads[page] (a page's title row for search results).
function O.BuildRows(child, colW)
    local rows, kids, parentOf, depthOf, heads = {}, {}, {}, {}, {}
    local page, dropped, pageOf, entryOf, laid = nil, {}, {}, {}, {}
    for _, entry in ipairs(ns.TOGGLES) do
        page = entry.group or page
        pageOf[entry[1]], entryOf[entry[1]] = page, entry
    end
    -- A windows page's own windows get their rows in its list, not where the table lists them; a listed window's own
    -- options (under[its key]) follow its row there.
    local under = {}
    for _, entry in ipairs(ns.TOGGLES) do
        for _, key in ipairs(entry.windows or EMPTY) do
            if pageOf[key] == pageOf[entry[1]] then laid[key] = true end
        end
    end
    for _, entry in ipairs(ns.TOGGLES) do
        if entry.parent and laid[entry.parent] and not entry.drop then
            under[entry.parent] = under[entry.parent] or {}
            table.insert(under[entry.parent], entry)
        end
    end
    for _, list in pairs(under) do
        for _, entry in ipairs(list) do laid[entry[1]] = true end
    end
    page = nil
    local function Add(row, parent)
        row.parent, row.page = parent, page
        row.depth = parent and ((depthOf[parent] or 0) + 1) or 0
        if page then row.keyLow = row.keyLow .. " " .. page:lower() end
        parentOf[row.key], depthOf[row.key] = parent, row.depth
        rows[#rows + 1] = row
        if parent then
            kids[parent] = kids[parent] or {}
            table.insert(kids[parent], row)
        end
    end
    local function Head(title, parent)
        local head = SubHead(child, title)
        Add(head, parent)
        head.keyLow, head.tipLow = "", ""
    end
    local function Box(entry)
        local box = Checkbox(child, entry[1], entry[2], entry[3], entry.radio)
        box.needs, box.offBy, box.grayWhen, box.parentOff = entry.needs, entry.offBy, entry.grayWhen, entry.parentOff
        box.grayIf, box.grayTip, box.hideIf = entry.grayIf, entry.grayTip, entry.hideIf
        if entry.search then box.keyLow = box.keyLow .. " " .. entry.search:lower() end
        Add(box, entry.parent)
        box.text:SetWidth(colW - 30 - box.depth * INDENT)
    end
    for _, entry in ipairs(ns.TOGGLES) do
        O.BuildPause()
        if entry.group then
            page = entry.group
            heads[page] = heads[page] or GroupHead(child, page, colW - 8)
        end
        -- An option of its piece's edit mode box (layout) has no row: it goes with the layout, this page with the profile.
        if not laid[entry[1]] and not entry.layout then
            if entry.sub then Head(entry.sub, entry.parent) end
            local dropGroup = entry.checks or entry.radio
            if entry.drop and not dropped[dropGroup] and not (entry.hideIf and entry.hideIf()) then
                dropped[dropGroup] = true
                local row = entry.checks and DropCheckRow(child, dropGroup) or DropRow(child, dropGroup, entry.dropPanel)
                row.needs, row.grayWhen, row.grayIf, row.grayTip = entry.needs, entry.grayWhen, entry.grayIf, entry.grayTip
                Add(row, entry.parent)
                row.text:SetWidth(colW - 14 - DROP_W - row.depth * INDENT)
            elseif not entry.drop then
                Box(entry)
            end
            Extras(entry, child, colW, Add)
        end
        if entry.windows then
            local list = {}
            for _, key in ipairs(entry.windows) do
                if entryOf[key] then list[#list + 1] = entryOf[key] end
            end
            table.sort(list, ByLabel)
            for _, window in ipairs(list) do
                local own = pageOf[window[1]]
                local box = WindowRow(child, window, own ~= page and own or nil, colW)
                Add(box)
                if box.setting then box.keyLow, box.tipLow = "", "" end
                for _, kid in ipairs(under[window[1]] or EMPTY) do Box(kid) end
            end
        end
    end
    return { rows = rows, kids = kids, parentOf = parentOf, heads = heads }
end
