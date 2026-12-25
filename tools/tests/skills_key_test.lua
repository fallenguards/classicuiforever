-- Offline test under Lua 5.4 for the Skills key (#316: Era opens the Skills pane by a key, Forever had none to set).
-- Bindings.xml lists one row in the game's key menu with no key of its own, so no player's key is ever changed; the
-- row's script (run here as the game runs it) opens the character sheet on its Skills page, and shuts it from there.
-- With our real panel calls (UI/WindowPanels.lua), the red line (UI/Dialogs.lua) and the English label's file.
-- Run from the addon root: lua tools/tests/skills_key_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

local function Read(path)
    local handle = io.open(ROOT .. path, "r")
    if not handle then return nil end
    local text = handle:read("a")
    handle:close()
    return text
end

---------------------------------------------------------------- the row in the game's key menu

local ROW = "CLASSICUIFOREVER_TOGGLESKILLS"
local xml = Read("/Bindings.xml") or ""
Check(xml ~= "", "the addon has a Bindings.xml for the game's key menu")
local rows, attrs, script = 0, nil, nil
for a, body in xml:gmatch("<Binding%s+([^>]-)>(.-)</Binding>") do
    rows = rows + 1
    if a:find('name="' .. ROW .. '"', 1, true) then attrs, script = a, body end
end
Check(rows == 1 and script ~= nil, "one row, the Skills key")
Check(attrs ~= nil and attrs:find('category="BINDING_HEADER_CLASSICUIFOREVER"', 1, true) ~= nil, "the row is under our own heading")
Check(not xml:lower():find("default", 1, true), "the row comes with no key of its own")

---------------------------------------------------------------- the game, as far as the key reaches

local fight, protected, said, sounds = false, false, 0, 0
local calls = { show = 0, hide = 0, bind = 0 }
function InCombatLockdown() return fight end
UIParent = {}
UIErrorsFrame = { AddMessage = function() said = said + 1 end }
ERR_NOT_IN_COMBAT = "You can't do that while in combat"
SOUNDKIT = { IG_CHARACTER_INFO_TAB = 1 }
function PlaySound() sounds = sounds + 1 end
for _, name in ipairs({ "SetBinding", "SetBindingClick", "SetOverrideBinding", "SetOverrideBindingClick", "SaveBindings" }) do
    _G[name] = function() calls.bind = calls.bind + 1 end
end

local function Page()
    local page = { shown = false }
    function page:IsShown() return self.shown end
    function page:Show() self.shown = true end
    function page:Hide() self.shown = false end
    return page
end
CHARACTERFRAME_SUBFRAMES = { "PaperDollFrame", "ReputationFrame", "SkillsFrame" }
for _, name in ipairs(CHARACTERFRAME_SUBFRAMES) do _G[name] = Page() end

CharacterFrame = { shown = false, refreshed = 0 }
function CharacterFrame:IsShown() return self.shown end
function CharacterFrame:Show() self.shown = true end
function CharacterFrame:Hide() self.shown = false end
function CharacterFrame:IsProtected() return protected end
function CharacterFrame:GetName() return "CharacterFrame" end
function CharacterFrame:GetNumPoints() return 0 end
function CharacterFrame:RefreshDisplay() self.refreshed = self.refreshed + 1 end
-- As the game's: the named page up, every other one away.
function CharacterFrame:ShowSubFrame(name)
    self.activeSubframe = name
    for _, page in ipairs(CHARACTERFRAME_SUBFRAMES) do
        if page == name then _G[page]:Show() else _G[page]:Hide() end
    end
end
function ShowUIPanel(frame)
    calls.show = calls.show + 1
    frame:Show()
end
function HideUIPanel(frame)
    calls.hide = calls.hide + 1
    frame:Hide()
end

---------------------------------------------------------------- our code

local function Nothing() end
local ns = setmetatable({
    L = {}, windowRawShown = {}, windowParts = {},
    GamepadUI = function() return false end, GamepadHolds = function() return false end,
    AnySecret = function() return false end, NewFrame = function() return {} end,
    GameRow = function() return 16, -116 end, WindowRowShift = function() return 0, 0 end,
}, { __index = function() return Nothing end })
assert(loadfile(ROOT .. "/Locales/enUS_Windows.lua"))("ClassicUIForever", ns)
assert(loadfile(ROOT .. "/UI/WindowPanels.lua"))("ClassicUIForever", ns)
local dialogs = Read("/UI/Dialogs.lua")
local from = dialogs:find("function ns.SayNotInCombat()", 1, true)
local to = from and dialogs:find("\nend", from, true)
assert(from and to, "UI/Dialogs.lua: the red line is in the file")
assert(load("local ns = ...\n" .. dialogs:sub(from, to + 4)))(ns)
local keysFile = loadfile(ROOT .. "/UI/Keys.lua")
Check(keysFile ~= nil, "UI/Keys.lua is there")
if keysFile then keysFile("ClassicUIForever", ns) end

Check(BINDING_HEADER_CLASSICUIFOREVER == "ClassicUI Forever", "the heading is the addon's name")
Check(_G["BINDING_NAME_" .. ROW] == "Toggle Skills Pane", "the row has its label")
for _, lang in ipairs({ "enUS", "deDE", "esES", "frFR", "itIT" }) do
    local text = Read("/Locales/" .. lang .. "_Windows.lua") or ""
    Check(text:find('L["KEY_SKILLS"] = "', 1, true) ~= nil, lang .. " has the row's label")
end
local loaded = false
for _, file in ipairs(dofile(ROOT .. "/tools/tests/toc_list.lua")(ROOT).files) do
    if file == "UI/Keys.lua" then loaded = true end
end
Check(loaded, "the game loads UI/Keys.lua")

-- The key pressed: the row's own script, as the game runs it.
local press = script and load(script) or Nothing
local function Reset(up, page)
    CharacterFrame.shown, CharacterFrame.refreshed = up, 0
    CharacterFrame:ShowSubFrame(page or "PaperDollFrame")
    calls.show, calls.hide, said, sounds = 0, 0, 0, 0
    for frame in pairs(ns.windowRawShown) do ns.windowRawShown[frame] = nil end
end

---------------------------------------------------------------- out of a fight

fight, protected = false, false
Reset(false)
press()
Check(CharacterFrame.shown and SkillsFrame.shown and not PaperDollFrame.shown, "sheet shut: the key opens it on the Skills page")
Check(calls.show == 1, "opened through the game's panel call")
Check(CharacterFrame.refreshed == 1, "the sheet's title and tabs follow the page")
press()
Check(not CharacterFrame.shown and calls.hide == 1, "on the Skills page: the same key shuts the sheet")

Reset(true, "ReputationFrame")
press()
Check(CharacterFrame.shown and SkillsFrame.shown and not ReputationFrame.shown, "sheet up on another page: the key turns to Skills")
Check(calls.show == 0 and calls.hide == 0, "turning the page neither opens nor shuts the sheet")
Check(sounds == 1, "turning the page plays the tab's sound")

---------------------------------------------------------------- in a fight

fight, protected = true, false
Reset(false)
press()
Check(CharacterFrame.shown and SkillsFrame.shown, "in a fight, a sheet the game does not protect opens on Skills")
Check(calls.show == 0, "in a fight it is shown raw: the game refuses an addon its panel call")
press()
Check(not CharacterFrame.shown and calls.hide == 0, "in a fight the same key shuts it, raw too")

fight, protected = true, true
Reset(false)
press()
Check(not CharacterFrame.shown and PaperDollFrame.shown, "in a fight, a sheet the game protects is left as it is")
Check(said == 1, "and that is said in red")
Reset(true, "SkillsFrame")
press()
Check(CharacterFrame.shown and said == 1, "a protected sheet up in a fight stays up, said in red")

---------------------------------------------------------------- nothing to open, and no key taken

fight, protected = false, false
Reset(false)
SkillsFrame.hidden = true
press()
Check(not CharacterFrame.shown, "a Skills page the game has switched off is not opened")
SkillsFrame.hidden = nil
local page = SkillsFrame
SkillsFrame = nil
local ok = pcall(press)
Check(ok and not CharacterFrame.shown, "a client with no Skills page: the key does nothing, without an error")
SkillsFrame = page
Check(calls.bind == 0, "no key is bound or saved by our code")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("skills_key_test: all checks passed")
