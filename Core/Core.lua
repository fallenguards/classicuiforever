local ADDON, ns = ...
local L = ns.L

-- A standalone package goes by its own name where the addon names itself (Core/Package.lua).
local NAME = ns.PACKAGE and ns.PACKAGE.title or "ClassicUI Forever"
if ns.PACKAGE then
    L["MAP_CLASSICUI_FOREVER"] = NAME
    L["CORE_CLASSICUI_FOREVER_N_NX"] = NAME .. "\n\n%s"
end

-- The art folder, the core's: a module addon's files read it here (their own addon name is their module's).
ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\media\\"
-- Chat lines lead with the 1.x bar's gryphon (the addon list icon), cut to its body: 128 x 76 of the file at 24 x 14.
ns.PREFIX = "|T" .. ns.MEDIA .. "UI-MainMenuBar-EndCap-Dwarf:14:24:0:0:128:128:0:128:52:128|t "
    .. "|cffe6c56c" .. NAME .. "|r: "

-- { key = db key, apply, restore, init, id }, walked in ns.MODULE_ORDER so bar art lays out
-- after end caps. id defaults to key (pageArrows rides classicBar's toggle).
ns.modules = {}

function ns.RegisterModule(key, mod)
    mod.key = key
    ns.modules[#ns.modules + 1] = mod
end

-- Stable in-place sort; unlisted ids go last in registration order and are logged.
local function OrderModules()
    local order, mods = ns.MODULE_ORDER, ns.modules
    if type(order) ~= "table" then return end
    local rank = {}
    for i, id in ipairs(order) do
        if rank[id] == nil then rank[id] = i end
    end
    local listed, unlisted, report = {}, {}, {}
    for i, mod in ipairs(mods) do
        local id = mod.id or mod.key
        local r = rank[id]
        if r then
            listed[#listed + 1] = { mod = mod, rank = r, at = i }
        else
            unlisted[#unlisted + 1] = mod
            report[#report + 1] = i .. "." .. tostring(id)
        end
    end
    table.sort(listed, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.at < b.at
    end)
    local n = 0
    for _, entry in ipairs(listed) do
        n = n + 1
        mods[n] = entry.mod
    end
    for _, mod in ipairs(unlisted) do
        n = n + 1
        mods[n] = mod
    end
    if #report > 0 then
        ns.Persist("modules: not in MODULE_ORDER, walked last: " .. table.concat(report, ", "))
    end
end

-- Never written to disk; only an attached dev addon receives these lines.
function ns.Persist(line)
    if ns.debugSink then ns.debugSink(line) end
end

-- Forever has a 16xxx toc, retail 120xxx; branch on this, never on whether a function exists.
function ns.OnForever()
    local _, _, _, toc = GetBuildInfo()
    return type(toc) == "number" and toc >= 16000 and toc < 17000
end

function ns.Print(msg)
    if ns.IsSecret(msg) then msg = "<protected value>" end
    DEFAULT_CHAT_FRAME:AddMessage(ns.PREFIX .. tostring(msg))
    ns.Persist(msg)
end

function ns.BeginOutput(title)
    ns.Persist("=== " .. title .. " " .. date("%Y-%m-%d %H:%M:%S") .. " ===")
end

function ns.FlushNotice()
    if ns.debugFlushNotice then ns.debugFlushNotice() end
end

-- Hands ns to the dev addon; nothing else calls it.
function ForeverClassicUI_AttachDevTools(fn)
    fn(ns)
end

-- xpcall handler: the error handler is looked up only when an error happens.
local function Report(err)
    return geterrorhandler()(err)
end
ns.Report = Report

function ns.SafeCall(fn, ...)
    local ok, err = xpcall(fn, Report, ...)
    return ok, err
end

-- Docked addons hear the sheet's layout here: the client's EventRegistry refuses our TriggerEvent (CallbackRegistry.lua:192).
local sheetLaid = {}
function ForeverClassicUI_OnSheetLaid(fn, owner)
    if type(fn) == "function" then sheetLaid[#sheetLaid + 1] = { fn = fn, owner = owner } end
end
function ns.SignalSheetLaid()
    for i = 1, #sheetLaid do ns.SafeCall(sheetLaid[i].fn, sheetLaid[i].owner) end
end

-- Client window writes wait for combat to end: a window written in combat can't close until
-- then and Escape skips it (the social window stuck open that way).
local calmJobs, calmWatch = {}, nil
function ns.WhenCalm(key, fn)
    if not InCombatLockdown() then return ns.SafeCall(fn) end
    calmJobs[key] = fn
    if calmWatch then return end
    calmWatch = CreateFrame("Frame")
    calmWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
    calmWatch:SetScript("OnEvent", function()
        if InCombatLockdown() then return end
        local held = calmJobs
        calmJobs = {}
        for _, job in pairs(held) do ns.SafeCall(job) end
    end)
end

function ns.GetMainBar()
    return MainActionBar or MainMenuBar
end

-- At most one deferred pass per frame; the callback is created once. A full one asked for too
-- wins; the bars' own and the changed-only one both run when both were asked.
local queued, queuedFull, queuedBars, queuedChanged = false, false, false, false
local NO_KEYS = {}
local function RunQueuedApply()
    local full, bars, changed = queuedFull, queuedBars, queuedChanged
    queued, queuedFull, queuedBars, queuedChanged = false, false, false, false
    if full then return ns.ApplyAll() end
    if bars then ns.ApplyBars() end
    if changed then ns.ApplyChanged(NO_KEYS) end
end
local function Queue(kind)
    if kind == "full" then queuedFull = true elseif kind == "bars" then queuedBars = true else queuedChanged = true end
    if queued then return end
    queued = true
    C_Timer.After(0, RunQueuedApply)
end
function ns.QueueApply() Queue("full") end
-- A setting written outside the options (a slider at rest, a dialog): the modules that read it, next frame.
function ns.QueueChanged() Queue("changed") end
-- The band laid again (bars the client hands over late, a status bar risen): the action bar's own
-- modules alone. Every module's pass there cost three 55 ms frames in the 3.5 s after each login.
function ns.QueueBars() Queue("bars") end

local toggleParent, toggleOrder, toggleNeeds

-- Toggle parents and order from ns.TOGGLES; lazy because Options loads later.
local function ToggleTree()
    if toggleParent or type(ns.TOGGLES) ~= "table" then return end
    toggleParent, toggleOrder, toggleNeeds = {}, {}, {}
    for i, entry in ipairs(ns.TOGGLES) do
        toggleParent[entry[1]] = entry.parent
        toggleOrder[entry[1]] = i
        toggleNeeds[entry[1]] = entry.needs
    end
end

-- A toggle held off while something else stands in its place (another author's addon without our skin for it): the
-- saved setting stays the player's, the module does not run, its row is grayed. fn() -> the reason, or nil; a second
-- true for a quiet hold (what stands in wears our look and rides the toggle: the row stays the player's to turn).
local heldOff = {}
function ns.HoldOffWhile(key, fn) heldOff[key] = fn end
function ns.KeyHeldOff(key)
    local fn = heldOff[key]
    if fn then return fn() end
end
-- The reason a row shows and a command is refused with: none for a quiet hold.
function ns.KeyHeldOffReason(key)
    local reason, quiet = ns.KeyHeldOff(key)
    if reason and not quiet then return reason end
end

-- A module runs while its toggle, every parent toggle and the toggle it needs (on another page) are on (a sub-toggle
-- alone never applies).
local function ModuleOn(key)
    if ns.db[key] == false or not ns.PackageRuns(key) then return false end
    if ns.KeyHeldOff(key) then return false end
    -- A module addon's setting while that addon does not run (Core/Modules.lua).
    if ns.ModuleKeyOff and ns.ModuleKeyOff(key) then return false end
    ToggleTree()
    local need = toggleNeeds and toggleNeeds[key]
    if need and need ~= key and not ModuleOn(need) then return false end
    local parent = toggleParent and toggleParent[key]
    if parent and parent ~= key then return ModuleOn(parent) end
    return true
end

-- A module whose pieces the gamepad interface (padOff) or another addon's action bars (barPiece, Bar/BarsTaken.lua)
-- replace stands down while that holds; toggles and reload debts stay. A padLogin window is never taken with the gamepad
-- on at login (its hand-back stays tainted).
ns.worldEntered = false   -- bar pieces first run at world entry: a bar addon after us takes the bars at login
local function Runs(mod)
    if not ModuleOn(mod.key) then return false end
    if mod.padLogin and ns.padSession then return false end
    if mod.barPiece and (not ns.worldEntered or (ns.BarsTaken and ns.BarsTaken())) then return false end
    return not (mod.padOff and ns.GamepadUI and ns.GamepadUI())
end

-- The interface switched since login while the loot window (its list laid for the login's interface, Windows/Loot.lua
-- PadList) or a padLogin or padHost module is on: only a reload swaps them.
function ns.PadSwapOwed()
    if ns.padSession == nil or not ns.GamepadUI then return false end
    if ns.GamepadUI() == ns.padSession then return false end
    if ns.ModuleInForce("lootWindow") then return true end
    for _, mod in ipairs(ns.modules) do
        if (mod.padLogin or mod.padHost) and ModuleOn(mod.key) then return true end
    end
    return false
end

-- Settings each module read in its last run (mod.reads, key to value; a table's entries in mod.inside, game settings in
-- mod.cvars): a change runs only the modules that read it. During a run ns.db is a reader noting each key; writes go
-- straight through. No record (an error) runs every pass.
local NIL_READ = {}
local realDb, reading, running
local dbReader = setmetatable({}, {
    __index = function(_, key)
        if reading then reading.db[key] = true end
        return realDb[key]
    end,
    __newindex = function(_, key, value) realDb[key] = value end,
})

-- ns.GetCVar and ns.GetCVarBool note theirs.
function ns.NoteCVarRead(name)
    if reading then reading.cvar[name] = true end
end

local function ReadInto(seen, fn, ...)
    local outer = reading
    if not outer then realDb, ns.db = ns.db, dbReader end
    reading = seen
    local ok = ns.SafeCall(fn, ...)
    reading = outer
    if outer then
        for key in pairs(seen.db) do outer.db[key] = true end
        for name in pairs(seen.cvar) do outer.cvar[name] = true end
    else
        ns.db = realDb
    end
    return ok
end

local function CVarNow(name)
    local value = ns.GetCVar(name)
    if value == nil then return NIL_READ end
    return value
end

-- A table's entries, one level down (a window's place is a new table each save).
local function Entries(t)
    local copy = {}
    for k, v in pairs(t) do copy[k] = v end
    return copy
end
local function SameEntries(t, copy)
    for k, v in pairs(t) do
        if copy[k] ~= v then return false end
    end
    for k in pairs(copy) do
        if t[k] == nil then return false end
    end
    return true
end

-- The values as the run left them.
local function Note(mod, seen)
    local reads, inside, cvars = mod.reads, mod.inside, mod.cvars
    for key in pairs(seen.db) do
        local value = realDb[key]
        if value == nil then value = NIL_READ end
        reads[key] = value
        inside[key] = type(value) == "table" and Entries(value) or nil
    end
    for name in pairs(seen.cvar) do cvars[name] = CVarNow(name) end
end

local function Step(mod)
    if Runs(mod) then mod.apply() else mod.restore() end
end

local function RunModule(mod)
    local seen, outer = { db = {}, cvar = {} }, running
    running = mod
    local ok = ReadInto(seen, Step, mod)
    running = outer
    if not ok then
        mod.reads = nil
        return
    end
    mod.reads, mod.inside, mod.cvars = wipe(mod.reads or {}), wipe(mod.inside or {}), wipe(mod.cvars or {})
    Note(mod, seen)
end

-- Work a module's run leaves for later (ns.Sched.Soon) counts as its run's reads.
function ns.PassReads(fn)
    local mod = running
    if not mod then return fn end
    return function(...)
        local seen, outer = { db = {}, cvar = {} }, running
        running = mod
        local ok = ReadInto(seen, fn, ...)
        running = outer
        if not ok then mod.reads = nil elseif mod.reads then Note(mod, seen) end
    end
end

-- named: keys a caller changed, for tables changed further down.
local function Stale(mod, named)
    local reads, inside = mod.reads, mod.inside
    if not reads then return true end
    for key, was in pairs(reads) do
        if named[key] then return true end
        local value = ns.db[key]
        if value == nil then value = NIL_READ end
        if value ~= was or (inside[key] and not SameEntries(value, inside[key])) then return true end
    end
    for name, was in pairs(mod.cvars) do
        if CVarNow(name) ~= was then return true end
    end
    return false
end

-- Modules move and re-level protected frames: a pass asked for in combat runs when it ends. A module that touches
-- nothing protected (inFight = true) runs now as well, so its toggle answers in a fight.
local applyAfterCombat, barsAfterCombat = false, false
local ran = {}
-- bars: the action bar's own modules (barPiece) and those the band's shape places (afterBars).
local function Pass(named, bars)
    if not ns.db or not ns.ready then return end
    wipe(ran)
    local fight = InCombatLockdown()
    if not fight then ns.WriteHeldCVars() elseif bars then barsAfterCombat = true else applyAfterCombat = true end
    for _, mod in ipairs(ns.modules) do
        if (mod.inFight or not fight) and (not bars or mod.barPiece or mod.afterBars)
            and (not named or Stale(mod, named)) then
            RunModule(mod)
            ran[#ran + 1] = mod
        end
    end
    if fight then return end
    -- Restores may still set needsReload; RELOAD_KEYS has the final word.
    if ns.ReloadAfterPass then ns.ReloadAfterPass() end
end

function ns.ApplyAll() Pass(nil) end
function ns.ApplyBars() Pass(nil, true) end
-- The dev addon's scope suite: what the last pass ran, and one module run alone.
function ns.PassRan() return ran end
ns.RunModule = RunModule

-- One module's pass alone, out of combat: a module catching up on what a fight refused it. The whole pass at a fight's
-- end cost a 60 to 90 ms frame at nearly every fight's end in a battleground (2026-12-02).
function ns.ApplyModule(key)
    if not ns.db or not ns.ready or InCombatLockdown() then return false end
    for _, mod in ipairs(ns.modules) do
        if mod.key == key then
            RunModule(mod)
            return true
        end
    end
    return false
end

-- Only the modules whose settings changed; keys may be empty (the values tell).
function ns.ApplyChanged(keys)
    local named = {}
    for i = 1, #keys do named[keys[i]] = true end
    Pass(named)
end

-- Per RELOAD_KEYS toggle: state at session start, last seen, and owed way ("on"/"off").
-- bookWired: spellbook key wired yet; askAfterCombat: a combat change is waiting.
local reload = { start = nil, seen = {}, owed = {}, bookWired = false, askAfterCombat = false }

-- Ticked and its parent in force, unless the rule sets own.
local function InForce(key)
    local rule = ns.RELOAD_KEYS[key]
    if rule and rule.own then return ns.db[key] ~= false end
    return ModuleOn(key)
end

-- Whether a toggle's replacement stands right now (public API): with a change still owed a reload, the session's start.
function ns.ModuleInForce(key)
    ToggleTree()
    if not ns.db or not (toggleOrder and toggleOrder[key]) then return false end
    if reload.owed[key] ~= nil and reload.start then return reload.start[key] == true end
    return ModuleOn(key)
end

-- Session snapshot, taken at login before the first pass.
local function TakeToggleStart()
    if reload.start or not ns.db then return end
    reload.start = {}
    for key in pairs(ns.RELOAD_KEYS) do
        local on = InForce(key)
        reload.start[key] = on
        reload.seen[key] = on
    end
end

-- After every pass, never in combat.
function ns.ReloadAfterPass()
    ns.needsReload = next(reload.owed) ~= nil
end

-- Options list order, then key.
local NO_ORDER = {}
local function ByToggleOrder(a, b)
    local order = toggleOrder or NO_ORDER
    local ra, rb = order[a.key] or 1000, order[b.key] or 1000
    if ra ~= rb then return ra < rb end
    return a.key < b.key
end
local function SortByToggleOrder(list)
    ToggleTree()
    table.sort(list, ByToggleOrder)
    return list
end

-- Toggles changed since the last look that owe a reload. A both-ways toggle back at its start
-- owes nothing (pins and wiring as built); turning an off-only one back on cancels its debt.
local function TakeReloadChanges()
    TakeToggleStart()
    local hits = {}
    if not reload.start then return hits end
    for key, rule in pairs(ns.RELOAD_KEYS) do
        local on = InForce(key)
        if on ~= reload.seen[key] then
            reload.seen[key] = on
            local way = on and "on" or "off"
            if rule.on and rule.off and on == reload.start[key] then
                reload.owed[key] = nil
            elseif rule[way] then
                reload.owed[key] = way
                hits[#hits + 1] = { key = key, text = rule[way] }
            elseif on == reload.start[key] then
                reload.owed[key] = nil
            end
        end
    end
    return SortByToggleOrder(hits)
end

function ns.ReloadOwed()
    return next(reload.owed) ~= nil
end

-- Owed reloads as { key, way }, in options list order.
function ns.ReloadOwedList()
    local list = {}
    for key, way in pairs(reload.owed) do list[#list + 1] = { key = key, way = way } end
    return SortByToggleOrder(list)
end

-- Popup text, capped at RELOAD_LINES; a child whose parent also changed rides the parent's line.
local RELOAD_LINES = 3
local function ReloadText(hits)
    local changed = {}
    for _, hit in ipairs(hits) do changed[hit.key] = true end
    local lines, more, said = {}, 0, {}
    for _, hit in ipairs(hits) do
        local parent = toggleParent and toggleParent[hit.key]
        if not (parent and changed[parent]) and not said[hit.text] then
            said[hit.text] = true
            if #lines < RELOAD_LINES then lines[#lines + 1] = hit.text else more = more + 1 end
        end
    end
    if more > 0 then lines[#lines + 1] = string.format(L["CORE_AND_N_MORE_THAT_A"], more) end
    return table.concat(lines, "\n\n")
end

-- Raw entry, not ns.ReloadPopup: this file loads before UI/Dialogs.lua.
StaticPopupDialogs["FOREVERCLASSICUI_RELOAD"] = {
    text = L["CORE_CLASSICUI_FOREVER_N_NX"],
    button1 = RELOADUI or "Reload Now",
    button2 = LATER or "Later",
    OnAccept = function() ns.ReloadForLayout() end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
    preferredIndex = 3,
}

-- Call after any toggle change; returns whether it asked. Deferred in combat: the pass waits
-- anyway and Reload Now there skips the layout work (ns.ReloadForLayout).
function ns.AskReloadIfNeeded()
    if InCombatLockdown() then
        reload.askAfterCombat = true
        return false
    end
    local hits = TakeReloadChanges()
    ns.needsReload = ns.ReloadOwed()
    if #hits > 0 then
        if StaticPopup_Show then StaticPopup_Show("FOREVERCLASSICUI_RELOAD", ReloadText(hits)) end
        return true
    end
    -- Nothing owed: drop a stale popup.
    if not ns.needsReload and StaticPopup_Hide then StaticPopup_Hide("FOREVERCLASSICUI_RELOAD") end
    return false
end

-- The player changed a toggle: run the pass, then ask for a reload if owed.
-- Told of every toggle, even one whose Apply waits for a fight's end; never polled.
local toggleWatchers = {}
function ns.OnToggle(fn)
    if type(fn) == "function" then toggleWatchers[#toggleWatchers + 1] = fn end
end

-- A radio row turned on turns the rest of its group off; the last one on stays on.
local function PickRadio(key)
    local group = ns.TOGGLE_RADIO and ns.TOGGLE_RADIO[key]
    if not group then return end
    local db = ns.db
    if db[key] ~= true then
        for i = 1, #group do
            if db[group[i]] == true then return end
        end
        db[key] = true
        return
    end
    for i = 1, #group do
        if group[i] ~= key then db[group[i]] = false end
    end
end

local function KeyEffects(key)
    -- One Bag is the Bags module's: with it off the game's Combined Bags stays the player's own.
    if key == "oneBag" and not ns.ModuleKeyOff("oneBag") then
        ns.SetCVarOrHold("combinedBags", ns.ModuleSetting("oneBag") == true and "1" or "0")
    end
    if key == "questLevels" then ns.SetCVarOrHold("showQuestLevel", ns.db.questLevels == true and "1" or "0") end
    if key == "questAutoTrack" then ns.SetCVarOrHold("autoQuestWatch", ns.db.questAutoTrack == true and "1" or "0") end
    if key == "hideHelpTips" then ns.SetCVarOrHold("hideHelptips", ns.db.hideHelpTips == true and "1" or "0") end
    if key == "questColors" and ns.OnForever() then
        ns.SetCVarOrHold("showQuestDifficultyColor", ns.db.questColors == true and "1" or "0")
    end
    if key == "plainNumbers" and not ns.ModuleKeyOff("plainNumbers") then
        ns.SetCVarOrHold("breakUpLargeNumbers", ns.ModuleSetting("plainNumbers") == true and "0" or "1")
    end
    if key == "platesOneSize" and ns.WritePlatesOneSize then ns.WritePlatesOneSize() end
    local coordCVar = ns.COORD_CVARS and ns.COORD_CVARS[key]
    if coordCVar then ns.SetCVarOrHold(coordCVar, ns.db[key] == true and "1" or "0") end
end

-- Keys changed at once (a toggle, a profile switch): their own effects, one pass, the watchers, the save.
-- full: every module runs (a profile switch).
function ns.TogglesChanged(changed, full)
    for i = 1, #changed do KeyEffects(changed[i]) end
    if full then ns.ApplyAll() else ns.ApplyChanged(changed) end
    for i = 1, #changed do
        for j = 1, #toggleWatchers do ns.SafeCall(toggleWatchers[j], changed[i]) end
    end
    -- Before the refresh so the window's footer sees the result.
    ns.AskReloadIfNeeded()
    -- The change may come from elsewhere (edit mode's bags dialog).
    if ns.RefreshOptionsWindow then ns.RefreshOptionsWindow() end
end

function ns.ToggleChanged(key)
    PickRadio(key)
    ns.TogglesChanged({ key })
end

-- Each save older than its version, in order; the last writes the newest dbVersion.
local function Migrate(saved)
    if saved < 3 then ns.KeepOldLook() elseif saved == 3 then ns.NoteBarsLook() end
    if saved < 6 then ns.HideThreatGlowNow() end
    if saved < 7 then ns.MarkEraScaleOffer() end
    if saved < 8 then ns.KeepGroupFinderEye() end
    if saved < 9 then ns.KeepBarArt() end
    if saved < 10 then ns.KeepLegacyIcon() end
    if saved < 11 then ns.OneTrackerChoice() end
    if saved < 12 then ns.FreeOptionsButton() end
    if saved < 13 then ns.FreeAddonBag() end
    if saved < 14 then ns.KeepAchievementsButton() end
    if saved < 15 then ns.KeepPieceSpots() end
    if saved < 16 then ns.OneProfTabsChoice() end
    if saved < 17 then ns.KeepQuestLogSingle() end
    if saved < 17 then ns.KeepMapNav() end
    if saved < 18 then ns.EyeSnapToDecide() end
    if saved < 19 then ns.KeepEnemyPlayerColor() end
    if saved < 19 then ns.BuffArrowChoice() end
    if saved < 19 then ns.KeepEliteNPCs() end
    if saved < 19 then ns.KeepGameWindowsOff() end
    if saved < 19 then ns.KeepOneBarLook() end
    if saved < 20 then ns.KeepOptionsButtonPick() end
    if saved < 21 then ns.KeepTexturedLook() end
    if saved < 22 then ns.OneBarAloneGone() end
    if saved < 23 then ns.NoteOneBarArt() end
    if saved < 24 then ns.KeepReagentSlot() end
    if saved < 25 then ns.KeepLootRollOff() end
    if saved < 26 then ns.DropWindowsSwitch() end
    if saved < 27 then ns.KeepSideBarSpot() end
    if saved < 29 then ns.SplitThemeParts() end
    if saved < 30 then ns.ShopOffRow() end
    if saved < 31 then ns.PaneShadeMiddle() end
    if saved < 32 then ns.OneKeyRingArtRow() end
    if saved < 33 then ns.PaneOnPaper() end
    if saved < 34 then ns.ProfTabsHidden() end
    if saved < 35 then ns.HideFinderWhoNow() end
    if saved < 37 then ns.PadAutorunStick() end
    if saved < 38 then ns.KeepBagsSpot() end
    if saved < 39 then ns.KeyRingShowPicks() end
    if saved < 41 then ns.BankBagsOn(saved) end
end

-- Our first frame: db loads and the post-combat pass runs before any other frame of ours sees the event.
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:RegisterEvent("UI_SCALE_CHANGED")
frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_REGEN_ENABLED" then
        if applyAfterCombat then
            applyAfterCombat, barsAfterCombat = false, false
            ns.ApplyAll()
        elseif barsAfterCombat then
            barsAfterCombat = false
            ns.ApplyBars()
        end
        -- A toggle changed in combat, weighed now that its pass has run.
        if reload.askAfterCombat then
            reload.askAfterCombat = false
            ns.AskReloadIfNeeded()
            if ns.RefreshOptionsWindow then ns.RefreshOptionsWindow() end
        end
        return
    end
    if event == "PLAYER_LOGOUT" then
        if ns.RepairSurnames then pcall(ns.RepairSurnames) end
        pcall(ns.RepairDamageNumbers)
        pcall(ns.GiveBackPlateStyle)
        pcall(ns.StoreProfile)
        -- Module addons the list turned off (or the whole suite): their game settings back, failed ones again.
        pcall(ns.ModulesLogout)
        -- Disabled in the addon list: the last chance to hand the UI back.
        if ns.BeingTurnedOff and ns.BeingTurnedOff() and ns.HandBack then pcall(ns.HandBack) end
        return
    end
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        ForeverClassicUIDB = ForeverClassicUIDB or {}
        ns.db = ForeverClassicUIDB
        -- Saved before this version (dbVersion 1): read before the defaults fill the gaps.
        local saved = next(ns.db) ~= nil and (ns.db.dbVersion or 1)
        ns.freshSettings = not saved
        local upgraded = saved and saved < 2
        local big = ns.db.defaultBarSize == true
        if saved then Migrate(saved) end
        ns.CopyDefaults(ns.db, ns.DB_DEFAULTS)
        -- Nothing of ours was ever zeroed on a fresh install: the game settings it holds are the player's own.
        if not saved then ns.db.surnamesRepaired, ns.db.damageNumbersRepaired = true, true end
        if upgraded then ns.KeepBarSize(big) end
        ns.BarSizeKey()
        ns.db.lastOutput = nil   -- stale keys from old saves
        ns.db.meterPanArt = nil
        ns.db.hideExtraBars = nil
        ns.db.searchOnlyMatches = nil
        ns.db.hideMapHelpButton = nil
        -- Crowd control left of the bar, gone after 0.30.0: its pick falls back to past the level.
        if ns.db.plateCCLeft == true and ns.db.plateCCAbove ~= true then ns.db.plateCCBeside = true end
        ns.db.plateCCLeft = nil
        -- Flat colour parts with no stone background, gone after 0.15.0.
        for _, key in ipairs({ "flatGryphons", "flatButtons", "flatUnitFrames", "flatMinimap", "flatNameplates" }) do
            ns.db[key] = nil
        end
        ns.db.capHeldLeft, ns.db.capHeldRight = nil, nil
        ns.KeepGameMicroButtons(saved)
        ns.ApplyPackage()
        -- The profile's One Bag, before the game reads Combined Bags at VARIABLES_LOADED: its bag code read clean after
        -- this write (dev bagmode probe, 2026-11-21).
        local oneBag = ns.ProfileOneBagWant(ns.LoadProfile())
        ns.KeyRingShowOwn()
        if oneBag and ns.ModuleDesired("Bags") ~= false then ns.SetCVar("combinedBags", oneBag) end
        -- The old default sat on the tracking spell; a dragged angle is never exactly 160.
        if ns.db.minimapCollectorAngle == 160 then ns.db.minimapCollectorAngle = nil end
        ns.MigrateMinimapShow(ns.db)
        ns.MergeMicroHide()
    elseif event == "PLAYER_LOGIN" then
        ns.ready = true
        ns.padSession = ns.GamepadUI() and true or false
        -- Toggles another addon sent before login (Options/Options.lua): settled before any module reads them.
        if ns.TellSwitches then ns.SafeCall(ns.TellSwitches) end
        OrderModules()
        for _, mod in ipairs(ns.modules) do
            if mod.init then ns.SafeCall(mod.init) end
        end
        TakeToggleStart()
        ns.ApplyAll()
        ns.OnEditMode(function() ns.QueueApply() end)
    else
        -- The bar pieces' first run, in the event itself: a reload in a fight is not yet in one here.
        if event == "PLAYER_ENTERING_WORLD" and not ns.worldEntered then
            ns.worldEntered = true
            ns.ApplyAll()
        end
        ns.QueueApply()
        if event == "PLAYER_ENTERING_WORLD" and not ns.layoutChecked and ns.FirstRun then
            ns.layoutChecked = true
            C_Timer.After(3, function()
                if ns.SelectClassicLayoutIfPending then ns.SelectClassicLayoutIfPending() end
                if ns.EraSizeOnFreshInstall then ns.EraSizeOnFreshInstall() end
                ns.FirstRun()
                if ns.OfferBarSize then ns.OfferBarSize() end
                if ns.OfferClassicLook then ns.OfferClassicLook() end
                if ns.OfferEraScale then ns.OfferEraScale() end
                if ns.OfferBandHandBack then ns.OfferBandHandBack() end
            end)
        end
    end
end)

-- Edit mode is watched, never hooked or listened to: our code in its callbacks taints the layout pass (party/raid, meter,
-- tracker). Its active flag flips only in the manager's OnShow/OnHide: a pure child hears both, answered the frame after.
local editWatchers = {}
local editWatched, editState
local function EditModeEdge()
    local open = ns.EditMode.Live()
    if open == editState then return end
    editState = open
    ns.EditMode.state = open
    for _, watcher in ipairs(editWatchers) do ns.SafeCall(watcher) end
end
local function QueueEditEdge()
    ns.Sched.NextFrame("core.editMode", EditModeEdge)
end
-- The manager is a load-time client frame; if a client lacks it yet, its addon's load makes the watcher.
local function WatchEditMode()
    if editWatched then return end
    local mgr = EditModeManagerFrame
    if not mgr then
        ns.EventFrame("ADDON_LOADED", function(self)
            if not EditModeManagerFrame then return end
            self:UnregisterAllEvents()
            WatchEditMode()
        end)
        return
    end
    editWatched = true
    -- Under its Border (the client marks it out of layout): the manager is a resize layout frame and counts its children.
    ns.Sched.OnVisible(mgr.Border or mgr, "core.editMode", QueueEditEdge)
    QueueEditEdge()
end
function ns.OnEditMode(fn)
    if type(fn) ~= "function" then return false end
    editWatchers[#editWatchers + 1] = fn
    if editState == nil then
        editState = ns.EditMode.Live()
        ns.EditMode.state = editState
        WatchEditMode()
    end
    return true
end

-- Last few blocked calls, printed by /fcui debug.
ns.blocked = {}
local watchdog = CreateFrame("Frame")
watchdog:RegisterEvent("ADDON_ACTION_BLOCKED")
watchdog:RegisterEvent("ADDON_ACTION_FORBIDDEN")
watchdog:SetScript("OnEvent", function(_, event, addon, func)
    if addon ~= ADDON and not ns.IsModuleAddon(addon) then return end
    table.insert(ns.blocked, 1, {
        event = event,
        func = tostring(func),
        when = date and date("%H:%M:%S") or "",
        combat = InCombatLockdown() and true or false,
        editMode = ns.EditMode.Live(),
    })
    for i = #ns.blocked, 6, -1 do table.remove(ns.blocked, i) end
    if ns.OfferStatus then ns.OfferStatus() end
end)

function ForeverClassicUI_OnAddonCompartmentClick()
    if ns.OpenOptions then ns.OpenOptions() end
end
