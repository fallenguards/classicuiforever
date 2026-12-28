local _, ns = ...

-- The cooldown manager's settings window at the usual window's size (the client's is 399 x 609), its three side tabs
-- in our side tab plate. The client lays its lists itself, seven icons a row: its rows are given smaller icons before
-- it lays them, never a scale (its drag and drop reads the rows unscaled) and never a field of ours.

local P = ns.panels
local A = P.after
local IsSecret = ns.IsSecret

local WIDTH, HEIGHT = 338, 424
-- The lists' box: as far in from the left border as its headers end short of the scroll bar (client 17, twice that),
-- down from the top and up from the foot as the client's, 30 left of the right edge for the scroll bar.
local LIST_LEFT, LIST_TOP, LIST_RIGHT, LIST_BOTTOM = 11, -72, -30, 29
-- A header's width (client 344) and a row's icon (client 38): seven and their six gaps of 8 from 13 in, inside it.
local LIST_W, ICON = 289, 31
local ROW_IN, ROW_END = 13, 11
-- The scroll bar's top, up level with the inset's line over the list and never over it (the client leaves the 12
-- between bare; at 11 our column's cap stood 3 pixels over the line).
local BAR_RAISE = 8
-- The first side tab off the window's top right, as the professions window's.
local TABS = { nil, 1, -51 }
-- The layout drop down (client 220) ends this far short of the Revert button, the two inside the window's foot.
local FOOT_LEFT, FOOT_RIGHT, FOOT_GAP, LAYOUTS_W = 5, 3, 6, 220
-- The search box (client 290, its gear button after it) ends as far short of the window's right as the client's.
local SEARCH_W = 290 - (399 - WIDTH)

-- True once the window wears our size: the client's rows then take the smaller icon as they are filled.
local narrow = false

-- An icon row's item, or a bar row (its icon the client's, the bar to the header's end).
local function SizeItem(item)
    if not narrow then return end
    if item.Bar then item:SetWidth(LIST_W - ROW_IN - ROW_END) else item:SetSize(ICON, ICON) end
end

local function FitHeader(section)
    local header = section and section.Header
    if not header then return end
    header:ClearAllPoints()
    header:SetPoint("TOPLEFT", section, "TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", section, "TOPLEFT", LIST_W, 0)
end

-- After each of the client's fills: every category it shows, its header to the list's width.
local function FitLists(frame)
    if not narrow then return end
    local pool = frame.categoryPool
    if type(pool) == "table" and pool.EnumerateActive then
        for category in pool:EnumerateActive() do FitHeader(category) end
    end
    local groups = frame.GroupBuffFilter
    if groups then
        FitHeader(groups.shownSection)
        FitHeader(groups.hiddenSection)
    end
end

-- content: the scrolled frame the client hangs its categories on (300 and 344 wide), no wider than the list.
local function PlaceList(list, frame, content)
    if not list then return end
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT", frame, "TOPLEFT", LIST_LEFT, LIST_TOP)
    list:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", LIST_RIGHT, LIST_BOTTOM)
    if content then content:SetWidth(LIST_W) end
end

-- The template hangs the bar off its scroll frame's right corners, level with them: its top points go up.
local function RaiseBar(bar)
    if not (bar and bar.GetNumPoints) then return end
    for i = 1, bar:GetNumPoints() do
        local point, rel, relPoint, x = bar:GetPoint(i)
        if type(point) == "string" and not IsSecret(point) and not IsSecret(x) and point:find("^TOP") then
            bar:SetPoint(point, rel, relPoint, x, BAR_RAISE)
        end
    end
end

-- The client sets the drop down to 220 at each setup; at our width it may not reach the Revert button.
local function FitFoot(frame)
    local layouts, undo = frame.LayoutDropdown, frame.UndoButton
    if not (narrow and layouts and undo) then return end
    local w = undo:GetWidth()
    if type(w) ~= "number" or IsSecret(w) then return end
    layouts:SetWidth(math.min(LAYOUTS_W, WIDTH - FOOT_LEFT - FOOT_RIGHT - FOOT_GAP - w))
end

local function Tabs(frame)
    TABS[1] = frame
    ns.AdoptSideTabs(frame, nil, nil, TABS)
end

-- The item mixins, hooked before the client makes a row: each row made after carries the hook, and is sized as the
-- client sets it, just before its grid is laid. Without them the window keeps the client's width.
local ITEM_HOOKS = { CooldownViewerSettingsItemMixin = { "SetAsCooldown", "SetAsEmptyCategory" },
    CooldownViewerSettingsBarItemMixin = { "SetAsCooldown", "SetAsEmptyCategory" }, GroupBuffFilterItemMixin = { "Init" } }
local hookable = true
for name, methods in pairs(ITEM_HOOKS) do
    local mixin = _G[name]
    for _, method in ipairs(methods) do
        if type(mixin) ~= "table" or type(mixin[method]) ~= "function" then
            hookable = false
        else
            ns.HookMethod(mixin, method, SizeItem)
        end
    end
end

function A.CooldownViewerSettings(frame)
    -- The client's panel art covered the inset's marble.
    if frame.Background then frame.Background:SetAlpha(0) end
    ns.DrainInput(frame.SearchBox)
    ns.SkinDropdown(frame.LayoutDropdown)
    ns.SkinRedButton(frame.UndoButton)
    local spells, groups = frame.CooldownScroll, frame.GroupBuffFilter
    -- Era's inner border round the list, as the social windows' and the vendor's.
    if frame.Inset then ns.ShowInsetBorder(frame.Inset.NineSlice, true) end
    -- Both lists are plain scroll frames whose spot nothing of the client's reads: a press on the track sends the knob.
    for i, bar in ipairs({ spells and spells.ScrollBar or false, groups and groups.Scroll and groups.Scroll.ScrollBar or false }) do
        if bar then
            ns.QuietScrollBar(bar, i == 1 and "cooldownSettings.knob" or "cooldownGroups.knob", true)
            ns.ScrollTrackJump(bar)
        end
    end
    frame:SetHeight(HEIGHT)
    if hookable then
        narrow = true
        frame:SetWidth(WIDTH)
        PlaceList(spells, frame, spells and spells.Content)
        PlaceList(groups, frame, groups and groups.Scroll and groups.Scroll.Content)
        if frame.SearchBox then frame.SearchBox:SetWidth(SEARCH_W) end
        ns.HookMethod(frame, "RefreshLayout", FitLists)
        ns.HookMethod(frame, "SetupLayoutManagerDropdown", FitFoot)
        FitLists(frame)
        FitFoot(frame)
    end
    RaiseBar(spells and spells.ScrollBar)
    RaiseBar(groups and groups.Scroll and groups.Scroll.ScrollBar)
    ns.HookScriptOnce(frame, "OnShow", Tabs, "cooldownTabs")
    Tabs(frame)
end
