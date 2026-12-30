-- Offline test under Lua 5.4: every search box wears the quest count's border (#288). The real UI/Controls.lua dresses
-- a box of the client's template, ours (ns.SearchBox) and the game's (ns.OldInput), once; the bag layout's smaller size
-- stands after it; every place that keeps a game search box goes through that call.
-- Run from the addon root: lua tools/tests/search_box_border_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end
local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local function Nothing() end
local INPUT = "Interface\\Common\\Common-Input-Border"
local quiet = { __index = function() return Nothing end }
local function Piece(atlas)
    local t = setmetatable({ atlas = atlas, w = 8, h = 20, coords = { 0, 0, 0, 1, 1, 0, 1, 1 }, writes = 0 }, quiet)
    function t:GetAtlas() return self.atlas end
    function t:GetTexture() return self.file end
    function t:SetTexture(f) self.file, self.atlas, self.writes = f, nil, self.writes + 1 end
    function t:GetTexCoord() return table.unpack(self.coords) end
    function t:SetTexCoord(...) self.coords = { ... } end
    function t:GetWidth() return self.w end
    function t:GetHeight() return self.h end
    function t:SetWidth(w) self.w = w end
    function t:SetHeight(h) self.h = h end
    function t:SetSize(w, h) self.w, self.h = w, h end
    return t
end
local function Box(parent)
    local box = setmetatable({ parent = parent, Left = Piece("common-search-border-left"),
        Middle = Piece("common-search-border-middle"), Right = Piece("common-search-border-right") }, quiet)
    function box:GetParent() return self.parent end
    function box:CreateFontString() return setmetatable({}, quiet) end
    return box
end
local function Bordered(box) return box.Left.file == INPUT and box.Middle.file == INPUT and box.Right.file == INPUT end

local marks = setmetatable({}, { __mode = "k" })
local drained = {}
local ns = setmetatable({ ART = setmetatable({}, { __index = function() return "art" end }), EMPTY = {}, bags = {}, db = {}, KEYS = setmetatable({}, { __index = function() return {} end }),
    Once = function(thing, key)
        marks[thing] = marks[thing] or {}
        if marks[thing][key] then return false end
        marks[thing][key] = true
        return true
    end,
    NewFrame = function(kind, _, parent, template)
        if template == "InputBoxTemplate" then return Box(parent) end
        return setmetatable({ GetNormalTexture = function() return Piece() end }, quiet)
    end,
    DrainInput = function(box) drained[box] = (drained[box] or 0) + 1 end,
    SetSizeIf = function(region, w, h) region:SetSize(w, h) end,
}, { __index = function() return Nothing end })
assert(loadfile(ROOT .. "/UI/Controls.lua"))("ClassicUIForever", ns)

local ours = ns.SearchBox({}, 120, "Search")
Check(Bordered(ours) and drained[ours] == 1, "our own search box has the quest count's border, in silver")

local bag = {}
BagItemSearchBox = Box(bag)
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Bags/BagHeader.lua"))("ClassicUIForever", ns)
ns.bags.PlaceSearch(setmetatable(bag, { __index = function() return nil end }))
Check(Bordered(BagItemSearchBox), "the bags' search box has it")
Check(BagItemSearchBox.Left.h == 17 and BagItemSearchBox.Middle.h == 17 and BagItemSearchBox.Left.w == 7,
    "at the bag header's own height")
local writes = BagItemSearchBox.Left.writes
ns.bags.PlaceSearch(bag)
Check(BagItemSearchBox.Left.writes == writes and BagItemSearchBox.Left.h == 17, "a second layout keeps it, dressed once")
ns.OldInput(nil)

local function Read(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local source = handle:read("a")
    handle:close()
    return source
end
local WINDOWS = "Modules/ClassicUIForever_Windows/"
for _, use in ipairs({ { WINDOWS .. "SpellBook.lua", "ns.OldInput(search)" }, { WINDOWS .. "SocialWindow.lua", "ns.OldInput(query)" },
    { WINDOWS .. "Bank.lua", "ns.OldInput(box)" }, { WINDOWS .. "Panels.lua", "ns.OldInput(_G.GuildItemSearchBox)" },
    { WINDOWS .. "PanelAfters.lua", "ns.OldInput(frame.SearchBox)" }, { WINDOWS .. "CooldownSettings.lua", "ns.OldInput(frame.SearchBox)" },
    { "Modules/ClassicUIForever_WorldMap/QuestMapPane.lua", "searchWas = ns.ClassicInputArt(box)" } }) do
    Check(Read(use[1]):find(use[2], 1, true) ~= nil, use[1]:match("[^/]+$") .. " dresses its search box so")
end
local chrome = Read("Windows/WindowChrome.lua")
local close = chrome:match("if opts%.closeOnly then(.-)return\n")
Check(close and close:find("opts.after(frame)", 1, true) ~= nil, "a window dressed by its X alone runs its own dress too")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("search_box_border_test: ok")
