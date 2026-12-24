-- Offline test under Lua 5.4 for the macro name on action buttons (Modules/ClassicUIForever_ActionBars/Buttons.lua
-- NameText, UnNameText). Classic Era draws it 10 high on a 36 px button, in a box as wide as the button; the client's
-- button is 45 with the name still 10 high and 36 wide, so at Era's button size it came out 8 high in a 29 px box (a
-- player's report: too small, and it does not fit). The name grows with the slot, as the key text does, and goes
-- back to the client's as the button is handed back.
-- Run from the addon root: lua tools/tests/button_name_text_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

local source = assert(io.open(ROOT .. "/Modules/ClassicUIForever_ActionBars/Buttons.lua")):read("a")
-- The two functions with the tables they keep, and the skin's own lines that call them.
local block = source:match("(local fontPut = .-\nlocal function UnNameText%(button%)\n.-\nend\n)")
Check(block ~= nil, "NameText and UnNameText are found")
Check(source:find("\n    KeyText%(button, s%)\n    NameText%(button, s%)\n") ~= nil, "the skin sizes the name beside the key text, by the same slot")
Check(source:find("\n    UnKeyText%(button%)\n    UnNameText%(button%)\n") ~= nil, "the hand-back puts the name back beside the key text")
local ns = { IsSecret = function() return false end, AnySecret = function() return false end }
assert(loadfile(ROOT .. "/Core/Setters.lua"))("ClassicUIForever", ns)
local NameText, UnNameText = assert(load((block or "") .. "\nreturn NameText, UnNameText", "names", "t",
    setmetatable({ ns = ns }, { __index = _G })))()

-- The client's name text: its font, height and box as the template gives them.
local function Name()
    local name = { font = { "Fonts\\FRIZQT__.TTF", 10, "OUTLINE" }, w = 36, h = 10, sets = 0 }
    function name:GetFont() return self.font[1], self.font[2], self.font[3] end
    function name:SetFont(file, height, flags)
        self.font = { file, height, flags }
        self.sets = self.sets + 1
    end
    function name:GetWidth() return self.w end
    function name:GetHeight() return self.h end
    function name:SetSize(w, h) self.w, self.h = w, h end
    return name
end

-- On the band the slot is the whole 45 button: Era's 36 grown by 45 / 36.
local BAND = 45 / 36
local button = { Name = Name() }
NameText(button, BAND)
local name = button.Name
Check(name.font[2] == 12.5, "on a 45 button the name is 12.5 high, Era's 10 on 36 (" .. tostring(name.font[2]) .. ")")
Check(name.w == 45 and name.h == 12.5, "its box is as wide as the button, as Era's (" .. tostring(name.w) .. " x " .. tostring(name.h) .. ")")
Check(name.font[1] == "Fonts\\FRIZQT__.TTF" and name.font[3] == "OUTLINE", "the client's font and outline are kept")
-- What a player sees: the button drawn at Era's 36 px (the bar at four fifths) and at the client's 45.
for _, shown in ipairs({ { 0.8, 36, 10 }, { 1, 45, 12.5 } }) do
    local scale, wide, high = shown[1], shown[2], shown[3]
    Check(math.abs(name.font[2] * scale - high) < 1e-9 and math.abs(name.w * scale - wide) < 1e-9, string.format(
        "drawn at %d px the name is %.1f px high and %d px wide (%.1f, %.1f)", wide, high, wide, name.font[2] * scale, name.w * scale))
end
-- Era's own proportion, whatever the button's size: a name 10/36 of the button high.
Check(math.abs(name.font[2] / 45 - 10 / 36) < 1e-9, "the name is 10/36 of the button high, as on Era's button")

-- A second pass at the same size does no work; another size is taken from the client's own, not from the last one.
local sets = name.sets
NameText(button, BAND)
Check(name.sets == sets, "the same size again sets nothing")
NameText(button, 1.1)
Check(math.abs(name.font[2] - 11) < 1e-9 and math.abs(name.w - 39.6) < 1e-9, "a smaller slot (a bar off the band) sizes from the client's 10 and 36, not from the last size")

-- Handed back: the client's own.
UnNameText(button)
Check(name.font[2] == 10 and name.w == 36 and name.h == 10, "handed back, the name is the client's 10 high in its 36 box")
sets = name.sets
UnNameText(button)
Check(name.sets == sets, "a second hand-back sets nothing")
NameText(button, BAND)
Check(name.font[2] == 12.5, "skinned again it grows again")

-- A button with no name text (a pet button of another build) and a text with no font yet are left alone.
Check(pcall(NameText, {}, BAND) and pcall(UnNameText, {}), "a button with no name text is passed over")
local bare = { Name = Name() }
bare.Name.GetFont = function() return nil end
NameText(bare, BAND)
Check(bare.Name.w == 36 and bare.Name.sets == 0, "a name text with no font yet is left as it is")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("button_name_text_test: ok")
