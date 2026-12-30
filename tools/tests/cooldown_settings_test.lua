-- Offline test under Lua 5.4 for the cooldown manager's settings window (Modules/ClassicUIForever_Windows/
-- CooldownSettings.lua): the usual window's 338 x 424 in place of the client's 399 x 609, its lists inside it with the
-- client's own grid laying smaller icons, headers as far from the left border as from the scroll bar, the scroll bar up
-- to the line over the list, and the client's three side tabs handed to our side tab look. Nothing of ours is written
-- on the client's frames. The real file is loaded; the window acts as CooldownViewerSettings.lua and .xml do.
-- Run from the addon root: lua tools/tests/cooldown_settings_test.lua (CI runs every tools/tests/*_test.lua).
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
local function Near(a, b, by) return type(a) == "number" and math.abs(a - b) <= (by or 0.01) end

-- A frame of the client: size, points and scripts kept under the test's own names (w_ fields).
local Widget = {}
Widget.__index = Widget
local function New(mixin)
    local f = setmetatable({ w_w = 0, w_h = 0, w_points = {}, w_scripts = {}, w_alpha = 1 }, Widget)
    -- As the client's XML mixin attribute: the mixin's functions copied onto the new frame.
    for k, v in pairs(mixin or {}) do f[k] = v end
    return f
end
function Widget:SetSize(w, h) self.w_w, self.w_h = w, h end
function Widget:SetWidth(w) self.w_w = w end
function Widget:SetHeight(h) self.w_h = h end
function Widget:GetWidth() return self.w_w end
function Widget:GetHeight() return self.w_h end
function Widget:SetAlpha(a) self.w_alpha = a end
function Widget:ClearAllPoints() self.w_points = {} end
function Widget:SetPoint(point, rel, relPoint, x, y)
    for i, p in ipairs(self.w_points) do
        if p[1] == point then self.w_points[i] = { point, rel, relPoint, x, y } return end
    end
    self.w_points[#self.w_points + 1] = { point, rel, relPoint, x, y }
end
function Widget:GetNumPoints() return #self.w_points end
function Widget:GetPoint(i) return table.unpack(self.w_points[i] or {}) end
function Widget:HookScript(name, fn)
    self.w_scripts[name] = self.w_scripts[name] or {}
    table.insert(self.w_scripts[name], fn)
end
local function Point(f, name)
    for _, p in ipairs(f.w_points) do
        if p[1] == name then return p end
    end
end
local function Pool(make)
    local pool = { active = {}, spare = {} }
    function pool:Acquire()
        local f = table.remove(self.spare) or make()
        self.active[#self.active + 1] = f
        return f
    end
    function pool:ReleaseAll()
        for _, f in ipairs(self.active) do self.spare[#self.spare + 1] = f end
        self.active = {}
    end
    function pool:EnumerateActive()
        local i = 0
        return function() i = i + 1 return self.active[i] end
    end
    return pool
end

-- The client's item mixins (CooldownViewerSettings.lua, GroupBuffFilter.lua): the bar item's made from the icon item's.
CooldownViewerSettingsItemMixin = {}
function CooldownViewerSettingsItemMixin:SetAsCooldown(id, index) self.cooldownID, self.orderIndex = id, index end
function CooldownViewerSettingsItemMixin:SetAsEmptyCategory(category) self.emptyCategory = category end
CooldownViewerSettingsBarItemMixin = {}
for k, v in pairs(CooldownViewerSettingsItemMixin) do CooldownViewerSettingsBarItemMixin[k] = v end
GroupBuffFilterItemMixin = {}
function GroupBuffFilterItemMixin:Init(groupBuffItem, section) self.groupBuffItem, self.section = groupBuffItem, section end
function hooksecurefunc(owner, name, fn)
    local old = owner[name]
    owner[name] = function(...)
        old(...)
        fn(...)
    end
end

-- GridLayoutFrame, as the client's categories set it: seven a row, 8 between, each child at its own size.
local function GridLayout(container, items)
    local x, y, rowH, right = 0, 0, 0, 0
    for i, item in ipairs(items) do
        if i > 1 and (i - 1) % container.stride == 0 then x, y, rowH = 0, y + rowH + container.childYPadding, 0 end
        item:ClearAllPoints()
        item:SetPoint("TOPLEFT", container, "TOPLEFT", x, -y)
        right = math.max(right, x + item:GetWidth())
        x, rowH = x + item:GetWidth() + container.childXPadding, math.max(rowH, item:GetHeight())
    end
    container.w_w = right
end

-- A category (CooldownViewerSettingsCategoryTemplate): 344 wide, its header across it, its rows 13 in under it.
local function Category(bars)
    local category = New()
    category.w_w = 344
    category.Header, category.Container = New(), New()
    category.Header:SetPoint("TOPLEFT", category, "TOPLEFT", 0, 0)
    category.Header:SetPoint("TOPRIGHT", category, "TOPRIGHT", 0, 0)
    category.Container:SetPoint("TOPLEFT", category.Header, "BOTTOMLEFT", 13, -15)
    category.Container.stride, category.Container.childXPadding, category.Container.childYPadding = bars and 1 or 7, bars and 0 or 8,
        bars and 10 or 8
    category.itemPool = Pool(function()
        local item = New(bars and CooldownViewerSettingsBarItemMixin or CooldownViewerSettingsItemMixin)
        if bars then
            item:SetSize(317, 38)
            item.Bar = New()
        else
            item:SetSize(38, 38)
        end
        return item
    end)
    -- CooldownViewerSettingsCategoryMixin:RefreshLayout.
    function category:RefreshLayout(count)
        self.itemPool:ReleaseAll()
        for i = 1, count do
            local item = self.itemPool:Acquire()
            item.layoutIndex = i
            item:SetAsCooldown(100 + i, i)
        end
        GridLayout(self.Container, self.itemPool.active)
    end
    return category
end

-- A scroll frame of ScrollFrameTemplate: its bar hung off its right corners, level with them.
local function Scroll()
    local scroll = New()
    scroll.ScrollBar, scroll.Content = New(), New()
    scroll.Content:SetWidth(344)
    scroll.ScrollBar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, 0)
    scroll.ScrollBar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, 0)
    return scroll
end

-- The window (CooldownViewerSettings.xml): 399 x 609, lists 17 in and 30 from the right, the layout drop down set to
-- 220 at each setup, a 164 wide Revert button.
local function Window()
    local frame = New()
    frame:SetSize(399, 609)
    frame.Background, frame.SearchBox, frame.LayoutDropdown, frame.UndoButton = New(), New(), New(), New()
    frame.Inset = { NineSlice = New() }
    frame.SearchBox:SetSize(290, 30)
    frame.UndoButton:SetSize(164, 22)
    frame.CooldownScroll = Scroll()
    frame.CooldownScroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 17, -72)
    frame.CooldownScroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 29)
    frame.GroupBuffFilter = New()
    frame.GroupBuffFilter:SetPoint("TOPLEFT", frame, "TOPLEFT", 17, -72)
    frame.GroupBuffFilter:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 29)
    frame.GroupBuffFilter.Scroll = Scroll()
    frame.GroupBuffFilter.shownSection, frame.GroupBuffFilter.hiddenSection = Category(false), Category(false)
    frame.categoryPool = Pool(function() return Category(false) end)
    frame.barCategory = Category(true)
    function frame:SetupLayoutManagerDropdown() self.LayoutDropdown:SetWidth(220) end
    -- CooldownViewerSettingsMixin:RefreshLayout: its categories released and added again, each filled.
    function frame:RefreshLayout()
        self.categoryPool:ReleaseAll()
        -- The bar category is of its own template: never handed out again as an icon category.
        local spare = self.categoryPool.spare
        for i = #spare, 1, -1 do
            if spare[i] == self.barCategory then table.remove(spare, i) end
        end
        for _, count in ipairs({ 8, 7, 2 }) do self.categoryPool:Acquire():RefreshLayout(count) end
        self.categoryPool.active[#self.categoryPool.active + 1] = self.barCategory
        self.barCategory:RefreshLayout(3)
    end
    function frame:ClientShows()
        self:RefreshLayout()
        for _, fn in ipairs(self.w_scripts.OnShow or {}) do fn(self) end
    end
    return frame
end

local function Load(adopted)
    local ns, P = { EMPTY = {}, L = setmetatable({}, { __index = function(_, k) return k end }) }, { after = {} }
    ns.panels = P
    function ns.IsSecret() return false end
    function ns.MissingPiece(name) Check(false, "the client has no " .. tostring(name)) end
    -- UI/SkillLineTab.lua's, which its own tests cover: here, what it is asked.
    function ns.AdoptSideTabs(window, under, own, first)
        adopted[#adopted + 1] = { window = window, under = under, own = own, frame = first and first[1], x = first and first[2],
            y = first and first[3] }
    end
    for _, stub in ipairs({ "OldInput", "DrainInput", "SkinDropdown", "SkinRedButton" }) do ns[stub] = function() end end
    -- UI/ScrollBars.lua's classic bar over a client thin one: here, which bars it is asked for.
    function ns.QuietScrollBar(bar, name, column) adopted.bars[#adopted.bars + 1] = { bar = bar, name = name, column = column } end
    -- UI/ScrollBars.lua's press on the track, and Panels.lua's inner border: which bars and which inset they are asked for.
    function ns.ScrollTrackJump(bar) adopted.jumps[#adopted.jumps + 1] = bar end
    function ns.ShowInsetBorder(slice, up) adopted.inset = { slice = slice, up = up } end
    assert(loadfile(ROOT .. "/Core/Hooks.lua"))("ClassicUIForever", ns)
    local file = loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/CooldownSettings.lua")
    Check(file ~= nil, "the settings window's file loads")
    if file then file("ClassicUIForever", ns) end
    return P.after.CooldownViewerSettings
end

local function Keys(t)
    local keys = {}
    for k in pairs(t) do keys[k] = true end
    return keys
end
local function NoNewKeys(t, before, what)
    for k in pairs(t) do
        -- w_ fields are this test's own notes on its stand-in frames.
        if not before[k] and not tostring(k):find("^w_") then Check(false, what .. " gained the field " .. tostring(k)) end
    end
end

-- His window measured (snip of 2026-12-27): the left border's inner edge 3.1 in, the scroll bar's left edge 30.6 from
-- the window's right.
local BORDER_IN, BAR_FROM_RIGHT = 3.1, 30.6

local adopted = { bars = {}, jumps = {} }
local after = Load(adopted)
Check(type(after) == "function", "the settings window's dressing is there")
if type(after) == "function" then
    -- The window is dressed at login, before the client ever fills it.
    local frame = Window()
    local frameKeys = Keys(frame)
    after(frame)
    Check(frame:GetWidth() == 338 and frame:GetHeight() == 424, "the window is the usual 338 x 424 (" .. frame:GetWidth() .. " x " ..
        frame:GetHeight() .. ")")
    local tl, br = Point(frame.CooldownScroll, "TOPLEFT"), Point(frame.CooldownScroll, "BOTTOMRIGHT")
    Check(tl[2] == frame and tl[4] == 11 and tl[5] == -72 and br[4] == -30 and br[5] == 29, "the list's box: 11 in, 30 from the right")
    tl = Point(frame.GroupBuffFilter, "TOPLEFT")
    Check(tl[2] == frame and tl[4] == 11, "the third tab's list in the same box")
    Check(frame.CooldownScroll.Content:GetWidth() == 289 and frame.GroupBuffFilter.Scroll.Content:GetWidth() == 289,
        "what the lists scroll is no wider than the list")
    local dressed = adopted.bars
    Check(#dressed == 2 and dressed[1].bar == frame.CooldownScroll.ScrollBar and dressed[2].bar == frame.GroupBuffFilter.Scroll.ScrollBar
        and dressed[1].name ~= dressed[2].name and dressed[1].column == true and dressed[2].column == true,
        "both lists' scroll bars wear our classic bar and its column: the third tab's too")
    Check(#adopted.jumps == 2 and adopted.jumps[1] == frame.CooldownScroll.ScrollBar
        and adopted.jumps[2] == frame.GroupBuffFilter.Scroll.ScrollBar, "a press on either list's track sends its knob there")
    Check(adopted.inset ~= nil and adopted.inset.slice == frame.Inset.NineSlice and adopted.inset.up == true,
        "the list wears Era's inner border, as the social windows'")
    Check(frame.SearchBox:GetWidth() == 229, "the search box ends inside the window (" .. frame.SearchBox:GetWidth() .. ")")
    for _, bar in ipairs({ frame.CooldownScroll.ScrollBar, frame.GroupBuffFilter.Scroll.ScrollBar }) do
        Check(Point(bar, "TOPLEFT")[5] == 8 and Point(bar, "TOPLEFT")[4] == 6, "a scroll bar's top is up level with the line over the list, its x kept")
        Check(Point(bar, "BOTTOMLEFT")[5] == 0, "its foot is left where the client hangs it")
    end

    -- The client shows the window: it fills every category, and its own grid lays the rows.
    frame:ClientShows()
    local first = frame.categoryPool.active[1]
    local items = first.itemPool.active
    Check(#items == 8, "the client filled a category of eight")
    local allSmall, lastOfRow, wrapped = true, items[7], items[8]
    for _, item in ipairs(items) do allSmall = allSmall and item:GetWidth() == 31 and item:GetHeight() == 31 end
    Check(allSmall, "each icon is 31, sized before the client's grid laid it")
    local rowEnd = 13 + Point(lastOfRow, "TOPLEFT")[4] + lastOfRow:GetWidth()
    Check(Near(rowEnd, 13 + 7 * 31 + 6 * 8) and rowEnd <= 289, "seven a row end inside the header (" .. rowEnd .. " of 289)")
    Check(Point(wrapped, "TOPLEFT")[4] == 0 and Point(wrapped, "TOPLEFT")[5] == -(31 + 8), "the eighth starts the next row, laid by the client")
    local header = first.Header
    local hl, hr = Point(header, "TOPLEFT"), Point(header, "TOPRIGHT")
    Check(hl[2] == first and hl[4] == 0 and hr[2] == first and hr[3] == "TOPLEFT" and hr[4] == 289, "a header is 289 wide from the list's left")
    local leftGap, rightGap = 11 - BORDER_IN, (338 - BAR_FROM_RIGHT) - (11 + 289)
    Check(Near(leftGap, rightGap, 1), string.format("a header stands as far from the left border as from the scroll bar (%.1f, %.1f)",
        leftGap, rightGap))
    local row = frame.barCategory.itemPool.active[1]
    Check(row:GetWidth() == 289 - 13 - 11 and row:GetHeight() == 38, "a bar row ends inside the header, its height the client's")
    Check(Point(frame.barCategory.Header, "TOPRIGHT")[4] == 289, "the bar category's header fitted too")

    -- The third tab: its two sections' headers, and its items as the client inits them.
    Check(Point(frame.GroupBuffFilter.shownSection.Header, "TOPRIGHT")[4] == 289 and
        Point(frame.GroupBuffFilter.hiddenSection.Header, "TOPRIGHT")[4] == 289, "the third tab's two headers fitted")
    local buff = New(GroupBuffFilterItemMixin)
    buff:SetSize(38, 38)
    buff:Init({}, frame.GroupBuffFilter.shownSection)
    Check(buff:GetWidth() == 31, "its items are 31 as the client sets them up")

    -- The client's foot: its drop down set to 220 at each setup, short of a 164 wide Revert button at our width.
    frame:SetupLayoutManagerDropdown()
    Check(frame.LayoutDropdown:GetWidth() == 338 - 5 - 3 - 6 - 164, "the layout drop down stops short of the Revert button (" ..
        frame.LayoutDropdown:GetWidth() .. ")")
    frame.UndoButton:SetWidth(73)
    frame:SetupLayoutManagerDropdown()
    Check(frame.LayoutDropdown:GetWidth() == 220, "with a narrow Revert button it keeps the client's 220")

    -- The side tabs: handed to our look at the dressing and on every show.
    Check(#adopted == 2 and adopted[1].window == frame and adopted[1].frame == frame and adopted[1].x == 1 and adopted[1].y == -51,
        "its side tabs are handed to our look, from the first side tab spot")
    frame:ClientShows()
    Check(#adopted == 3, "again on each show")
    Check(frame.categoryPool.active[1].itemPool.active[1]:GetWidth() == 31, "filled again: still 31")
    after(frame)
    frame:ClientShows()
    Check(#adopted == 5, "dressed twice: one hook on the client's show, not two")

    -- Nothing of ours on the client's frames: a field of ours would taint what the client reads there.
    NoNewKeys(frame, frameKeys, "the window")
    NoNewKeys(first, Keys(Category(false)), "a category")
    local plain = New(CooldownViewerSettingsItemMixin)
    plain.layoutIndex, plain.cooldownID, plain.orderIndex = 1, 1, 1
    NoNewKeys(items[1], Keys(plain), "an item")
end

-- A client without the item mixins: the window keeps its width (its rows could not be fitted), the usual height still.
CooldownViewerSettingsItemMixin, CooldownViewerSettingsBarItemMixin, GroupBuffFilterItemMixin = nil, nil, nil
local wide = Load({ bars = {}, jumps = {} })
if type(wide) == "function" then
    local frame = Window()
    wide(frame)
    Check(frame:GetWidth() == 399 and frame:GetHeight() == 424, "without the client's item mixins: 399 wide still, 424 tall (" ..
        frame:GetWidth() .. " x " .. frame:GetHeight() .. ")")
    Check(Point(frame.CooldownScroll, "TOPLEFT")[4] == 17, "and its list left where the client put it")
end

if failed > 0 then
    print("cooldown settings: " .. failed .. " failures")
    os.exit(1)
end
print("cooldown settings: ok")
