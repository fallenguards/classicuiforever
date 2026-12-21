local _, ns = ...
local L = ns.L
local B = ns.band

-- The micro group's settings dialog (Size, Width, Hide Bar Art and the fade rows), where it opens, and a size kept
-- in place for a moved group. The group and its row are BandMicro.lua.

local MicroUserScale, MicroUserWidth = B.MicroUserScale, B.MicroUserWidth
-- The size dialog's height with the fade rows (Bar/BarFade.lua) under its art box.
local MICRO_DIALOG_H = 362

local function Percent(value) return string.format("%d%%", value) end

local function RefreshMicroDialog()
    local dialog = B.art and B.art.microDialog
    if dialog and dialog:IsShown() then dialog:Refresh() end
end
B.RefreshMicroDialog = RefreshMicroDialog
-- The reset buttons alone: a slider under the player's hand is never refilled.
local function RefreshMicroButtons()
    local dialog = B.art.microDialog
    if dialog and dialog:IsShown() then dialog:Buttons() end
end

local function SaveMicro()
    RefreshMicroDialog()
    ns.QueueChanged()
end

local function MicroSizeValues() return math.floor(MicroUserScale() * 100 + 0.5), 50, 200, 30 end
local function MicroWidthValues() return math.floor(MicroUserWidth() * 100 + 0.5), 50, 200, 30 end

-- A new size keeps a moved group's anchor where it stands on the screen, as the client's SetScaleOverride does: its
-- place is kept in its own scale (offsets read at that size), so a size alone carried it across the screen. nil: the
-- default size.
local function SetMicroScale(value)
    local old, new = MicroUserScale(), math.max(0.5, math.min(2, value or 1))
    local pos = ns.db.microPos
    if ns.ValidPlace(pos) and math.abs(new - old) > 1e-6 then
        local k = old / new
        ns.db.microPos = { point = pos.point, relPoint = pos.relPoint, x = pos.x * k, y = pos.y * k }
    end
    ns.db.microScale = value and new or nil
end

local function OnMicroSize(value)
    ns.MicroTouched()
    SetMicroScale(value / 100)
    RefreshMicroButtons()
    ns.QueueChanged()
end
local function OnMicroWidth(value)
    ns.MicroTouched()
    ns.db.microWidth = math.max(0.5, math.min(2, value / 100))
    RefreshMicroButtons()
    ns.QueueChanged()
end

-- A labelled stepper slider row of the dialog; init and onChange as B.GuardedSlider takes them.
local function DialogSlider(dialog, anchor, y, text, init, onChange)
    local label = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
    label:SetSize(100, 32)
    label:SetJustifyH("LEFT")
    label:SetPoint("TOPLEFT", anchor, "TOPLEFT", anchor == dialog and 20 or 0, y)
    label:SetText(text)
    local slider, formatters = B.StepperSlider(dialog, 200, label, 5, Percent)
    if not slider then return label, nil end
    return label, B.GuardedSlider(slider, init, onChange, { formatters = formatters, owner = dialog })
end

-- Micro group settings shaped like the client's edit mode dialog (same templates); the client has none for a piece not its own.
local function MicroDialog()
    local art = B.art
    local dialog = art.microDialog
    if dialog then return dialog end
    dialog = B.EditDialog("ForeverClassicUIMicroDialog", 383, MICRO_DIALOG_H, L["BAR_MICRO_MENU"])
    art.microDialog = dialog

    -- Size scales the group, buttons and art; Width widens or narrows the row round buttons of that size.
    local label, initSize = DialogSlider(dialog, dialog, -48, HUD_EDIT_MODE_SETTING_MICRO_MENU_SIZE or "Size", MicroSizeValues, OnMicroSize)
    local widthLabel, initWidth = DialogSlider(dialog, label, -36, L["BAR_MICRO_WIDTH"], MicroWidthValues, OnMicroWidth)
    dialog.InitSlider, dialog.InitWidth = initSize, initWidth

    local hideArt = CreateFrame("CheckButton", nil, dialog, "UICheckButtonTemplate")
    hideArt:SetSize(30, 30)
    hideArt:SetPoint("TOPLEFT", widthLabel, "BOTTOMLEFT", 0, -4)
    ns.EditModeCheck(hideArt)
    local hideLabel = hideArt:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
    hideLabel:SetPoint("LEFT", hideArt, "RIGHT", 4, 0)
    hideLabel:SetText(HUD_EDIT_MODE_SETTING_ACTION_BAR_HIDE_BAR_ART or "Hide Bar Art")
    hideArt:SetScript("OnClick", function(self)
        ns.MicroTouched()
        ns.db.hideMicroArt = self:GetChecked() and true or false
        ns.ToggleChanged("hideMicroArt")
    end)
    dialog.hideArt = hideArt
    if B.MicroFadeRows then
        local _, initFade = B.MicroFadeRows(dialog, hideArt, DialogSlider)
        dialog.InitFade = initFade
    end

    -- Back in its place means default size and width too, so the pieces fit.
    local reset = B.EditDialogReset(dialog, function()
        ns.MicroTouched()
        ns.db.microPos, ns.db.microScale, ns.db.microWidth = nil, nil, nil
        SaveMicro()
    end)
    dialog.reset = reset

    local resize = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
    resize:SetSize(330, 28)
    resize:SetPoint("BOTTOM", reset, "TOP", 0, 6)
    resize:SetText(L["BAR_RESET_TO_DEFAULT_SIZE"])
    resize:SetScript("OnClick", function()
        ns.MicroTouched()
        SetMicroScale(nil)
        ns.db.microWidth = nil
        SaveMicro()
    end)
    dialog.resize = resize
    ns.EditModeRed(resize)

    function dialog:Buttons()
        self.reset:SetEnabled(ns.db.microPos ~= nil)
        self.resize:SetEnabled(math.abs(MicroUserScale() - 1) > 0.001 or math.abs(MicroUserWidth() - 1) > 0.001)
    end
    function dialog:Refresh()
        if self.InitSlider then self.InitSlider() end
        if self.InitWidth then self.InitWidth() end
        self.hideArt:SetChecked(ns.db.hideMicroArt == true)
        if self.InitFade then self.InitFade() end
        self:Buttons()
    end
    dialog:SetScript("OnShow", function(self) self:Refresh() end)
    dialog:SetScript("OnHide", function()
        local handle = art.microHome and art.microHome.handle
        if handle and handle.Dress then handle.Dress("editmode-actionbar-highlight") end
    end)
    return dialog
end

local DIALOG_GAP = 40

-- Over the group as it stands when opened, held to the screen: hung on the group, a Size change moved the dialog and
-- its slider out from under the cursor, which read a new size, which moved it again.
local function PlaceDialog(dialog, home)
    local left, right, top = home:GetLeft(), home:GetRight(), home:GetTop()
    if not (left and right and top) or ns.AnySecret(left, right, top) then return end
    local k = home:GetEffectiveScale() / UIParent:GetEffectiveScale()
    ns.SetPointOnce(dialog, "BOTTOM", UIParent, "BOTTOMLEFT", (left + right) / 2 * k, top * k + DIALOG_GAP)
end

B.SaveMicro, B.SetMicroScale, B.MicroDialog, B.PlaceMicroDialog = SaveMicro, SetMicroScale, MicroDialog, PlaceDialog
