-- Offline test under Lua 5.4 for the group finder's activity menu (Modules/ClassicUIForever_Windows/FinderActivityMenu.lua):
-- it scrolls past 400 (2026-12-06: 40 dungeons ran off the screen), and a checkbox another addon puts last under a
-- divider (LFG - How It Should Be's Show All Level Ranges) stays in sight under the scroll instead of at its end.
-- Run from the addon root: lua tools/tests/finder_activity_menu_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 213

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

local function Noop() end

------------------------------------------------------------------ stub widgets

local Frame
local frameMethods = {
    SetPoint = function(self, point, rel, relPoint, x, y)
        for _, p in ipairs(self.points) do
            if p[1] == point then
                p[2], p[3], p[4], p[5] = rel, relPoint, x, y
                return
            end
        end
        self.points[#self.points + 1] = { point, rel, relPoint, x, y }
    end,
    GetNumPoints = function(self) return #self.points end,
    GetPoint = function(self, i) return table.unpack(self.points[i] or {}) end,
    ClearAllPoints = function(self) self.points = {} end,
    SetParent = function(self, parent) self.parent = parent end,
    GetParent = function(self) return self.parent end,
    SetHeight = function(self, h) self.h = h end,
    GetHeight = function(self) return self.h end,
    SetSize = function(self, w, h) self.w, self.h = w, h end,
    SetFrameLevel = function(self, level) self.level = level end,
    GetFrameLevel = function(self) return self.level end,
    Show = function(self) self.shown = true end,
    Hide = function(self) self.shown = false end,
    IsShown = function(self) return self.shown end,
    SetShown = function(self, on) self.shown = on and true or false end,
    SetAlpha = function(self, a) self.alpha = a end,
    SetScript = function(self, name, fn) self.scripts[name] = fn end,
    SetText = function(self, text) self.text = text end,
    GetText = function(self) return self.text end,
    SetFontObject = function(self, font) self.font = font end,
    GetFontObject = function(self) return self.font end,
    CreateTexture = function() return Frame() end,
    CreateFontString = function() return Frame() end,
}
Frame = function(h)
    return setmetatable({ points = {}, scripts = {}, shown = true, h = h or 0, level = 1, alpha = 1 },
        { __index = function(_, k) return frameMethods[k] or Noop end })
end

------------------------------------------------------------------ stub client and addon

local played, picked = {}, {}
local made = {}
local game = {
    UIParent = Frame(),
    CreateFrame = function() local f = Frame(); made[#made + 1] = f; return f end,
    PlaySound = function(kit) played[#played + 1] = kit end,
    MenuInputContext = { MouseButton = "mouse" },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}
local menus = {}
game.Menu = { ModifyMenu = function(tag, fn) menus[tag] = fn end }

local on, shownHook, nextFrame = true, nil, nil
local ns = {
    GroupFinderActive = function() return on end,
    OnMenuShown = function(_, fn) shownHook = fn end,
    Sched = { NextFrame = function(_, fn) nextFrame = fn end },
    NewFrame = function() local f = Frame(); made[#made + 1] = f; return f end,
    AnySecret = function() return false end,
    Near = function(a, b, tol) return math.abs(a - b) <= tol end,
}

local env = setmetatable({}, { __index = function(_, k)
    if game[k] ~= nil then return game[k] end
    return _G[k]
end })
local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Windows/FinderActivityMenu.lua", "r"))
local source = handle:read("a")
handle:close()
assert(load(source, "FinderActivityMenu", "t", env))(nil, ns)
assert(menus.MENU_LFG_BROWSE_ACTIVITY and shownHook, "the menu modifier and the show hook registered")

------------------------------------------------------------------ one open of the menu

local ROW_H, DIVIDER_H, BOX_Y = 20, 13, 15

local function Desc(kind)
    local d = { kind = kind, inits = {} }
    function d:AddInitializer(fn) self.inits[#self.inits + 1] = fn end
    function d:IsCheckbox() return kind ~= "divider" end
    function d:IsSelectionIgnored() return kind == "levels" end
    function d:IsSelected() return kind == "levels" end
    function d:GetSoundKit() return 856 end
    function d:Pick(context, button) picked[#picked + 1] = { context, button } end
    return d
end

-- rows activities, then (unless bare) the other addon's divider and checkbox; the client's acquire, then each row's
-- initializers in order (a size returned is the row's size), then the show.
local function Open(rows, bare)
    local list = {}
    for i = 1, rows do list[i] = Desc("activity") end
    if not bare then
        list[#list + 1] = Desc("divider")
        list[#list + 1] = Desc("levels")
    end
    local root = { acquired = {}, released = {} }
    function root:SetScrollMode(h) self.scroll = h end
    function root:AddMenuAcquiredCallback(fn) self.acquired[#self.acquired + 1] = fn end
    function root:AddMenuReleasedCallback(fn) self.released[#self.released + 1] = fn end
    function root:EnumerateElementDescriptions() return ipairs(list) end
    menus.MENU_LFG_BROWSE_ACTIVITY(nil, root)
    local menu = Frame()
    menu.level = 500
    local box, bar = Frame(), Frame()
    box:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -8)
    box:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -34, BOX_Y)
    rawset(menu, "ScrollBox", box)
    rawset(menu, "ScrollBar", bar)
    for _, fn in ipairs(root.acquired) do fn(menu) end
    -- A submenu acquired after it leaves the pin alone.
    for _, fn in ipairs(root.acquired) do fn(Frame()) end
    local frames = {}
    local function Init()
        for i, desc in ipairs(list) do
            local frame = frames[i] or Frame(desc.kind == "divider" and DIVIDER_H or ROW_H)
            frames[i] = frame
            if desc.kind == "levels" then frame.fontString = Frame(); frame.fontString.text = "Show All Level Ranges" end
            for _, init in ipairs(desc.inits) do
                local w, h = init(frame, desc, menu)
                if w and h then frame:SetSize(w, h) end
            end
        end
    end
    Init()
    box.shown = rows * ROW_H > 400
    shownHook(menu)
    return { root = root, menu = menu, box = box, bar = bar, frames = frames, list = list, Init = Init }
end

local function BoxY(m)
    for _, p in ipairs(m.box.points) do
        if p[1] == "BOTTOMRIGHT" then return p[5] end
    end
end
local function Foot()
    for _, f in ipairs(made) do
        if f.label then return f end
    end
end
local function Close(m)
    for _, fn in ipairs(m.root.released) do fn(m.menu) end
end

------------------------------------------------------------------ a long list: the last row stays in sight

local long = Open(40)
Check(long.root.scroll == 400, "its activity menu scrolls past 400")
local divider, levels = long.frames[41], long.frames[42]
Check(divider.alpha == 0 and divider.h == 1, "the divider over the other addon's checkbox leaves the list")
Check(levels.alpha == 0 and levels.h == 1, "the other addon's checkbox leaves the list")
Check(long.frames[40].alpha == 1 and long.frames[40].h == ROW_H, "the last activity stays in the list")
Check(BoxY(long) == BOX_Y + DIVIDER_H + ROW_H, "the list ends above our row")
local foot = Foot()
Check(foot and foot.shown and foot.parent == long.menu, "our row shows in the menu")
Check(foot and foot.h == DIVIDER_H + ROW_H, "our row holds a divider and one row")
Check(foot and foot.points[1] and foot.points[1][2] == long.box and foot.points[2][2] == long.bar,
    "our row under the list, the scroll bar's width too")
Check(foot and foot.level > long.menu.level, "our row over the menu")
Check(foot and foot.label.text == "Show All Level Ranges", "our row says the other addon's words")
Check(foot and foot.mark.shown == true, "our row ticked while its checkbox is")

-- Shown again or a frame later with no new layout: no second move.
nextFrame()
shownHook(long.menu)
Check(BoxY(long) == BOX_Y + DIVIDER_H + ROW_H, "the list raised once per layout")

-- A pick refreshes the menu: the client lays the list to the bottom again, we raise it the next frame.
long.box:SetPoint("BOTTOMRIGHT", long.menu, "BOTTOMRIGHT", -34, BOX_Y)
nextFrame = nil
long.Init()
Check(nextFrame ~= nil, "a refresh asks for the list again")
if nextFrame then nextFrame() end
Check(BoxY(long) == BOX_Y + DIVIDER_H + ROW_H, "after a pick the list ends above our row again")

-- Our row picks the other addon's checkbox, with its sound.
local row
for _, f in ipairs(made) do
    if f.scripts.OnClick then row = f end
end
row.scripts.OnClick(row, "LeftButton")
Check(picked[1] and picked[1][1] == "mouse" and picked[1][2] == "LeftButton", "our row picks its checkbox")
Check(played[1] == 856, "with its checkbox's sound")

Close(long)
Check(not foot.shown, "our row goes with the menu")

------------------------------------------------------------------ a short list, no row of theirs, our finder off

local short = Open(10)
Check(short.frames[12].alpha == 1 and short.frames[12].h == ROW_H, "a short list: their checkbox stays in the list")
Check(BoxY(short) == BOX_Y, "a short list: the list as the client lays it")
Check(not foot.shown, "a short list: no row of ours")
Close(short)

local bare = Open(40, true)
Check(bare.frames[40].alpha == 1, "no checkbox of theirs: every row stays")
Check(BoxY(bare) == BOX_Y, "no checkbox of theirs: the list as the client lays it")
Check(not foot.shown, "no checkbox of theirs: no row of ours")
Close(bare)

on = false
local off = Open(40)
Check(off.root.scroll == nil and #off.root.acquired == 0, "our finder off: its activity menu as the game makes it")

if failed > 0 then
    print("finder_activity_menu_test: " .. failed .. " failed")
    os.exit(1)
end
print("finder_activity_menu_test: ok")
