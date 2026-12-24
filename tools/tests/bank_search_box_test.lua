-- Offline test under Lua 5.4 for the bank's search box beside "Item Slots" (Modules/ClassicUIForever_Windows/Bank.lua
-- PlaceBankSearch, #288). The title stands over the grid's middle as Era's, whose bank has no search box; the game's
-- box ran under it in a language whose title is long. The box is narrower and further right, and narrower yet for a
-- longer title; the title never moves. Entered through the bank's skin and its next show, with our real setters.
-- Run from the addon root: lua tools/tests/bank_search_box_test.lua (CI runs every tools/tests/*_test.lua).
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

Enum = { BagIndex = { Characterbanktab = 5 }, BankType = { Character = 0 }, ItemQuality = {} }
local function Nothing() end
local quiet = { __index = function() return Nothing end }
local function Quiet() return setmetatable({}, quiet) end
local forever = true
local ns = setmetatable({ OnForever = function() return forever end, IsSecret = function() return false end,
    AnySecret = function() return false end, FONT_GOLD = "gold" }, { __index = function() return Nothing end })
assert(loadfile(ROOT .. "/Core/Setters.lua"))("ClassicUIForever", ns)
ns.TileTex, ns.Dress, ns.OwnTexture, ns.OwnFontString = Quiet, Quiet, Quiet, Quiet
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/Bank.lua"))("ClassicUIForever", ns)

-- Forever's bank with our grid: 420 wide. The game's box: 110 wide, 56 in from the right, its left art 5 past its edge.
local WIDE, BOX_ART = 420, 5
local function Bank(textWidth, noBox)
    local frame = setmetatable({ scripts = {}, textWidth = textWidth, BankPanel = setmetatable({ NineSlice = {}, EdgeShadows = false,
        PurchaseButton = false, MoneyFrame = false, itemButtonPool = false }, quiet), Background = false, BagCost = false,
        BagText = false, PortraitContainer = false, itemButtonBagPool = false, fcui = false, fcuiBank = false }, quiet)
    function frame:GetWidth() return WIDE end
    function frame:HookScript(name, fn) self.scripts[name] = fn end
    function frame:CreateFontString()
        local title = setmetatable({ points = {}, SetScaleBase = false, ClearAllPointsBase = false, SetPointBase = false }, quiet)
        function title:GetStringWidth() return frame.textWidth end
        function title:ClearAllPoints() self.points = {} end
        function title:SetPoint(...) self.points[#self.points + 1] = { ... } end
        frame.title = title
        return title
    end
    local box = { width = 110, points = { { "TOPRIGHT", frame, "TOPRIGHT", -56, -33 } }, writes = 0 }
    function box:GetNumPoints() return #self.points end
    function box:GetPoint(i) return table.unpack(self.points[i]) end
    function box:ClearAllPoints() self.points = {} end
    function box:SetPoint(...)
        self.points[#self.points + 1] = { ... }
        self.writes = self.writes + 1
    end
    function box:GetWidth() return self.width end
    function box:SetWidth(w)
        self.width = w
        self.writes = self.writes + 1
    end
    frame.BankItemSearchBox = not noBox and box
    return frame, box
end

-- Across the window: the title's right end, and where the box's left art begins.
local function TitleEnd(frame) return WIDE / 2 + frame.title.points[1][4] + frame.textWidth / 2 end
local function BoxStart(box) return WIDE + box.points[1][4] - box.width - BOX_ART end
local function Centered(frame) return #frame.title.points == 1 and frame.title.points[1][4] == 0 and frame.title.points[1][5] == -46 end

-- English: a short title.
local frame, box = Bank(58)
ns.SkinBank(frame)
Check(Centered(frame), "the title stands over the grid's middle, as Era's")
Check(box.width == 88, "the box is 88 wide, not the game's 110 (" .. box.width .. ")")
Check(#box.points == 1 and box.points[1][1] == "TOPRIGHT" and box.points[1][2] == frame and box.points[1][4] == -50
    and box.points[1][5] == -33, "its right end 50 in from the window's, 6 further right than the game's, at the game's height")
local writes = box.writes
frame.scripts.OnShow(frame)
Check(box.writes == writes, "the next show sets nothing again")

-- French: "Emplacements d'objet", which ran under the game's box (its art began at 249).
frame, box = Bank(125)
Check(TitleEnd({ title = { points = { { 0, 0, 0, 0 } } }, textWidth = 125 }) > WIDE - 56 - 110 - BOX_ART, "a French title ran under the game's box")
ns.SkinBank(frame)
Check(Centered(frame), "a long title stays over the middle")
Check(TitleEnd(frame) <= BoxStart(box) - 4, string.format("and ends 4 before the box's art (%.1f, art from %.1f)", TitleEnd(frame), BoxStart(box)))
Check(box.width == 88, "the box keeps its 88 (" .. box.width .. ")")

-- A longer title yet: the box gives way, never the title.
frame, box = Bank(150)
ns.SkinBank(frame)
Check(Centered(frame) and TitleEnd(frame) <= BoxStart(box) - 4, string.format("a longer title: the box is narrower (%.0f) and clear of it",
    box.width))
Check(box.width < 88 and box.width >= 60 and box.points[1][4] == -50, "narrowed from its left, its right end kept")
frame.textWidth = 58
frame.scripts.OnShow(frame)
Check(box.width == 88, "back to 88 with a short title")
frame, box = Bank(260)
ns.SkinBank(frame)
Check(box.width == 60 and Centered(frame), "never under 60 wide")

-- No box on this bank: nothing to place. Retail's wide bank: the game's box as it is.
Check(pcall(ns.SkinBank, (Bank(125, true))), "a bank without the box is passed over")
forever = false
frame, box = Bank(125)
ns.SkinBank(frame)
Check(box.width == 110 and box.points[1][4] == -56 and box.writes == 0, "off Forever the game's box is left as it is")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("bank_search_box_test: ok")
