local _, ns = ...
local L = ns.L
local O = ns.options

-- The options window's switch for a page that is a module addon (Core/Modules.lua): its state and one button in the
-- page's header (Options/OptionsWindow.lua makes them), the same switch as the game's AddOns list for this character.

-- The header button: the other state than the list's, asked first (Core/Modules.lua's popup).
function O.ModuleClick(frame)
    local id = frame.pageModule
    if id then ns.AskModuleSwitch(id, ns.ModuleDesired(id) ~= true) end
end

-- A module page's header: whether the module runs now, what the AddOns list does next, and the one button.
local MODULE_GREEN, MODULE_RED, MODULE_YELLOW, MODULE_GRAY = { 0.25, 1, 0.25 }, { 1, 0.3, 0.3 }, { 1, 0.82, 0 }, { 0.6, 0.6, 0.6 }
function O.ModuleHeader(frame, toggles)
    local moduleOf = {}
    for _, entry in ipairs(ns.TOGGLES) do
        if entry.group and entry.module then moduleOf[entry.group] = entry.module end
    end
    local id = toggles and not ns.PACKAGE and moduleOf[frame.page] or nil
    frame.pageModule = id
    frame.moduleSwitch:SetShown(id ~= nil)
    frame.moduleState:SetShown(id ~= nil)
    if not id then return end
    local f = ns.ModuleFacts(id)
    local live = f.running and not f.released
    local text, color, label
    if not f.installed then
        text, color, label = L["MODULE_MISSING"], MODULE_GRAY, L["MODULE_TURN_ON"]
    elseif f.desired == true then
        text, color, label = live and L["MODULE_IS_ON"] or L["MODULE_ON_NEXT"], live and MODULE_GREEN or MODULE_YELLOW,
            L["OPTWIN_TURN_OFF"]
    else
        text, color, label = live and L["MODULE_OFF_NEXT"] or L["MODULE_IS_OFF"], live and MODULE_YELLOW or MODULE_RED,
            L["MODULE_TURN_ON"]
    end
    frame.moduleState:SetText(text)
    frame.moduleState:SetTextColor(color[1], color[2], color[3])
    frame.moduleSwitch:SetText(label)
    frame.moduleSwitch:SetEnabled(f.installed == true)
end
