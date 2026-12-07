-- Offline test under Lua 5.4 for the action bars' part of the status report (Options/StatusBars.lua, the layout share
-- text in Core/EditMode.lua, their place in Options/Status.lua). A report of bars 4 and 5 moving in a fight took a round
-- of questions the report could answer itself (2026-12-06): which bars the game has on, each bar's record in the layout
-- against where it stands, and the layout's share text. The whole real files are loaded on a stub client.
-- Run from the addon root: lua tools/tests/status_bars_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 212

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
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a")
    handle:close()
    return text
end

------------------------------------------------------------------ the stub client and addon

local SECRET = {}
Enum = { EditModeActionBarSetting = { Orientation = 0, NumRows = 1, NumIcons = 2, IconSize = 3, IconPadding = 4 } }
function InCombatLockdown() return false end

local function Frame(name, fields)
    local f = fields or {}
    f.name = name
    function f:GetName() return self.name end
    function f:IsShown() return self.shown ~= false end
    function f:IsVisible() return self.shown ~= false end
    function f:GetPoint() return table.unpack(self.point or {}) end
    function f:GetWidth() return self.w or 0 end
    function f:GetHeight() return self.h or 0 end
    function f:GetScale() return self.scale or 1 end
    function f:GetEffectiveScale() return 0.9 end
    function f:GetAlpha() return self.alpha or 1 end
    function f:GetLeft() return self.left end
    function f:GetBottom() return self.bottom end
    function f:GetParent() return self.parent end
    return f
end

UIParent = Frame("UIParent")
local holder = Frame(nil, { alpha = 0.5 })
local slot = Frame(nil, { parent = holder })
local button4 = Frame("MultiBarRightButton1", { parent = slot, left = 1873.25, bottom = 640 })
MultiBarRight = Frame("MultiBarRight", { system = 1, systemIndex = 4, point = { "RIGHT", UIParent, "RIGHT", -5, -77 }, w = 45, h = 570,
    actionButtons = { button4 }, defaultSpot = true })
local main = Frame("MainActionBar", { system = 1, systemIndex = 1, point = { "BOTTOM", UIParent, "BOTTOM", 0, 45 }, w = 562, h = 45,
    actionButtons = { Frame("ActionButton1", { parent = Frame("MainActionBarContainer1"), left = 345, bottom = 12 }) }, defaultSpot = false })
-- A bar the layout has no record of, with no buttons, hidden; and one whose place the game holds back.
StanceBar = Frame("StanceBar", { system = 1, systemIndex = 11, shown = false })
PetActionBar = Frame("PetActionBar", { system = 1, systemIndex = 12, point = { SECRET, UIParent, "BOTTOM", 1, 2 }, w = SECRET })

local layout = { layoutName = "Mine", systems = {
    { system = 1, systemIndex = 4, isInDefaultPosition = true,
        anchorInfo = { point = "RIGHT", relativeTo = "UIParent", relativePoint = "RIGHT", offsetX = -5, offsetY = -77 },
        settings = { { setting = 0, value = 1 }, { setting = 1, value = 1 }, { setting = 2, value = 12 }, { setting = 9, value = 3 } } },
    { system = 1, systemIndex = 1, isInDefaultPosition = false, anchorInfo = { point = "BOTTOM", relativeTo = "UIParent", relativePoint = "BOTTOM",
        offsetX = 0, offsetY = 45 }, settings = {} },
    { system = 1, systemIndex = 12, isInDefaultPosition = true },
    { system = 3, systemIndex = 4, isInDefaultPosition = false },
} }
EditModeManagerFrame = { GetActiveLayoutInfo = function() return layout end }
local toggles = { true, false, true, true, false, false, false }
function GetActionBarToggles() return table.unpack(toggles, 1, 7) end
local shareCalls, shareText, shareFails = 0, string.rep("x", 1234), false
C_EditMode = { ConvertLayoutInfoToString = function(info)
    shareCalls = shareCalls + 1
    if shareFails then error("refused") end
    return info == layout and shareText or "other"
end }

local ns = {
    EMPTY = {},
    IsSecret = function(v) return v == SECRET end,
    Once = function() return true end,
    GetMainBar = function() return main end,
    band = { HolderOf = function(bar) return bar == MultiBarRight and holder or nil end },
}
assert(loadfile(ROOT .. "/Core/EditMode.lua"))("ClassicUIForever", ns)
-- The real default-spot reader wants the game's method on the frame.
for _, bar in ipairs({ MultiBarRight, main }) do
    function bar:IsInDefaultPosition() return self.defaultSpot end
end
assert(loadfile(ROOT .. "/Options/StatusBars.lua"))("ClassicUIForever", ns)

local function Lines() return table.concat(ns.StatusBarLines(), "\n") end
local function Has(text, piece) return text:find(piece, 1, true) ~= nil end

------------------------------------------------------------------ the bars' lines

local text = Lines()
Check(Has(text, "Action bars on in the game's options: 2 4 5 (of 2 to 8)"), "the bars the game has on, by number")
Check(Has(text, "Action Bar 4 (MultiBarRight): shown yes, default spot yes, RIGHT>UIParent.RIGHT -5.0,-77.0, 45.0x570.0 scale 1.00"),
    "a bar's live place, size and scale")
Check(Has(text, "    layout: default spot yes, RIGHT>UIParent.RIGHT -5.0,-77.0; Orientation 1, NumRows 1, NumIcons 12, 9 3"),
    "its record in the layout with its settings by name (a setting with no name by its number)")
Check(Has(text, "    first button MultiBarRightButton1 in our slot, seen yes, at 1873.2,640.0 scale 0.90; our holder shown yes alpha 0.50"),
    "its first button, in our slot, and our holder")
Check(Has(text, "Action Bar 1 (MainActionBar): shown yes, default spot no, BOTTOM>UIParent.BOTTOM 0.0,45.0"), "bar 1 is whichever frame the client has")
Check(Has(text, "    layout: default spot no, BOTTOM>UIParent.BOTTOM 0.0,45.0; no settings"), "a record with no settings says so")
Check(Has(text, "    first button ActionButton1 on MainActionBarContainer1, seen yes, at 345.0,12.0 scale 0.90"), "a button on the game's own frame names it")
Check(not Has(text, "ActionButton1 on MainActionBarContainer1, seen yes, at 345.0,12.0 scale 0.90; our holder"), "and no holder is claimed for it")
Check(Has(text, "Stance Bar (StanceBar): shown no, default spot ?, no anchor"), "a hidden bar with no anchor and no default-spot reading")
Check(Has(text, "    layout: no record of this bar"), "a bar the layout holds no record of")
Check(Has(text, "    first button: none"), "a bar with no buttons")
Check(Has(text, "Pet Bar (PetActionBar): shown yes, default spot ?, held, heldx0.0 scale 1.00"), "values the game holds back read held, no error")
Check(Has(text, "    layout: default spot yes, no anchor; no settings"), "a record with no anchor and no settings")
Check(not Has(text, "Action Bar 2"), "a bar the client lacks has no lines")

-- Unreadable pieces.
local kept = EditModeManagerFrame
EditModeManagerFrame = nil
text = Lines()
Check(Has(text, "    layout: unreadable") and Has(text, "Action Bar 4 (MultiBarRight): shown yes"), "no layout to read: said per bar, the live lines stay")
EditModeManagerFrame = kept
local keptToggles = GetActionBarToggles
GetActionBarToggles = nil
Check(Has(Lines(), "Action bars on in the game's options: unreadable"), "a client without the toggles call")
GetActionBarToggles = function() return SECRET end
Check(Has(Lines(), "Action bars on in the game's options: held"), "toggles the game holds back")
GetActionBarToggles = function() return false, false end
Check(Has(Lines(), "Action bars on in the game's options: none (of 2 to 3)"), "none on")
GetActionBarToggles = keptToggles
ns.band = nil
text = Lines()
Check(Has(text, "    first button MultiBarRightButton1 on unnamed, seen yes") and not Has(text, "our holder"), "the Action Bars module off: no holder, no error")

------------------------------------------------------------------ the layout's share text

local share = ns.StatusLayoutText()
Check(#share == 2 and share[1] == "Edit mode layout text (1234 characters, on the next line):" and share[2] == shareText,
    "the share text with its length before it")
shareFails = true
share = ns.StatusLayoutText()
Check(#share == 1 and share[1] == "Edit mode layout text: not readable now", "the game refusing the call: said, no error")
shareFails = false
shareText = SECRET
Check(ns.StatusLayoutText()[1] == "Edit mode layout text: not readable now", "a text the game holds back: said")
shareText = ""
Check(ns.StatusLayoutText()[1] == "Edit mode layout text: not readable now", "an empty text: said")
C_EditMode = nil
Check(ns.StatusLayoutText()[1] == "Edit mode layout text: not readable now", "a client without the call: said")
Check(ns.LayoutShareText(nil) == nil, "no layout: nothing")

------------------------------------------------------------------ their place in the report, and the hint

local status = Read("Options/Status.lua")
local bars = status:find("for _, line in ipairs(ns.StatusBarLines()) do Add(line) end", 1, true)
local last = status:find("for _, line in ipairs(ns.StatusLayoutText()) do Add(line) end", 1, true)
local stopped = status:find('Add("Stopped after errors this session:")', 1, true)
local done = status:find('return table.concat(lines, "\\n")', 1, true)
Check(bars and last and stopped and done and bars < stopped and stopped < last and last < done,
    "the bars' lines stand in the report and the share text is its last part")
local listed = false
for _, file in ipairs(dofile(ROOT .. "/tools/tests/toc_list.lua")(ROOT).files) do
    if file == "Options/StatusBars.lua" then listed = true end
end
Check(listed, "the new file is in a load list")

-- No screenshot offered: one of the first lines was taken for the whole report.
for _, lang in ipairs({ "enUS", "deDE", "esES", "frFR", "itIT" }) do
    local hint = Read("Locales/" .. lang .. ".lua"):match('L%["OPTWIN_REPORTING_A_BUG_TAKE_A"%] = "([^\n]*)"')
    Check(hint ~= nil, lang .. ": the hint is there")
    if hint then
        local lower = hint:lower()
        Check(not lower:find("screenshot", 1, true) and not lower:find("captura", 1, true) and not lower:find("capture", 1, true),
            lang .. ": the hint offers no screenshot")
        Check(lower:find("ctrl+c", 1, true) ~= nil or lower:find("strg+c", 1, true) ~= nil, lang .. ": it still says how to copy")
    end
end

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("status_bars_test: all checks passed")
