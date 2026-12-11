-- Offline test under Lua 5.4 for #322 (Modules/ClassicUIForever_Windows/ProfessionsHost.lua, Core/Core.lua
-- ns.HoldOffWhile, Options/Options.lua Held, Options/OptionsWindow.lua O.RefreshRows). A player with SkillUp Forever
-- on: our single pane professions window showed that addon's wide frame behind it and broke after some use. The
-- author, 2026-12-11: with SkillUp Forever on and no classic skin of ours for it alongside, the Professions book and
-- Profession windows toggles are forced off. The saved settings stay the player's.
-- Run from the addon root: lua tools/tests/skillup_host_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end
local function Read(path)
    local handle = io.open(ROOT .. "/" .. path, "r")
    if not handle then return nil end
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end
local function Cut(text, from, upto)
    local a = assert(text:find(from, 1, true), from)
    local b = assert(text:find(upto, a, true), upto)
    return text:sub(a, b + #upto - 1)
end

------------------------------------------------------------------ the rule: SkillUp Forever on, no skin of ours

local HOST, SKIN = "SkillUpForever", "ClassicUIForever_SkillUpForever"
local hostSrc = Read("Modules/ClassicUIForever_Windows/ProfessionsHost.lua")
Check(hostSrc ~= nil, "Modules/ClassicUIForever_Windows/ProfessionsHost.lua is there")

-- A session: which addons the list has on for this character, which are installed, which are loaded already.
local function Session(on, installed, loaded, guid, messages)
    local holds, printed, login = {}, {}, nil
    local ns = { L = setmetatable({}, { __index = function(_, key) return key end }), db = { addonMessages = messages },
        HoldOffWhile = function(key, fn) holds[key] = fn end,
        EventFrame = function(_, fn) login = fn return { UnregisterAllEvents = function() end } end,
        Print = function(line) printed[#printed + 1] = line end }
    local env = setmetatable({ ns = ns,
        C_AddOns = {
            IsAddOnLoaded = function(name) return loaded[name] == true end,
            GetAddOnInfo = function(name) return name, name, "", installed[name] == true, (not installed[name]) and "MISSING" or nil end,
            GetAddOnEnableState = function(name) return on[name] and 2 or 0 end,
        },
        UnitGUID = function() return guid end,
        C_Timer = { After = function(_, fn) fn() end } }, { __index = _G })
    assert(load(hostSrc, "@ProfessionsHost.lua", "t", env))("ClassicUIForever", ns)
    return holds, printed, function() login({ UnregisterAllEvents = function() end }) end, on
end

if hostSrc then
    local both = { [HOST] = true, [SKIN] = true }
    local holds, printed, Login = Session({ [HOST] = true }, { [HOST] = true }, {}, "Player-1", true)
    Check(type(holds.professionsBook) == "function" and type(holds.tradeSkill) == "function",
        "both toggles are held: the Professions book and the Profession windows")
    Check(holds.professionsBook and holds.professionsBook() == "HOST_SKILLUP_HELD" and holds.tradeSkill() == "HOST_SKILLUP_HELD",
        "SkillUp Forever on for this character, no skin of ours: held off, with the reason")
    Login()
    Check(#printed == 1 and printed[1] == "|cffff4040HOST_SKILLUP_SAID|r", "said once at login, in red (" .. tostring(printed[1]) .. ")")

    holds, printed, Login = Session({ [HOST] = true }, { [HOST] = true }, {}, "Player-1", false)
    Login()
    Check(#printed == 0 and holds.professionsBook() ~= nil, "with the addon's login lines off: held all the same, nothing said")

    holds = Session(both, both, {}, "Player-1", true)
    Check(holds.professionsBook() == nil, "with our skin for it on alongside: the Professions book is ours again")
    local stands, quiet = holds.tradeSkill()
    Check(stands ~= nil and quiet == true, "and our Profession windows stand down quietly for its window in our look")

    holds, printed, Login = Session({}, {}, {}, "Player-1", true)
    Login()
    Check(holds.professionsBook() == nil and #printed == 0, "no SkillUp Forever: not held, nothing said")

    holds = Session({}, { [HOST] = true }, {}, "Player-1", true)
    Check(holds.professionsBook() == nil, "installed but off for this character: not held")

    holds = Session({ [HOST] = true }, {}, {}, "Player-1", true)
    Check(holds.professionsBook() == nil, "ticked in the list but not installed: not held")

    holds = Session({}, {}, { [HOST] = true }, nil, true)
    Check(holds.professionsBook() ~= nil, "loaded already, before the character is known: held")

    -- What loads cannot change in a session: the list ticked off later does not turn ours on half way.
    local on = { [HOST] = true }
    holds = Session(on, { [HOST] = true }, {}, "Player-1", true)
    Check(holds.professionsBook() ~= nil, "held as the session starts")
    on[HOST] = nil
    Check(holds.professionsBook() ~= nil, "the list unticked mid-session: still held till the interface loads again")
end
-- The author, 2026-12-11, of the reason on the row: "why doesnt it mention our addon?" Both texts name our skin for
-- it, by the name a player finds it under.
if hostSrc then
    local said = {}
    local env = setmetatable({ ns = { L = { HOST_SKILLUP_HELD = "held without %s", HOST_SKILLUP_SAID = "said without %s" },
        db = { addonMessages = true }, HoldOffWhile = function(key, fn) said[key] = fn end,
        EventFrame = function(_, fn) said.login = fn end, Print = function(line) said.line = line end },
        C_AddOns = { IsAddOnLoaded = function(name) return name == HOST end }, UnitGUID = function() return "Player-1" end,
        C_Timer = { After = function(_, fn) fn() end } }, { __index = _G })
    assert(load(hostSrc, "@ProfessionsHost.lua", "t", env))("ClassicUIForever", env.ns)
    local project = "ClassicUI Forever: SkillUp Forever Classic Skin"
    Check(said.professionsBook() == "held without " .. project, "the row's reason names our skin: " .. tostring(said.professionsBook()))
    said.login({ UnregisterAllEvents = function() end })
    Check(said.line == "|cffff4040said without " .. project .. "|r", "the login line names our skin: " .. tostring(said.line))
end
for _, lang in ipairs({ "enUS", "deDE", "frFR", "itIT", "esES" }) do
    local text = Read("Locales/" .. lang .. ".lua") or ""
    for _, key in ipairs({ "HOST_SKILLUP_HELD", "HOST_SKILLUP_SAID" }) do
        local line = text:match('L%["' .. key .. '"%] = "([^"]*)"') or ""
        Check(select(2, line:gsub("%%s", "")) == 1 and line:find("SkillUp Forever", 1, true) ~= nil,
            lang .. " " .. key .. " has one place for our skin's name")
    end
end
-- The author, the same day, the skin not yet out: "we should just say the skin is coming soon." Neither text may send
-- a player looking for an addon that cannot be had yet.
local SOON = { enUS = "coming soon", deDE = "erscheint bald", frFR = "arrive bientôt", itIT = "arriverà presto", esES = "llegará pronto" }
for lang, soon in pairs(SOON) do
    local text = Read("Locales/" .. lang .. ".lua") or ""
    for _, key in ipairs({ "HOST_SKILLUP_HELD", "HOST_SKILLUP_SAID" }) do
        local line = text:match('L%["' .. key .. '"%] = "([^"]*)"') or ""
        Check(line:find(soon, 1, true) ~= nil, lang .. " " .. key .. " says our skin is coming soon")
        Check(line:find("%%s[^,]") == nil, lang .. " " .. key .. " names the skin only as what is coming")
    end
end
local toc = Read("Modules/ClassicUIForever_Windows/ClassicUIForever_Windows.toc") or ""
Check(toc:find("\nProfessionsHost.lua\nProfessionsBook.lua\n", 1, true) ~= nil, "the rule loads before the book and the windows it holds")

------------------------------------------------------------------ held off: the module does not run, the setting stays

local core = Read("Core/Core.lua")
local hasHold = core:find("function ns.HoldOffWhile(key, fn)", 1, true) ~= nil
Check(hasHold, "ns.HoldOffWhile exists")
if hasHold then
    local ns = { db = { professionsBook = true, profBookBig = true, tradeSkill = true, questLog = true },
        PackageRuns = function() return true end,
        TOGGLES = { { "professionsBook" }, { "profBookBig", parent = "professionsBook" }, { "tradeSkill" }, { "questLog" } } }
    local chunk = Cut(core, "local toggleParent, toggleOrder, toggleNeeds", "ns.worldEntered = false")
    local a = assert(chunk:find("-- A module whose pieces the gamepad interface", 1, true))
    local ModuleOn = assert(load(chunk:sub(1, a - 1) .. "return ModuleOn", "@Core.lua", "t", setmetatable({ ns = ns }, { __index = _G })))()
    Check(ModuleOn("professionsBook") and ModuleOn("profBookBig") and ModuleOn("tradeSkill"), "nothing held: all three run")
    local held = true
    ns.HoldOffWhile("professionsBook", function() return held and "the reason" or nil end)
    Check(ns.KeyHeldOff("professionsBook") == "the reason", "the reason can be read")
    Check(ModuleOn("professionsBook") == false, "held off: the Professions book does not run")
    Check(ModuleOn("profBookBig") == false, "nor anything under it")
    Check(ModuleOn("tradeSkill") == true and ModuleOn("questLog") == true, "what is not held runs as before")
    Check(ns.db.professionsBook == true and ns.db.profBookBig == true, "the saved settings stay the player's")
    held = false
    Check(ModuleOn("professionsBook") == true and ModuleOn("profBookBig") == true, "no longer held: back as saved")
    -- A quiet hold: the module stands down, nothing is said on its row.
    ns.HoldOffWhile("tradeSkill", function() return "our skin", true end)
    Check(ModuleOn("tradeSkill") == false, "a quiet hold: the module does not run")
    Check(ns.KeyHeldOffReason("tradeSkill") == nil, "and its row has no reason to show")
    Check(ns.KeyHeldOffReason("professionsBook") == nil, "a hold let go has none either")
    held = true
    Check(ns.KeyHeldOffReason("professionsBook") == "the reason", "a plain hold shows its reason")
end

------------------------------------------------------------------ the options: refused, unchecked, grayed, with the reason

local options = Read("Options/Options.lua")
do
    local reason
    local ns = { KeyHeldOffReason = function(key) return key == "professionsBook" and reason or nil end }
    local Held = assert(load(Cut(options, "local holds = {}", "\nend\n") .. "return Held, ns.HoldToggle", "@Options.lua", "t",
        setmetatable({ ns = ns }, { __index = _G })))()
    reason = "the reason"
    Check(Held("professionsBook", true) == "the reason", "turning it on by command is refused with the reason")
    Check(Held("professionsBook", false) == nil, "turning it off is nobody's to refuse")
    Check(Held("tradeSkill", true) == nil, "another toggle is free")
    ns.HoldToggle("groupFinder", function(on) return on == false and "kept on" or nil end)
    Check(Held("groupFinder", false) == "kept on", "a toggle's own hold still answers")
end

local window = Read("Options/OptionsWindow.lua")
do
    local heldKey = "professionsBook"
    local ns = { db = { professionsBook = true, profBookBig = true, questLog = true },
        KeyHeldOffReason = function(key) return key == heldKey and "the reason" or nil end,
        ModuleKeyOff = function() return false end }
    local O = { OffByOn = function() return false end }
    assert(load(Cut(window, "function O.RefreshRows(built)", "\nend\n"), "@OptionsWindow.lua", "t",
        setmetatable({ ns = ns, O = O }, { __index = _G })))()
    local function Row(key, parent)
        local row = { key = key, parent = parent, text = { SetFontObject = function() end } }
        function row:SetChecked(on) self.checked = on end
        function row:SetEnabled(on) self.enabled = on end
        return row
    end
    local book, big, quest = Row("professionsBook"), Row("profBookBig", "professionsBook"), Row("questLog")
    O.RefreshRows({ rows = { book, big, quest }, parentOf = {} })
    Check(book.checked == false and book.enabled == false, "the held row shows unchecked and grayed")
    Check(big.enabled == false, "the rows under it are grayed")
    Check(quest.checked == true and quest.enabled == true, "another row is as before")
    heldKey = nil
    O.RefreshRows({ rows = { book, big, quest }, parentOf = {} })
    Check(book.checked == true and book.enabled == true and big.enabled == true, "no longer held: the rows as saved")
end
local rows = Read("Options/OptionsRows.lua")
-- The author, 2026-12-11, of the reason in the tooltip's gold: "the text needs to be red for any text that isnt
-- standard, and caused by not having the addon."
Check(rows:find("local HELD_OFF_RED = { 1, 0.25, 0.25 }", 1, true) ~= nil
    and rows:find("{ TipHeldOff, HELD_OFF_RED[1], HELD_OFF_RED[2], HELD_OFF_RED[3], true }", 1, true) ~= nil,
    "the grayed row's tooltip gives the reason, in red")

if failed > 0 then
    print(string.format("skillup host: %d failed", failed))
    os.exit(1)
end
print("skillup host: ok")
