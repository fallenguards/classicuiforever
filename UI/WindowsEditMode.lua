local _, ns = ...
local L = ns.L

-- ClassicUI Forever Windows: our edit mode window around the window placeholders (UI/WindowHandles.lua), and its toggle
-- on the client's HUD Edit Mode window.

local W = ns.windowEdit
local WINDOWS, Clean, ValidFlag, Places, Scales, Freed = W.WINDOWS, W.Clean, W.ValidFlag, W.Places, W.Scales, W.Freed
local Set, DialogKeys = W.Set, W.DialogKeys
local Ratio, PlaceAll, LayHandle, Refresh = W.Ratio, W.PlaceAll, W.LayHandle, W.Refresh

-- A piece moved by its own layout (a gryphon as the band changes length): its box follows while shown.
function ns.LayWindowHandle(key)
    if not W.HandleShown(key) then return end
    for _, entry in ipairs(WINDOWS) do
        if entry.key == key then LayHandle(entry) end
    end
end
local ShowHandle, Return = W.ShowHandle, W.Return
local Plain = ns.Safe

-- Shaped like the client's HUD Edit Mode (510 wide, 225 x 32 check rows in two columns, Revert All Changes and Save).
-- The client's is shut by its own close button and opened by /editmode, both pressed by secure pads in its name: from
-- our code they would taint its layouts.
local MODE_W, MODE_PAD, ROW_W, ROW_H = 510, 20, 225, 32
local MODE_TOP = 110
local SECTION_GAP = 40
-- The list (headings and rows) scrolls past nine rows' height, from just over its first heading.
local LIST_TOP, LIST_MAX_H, BAR_ROOM = MODE_TOP - 32, 9 * ROW_H + 12, 40
local FOOT_W, FOOT_H, FOOT_X, FOOT_Y, FOOT_GAP = 220, 28, 15, 16, 14
-- The toggle's top right from the client's window's, beside its layout dropdown; Back from our window's top left.
local TOGGLE_X, TOGGLE_Y, TOGGLE_H = -20, -50, 26
local BACK_X, BACK_Y, BACK_W, BACK_H, ARROW = 14, -12, 44, 24, 16
local EDIT_MODE_SLASH = SLASH_EDITMODE1 or "/editmode"
local MODE_TITLE = L["UI_CLASSICUI_FOREVER_WINDOWS"]
local MODE_HELP = L["UI_CHECK_THE_WINDOWS_TO_MOVE"]
local UNSAVED = "FCUI_WINDOWS_UNSAVED"
local mode, modeToggle
-- The toggle pressed edit mode's close: our mode opens once it is shut (its unsaved changes prompt may hold it).
local closing = false
-- Where the client's window stood (UIParent units, top centre), for ours to open there.
local spotX, spotY
-- Places, sizes and unlocks as the mode opened or last saved; any other way out goes back to them, as edit mode does.
local saved

local function Picked() return Clean("editWindowsShown", ValidFlag) end

-- Windows sharing a place and size (the spellbook's pages, the NPC's windows): one row and box, named as a list.
local Leader, Worn = W.Leader, W.Worn
-- Sharing its leader's place and size now: no row or box of its own.
local function Folded(entry)
    return entry.followSize == true and Leader(entry) ~= entry
end
-- Whether any window can share this one's place and size (its row takes the mode window's whole width).
local function Leads(entry)
    for _, other in ipairs(WINDOWS) do
        if other.follows == entry.key and other.followSize then return true end
    end
    return false
end
-- Its name in edit mode: its own, then every window ours that shares its place and size now.
local names = {}
local function Label(entry)
    wipe(names)
    names[1] = entry.label
    for _, other in ipairs(WINDOWS) do
        if other ~= entry and Folded(other) and Leader(other) == entry and Worn(other) then names[#names + 1] = other.label end
    end
    return table.concat(names, L["UI_NAMES_JOIN"])
end
W.Folded, W.Leads, W.Label = Folded, Leads, Label

local function ShowPicked(on)
    local picked = Picked()
    for _, entry in ipairs(WINDOWS) do
        if not entry.gameEdit then ShowHandle(entry, on and picked[entry.key] == true and not Folded(entry)) end
    end
    if not on then W.HideDialog() end
end

local function EachKey(fn)
    for _, entry in ipairs(WINDOWS) do fn(entry, entry.key) end
end

local function Snapshot()
    local snap = { pos = {}, scale = {}, free = {}, map = ns.db.mapUnlocked == true }
    for key, pos in pairs(Places()) do snap.pos[key] = { pos[1], pos[2] } end
    for key, scale in pairs(Scales()) do snap.scale[key] = scale end
    for key in pairs(Freed()) do snap.free[key] = true end
    snap.ring = {}
    for _, entry in ipairs(WINDOWS) do
        if entry.ringKey then snap.ring[entry.key] = ns.db[entry.ringKey] or false end
    end
    -- As saved: Revert writes it back as it was (a nil Snap to minimap is on).
    snap.set = {}
    for _, key in ipairs(DialogKeys()) do snap.set[key] = ns.db[key] end
    return snap
end

local function SamePlace(a, b)
    if not (a and b) then return a == b end
    return math.abs(a[1] - b[1]) < 0.5 and math.abs(a[2] - b[2]) < 0.5
end

-- Against snap, else ours as last saved.
local function Dirty(snap)
    snap = snap or saved
    if not snap then return false end
    if (ns.db.mapUnlocked == true) ~= snap.map then return true end
    for _, key in ipairs(DialogKeys()) do
        if (ns.db[key] or false) ~= (snap.set[key] or false) then return true end
    end
    for _, entry in ipairs(WINDOWS) do
        if entry.ringKey and (ns.db[entry.ringKey] or false) ~= snap.ring[entry.key] then return true end
    end
    local places, scales, freed = Places(), Scales(), Freed()
    local dirty = false
    EachKey(function(_, key)
        if dirty then return end
        dirty = not SamePlace(places[key], snap.pos[key])
            or math.abs((scales[key] or 1) - (snap.scale[key] or 1)) > 0.001
            or (freed[key] == true) ~= (snap.free[key] == true)
    end)
    return dirty
end

-- Back to the snapshot; apply = false (logout) writes the saved tables only.
local function Restore(snap, apply)
    local places, scales, freed = Places(), Scales(), Freed()
    for _, entry in ipairs(WINDOWS) do
        if entry.ringKey then
            Set(entry.ringKey, snap.ring[entry.key] or nil)
            if apply then Return(entry) end
        end
    end
    EachKey(function(entry, key)
        local frame = ns.WindowFrame(entry)
        local placed = places[key] ~= nil
        local pos = snap.pos[key]
        places[key] = pos and { pos[1], pos[2] } or nil
        scales[key] = snap.scale[key]
        freed[key] = snap.free[key]
        if apply and frame and placed and not places[key] then Return(entry) end
    end)
    if (ns.db.mapUnlocked == true) ~= snap.map then
        Set("mapUnlocked", snap.map)
        if apply then ns.ToggleChanged("mapUnlocked") end
    end
    local changed = {}
    for _, key in ipairs(DialogKeys()) do
        if (ns.db[key] or false) ~= (snap.set[key] or false) then
            Set(key, snap.set[key])
            changed[#changed + 1] = key
        end
    end
    if apply and #changed > 0 then ns.TogglesChanged(changed) end
    if not apply then return end
    PlaceAll()
    for _, entry in ipairs(WINDOWS) do LayHandle(entry) end
    Refresh()
end

local function Save() saved = Snapshot() end
local function RevertAll() if saved then Restore(saved, true) end end

-- gameEdit pieces (the gryphons) move in the game's own edit mode, and are kept as its own pieces are: per layout
-- (UI/WindowLayouts.lua), written by its Save, put back by Revert All, dropped when the mode shuts with them unsaved.
local gameSaved

-- A classic layout reset settles both snapshots: else the mode left open put the old places back at logout.
function ns.SettleWindowEdits()
    if saved then saved = Snapshot() end
    if gameSaved then gameSaved = Snapshot() end
end

-- A layout's record just worn (another layout picked): that is the saved state now.
function W.GameSettled()
    if gameSaved then gameSaved = Snapshot() end
end

-- Each while its piece stands: the gryphons with the classic bar on, another by its own gameIf (the quest watch).
local function GameBoxes(on)
    local bar = ns.ClassicBarActive ~= nil and ns.ClassicBarActive()
    for _, entry in ipairs(WINDOWS) do
        if entry.gameEdit then
            local stands = entry.gameIf and entry.gameIf() or (not entry.gameIf and bar)
            ShowHandle(entry, on and stands and true or false)
        end
    end
end

-- A global piece (one place for every layout) is saved as it stands whatever the layout: a preset, which keeps no
-- layout's places, keeps it too.
local function KeepGlobal(snap)
    local places, scales = Places(), Scales()
    for _, entry in ipairs(WINDOWS) do
        if entry.gameEdit and entry.global then
            local pos = places[entry.key]
            snap.pos[entry.key] = pos and { pos[1], pos[2] } or nil
            snap.scale[entry.key] = scales[entry.key]
        end
    end
    return snap
end

local function GameFootClick(revert)
    if not gameSaved then return end
    if revert then
        if Dirty(gameSaved) then Restore(gameSaved, true) end
    elseif not W.SaveLayoutSpots() then
        -- A preset: the game asks for a new layout's name, and the change stays unsaved until one is made.
        KeepGlobal(gameSaved)
        return
    end
    gameSaved = Snapshot()
end

local function SyncGameFoot()
    if gameSaved and Dirty(gameSaved) then ns.LightEditFoot("windowsHooked", GameFootClick) end
end

-- The game's own prompt (it has changes of its own too): Save and Exit shuts the mode inside its click, so ours are
-- written before it; on a preset they wait for the new layout.
local function SaveBeforeExit()
    if not (gameSaved and Dirty(gameSaved)) then return end
    if W.SaveLayoutSpots() then gameSaved = Snapshot() else KeepGlobal(gameSaved) end
end

local function HookExitPrompt()
    local prompt = _G["EditModeUnsavedChangesDialog"]
    local button = prompt and prompt.SaveAndProceedButton
    if button and ns.Once(button, "windowsHooked") then button:HookScript("PreClick", SaveBeforeExit) end
end

-- data: "close" when the close button asked; Back stays up (the choice made, it goes back on the next press).
-- The client's own exit prompt, in its words and order: Save and Exit, Exit (drops the changes), Cancel.
ns.Popup(UNSAVED, {
    text = _G.HUD_EDIT_MODE_UNSAVED_CHANGES_EXIT_DIALOG_TITLE
        or L["UI_IF_YOU_EXIT_NOW_YOU"],
    button1 = _G.HUD_EDIT_MODE_SAVE_AND_EXIT or "Save and Exit",
    button2 = _G.HUD_EDIT_MODE_EXIT or "Exit",
    button3 = CANCEL,
    OnAccept = function(_, data)
        Save()
        if data == "close" and mode then mode:Hide() end
    end,
    OnCancel = function(_, data, reason)
        if reason ~= "clicked" then return end
        RevertAll()
        if data == "close" and mode then mode:Hide() end
    end,
    OnAlt = function() end,
    -- Escape is Cancel, as on the client's.
    OnEscape = function() end,
})

local function TryClose()
    if Dirty() then
        StaticPopup_Show(UNSAVED, nil, nil, "close")
    else
        mode:Hide()
    end
end

local TOGGLE_TIP = { text = MODE_TITLE, r = 1, g = 1, b = 1, lines = { {
    L["UI_SWITCH_TO_MOVING_THE_CLASSICUI"], nil, nil, nil, true } } }
local BACK_TIP = { text = L["UI_BACK_TO_REGULAR_EDIT_MODE"], r = 1, g = 1, b = 1, lines = { {
    L["UI_THE_HUD_EDIT_MODE_SAVE"], nil, nil, nil, true } } }

-- On the client's window: the check and its label under one button, which its pad covers whole.
local function Toggle()
    local hit = CreateFrame("Button", nil, UIParent)
    hit:SetHeight(TOGGLE_H)
    local check = ns.NewFrame("CheckButton", nil, hit, "UICheckButtonTemplate")
    check:SetSize(TOGGLE_H, TOGGLE_H)
    check:SetPoint("LEFT", hit, "LEFT", 0, 0)
    check:EnableMouse(false)
    ns.EditModeCheck(check)
    local label = check:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    label:SetPoint("LEFT", check, "RIGHT", 2, 0)
    label:SetText(MODE_TITLE)
    hit:SetWidth(TOGGLE_H + 4 + math.ceil(label:GetStringWidth()))
    ns.AttachTip(hit, TOGGLE_TIP)
    hit:HookScript("OnEnter", function() check:LockHighlight() end)
    hit:HookScript("OnLeave", function() check:UnlockHighlight() end)
    -- Reached only without its pad (a fight, or a moment after a drag): edit mode never shuts from our code.
    hit:SetScript("OnClick", function() if InCombatLockdown() then ns.SayNotInCombat() end end)
    return hit
end

local function PromptUp()
    local prompt = _G["EditModeUnsavedChangesDialog"]
    return prompt ~= nil and prompt:IsShown()
end

-- Each frame while edit mode shows: the toggle on the client's window by measure (a frame hung on it would lose the
-- window its anchor on a drag), and a press the prompt cancelled forgotten.
local function Follow()
    local mgr = EditModeManagerFrame
    if closing and ns.EditMode.Live() and not PromptUp() then closing = false end
    local k = mgr and Ratio(mgr)
    local left, right, top = mgr and Plain(mgr:GetLeft()), mgr and Plain(mgr:GetRight()), mgr and Plain(mgr:GetTop())
    if not (k and left and right and top) then return end
    spotX, spotY = (left + right) / 2 * k, top * k
    local x, y = right * k + TOGGLE_X, top * k + TOGGLE_Y
    if not ns.IsAt(modeToggle, "TOPRIGHT", UIParent, "BOTTOMLEFT", x, y) then
        ns.SetPointOnce(modeToggle, "TOPRIGHT", UIParent, "BOTTOMLEFT", x, y)
    end
    ns.SetLevelIf(modeToggle, mgr:GetFrameLevel() + 20)
end

local function PressedClose() closing = true end

local function ModeToggle()
    if modeToggle then return modeToggle end
    modeToggle = Toggle()
    -- A layer over edit mode's own: its tutorial's box (DIALOG, level 9000) lies over this corner and took the clicks.
    modeToggle:SetFrameStrata("FULLSCREEN_DIALOG")
    modeToggle:Hide()
    ns.Sched.Attach(modeToggle, { name = "windows.follow", every = 0, fn = Follow })
    ns.Sched.Attach(modeToggle, { name = "windows.gameDirty", every = 0.2, fn = SyncGameFoot })
    local close = EditModeManagerFrame and EditModeManagerFrame.CloseButton
    if close then ns.MapPad(modeToggle, "FULLSCREEN_DIALOG", PressedClose, close, nil, true) end
    return modeToggle
end

local function SyncToggle()
    local mgr = EditModeManagerFrame
    if mgr and ns.db and mgr:IsVisible() and ns.EditMode.Live() then
        local toggle = ModeToggle()
        Follow()
        if not toggle:IsShown() then toggle:Show() end
    elseif modeToggle and modeToggle:IsShown() then
        modeToggle:Hide()
    end
end

-- Rows two to a line; a window others share takes a whole line after them, its list of names wrapped inside it.
-- Returns each entry's column and line, and the lines used.
local function Slots(entries)
    local slots = {}
    for _, entry in ipairs(entries) do
        if not Leads(entry) then
            slots[entry] = { #slots % 2, math.floor(#slots / 2) }
            slots[#slots + 1] = entry
        end
    end
    local line = math.ceil(#slots / 2)
    for _, entry in ipairs(entries) do
        if Leads(entry) then
            slots[entry] = { 0, line, true }
            line = line + 1
        end
    end
    return slots, line
end

-- Why another addon has a window, or nil while it is ours: its box never comes here (#336 offered the row and said
-- nothing).
local function HeldBy(entry)
    if not ns.MoverHolds(ns.WindowFrame(entry), entry.name) then return nil end
    return ns.MoverTook(entry.name) and L["UI_WINDOW_HELD_MOVER"] or L["UI_WINDOW_HELD_LEFT"]
end

-- A row's tip: why it is grayed while held, else the entry's own tip.
local function RowTip(entry)
    local base = entry.tipSpec
    local baseLine = base and base.lines and base.lines[1] and base.lines[1][1]
    return { r = 1, g = 1, b = 1,
        text = function(self)
            if HeldBy(self.entry) then return Label(self.entry) end
            return base and base.text or nil
        end,
        lines = { { function(self) return HeldBy(self.entry) or baseLine end, nil, nil, nil, true } } }
end

-- Grayed and unticked while another addon holds its window.
local function SyncHeld(check, picked)
    local held = HeldBy(check.entry) ~= nil
    check:SetEnabled(not held)
    check:SetChecked(not held and picked[check.entry.key] == true)
    local shade = held and 0.5 or 1
    check.label:SetTextColor(shade, shade, shade)
end

-- top: in the window's units; the row hangs in the list's scrolling content.
local function ModeCheck(list, entry, slot, top)
    local col, row, wide = slot[1], slot[2], slot[3]
    local width = wide and 2 * ROW_W or ROW_W
    local check = ns.NewFrame("CheckButton", nil, list, "UICheckButtonTemplate")
    check:SetSize(ROW_H, ROW_H)
    check:SetPoint("TOPLEFT", list, "TOPLEFT", MODE_PAD + col * ROW_W, -(top - LIST_TOP + row * ROW_H))
    check:SetHitRectInsets(0, -(width - ROW_H), 0, 0)
    ns.EditModeCheck(check)
    local label = check:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
    label:SetPoint("LEFT", check, "RIGHT", 5, 0)
    if wide then
        label:SetWidth(width - ROW_H - 5)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(true)
    end
    label:SetText(Label(entry))
    check.label = label
    ns.AttachTip(check, RowTip(entry))
    check.entry = entry
    check:SetScript("OnClick", function(self)
        local on = self:GetChecked() and true or false
        Picked()[self.entry.key] = on or nil
        ShowHandle(self.entry, on)
    end)
    return check
end

local function FootButton(text, point, x, onClick)
    local button = ns.NewFrame("Button", nil, mode, "UIPanelButtonTemplate")
    button:SetSize(FOOT_W, FOOT_H)
    button:SetPoint(point, mode, point, x, FOOT_Y)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    ns.EditModeRed(button)
    return button
end

-- Back runs /editmode through its pad; with changes unsaved the pad stands down and Back asks first.
local function BackMacro()
    if Dirty() then return nil end
    return EDIT_MODE_SLASH
end

local function BackClick()
    if InCombatLockdown() then
        ns.SayNotInCombat()
    elseif Dirty() then
        StaticPopup_Show(UNSAVED, nil, nil, "back")
    end
end

local function NoOp() end

local function SyncFoot()
    local dirty = Dirty()
    mode.save:SetEnabled(dirty)
    mode.revert:SetEnabled(dirty)
end

local function Mode()
    if mode then return mode end
    -- The windows first, then each piece section (the minimap's) under its own heading; gameEdit pieces have no row.
    local windows, sections, byTitle = {}, {}, {}
    for _, entry in ipairs(WINDOWS) do
        -- A window sharing its leader's place and size is named in the leader's row.
        local title, listed = entry.section, not entry.gameEdit and not Folded(entry)
        if title and listed then
            local list = byTitle[title]
            if not list then
                list = { title = title }
                byTitle[title] = list
                sections[#sections + 1] = list
            end
            list[#list + 1] = entry
        elseif listed then
            windows[#windows + 1] = entry
        end
    end
    local windowSlots, lines = Slots(windows)
    local tall = MODE_TOP + lines * ROW_H
    for _, list in ipairs(sections) do
        list.top = tall + SECTION_GAP
        list.slots, lines = Slots(list)
        tall = list.top + lines * ROW_H
    end
    local listH = tall - LIST_TOP
    local viewH = math.min(listH, LIST_MAX_H)
    -- Under a window's own dialog (200), children and all: lowered after they were made, its close stood over it.
    mode = ns.band.EditDialog("ForeverClassicUIWindowsEditMode", MODE_W, LIST_TOP + viewH + FOOT_GAP + FOOT_H + FOOT_Y,
        MODE_TITLE, 150)
    mode.close:SetScript("OnClick", TryClose)
    local back = ns.NewFrame("Button", nil, mode, "UIPanelButtonTemplate")
    back:SetSize(BACK_W, BACK_H)
    back:SetPoint("TOPLEFT", mode, "TOPLEFT", BACK_X, BACK_Y)
    ns.EditModeRed(back)
    local arrow = back:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(ARROW, ARROW)
    arrow:SetPoint("CENTER", back, "CENTER", 0, 0)
    arrow:SetAtlas("common-icon-backarrow")
    back:SetScript("OnClick", BackClick)
    ns.AttachTip(back, BACK_TIP)
    ns.MapPad(back, "DIALOG", NoOp, BackMacro)
    local help = mode:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    help:SetPoint("TOPLEFT", mode, "TOPLEFT", MODE_PAD + 5, -46)
    help:SetWidth(MODE_W - 2 * MODE_PAD - 10)
    help:SetJustifyH("LEFT")
    help:SetText(MODE_HELP)
    local scroll = ns.NewFrame("ScrollFrame", nil, mode)
    scroll:SetPoint("TOPLEFT", mode, "TOPLEFT", 0, -LIST_TOP)
    scroll:SetSize(MODE_W - BAR_ROOM, viewH)
    local list = ns.NewFrame("Frame", nil, scroll)
    list:SetSize(MODE_W - BAR_ROOM, listH)
    scroll:SetScrollChild(list)
    local bar = ns.ClassicScrollBar(mode, scroll, function(value) scroll:SetVerticalScroll(value) end)
    bar.hideWhenIdle = true
    bar:SetRange(listH - viewH, ROW_H)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta) bar:SetValue(bar:GetValue() - delta * ROW_H) end)
    local function Heading(text, top)
        local head = list:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        head:SetPoint("BOTTOMLEFT", list, "TOPLEFT", MODE_PAD + 5, -(top - 6 - LIST_TOP))
        head:SetText(text)
    end
    Heading(L["UI_WINDOWS"], MODE_TOP)
    mode.checks = {}
    for _, entry in ipairs(windows) do
        mode.checks[#mode.checks + 1] = ModeCheck(list, entry, windowSlots[entry], MODE_TOP)
    end
    for _, section in ipairs(sections) do
        Heading(section.title, section.top)
        for _, entry in ipairs(section) do
            mode.checks[#mode.checks + 1] = ModeCheck(list, entry, section.slots[entry], section.top)
        end
    end
    mode.revert = FootButton(HUD_EDIT_MODE_REVERT_ALL_CHANGES or "Revert All Changes", "BOTTOMLEFT", FOOT_X, RevertAll)
    mode.save = FootButton(HUD_EDIT_MODE_SAVE_LAYOUT or "Save", "BOTTOMRIGHT", -FOOT_X, Save)
    ns.Sched.Attach(mode, { name = "windows.dirty", every = 0.2, fn = SyncFoot })
    mode:SetScript("OnShow", function(self)
        Save()
        local picked = Picked()
        for _, check in ipairs(self.checks) do
            -- A mover takes a window the first time it shows: read each time this opens.
            SyncHeld(check, picked)
            -- The windows sharing a row change with their restyles' boxes.
            check.label:SetText(Label(check.entry))
        end
        ShowPicked(true)
        SyncFoot()
    end)
    mode:SetScript("OnHide", function()
        if Dirty() then RevertAll() end
        saved = nil
        ShowPicked(false)
    end)
    return mode
end

local function OpenMode()
    local m = Mode()
    if spotX then
        ns.SetPointOnce(m, "TOP", UIParent, "BOTTOMLEFT", spotX, spotY)
    elseif m:GetNumPoints() == 0 then
        m:SetPoint("TOP", UIParent, "TOP", 0, -100)
    end
    m:Show()
end

local watched = false
local function QueueSync() ns.Sched.NextFrame("windows.toggle", SyncToggle) end

-- The client's edit mode opening shuts ours; shut after the toggle's press, ours opens.
local function OnEditMode()
    local mgr = EditModeManagerFrame
    if not (mgr and ns.db) then return end
    if not watched then
        watched = true
        -- Under its Border: the manager is a resize layout frame and counts its children.
        ns.Sched.OnVisible(mgr.Border or mgr, "windowsToggle", QueueSync)
    end
    SyncToggle()
    if ns.EditMode.Live() then
        closing = false
        if mode and mode:IsShown() then mode:Hide() end
        if not gameSaved then
            W.LayoutEditBegan()
            gameSaved = Snapshot()
        end
        HookExitPrompt()
        GameBoxes(true)
        return
    end
    GameBoxes(false)
    -- Shut with a change unsaved: dropped, as the game drops its own (a layout made in the same press still takes it).
    if gameSaved and Dirty(gameSaved) then
        W.LayoutEditLeft()
        Restore(gameSaved, true)
    end
    gameSaved = nil
    if closing then
        closing = false
        OpenMode()
    end
end
ns.OnEditMode(OnEditMode)

-- Logging out with the mode up leaves nothing unsaved behind.
ns.EventFrame("PLAYER_LOGOUT", function()
    if mode and mode:IsShown() and saved and Dirty() then Restore(saved, false) end
end)
