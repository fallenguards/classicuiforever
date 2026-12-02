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

    -- A module's switch is the AddOns list (Core/Modules.lua), never a saved setting: left out here.
    for _, entry in ipairs(ns.TOGGLES) do
        if not entry.native then Checkbox(entry[1], entry[2], entry[3]) end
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
        local value = entry.native and ns.ModuleDesired(entry.native) or ns.db[entry[1]]
        ns.Print("  " .. entry[1] .. " = " .. tostring(value))
    end
end

local function SetBool(key, value)
    -- A module's switch asks first, as its box does.
    local id = ns.ModuleOfSwitch(key)
    if id then
        local on = value == "on" or value == "true" or value == "1"
        if not on and value ~= "off" and value ~= "false" and value ~= "0" then on = ns.ModuleDesired(id) ~= true end
        ns.AskModuleSwitch(id, on)
        return
    end
    if value == "on" or value == "true" or value == "1" then
        ns.db[key] = true
    elseif value == "off" or value == "false" or value == "0" then
        ns.db[key] = false
    else
        ns.db[key] = not ns.db[key]
    end
    ns.Print(key .. " = " .. tostring(ns.db[key]))
    ns.ToggleChanged(key)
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
        if ns.ClassicLayoutActive() and ns.db.classicBar ~= false then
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
        ns.ToggleLegacy()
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
        if key then SetBool(key, arg) else Help() end
    end
end

ns.RegisterModule("options", { init = BuildSettings, apply = function() end, restore = function() end })
