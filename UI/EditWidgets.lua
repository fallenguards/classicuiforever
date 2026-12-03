local _, ns = ...

-- Edit mode's look for our own dialogs, boxes and sliders: the band's, the windows', the queue eye's and the damage
-- meter's. In the core, there with the Action Bars module off; that module fills the same ns.band with its own.
local B = {}
ns.band = B

-- Copy of the client's edit mode box layout (local to its file): same nine pieces, same names.
local SELECTION_LAYOUT = {
    TopRightCorner = { atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = 8, y = 8 },
    TopLeftCorner = { atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = -8, y = 8 },
    BottomLeftCorner = { atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = -8, y = -8 },
    BottomRightCorner = { atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = 8, y = -8 },
    TopEdge = { atlas = "_%s-NineSlice-EdgeTop" },
    BottomEdge = { atlas = "_%s-NineSlice-EdgeBottom" },
    LeftEdge = { atlas = "!%s-NineSlice-EdgeLeft" },
    RightEdge = { atlas = "!%s-NineSlice-EdgeRight" },
    Center = { atlas = "%s-NineSlice-Center", x = -8, y = 8, x1 = 8, y1 = -8 },
}

-- Edit mode handle over a piece of ours, in the client's strata for its own (inside the edit mode window's layer it covered
-- that window): the client's box, blue, yellow while held (handle.Dress(kit)), label centred when given.
function B.SelectionHandle(home, text, font)
    local handle = CreateFrame("Frame", nil, home)
    handle:SetAllPoints(home)
    handle:SetFrameStrata("MEDIUM")
    handle:SetFrameLevel(1010)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:Hide()
    function handle.Dress(kit)
        if handle.kit == kit then return end
        handle.kit = kit
        if NineSliceUtil and NineSliceUtil.ApplyLayout then
            pcall(NineSliceUtil.ApplyLayout, handle, SELECTION_LAYOUT, kit)
        end
    end
    handle.Dress("editmode-actionbar-highlight")
    if text then
        local label = handle:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightLarge")
        label:SetPoint("CENTER", handle, "CENTER", 0, 0)
        label:SetText(text)
        handle.label = label
        handle.label = label
        handle.label = label
    end
    return handle
end

-- Panels beside edit mode dialogs wear its translucent border, dressed like it, or a dark fill without the template.
function B.PanelBorder(frame)
    local okBorder, border = pcall(CreateFrame, "Frame", nil, frame, "DialogBorderTranslucentTemplate")
    if okBorder and border then
        border:SetAllPoints(frame)
        ns.EditModeBorder(border)
    else
        local ground = frame:CreateTexture(nil, "BACKGROUND")
        ground:SetAllPoints(frame)
        ground:SetColorTexture(0, 0, 0, 0.85)
    end
end

-- Our settings dialog shaped like the client's edit mode one (same templates): border, title, close; hidden.
-- level: set before its children are made, so none stands above a dialog meant to be over it (200 by default).
function B.EditDialog(name, width, height, text, level)
    local dialog = CreateFrame("Frame", name, UIParent)
    dialog:SetSize(width, height)
    dialog:SetFrameStrata("DIALOG")
    dialog:SetFrameLevel(level or 200)
    ns.MakeDraggable(dialog)
    dialog:Hide()
    B.PanelBorder(dialog)
    local title = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
    title:SetPoint("TOP", dialog, "TOP", 0, -15)
    if text then title:SetText(text) end
    dialog.title = title
    local close = CreateFrame("Button", nil, dialog, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", dialog, "TOPRIGHT", 0, 0)
    close:SetScript("OnClick", function() dialog:Hide() end)
    ns.EditModeClose(close)
    dialog.close = close
    ns.CloseOnEscape(dialog, function() close:Click() end)
    return dialog
end

-- Its red Reset To Default Position along the foot.
function B.EditDialogReset(dialog, onClick)
    local reset = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
    reset:SetSize(dialog:GetWidth() - 53, 28)
    reset:SetPoint("BOTTOM", dialog, "BOTTOM", 0, 22)
    reset:SetText(HUD_EDIT_MODE_RESET_POSITION or "Reset To Default Position")
    reset:SetScript("OnClick", onClick)
    ns.EditModeRed(reset)
    return reset
end

-- Client slider with steppers (32 high, beside anchor) and its right-label formatter; nil without the template.
function B.StepperSlider(parent, width, anchor, x, format)
    local okSlider, slider = pcall(CreateFrame, "Frame", nil, parent, "MinimalSliderWithSteppersTemplate")
    if not (okSlider and slider and slider.Init) then return nil end
    slider:SetSize(width, 32)
    slider:SetPoint("LEFT", anchor, "RIGHT", x, 0)
    ns.EditModeSlider(slider)
    B.OnSliderValue(slider, function() ns.SilverSlider(slider) end, slider)
    local formatters
    if CreateMinimalSliderFormatter and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
        local right = MinimalSliderWithSteppersMixin.Label.Right
        formatters = { [right] = CreateMinimalSliderFormatter(right, format) }
    end
    return slider, formatters
end

function B.OnSliderValue(slider, fn, owner)
    if slider.RegisterCallback and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Event then
        slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, fn, owner)
    end
end

-- A stepper slider filled from init() -> value, min, max, steps under a guard, so its own Init never reaches onChange(value).
-- opts: formatters, owner (the callback's), enabled() dims it and opts.label when false. Returns the fill function.
function B.GuardedSlider(slider, init, onChange, opts)
    opts = opts or ns.EMPTY
    local formatters, enabled, label = opts.formatters, opts.enabled, opts.label
    local filling = false
    B.OnSliderValue(slider, function(_, value)
        if filling or type(value) ~= "number" then return end
        onChange(value)
    end, opts.owner)
    return function()
        filling = true
        local value, low, high, steps = init()
        slider:Init(value, low, high, steps, formatters)
        ns.SilverSlider(slider)
        filling = false
        if not enabled then return end
        local on = enabled()
        slider:SetAlpha(on and 1 or 0.4)
        if slider.SetEnabled then pcall(slider.SetEnabled, slider, on) end
        if label then label:SetFontObject(on and "GameFontHighlightMedium" or "GameFontDisableMed3") end
    end
end

-- An extra panel's foot: addon settings save on click, outside Save/Revert, and it says so (a dark Save reads as
-- "nothing happened"); and its red size reset, placed beside Revert Changes by its owner. Returns the button.
function B.DialogFoot(extra, note, label, onClick)
    local saved = extra:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    saved:SetPoint("BOTTOMLEFT", extra, "BOTTOMLEFT", 26, 14)
    saved:SetText(note)
    local resize = CreateFrame("Button", nil, extra, "UIPanelButtonTemplate")
    resize:SetHeight(28)
    resize:SetText(label)
    resize:SetFrameLevel(210)
    resize:SetScript("OnClick", onClick)
    ns.EditModeRed(resize)
    return resize
end

-- A check row in an extra panel under edit mode's dialog (the bags', the queue eye's), or in our edit mode's.
function B.DialogCheck(extra, rel, relPoint, x, y, label, onClick)
    local check = CreateFrame("CheckButton", nil, extra, "UICheckButtonTemplate")
    check:SetSize(30, 30)
    check:SetPoint("TOPLEFT", rel, relPoint, x, y)
    check:SetScript("OnClick", onClick)
    ns.EditModeCheck(check)
    check.label = check:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
    check.label:SetPoint("LEFT", check, "RIGHT", 6, 0)
    check.label:SetText(label)
    return check
end
