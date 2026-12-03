-- Offline test under Lua 5.4 for the Nameplates module addon's switch and hand-back (Core/Modules.lua, with the real
-- Core/Core.lua, Core/Settings.lua and the module's Modules/ClassicUIForever_Nameplates/NamePlateOptions.lua), per
-- dev/plans/REFACTOR-PILOT.md: the AddOns list is the switch, the game settings it wrote go back (a write counts only
-- once it reads back), nothing is written at login, a refused or skipped reload never reapplies, two characters and
-- account-wide settings stay apart, and older builds' saved values keep their own path.
-- Run from the addon root: lua tools/tests/module_pilot_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed, passed = 0, 0
local function Check(what, ok)
    if ok then
        passed = passed + 1
    else
        failed = failed + 1
        print("FAIL " .. what)
    end
end

------------------------------------------------------------------ the stub client

local ADDON = "ClassicUIForever_Nameplates"
local SIMPLE = "nameplateSimplifiedTypes"
local me = "Player-1-A"
function UnitGUID() return me end
local fight = false
function InCombatLockdown() return fight end
function GetBuildInfo() return "", "", "", 16001 end
local errors = 0
function geterrorhandler() return function(err) errors = errors + 1 print("error: " .. tostring(err)) end end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
C_Timer = { After = function(_, fn) fn() end }
StaticPopupDialogs = {}
local coreEvents
function CreateFrame()
    return { RegisterEvent = function() end,
        SetScript = function(_, kind, fn) if kind == "OnEvent" and not coreEvents then coreEvents = fn end end }
end

-- Game settings: per character ones kept per GUID.
local perCharacter = { [SIMPLE] = false }
local cvars, charCvars, writes, refuseWrite = {}, {}, 0, false
local function Store(name)
    if perCharacter[name] then
        charCvars[me] = charCvars[me] or {}
        return charCvars[me]
    end
    return cvars
end
C_CVar = {
    GetCVar = function(name) return Store(name)[name] end,
    -- A refused write answers nothing and changes nothing.
    SetCVar = function(name, value)
        if refuseWrite then return end
        writes = writes + 1
        Store(name)[name] = tostring(value)
        return true
    end,
}

-- The AddOns list, per character.
local enabled, saves, refuseList, missing = {}, 0, false, false
local function State(name, guid)
    enabled[guid] = enabled[guid] or {}
    if enabled[guid][name] == nil then enabled[guid][name] = 2 end
    return enabled[guid][name]
end
C_AddOns = {
    GetAddOnEnableState = function(name, guid) return State(name, guid) end,
    EnableAddOn = function(name, guid) if not refuseList then State(name, guid) enabled[guid][name] = 2 end end,
    DisableAddOn = function(name, guid) if not refuseList then State(name, guid) enabled[guid][name] = 0 end end,
    SaveAddOns = function() saves = saves + 1 end,
    GetAddOnInfo = function(name) return name, name, "", true, missing and "MISSING" or nil end,
}

------------------------------------------------------------------ sessions

local saved = { fullPlates = true }
local ns, reloads, popups, suiteOff
-- A load of the suite: the core's files, and the module's when its addon loads (attached).
local function Session(attached)
    reloads, popups, coreEvents = 0, {}, nil
    ns = { L = setmetatable({}, { __index = function(_, k) return k end }), NP = { EachPlate = function() return 0 end } }
    assert(loadfile(ROOT .. "/Core/Core.lua"))("ClassicUIForever", ns)
    assert(loadfile(ROOT .. "/Core/Settings.lua"))("ClassicUIForever", ns)
    assert(loadfile(ROOT .. "/Core/Modules.lua"))("ClassicUIForever", ns)
    function ns.GetCVar(name) ns.NoteCVarRead(name) return C_CVar.GetCVar(name) end
    function ns.GetCVarPerCharacter(name) return perCharacter[name] == true end
    function ns.GetCVarDefault() return nil end
    function ns.PackageRuns() return true end
    function ns.EventFrame() return { UnregisterAllEvents = function() end } end
    function ns.ReloadForLayout() reloads = reloads + 1 end
    function ns.Popup(name, def) popups[name] = def end
    function ns.BeingTurnedOff() return suiteOff == true end
    function StaticPopup_Show(name, text, _, data) popups.shown, popups.text, popups.data = name, text, data end
    ns.RELOAD_KEYS = {}
    ns.db, ns.ready = saved, true
    if attached then
        Check("the module attaches", ForeverClassicUI_AttachModule(ADDON, ns) == true)
        assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Nameplates/NamePlateOptions.lua"))("ClassicUIForever", ns)
    end
    ns.ApplyAll()
end
local function Accept() popups[popups.shown].OnAccept(nil, popups.data) end
local function Simple() return Store(SIMPLE)[SIMPLE] end
-- The session's end through the core's own event handler (Core/Core.lua's first frame).
local function Logout() coreEvents(nil, "PLAYER_LOGOUT") end

------------------------------------------------------------------ the popup path, a skipped reload, back on

cvars[SIMPLE] = "1"
Session(true)
Check("Full plates writes its setting", Simple() == "0")
local entry = saved.ledger and saved.ledger.account[SIMPLE]
Check("the value before is in the account ledger", entry and entry.was == "1" and entry.ours == "0"
    and entry.owner == "Nameplates")

local before = writes
ns.AskModuleSwitch("Nameplates", false)
Check("asking writes nothing (a canceled popup changes nothing)", writes == before and Simple() == "0"
    and State(ADDON, me) == 2)
Accept()
Check("the popup's button gives the setting back", Simple() == "1")
Check("and lets the entry go", saved.ledger.account[SIMPLE] == nil)
Check("the AddOns list has it off for this character", State(ADDON, me) == 0)
Check("the list is saved before the reload", saves == 1 and reloads == 1)

-- The reload did not happen: the session runs on, the module still loaded.
before = writes
for _ = 1, 100 do ns.ApplyAll() end
Check("a session that runs on never reapplies", Simple() == "1" and writes == before)
ns.SwitchModule("Nameplates", true)
Check("turned back on in the same session: taken again, no reload", Simple() == "0" and reloads == 1)
entry = saved.ledger.account[SIMPLE]
Check("with the restored value as the one before", entry and entry.was == "1")

------------------------------------------------------------------ the list refuses the change: rolled back

refuseList = true
Check("a refused list change is reported", ns.SwitchModule("Nameplates", false) == false)
refuseList = false
Check("and the module takes its setting again", Simple() == "0" and State(ADDON, me) == 2 and reloads == 1)

------------------------------------------------------------------ the AddOns list unticks it: given back at logout

enabled[me][ADDON] = 0
ns.ModulesLogout()
Check("unticked in the list: given back at logout", Simple() == "1" and saved.ledger.account[SIMPLE] == nil)

------------------------------------------------------------------ the whole suite unticked, the module's box still on

enabled[me][ADDON] = 2
Session(true)
Check("on again after the reload", Simple() == "0")
suiteOff = true
ns.ModulesLogout()
suiteOff = false
Check("the parent unticked gives every running module's settings back", Simple() == "1")

------------------------------------------------------------------ a newer value is kept

Session(true)
cvars[SIMPLE] = "2"
enabled[me][ADDON] = 0
ns.ModulesLogout()
Check("a value the player set since is kept", Simple() == "2" and saved.ledger.account[SIMPLE] == nil)

------------------------------------------------------------------ a refused hand-back waits for the next logout, never login

enabled[me][ADDON] = 2
cvars[SIMPLE] = "1"
Session(true)
enabled[me][ADDON] = 0
refuseWrite = true
ns.ModulesLogout()
refuseWrite = false
entry = saved.ledger.account[SIMPLE]
Check("a refused hand-back is kept, marked", Simple() == "0" and entry and entry.outcome == "failed")
before = writes
Session(false)
Check("the next login writes nothing", writes == before and Simple() == "0")
Check("the module's rows are off while it does not run", ns.ModuleKeyOff("fullPlates") and ns.ModuleKeyOff("namePlates"))
ns.ModulesLogout()
Check("its next logout gives it back", Simple() == "1" and saved.ledger.account[SIMPLE] == nil)

------------------------------------------------------------------ two characters, a setting the game keeps per character

perCharacter[SIMPLE] = true
charCvars = { ["Player-1-A"] = { [SIMPLE] = "1" }, ["Player-1-B"] = { [SIMPLE] = "1" } }
enabled[me][ADDON] = 2
Session(true)
Check("A: written on A alone", Simple() == "0" and charCvars["Player-1-B"][SIMPLE] == "1")
Check("A: kept in A's ledger", (saved.ledger.char["Player-1-A"] or {})[SIMPLE] ~= nil and saved.ledger.account[SIMPLE] == nil)
me = "Player-1-B"
enabled[me] = { [ADDON] = 0 }
Session(false)
ns.ModulesLogout()
Check("B with the module off never touches A's setting", charCvars["Player-1-A"][SIMPLE] == "0")
me = "Player-1-A"
enabled[me][ADDON] = 0
Session(false)
ns.ModulesLogout()
Check("A with it off gets its own back", charCvars["Player-1-A"][SIMPLE] == "1")
perCharacter[SIMPLE] = false

------------------------------------------------------------------ older builds' saved values keep their own path

enabled[me][ADDON] = 2
cvars[SIMPLE] = "1"
saved.savedSimplifiedTypes = "1"
saved.platesOneSizeWas = { nameplateMinScale = "0.800000" }
cvars[SIMPLE] = "0"
Session(true)
Check("an older build's saved value: no ledger entry made", saved.ledger.account[SIMPLE] == nil and Simple() == "0")
ns.AskModuleSwitch("Nameplates", false)
Accept()
Check("turned off: the row's own restore gives the older value back", Simple() == "1"
    and saved.savedSimplifiedTypes == nil)
Check("Same size's older values stay for its own row", saved.platesOneSizeWas
    and saved.platesOneSizeWas.nameplateMinScale == "0.800000")
-- The reload skipped, the older path's writer stands down too.
saved.savedSimplifiedTypes = "1"
before = writes
for _ = 1, 20 do ns.ApplyAll() end
Check("released: the older path never writes again in the session", Simple() == "1" and writes == before)
saved.savedSimplifiedTypes = nil

------------------------------------------------------------------ an older save with no ledger, unticked in the list

saved.ledger = nil
saved.savedSimplifiedTypes = "1"
cvars[SIMPLE] = "0"
enabled[me][ADDON] = 2
Session(true)
enabled[me][ADDON] = 0
Logout()
Check("an older save with no ledger: unticked, its value back at logout", Simple() == "1"
    and saved.savedSimplifiedTypes == nil)

saved.savedSimplifiedTypes = "1"
cvars[SIMPLE] = "0"
enabled[me][ADDON] = 2
Session(true)
enabled[me][ADDON] = 0
refuseWrite = true
Logout()
refuseWrite = false
Check("a refused write keeps the older saved value", Simple() == "0" and saved.savedSimplifiedTypes == "1")
cvars[SIMPLE] = "2"
Logout()
Check("a value set since wins over the older saved one", Simple() == "2" and saved.savedSimplifiedTypes == nil)

------------------------------------------------------------------ a refused older copy is tried again once the module is gone

saved.ledger, saved.cvarWas = nil, nil
saved.savedSimplifiedTypes = "1"
cvars[SIMPLE] = "0"
enabled[me][ADDON] = 2
Session(true)
enabled[me][ADDON] = 0
refuseWrite = true
Logout()
refuseWrite = false
Check("refused at the untick's logout: the older copy is kept", Simple() == "0" and saved.savedSimplifiedTypes == "1")
Session(false)
local unreadable = C_CVar.GetCVar
C_CVar.GetCVar = function() return nil end
Logout()
C_CVar.GetCVar = unreadable
Check("a setting that reads nothing keeps the older copy", saved.savedSimplifiedTypes == "1")
Logout()
Check("the module gone: the next logout gives the older copy back", Simple() == "1" and saved.savedSimplifiedTypes == nil)

------------------------------------------------------------------ the whole addon's turn-off never writes an older copy over a newer value

local Loose = setmetatable({}, {})
getmetatable(Loose).__index = function() return Loose end
getmetatable(Loose).__call = function() return Loose end
local function LoadLayout()
    ns.options = { TITLE = "ClassicUI Forever" }
    -- What Layout.lua calls as it loads: present, doing nothing.
    setmetatable(ns, { __index = function() return Loose end })
    local env = setmetatable({}, { __index = function(_, k) local v = _G[k] if v ~= nil then return v end return Loose end })
    assert(loadfile(ROOT .. "/Options/Layout.lua", "t", env))("ClassicUIForever", ns)
    function ns.OurLayoutActive() return false end
end
saved.ledger, saved.savedSimplifiedTypes = nil, nil
saved.cvarWas = { [SIMPLE] = "1", nameplateMinScale = "0.8" }
cvars[SIMPLE], cvars.nameplateMinScale = "2", "1"
enabled[me][ADDON] = 2
Session(true)
LoadLayout()
Check("Full plates over the player's 2", Simple() == "0")
cvars[SIMPLE] = "3"
enabled[me].ClassicUIForever = 0
Logout()
enabled[me].ClassicUIForever = 2
Check("the whole addon off: the player's newer 3 stays, not the old copy's 1", Simple() == "3")
Check("the whole addon's hand-back still gives back its other settings", cvars.nameplateMinScale == "0.8")
Check("and lets every older copy go", saved.cvarWas == nil)

------------------------------------------------------------------ an older copy, then the player's own value, then a pass

saved.ledger, saved.cvarWas = nil, nil
saved.savedSimplifiedTypes = "1"
cvars[SIMPLE] = "0"
enabled[me][ADDON] = 2
Session(true)
cvars[SIMPLE] = "2"
ns.ApplyAll()
Check("the player's 2 under an older copy: the copy is let go", saved.savedSimplifiedTypes == nil and Simple() == "0")
enabled[me][ADDON] = 0
Logout()
Check("unticked: the player's 2 comes back, not the older copy's 1", Simple() == "2")

------------------------------------------------------------------ a change of the player's between passes is the one given back

saved.ledger = nil
cvars[SIMPLE] = "1"
enabled[me][ADDON] = 2
Session(true)
Check("applied over 1", Simple() == "0")
cvars[SIMPLE] = "2"
ns.ApplyAll()
local again = saved.ledger and saved.ledger.account[SIMPLE]
Check("the row takes it again", Simple() == "0" and again and again.was == "2")
enabled[me][ADDON] = 0
Logout()
Check("unticked: the player's 2 comes back, not the older 1", Simple() == "2")
-- A failed re-apply leaves the earlier entry alone.
enabled[me][ADDON] = 2
cvars[SIMPLE] = "1"
Session(true)
cvars[SIMPLE] = "3"
refuseWrite = true
ns.ApplyAll()
refuseWrite = false
local kept = saved.ledger and saved.ledger.account[SIMPLE]
Check("a refused re-apply keeps the entry as it was", kept and kept.was == "1" and kept.ours == "0")

------------------------------------------------------------------ the options: the page header's switch, the module off at login

enabled[me][ADDON] = 0
Session(false)
local O = {}
-- The whole header file, loaded against the session's namespace.
local function LoadHeader()
    ns.options = O
    assert(loadfile(ROOT .. "/Options/ModuleSwitch.lua"))(ADDON, ns)
end
ns.TOGGLES = { { "namePlates", "Nameplates", group = "Nameplates", module = "Nameplates" }, { "fullPlates", "Full" },
    { "minimap", "Minimap", group = "Minimap" } }
LoadHeader()
-- Text widgets: a glyph is `per` wide in the large font (two thirds of it in the normal one), a line 16 high, words
-- wrapped into the set width up to the set lines, IsTruncated when they do not fit.
local function Widget(per)
    local w = { shown = false, per = per or 8, width = 0, lines = 0, font = "GameFontNormalLarge" }
    function w:SetShown(on) self.shown = on end
    function w:SetText(t) self.text = t end
    function w:SetTextColor(r, g, b) self.color = { r, g, b } end
    function w:SetEnabled(on) self.enabled = on end
    function w:SetWidth(n) self.width = n end
    function w:GetWidth() return self.width > 0 and self.width or self:GetUnboundedStringWidth() end
    function w:SetMaxLines(n) self.lines = n end
    function w:SetFontObject(f) self.font = f end
    function w:GetUnboundedStringWidth()
        return #(self.text or "") * self.per * (self.font == "GameFontNormal" and 2 / 3 or 1)
    end
    function w:Wrapped()
        if self.width <= 0 then return 1 end
        local scale, lines, used = self.per * (self.font == "GameFontNormal" and 2 / 3 or 1), 1, 0
        for word in (self.text or ""):gmatch("%S+") do
            local need = (used > 0 and used + 1 or 0) + #word
            if need * scale > self.width and used > 0 then lines, used = lines + 1, #word else used = need end
        end
        return lines
    end
    function w:IsTruncated() return self.lines > 0 and self:Wrapped() > self.lines end
    function w:GetStringHeight() return 16 * math.min(self:Wrapped(), self.lines > 0 and self.lines or 99) end
    return w
end
local frame = { page = "Nameplates", moduleSwitch = Widget(), moduleState = Widget(5), pageTitle = Widget(),
    pageBox = { GetWidth = function() return 584 end }, stateRight = 16 + 190 + 12 + 90 + 8 }
O.ModuleHeader(frame, true)
Check("the module page's header shows its switch", frame.moduleSwitch.shown and frame.moduleState.shown)
Check("off at login: it says Module off, the button says Turn on", frame.moduleState.text == "MODULE_IS_OFF"
    and frame.moduleSwitch.text == "MODULE_TURN_ON" and frame.moduleSwitch.enabled == true)
O.ModuleClick(frame)
Check("the button asks first", popups.shown == "FCUI_MODULE_ON" and State(ADDON, me) == 0)
Accept()
Check("the popup's button turns it on in the list", State(ADDON, me) == 2 and reloads == 1)
O.ModuleHeader(frame, true)
Check("before the reload the header says it comes on after it", frame.moduleState.text == "MODULE_ON_NEXT"
    and frame.moduleSwitch.text == "OPTWIN_TURN_OFF")
frame.page = "Minimap"
O.ModuleHeader(frame, true)
Check("a page that is no module has no switch", not frame.moduleSwitch.shown and not frame.moduleState.shown)
frame.page = "Nameplates"
O.ModuleHeader(frame, false)
Check("no switch over a search or a reading page", not frame.moduleSwitch.shown)
missing = true
O.ModuleHeader(frame, true)
Check("a missing folder: said, and the button grayed", frame.moduleState.text == "MODULE_MISSING"
    and frame.moduleSwitch.enabled == false)
missing = false
enabled[me][ADDON] = 2
Session(true)
ns.TOGGLES = { { "namePlates", "Nameplates", group = "Nameplates", module = "Nameplates" } }
LoadHeader()
O.ModuleHeader(frame, true)
Check("running and on: Module on, Turn off", frame.moduleState.text == "MODULE_IS_ON" and frame.moduleSwitch.text == "OPTWIN_TURN_OFF")

-- The longest title and state there are (Italian Character page, a pending switch): never under the state.
frame.pageTitle:SetText("Nameplates")
Check("a short title stays one line at its own width", O.ModuleHeader(frame, true) == 0 and frame.pageTitle.width == 0)
frame.pageTitle:SetText("Personaggio, incantesimi, talenti")
local realL = ns.L
ns.L = setmetatable({ MODULE_IS_ON = "Disattivato dopo il ricaricamento" }, { __index = realL })
LoadHeader()
local drop = O.ModuleHeader(frame, true)
local titleRight = 14 + frame.pageTitle.width
local stateLeft = 584 - frame.stateRight - frame.moduleState:GetWidth()
Check("the long title is held left of the state (" .. titleRight .. " <= " .. stateLeft - 12 .. ")",
    frame.pageTitle.width > 0 and titleRight <= stateLeft - 12)
Check("and shown whole, on two lines", not frame.pageTitle:IsTruncated() and frame.pageTitle:Wrapped() == 2)
Check("the list moves down by its second line (" .. tostring(drop) .. ")", drop == 16)
ns.L = realL
LoadHeader()
frame.page = "Minimap"
Check("a page without a module gets the title's own width back", O.ModuleHeader(frame, true) == 0
    and frame.pageTitle.width == 0 and frame.pageTitle.font == "GameFontNormalLarge")
frame.page = "Nameplates"

------------------------------------------------------------------ two pages' questions open at once

enabled[me][ADDON] = 2
enabled[me].ClassicUIForever_Chat = 2
Session(true)
ns.AskModuleSwitch("Nameplates", false)
local offAsk = { name = popups.shown, data = popups.data }
ns.AskModuleSwitch("Chat", false)
local chatAsk = { name = popups.shown, data = popups.data }
Check(offAsk.data == "Nameplates" and chatAsk.data == "Chat", "each question carries its own module")
popups[offAsk.name].OnAccept(nil, offAsk.data)
Check(State(ADDON, me) == 0 and State("ClassicUIForever_Chat", me) == 2,
    "answering the first turns off its own module, never the other's")

------------------------------------------------------------------ a module of several pages

Session(true)
ns.L.MODULE_PAGES, ns.L.MODULE_NAME_WINDOWS = "pages: %s", "Windows and Menus"
ns.TOGGLES = { { "questLog", "Quest log", group = "Quests", module = "Windows" },
    { "characterSheet", "Character", group = "Character", module = "Windows" },
    { "namePlates", "Nameplates", group = "Nameplates", module = "Nameplates" } }
ns.AskModuleSwitch("Windows", false)
Check(popups.data == "Windows" and popups.text:find("pages: Quests, Character", 1, true) ~= nil,
    "turning off a module of several pages names every page it holds (" .. tostring(popups.text) .. ")")
ns.AskModuleSwitch("Nameplates", false)
Check(not popups.text:find("pages:", 1, true), "a one-page module's question lists no pages")
LoadHeader()
frame.page = "Character"
O.ModuleHeader(frame, true)
Check(frame.moduleState.text:find("^Windows and Menus: ") ~= nil and frame.pageModule == "Windows",
    "a page of a bigger module says which module its button turns (" .. tostring(frame.moduleState.text) .. ")")
frame.page = "Nameplates"
O.ModuleHeader(frame, true)
Check(not frame.moduleState.text:find(":", 1, true), "a one-page module's header needs no name")

------------------------------------------------------------------ One Bag needs the Bags module

Session(true)
cvars.combinedBags = "0"
saved.oneBag = true
ns.ToggleChanged("oneBag")
Check("the Bags module not running: One Bag leaves the game's Combined Bags alone", cvars.combinedBags == "0")
enabled[me].ClassicUIForever_Bags = 2
Check("the Bags module attaches", ForeverClassicUI_AttachModule("ClassicUIForever_Bags", {}) == true)
ns.ToggleChanged("oneBag")
Check("running: One Bag writes it", cvars.combinedBags == "1")
saved.oneBag, cvars.combinedBags = nil, nil

------------------------------------------------------------------ an owned copy refused, retried with its module gone

-- The Gamepad layer wrote soft target interact (ours 1, the player's 0 kept in cvarWas, its owner noted).
Session(true)
enabled[me].ClassicUIForever_Gamepad = 2
Check("the Gamepad module attaches", ForeverClassicUI_AttachModule("ClassicUIForever_Gamepad", {}) == true)
cvars.SoftTargetInteract = "1"
saved.cvarWas = saved.cvarWas or {}
saved.cvarWas.SoftTargetInteract = "0"
ns.NoteCVarOwner("SoftTargetInteract", "Gamepad", "1")
Check("an owned copy is the module's, not the whole addon's hand-back", ns.ModuleOwnsCVar("SoftTargetInteract"))
Logout()
Check("a running module's copy waits at logout", cvars.SoftTargetInteract == "1" and saved.cvarWas.SoftTargetInteract == "0")
refuseWrite = true
ns.ModuleHandBack("Gamepad")
refuseWrite = false
Check("a refused hand-back keeps the player's value and its owner", cvars.SoftTargetInteract == "1"
    and saved.cvarWas.SoftTargetInteract == "0" and saved.cvarOwner and saved.cvarOwner.SoftTargetInteract
    and saved.cvarOwner.SoftTargetInteract.owner == "Gamepad")
-- The next session: the Gamepad module off, its code never loaded; the core retries at logout.
enabled[me].ClassicUIForever_Gamepad = 0
Session(true)
Logout()
Check("the core gives it back with the module gone", cvars.SoftTargetInteract == "0"
    and saved.cvarWas.SoftTargetInteract == nil and saved.cvarOwner.SoftTargetInteract == nil)
-- A newer value set while the module ran (the player's or another addon's) stands: ours is let go, nothing written.
enabled[me].ClassicUIForever_Gamepad = 2
Session(true)
Check("the Gamepad module attaches again", ForeverClassicUI_AttachModule("ClassicUIForever_Gamepad", {}) == true)
cvars.SoftTargetInteract = "1"
saved.cvarWas.SoftTargetInteract = "0"
ns.NoteCVarOwner("SoftTargetInteract", "Gamepad", "1")
cvars.SoftTargetInteract = "2"
before = writes
ns.ModuleHandBack("Gamepad")
Check("a newer value survives the hand-back", cvars.SoftTargetInteract == "2" and writes == before
    and saved.cvarWas.SoftTargetInteract == nil and saved.cvarOwner.SoftTargetInteract == nil)

------------------------------------------------------------------ a missing module folder

missing = true
Session(false)
Check("a missing folder reads as not installed", ns.ModuleFacts("Nameplates").installed == false)
missing = false

Check("no pass raised an error", errors == 0)
print(string.format("module pilot: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
