local _, ns = ...
local L = ns.L

-- Settings category, /fcui help and the slash commands.

local TITLE = ns.options.TITLE
local Debug = ns.options.Debug

local category

local function BuildSettings()
    -- EasyFind's search finds every row of our window, each opened on its page.
    if EasyFind and EasyFind.API and EasyFind.API.RegisterSettingsIndex then
        EasyFind.API.RegisterSettingsIndex(TITLE, ns.OptionsIndexRows)
    end
    if not Settings or not Settings.RegisterAddOnCategory then return end
    -- The color picker: its own settings on one page.
    if ns.PickerCanvas and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(ns.PickerCanvas(), TITLE)
        Settings.RegisterAddOnCategory(category)
        return
    end
    -- Our own panel as canvas pages: the search and every page's buttons on our entry, each page under it as the game
    -- lists other addons' pages.
    if Settings.RegisterCanvasLayoutCategory and ns.OptionsCanvas then
        local cat = Settings.RegisterCanvasLayoutCategory(ns.OptionsCanvas(), TITLE)
        if Settings.RegisterCanvasLayoutSubcategory then
            for _, page in ipairs(ns.OptionsPageNames()) do
                Settings.RegisterCanvasLayoutSubcategory(cat, ns.OptionsCanvas(page), page)
            end
        end
        Settings.RegisterAddOnCategory(cat)
        category = cat
        return
    end
    -- Fallback: a plain checkbox list.
    if not Settings.RegisterVerticalLayoutCategory or not Settings.RegisterAddOnSetting then return end
    local cat = Settings.RegisterVerticalLayoutCategory(TITLE)

    local function Checkbox(key, label, tooltip)
        local setting = Settings.RegisterAddOnSetting(cat, "FCUI_" .. key, key, ns.db, Settings.VarType.Boolean, label, ns.DB_DEFAULTS[key])
        setting:SetValueChangedCallback(function() ns.ToggleChanged(key) end)
        Settings.CreateCheckbox(cat, setting, tooltip)
    end

    for _, entry in ipairs(ns.TOGGLES) do
        Checkbox(entry[1], entry[2], entry[3])
    end

    Settings.RegisterAddOnCategory(cat)
    category = cat
end

function ns.OpenBlizzardSettings()
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
    else
        ns.Print(L["OPTWIN_USE_FCUI_HELP_FOR_COMMANDS"])
    end
end

local function Help()
    ns.Print("commands:")
    ns.Print(L["CHAT_1"])
    ns.Print(L["CHAT_2"])
    for _, entry in ipairs(ns.TOGGLES) do
        ns.Print("  /fcui " .. entry[1] .. " on|off - " .. entry[2])
    end
    ns.Print(L["CHAT_3"])
    ns.Print(L["CHAT_4"])
    ns.Print(L["CHAT_5"])
    ns.Print(L["CHAT_6"])
    ns.Print(L["CHAT_7"])
    ns.Print(L["CHAT_8"])
    ns.Print(L["CHAT_9"])
    ns.Print(L["CHAT_10"])
    ns.Print(L["CHAT_LEGACY"])
end

local function Status()
    ns.Print("textures: " .. ns.db.textureSource)
    for _, entry in ipairs(ns.TOGGLES) do
        ns.Print("  " .. entry[1] .. " = " .. tostring(ns.db[entry[1]]))
    end
end

-- on|off|true|false|1|0, anything else flips it.
local function Wanted(key, value)
    if value == "on" or value == "true" or value == "1" then return true end
    if value == "off" or value == "false" or value == "0" then return false end
    return not ns.db[key]
end

local function SetBool(key, on)
    ns.db[key] = on
    ns.Print(key .. " = " .. tostring(ns.db[key]))
    ns.ToggleChanged(key)
end

-- A module may hold its setting where it is: fn(on) -> the reason the change is refused, or nil.
local holds = {}
function ns.HoldToggle(key, fn) holds[key] = fn end
local function Held(key, on)
    -- Held off (Core/Core.lua ns.HoldOffWhile): turning it on is refused with that reason.
    local off = on and ns.KeyHeldOffReason and ns.KeyHeldOffReason(key)
    if off then return off end
    local fn = holds[key]
    return fn and fn(on) or nil
end

---------------------------------------------------------------- another addon's switches

-- No player can type before login: a toggle sent then came from another addon (LFG - How It Should Be 1.9.7 sends
-- "groupFinder off" as it loads). Kept, applied by the login pass, and told to the player at login.
local switches = {}
local SAY_AFTER = 4   -- after the login chat

-- The sending addon's folder, from the call's stack; nil when none shows.
local function Sender()
    for name in (debugstack(3, 20, 0) or ""):gmatch("AddOns[/\\]([^/\\]+)[/\\]") do
        if not name:find("^ClassicUIForever") then return name end
    end
end

-- held: refused (the setting stays), said at login all the same.
local function NoteSwitch(key, on, held)
    if not held then ns.db[key] = on end
    switches[#switches + 1] = { key = key, on = on, by = Sender(), held = held ~= nil }
end

local function Label(key)
    for _, entry in ipairs(ns.TOGGLES) do
        if entry[1] == key then return entry[2] end
    end
    return key
end

-- The module owning a setting claims its switches: fn(switches) marks those it said (switch.told) and may add its own.
local claims = {}
function ns.OnAddonSwitch(fn) claims[#claims + 1] = fn end

-- At login, before any module starts (Core/Core.lua): each switch said once, by its module or here.
function ns.TellSwitches()
    for _, fn in ipairs(claims) do ns.SafeCall(fn, switches) end
    for _, switch in ipairs(switches) do
        if not switch.told then
            local line = L["SWITCH_OTHER"]:format(switch.by or UNKNOWN or "?", Label(switch.key))
            C_Timer.After(SAY_AFTER, function() ns.Print("|cffff4040" .. line .. "|r") end)
        end
    end
    wipe(switches)
end

-- The color picker is an addon of its own: its own command, never the full addon's.
local PICKER = ns.PACKAGE and not ns.PACKAGE.piece
ns.SLASH = PICKER and "/fcp" or "/fcui"
SLASH_FOREVERCLASSICUI1 = ns.SLASH
SLASH_FOREVERCLASSICUI2 = PICKER and "/fallenscolorpicker" or "/foreverclassicui"
SlashCmdList.FOREVERCLASSICUI = function(msg)
    msg = (msg or ""):lower()
    local cmd, arg = msg:match("^(%S+)%s*(%S*)$")
    if not cmd then
        ns.OpenOptions()
        return
    end
    if cmd == "settings" then
        ns.OpenBlizzardSettings()
    elseif cmd == "help" then
        Help()
    elseif cmd == "status" or cmd == "report" then
        if ns.ShowStatus then ns.ShowStatus() end
    elseif cmd == "toggles" then
        ns.BeginOutput("status")
        Status()
        ns.FlushNotice()
    elseif cmd == "debug" then
        ns.BeginOutput("debug")
        Debug()
        ns.FlushNotice()
    elseif cmd == "off" then
        StaticPopup_Show("FCUI_TURN_OFF")
    elseif cmd == "adopt" then
        if ns.ClassicLayoutActive() and ns.ModuleSetting("classicBar") ~= false then
            ns.QueueLayoutJob("adopt", true)
            ns.AskLayoutReload(L["OPTWIN_EVERY_BAR_GOES_BACK_ONTO"])
        else
            ns.Print(L["CHAT_11"])
        end
    elseif cmd == "pin" then
        ns.Print(L["CHAT_12"])
    elseif cmd == "layout" then
        ns.CreateClassicLayout()
    elseif cmd == "legacy" then
        if ns.ToggleLegacy then ns.ToggleLegacy() end
    elseif cmd == "welcome" then
        ns.ShowWelcome()
    elseif cmd == "whatsnew" or cmd == "news" then
        ns.ShowWhatsNew()
    elseif cmd == "dev" then
        -- Unlisted: the next reload runs as a fresh install.
        ns.db.welcomed = false
        ns.db.layoutPrompted = nil
        ns.Print(L["CHAT_13"])
        if arg == "reload" then ns.ReloadForLayout() end
    elseif cmd == "prompt" then
        ns.db.layoutPrompted = nil
        StaticPopup_Show("FCUI_FIRST_LOGIN")
    elseif cmd == "reset" then
        -- Wipes all saved data, layout bookkeeping included.
        wipe(ns.db)
        for k, v in pairs(ns.DB_DEFAULTS) do ns.db[k] = v end
        ns.Print(L["CHAT_14"])
        -- Same path as one toggle, so a changed piece asks for its reload.
        ns.ToggleChanged()
    elseif cmd == "textures" then
        if arg == "builtin" or arg == "bundled" then
            ns.db.textureSource = arg
            ns.Print("textures = " .. arg)
            ns.ApplyAll()
        else
            ns.Print("usage: /fcui textures builtin|bundled")
        end
    else
        -- cmd is lowercased but keys are camelCase; any boolean key matches.
        local key
        for name, value in pairs(ns.DB_DEFAULTS) do
            if type(value) == "boolean" and name:lower() == cmd then key = name break end
        end
        if not key then return Help() end
        local on = Wanted(key, arg)
        local held = Held(key, on)
        if not ns.ready then
            NoteSwitch(key, on, held)
        elseif held then
            ns.Print(held)
        else
            SetBool(key, on)
        end
    end
end

ns.RegisterModule("options", { init = BuildSettings, apply = function() end, restore = function() end })
