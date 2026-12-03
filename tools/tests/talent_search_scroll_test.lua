-- Offline test under Lua 5.4: a talent the API hands a search (ns.TalentWindowButtonFor) is scrolled into its view.
-- The single tree scrolls (a full tree is taller than the view): a bottom-tier talent's ring sat below the window on
-- a clipped button (the author, 2026-12-03, a talent clicked in EasyFind's results).
-- Run from the addon root: lua tools/tests/talent_search_scroll_test.lua (CI runs every tools/tests/*_test.lua).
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

local source = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Windows/TalentWindow.lua")):read("a")
local scroll = source:match("\nlocal function ScrollIntoView%(view, button%)\n.-\nend\n")
local lookup = source:match("\nfunction ns%.TalentWindowButtonFor%(frame, spellID%)\n.-\nend\n")
Check(scroll ~= nil, "ScrollIntoView is found")
Check(lookup ~= nil, "TalentWindowButtonFor is found")

local ns = {}
local chunk = "local ns, VIEW_H, BUTTON = ...\n" .. (scroll or "") .. (lookup or "")
assert(load(chunk, "TalentWindow", "t", _G))(ns, 332, 37)

local function Bar(value, max)
    local bar = { value = value }
    function bar:GetValue() return self.value end
    function bar:SetValue(v) self.value = math.max(0, math.min(v, max)) end
    return bar
end

local function Button(spellID, y)
    return {
        talent = { spellID = spellID },
        IsVisible = function() return true end,
        GetPoint = function() return "TOPLEFT", nil, "TOPLEFT", 35, y end,
    }
end

local function Window(value)
    local frame = {
        IsShown = function() return true end,
        scroll = { GetHeight = function() return 332 end },
        bar = Bar(value, 455 - 332),
        buttons = { Button(1, -20), Button(7, -398) },
    }
    return frame
end

local frame = Window(0)
Check(ns.TalentWindowButtonFor(frame, 7) == frame.buttons[2], "the bottom talent's button is handed over")
local top = frame.bar:GetValue()
Check(398 >= top and 398 + 37 <= top + 332, "the bottom talent is in sight (scrolled to " .. tostring(top) .. ")")

frame = Window(0)
ns.TalentWindowButtonFor(frame, 1)
Check(frame.bar:GetValue() == 0, "a talent already in sight leaves the view where it is")

frame = Window(123)
ns.TalentWindowButtonFor(frame, 1)
top = frame.bar:GetValue()
Check(20 >= top and 20 + 37 <= top + 332, "a top talent scrolled out above comes back (" .. tostring(top) .. ")")

Check(ns.TalentWindowButtonFor(Window(0), 99) == nil, "a talent not on the tree: nothing")

if failed > 0 then
    print(failed .. " failed")
    os.exit(1)
end
print("talent_search_scroll_test: all passed")
