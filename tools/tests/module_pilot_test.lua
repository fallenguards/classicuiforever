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
function CreateFrame()
    return { RegisterEvent = function() end, SetScript = function() end }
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
    reloads, popups = 0, {}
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
    function StaticPopup_Show(name) popups.shown = name end
    ns.RELOAD_KEYS = {}
    ns.db, ns.ready = saved, true
    if attached then
        Check("the module attaches", ForeverClassicUI_AttachModule(ADDON, ns) == true)
        assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Nameplates/NamePlateOptions.lua"))("ClassicUIForever", ns)
    end
    ns.ApplyAll()
end
local function Accept() popups[popups.shown].OnAccept() end
local function Simple() return Store(SIMPLE)[SIMPLE] end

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

------------------------------------------------------------------ a missing module folder

missing = true
Session(false)
Check("a missing folder reads as not installed", ns.ModuleFacts("Nameplates").installed == false)
missing = false

Check("no pass raised an error", errors == 0)
print(string.format("module pilot: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
