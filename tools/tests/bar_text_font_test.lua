-- Offline test under Lua 5.4 for another addon's font on the action buttons' key text and macro names
-- (Modules/ClassicUIForever_ActionBars/Buttons.lua PutFont, FontTaken). A button's width drifts by a hair as its bar is
-- placed; that read as a new size, and our font went back over the other addon's on those bars. Entered through the
-- module's own apply and restore and the key text size option, with our real setters.
-- Run from the addon root: lua tools/tests/bar_text_font_test.lua (CI runs every tools/tests/*_test.lua).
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

function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function CreateFrame() return {} end

-- A text as the client keeps it: the thick outline reads back with the plain one beside it, the size a hair off.
local function Text(file, size, flags)
    local text = { font = { file, size, flags }, w = 36, h = 10, sets = 0, alpha = 1 }
    function text:GetFont() return self.font[1], self.font[2], self.font[3] end
    function text:SetFont(f, s, fl)
        if fl == "THICKOUTLINE, MONOCHROME" then fl = "OUTLINE, THICKOUTLINE, MONOCHROME" end
        self.font = { f, s + 0.00001, fl or "" }
        self.sets = self.sets + 1
    end
    function text:GetWidth() return self.w end
    function text:GetHeight() return self.h end
    function text:SetSize(w, h) self.w, self.h = w, h end
    function text:GetAlpha() return self.alpha end
    function text:SetAlpha(a) self.alpha = a end
    return text
end
local FRIZ, ARIAL, THEIRS = "Fonts\\FRIZQT__.TTF", "Fonts\\ARIALN.TTF", "Interface\\AddOns\\Other\\Expressway.ttf"
local THICK = "OUTLINE, THICKOUTLINE, MONOCHROME"

local module
local ns = { db = { classicBar = true, keyTextSize = 12, squareIcons = true }, EMPTY = {},
    IsSecret = function() return false end, AnySecret = function() return false end }
assert(loadfile(ROOT .. "/Core/Setters.lua"))("ClassicUIForever", ns)
local function Nothing() end
ns.RegisterModule = function(_, mod) module = mod end
ns.ClassicBarActive = function() return true end
ns.ThemeName, ns.SetButtonTex, ns.SetTex, ns.EachState, ns.OnToggle = Nothing, Nothing, Nothing, Nothing, Nothing
ns.EventFrame = function() return {} end
ns.Sched = { OnFrame = function() return { Wake = Nothing, Sleep = Nothing, Kick = Nothing } end, Attach = Nothing }
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_ActionBars/Buttons.lua"))("ClassicUIForever", ns)

local function Button()
    local button = { HotKey = Text(ARIAL, 12, "OUTLINE"), Name = Text(FRIZ, 10, ""), width = 45 }
    function button:GetWidth() return self.width end
    function button:GetName() return "ActionButton1" end
    return button
end
local button, other = Button(), Button()
MainActionBar = { actionButtons = { button, other }, GetName = function() return "MainActionBar" end }
local key, name = button.HotKey, button.Name
local function Holds(text, file, size, flags)
    return text.font[1] == file and math.abs(text.font[2] - size) < 0.01 and text.font[3] == flags
end

module.apply()
Check(Holds(key, ARIAL, 15, THICK) and Holds(name, FRIZ, 12.5, ""), "a load dresses the key text and the name")

-- The widths read in the game: no new size, so nothing is set.
local sets = key.sets + name.sets
for _, width in ipairs({ 45.000004, 45.000141, 44.999851, 44.999973 }) do
    button.width = width
    module.apply()
end
Check(key.sets + name.sets == sets, "a width a hair off sets nothing")

-- The other addon sets its font on the first button.
key:SetFont(THEIRS, 10, "OUTLINE")
name:SetFont(THEIRS, 10, "OUTLINE")
button.width = 45
module.apply()
Check(Holds(key, THEIRS, 10, "OUTLINE") and Holds(name, THEIRS, 10, "OUTLINE"), "its font holds through another pass")
button.width, other.width = 36, 36
module.apply()
Check(Holds(key, THEIRS, 10, "OUTLINE") and Holds(name, THEIRS, 10, "OUTLINE"), "its font holds when the button's size does change")
Check(math.abs(name.w - 36) < 0.01, "the name's box still follows the button")
Check(Holds(other.HotKey, ARIAL, 12, THICK) and Holds(other.Name, FRIZ, 10, ""), "a button it left alone follows the new size")
ns.SetKeyTextSize(18)
Check(Holds(key, THEIRS, 10, "OUTLINE"), "our key text size leaves its font alone")
Check(Holds(other.HotKey, ARIAL, 18, THICK), "our key text size still sizes a text of ours")

-- Our skin off and on again.
module.restore()
Check(Holds(key, THEIRS, 10, "OUTLINE") and Holds(name, THEIRS, 10, "OUTLINE"), "handed back, its font stays")
Check(Holds(other.HotKey, ARIAL, 12, "OUTLINE") and Holds(other.Name, FRIZ, 10, ""), "handed back, a text of ours is the client's")
module.apply()
Check(Holds(key, THEIRS, 10, "OUTLINE") and Holds(name, THEIRS, 10, "OUTLINE"), "dressed again, its font stays")
Check(Holds(other.HotKey, ARIAL, 18, THICK), "dressed again, a text of ours is ours")

-- Only the size or only the outline changed: the player's pick as well.
other.HotKey:SetFont(ARIAL, 9, THICK)
other.Name:SetFont(FRIZ, 10, "OUTLINE")
other.width = 45
module.apply()
Check(Holds(other.HotKey, ARIAL, 9, THICK) and Holds(other.Name, FRIZ, 10, "OUTLINE"), "a size or an outline of its own is kept too")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("bar_text_font_test: ok")
