-- Offline test under Lua 5.4 for the list pages' search boxes and What's Training's Filter menu (UI/Controls.lua
-- ns.ClassicInputArt, Modules/ClassicUIForever_Windows/ProfessionsTraining.lua DressMenu). The author 2026-12-09: "the
-- search bars in both cases using wrong art. need to match the box that holds the 'Quests: n/n' in quest log", and
-- "prof version has the filter dropdown in forever theme instead of classic" (its menu is its own frame, which our
-- client menu dress never sees).
-- Run from the addon root: lua tools/tests/list_header_art_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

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
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end

-- The source from a line to the end of the function or block that follows it.
local function Cut(text, from, upto)
    local a = assert(text:find(from, 1, true), from)
    local b = assert(text:find(upto, a, true), upto)
    return text:sub(a, b + #upto - 1)
end

------------------------------------------------------------------ the search box: the quest log's count box art

local controls = Read("UI/Controls.lua")
local chunk = Cut(controls, "local INPUT_BORDER", "\nend\n") .. Cut(controls, "function ns.UndoInputArt(box, was)", "\nend\n")
local drained, undrained = 0, 0
local ns = {
    PointsOf = function(r) local c = {} for i, p in ipairs(r.points) do c[i] = { table.unpack(p) } end return c end,
    PutPoints = function(r, points) r.points = points end,
    SetPointOnce = function(r, ...) r.points = { { ... } } end,
    SetTwoPointsIf = function(r, p1, r1, rp1, x1, y1, p2, r2, rp2, x2, y2)
        r.points = { { p1, r1, rp1, x1, y1 }, { p2, r2, rp2, x2, y2 } }
    end,
    DrainInput = function(_, drain) if drain then undrained = undrained + 1 else drained = drained + 1 end end,
    UndrainBronze = function() end,
}
assert(load(chunk, "@UI/Controls.lua", "t", setmetatable({ ns = ns }, { __index = _G })))()

local function Piece(atlas)
    local t = { atlas = atlas, w = 12, h = 32, coords = { 0, 0, 0, 1, 1, 0, 1, 1 }, points = { { "TOPLEFT", "box", "TOPLEFT", 0, 0 } } }
    function t:GetAtlas() return self.atlas end
    function t:SetAtlas(a) self.atlas, self.file = a, nil end
    function t:GetTexture() return self.file end
    function t:SetTexture(f) self.file, self.atlas = f, nil end
    function t:GetTexCoord() return table.unpack(self.coords) end
    function t:SetTexCoord(...) self.coords = { ... } end
    function t:GetWidth() return self.w end
    function t:GetHeight() return self.h end
    function t:SetWidth(w) self.w = w end
    function t:SetHeight(h) self.h = h end
    function t:SetSize(w, h) self.w, self.h = w, h end
    return t
end
local box = { Left = Piece("common-search-border-left"), Middle = Piece("common-search-border-middle"),
    Right = Piece("common-search-border-right") }
local was = ns.ClassicInputArt(box)
local INPUT = "Interface\\Common\\Common-Input-Border"
Check(was ~= nil, "a box from the client's newer search box takes the old art")
Check(box.Left.file == INPUT and box.Middle.file == INPUT and box.Right.file == INPUT,
    "its three pieces wear the quest log count box's art (Common-Input-Border)")
Check(box.Left.coords[2] == 0.0625 and box.Middle.coords[1] == 0.0625 and box.Middle.coords[2] == 0.9375
    and box.Right.coords[1] == 0.9375 and box.Left.coords[4] == 0.625, "cut as Era's input box (its ends, its middle)")
Check(box.Left.w == 8 and box.Right.w == 8 and box.Left.h == 20 and box.Left.points[1][4] == -5,
    "Era's sizes and spots: 8 wide ends, 20 high, the left end 5 out")
Check(box.Middle.points[1][2] == box.Left and box.Middle.points[2][2] == box.Right, "the middle between its ends")
Check(drained == 1, "drained to silver as every box")
ns.UndoInputArt(box, was)
Check(box.Left.atlas == "common-search-border-left" and box.Left.w == 12 and box.Left.h == 32 and undrained == 1,
    "our look off: its own art back")
Check(ns.ClassicInputArt({ Left = function() end }) == nil, "a box without those pieces is left alone")

------------------------------------------------------------------ the Filter's own menu: Era's drop down art

local training = Read("Modules/ClassicUIForever_Windows/ProfessionsTraining.lua")
local menuChunk = Cut(training, "local menus = setmetatable", "\nend\n")
local env = setmetatable({ styled = true, rawget = rawget, setmetatable = setmetatable }, { __index = _G })
local hooks = {}
env.ns = {
    IronMenuArt = function(menu) local art = { shown = true, menu = menu } return art end,
    HookMethod = function(frame, method, fn) hooks[frame] = hooks[frame] or {} hooks[frame][method] = fn end,
    SetShownIf = function(f, on) f.shown = on end,
    SetAlphaIf = function(f, a) f.alpha = a end,
}
local DressMenu = assert(load(menuChunk .. "return DressMenu", "@ProfessionsTraining.lua", "t", env))()
local function Menu()
    return { backing = { alpha = 0.925 }, borderFrame = { shown = true } }
end
local menu = Menu()
DressMenu(menu)
Check(menu.backing.alpha == 0 and menu.borderFrame.shown == false, "its menu's own backing and gold rim put away")
Check(hooks[menu] and hooks[menu].OpenSubmenu ~= nil, "its submenus watched as they open")
local sub = Menu()
menu.submenu = sub
hooks[menu].OpenSubmenu(menu)
Check(sub.backing.alpha == 0 and sub.borderFrame.shown == false, "a submenu dressed as it opens")
env.styled = false
DressMenu(menu)
Check(menu.backing.alpha == 0.925 and menu.borderFrame.shown == true, "our look off: its own backing and rim back")
Check(training:find('ns.HookMethod(view.filterDropdown, "OpenMenu", MenuOpened)', 1, true) ~= nil,
    "the Filter's menu dressed each time it opens")
Check(training:find("DressSearch(view.searchBox)", 1, true) ~= nil, "the professions list's search wears the old box")
Check(Read("Modules/ClassicUIForever_Windows/BookTraining.lua"):find("ns.ClassicInputArt(page.searchBox)", 1, true) ~= nil,
    "the spellbook list's search wears the old box")

if failed > 0 then
    print(string.format("list header art: %d failed", failed))
    os.exit(1)
end
print("list header art: ok")
