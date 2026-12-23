local _, ns = ...

-- Side panel stat page: every section but resistances (the sheet has a column), each in a box. A head folds its box
-- on a click and moves it on a drag; the order and the folds are the profile's (statListOrder, statListFolded).

local Lines = ns.StatLines
local LIST_BOX = { bg = { 0, 0, 0, 0.55 }, bgFirst = true, grey = Lines.RIM }
local LIST_ROW, LIST_HEAD, LIST_GAP = 13, 20, 3
-- The stat boxes' own width from the page's left (SIDE_PANEL_WIDTH widens only the panel); the scroll bar from the
-- page's top right and bottom right corners (x + right, y + up).
local STATS_LIST_WIDTH = 168
local STATS_SCROLL_X = -9
local STATS_SCROLL_TOP = -2
local STATS_SCROLL_BOTTOM = 1
-- Its housing (the column art): left from the bar, ends past the bar's (top up, foot down: the housing's length is the
-- bar's plus both); arrow nudges; the knob beside the arrows' line and its run past the track's ends.
local STATS_SCROLL_HOUSING_X = -10.5
local STATS_SCROLL_HOUSING_TOP = 7
local STATS_SCROLL_HOUSING_BOTTOM = -6
local STATS_SCROLL_UP_ARROW_X = 0
local STATS_SCROLL_UP_ARROW_Y = 2
local STATS_SCROLL_DOWN_ARROW_X = 0
local STATS_SCROLL_DOWN_ARROW_Y = -2
local STATS_SCROLL_KNOB_X = 1
local STATS_SCROLL_KNOB_TRAVEL = 7
-- A dragged box this close to the page's top or bottom scrolls it, at this many units a second.
local EDGE, EDGE_SPEED = 24, 240
local list

-- The side panel's scroll bar, the stat page's and the equipment page's alike (same spot): on page (either page frame,
-- both laid the same), dressed as the old bar, every number above.
function ns.PlaceSidePanelScroll(bar, page)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", page, "TOPRIGHT", STATS_SCROLL_X, STATS_SCROLL_TOP)
    bar:SetPoint("BOTTOMLEFT", page, "BOTTOMRIGHT", STATS_SCROLL_X, STATS_SCROLL_BOTTOM)
    ns.SkinMinimalScrollBar(bar)
    ns.ScrollTrackArt(bar, {
        houseX = STATS_SCROLL_HOUSING_X,
        houseTop = STATS_SCROLL_HOUSING_TOP,
        houseFoot = STATS_SCROLL_HOUSING_BOTTOM,
        upX = STATS_SCROLL_UP_ARROW_X,
        upY = STATS_SCROLL_UP_ARROW_Y,
        downX = STATS_SCROLL_DOWN_ARROW_X,
        downY = STATS_SCROLL_DOWN_ARROW_Y,
        knobX = STATS_SCROLL_KNOB_X,
        knobReach = STATS_SCROLL_KNOB_TRAVEL,
    })
end

---------------------------------------------------------------- order and folds

-- Section keys in one string each, so a profile copies them as any other pick.
local function Keys(text)
    local keys, set = {}, {}
    if type(text) == "string" then
        for key in text:gmatch("%w+") do
            if not set[key] then keys[#keys + 1], set[key] = key, true end
        end
    end
    return keys, set
end

-- The boxes in the saved order; one it does not name keeps its usual place after them.
local function Sort()
    local rank = {}
    for i, key in ipairs((Keys(ns.db.statListOrder))) do rank[key] = i end
    table.sort(list.boxes, function(a, b)
        local x, y = rank[a.section.key] or 100 + a.usual, rank[b.section.key] or 100 + b.usual
        return x < y
    end)
end

local function SaveOrder()
    local keys, usual = {}, true
    for i, box in ipairs(list.boxes) do
        keys[i] = box.section.key
        usual = usual and box.usual == i
    end
    ns.db.statListOrder = usual and "" or table.concat(keys, " ")
end

local function Fold(key)
    local keys, set = Keys(ns.db.statListFolded)
    if set[key] then
        for i = #keys, 1, -1 do
            if keys[i] == key then table.remove(keys, i) end
        end
    else
        keys[#keys + 1] = key
    end
    ns.db.statListFolded = table.concat(keys, " ")
end

---------------------------------------------------------------- layout

local function PlaceBox(box, y)
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", list.child, "TOPLEFT", 0, -y)
    box:SetPoint("TOPRIGHT", list.child, "TOPRIGHT", 0, -y)
end

local function LayoutList()
    local width = list.scroll:GetWidth()
    if width and width > 0 then list.child:SetWidth(width) end
    local drag = list.drag
    if not drag then Sort() end
    local _, folded = Keys(ns.db.statListFolded)
    local y = 0
    for _, box in ipairs(list.boxes) do
        local open = not folded[box.section.key]
        ns.SetCollapseIcon(box.head.icon, not open)
        local n = 0
        for i, row in ipairs(box.rows) do
            if open and box.has[i] then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", box, "TOPLEFT", 10, -LIST_HEAD - n * LIST_ROW)
                row:SetPoint("RIGHT", box, "RIGHT", -8, 0)
                row:Show()
                n = n + 1
            else
                row:Hide()
            end
        end
        local tall = LIST_HEAD + (n > 0 and n * LIST_ROW + 6 or 4)
        box:SetHeight(tall)
        box.y, box.tall = y, tall
        PlaceBox(box, drag and drag.box == box and drag.y or y)
        y = y + tall + LIST_GAP
    end
    list.extent = y
    list.child:SetHeight(math.max(1, y))
    -- A fold can leave the view past the new end.
    local over = math.max(0, y - (list.scroll:GetHeight() or 0))
    local at = list.scroll:GetVerticalScroll()
    if not ns.IsSecret(at) and at > over then list.scroll:SetVerticalScroll(over) end
    list.laid = true
end

---------------------------------------------------------------- dragging a box by its head

local function CursorY()
    local _, y = GetCursorPosition()
    return y / list.child:GetEffectiveScale()
end

local function ScrollAt()
    local at = list.scroll:GetVerticalScroll()
    return not ns.IsSecret(at) and at or 0
end

-- Near the page's edge the page scrolls on, so a box reaches a place out of view.
local function EdgeScroll(cursor, elapsed)
    local top, tall = list.scroll:GetTop(), list.scroll:GetHeight()
    if ns.IsSecret(top) or ns.IsSecret(tall) or not top then return end
    local way = (cursor > top - EDGE and -1) or (cursor < top - tall + EDGE and 1) or 0
    if way == 0 then return end
    local at = ScrollAt()
    local to = math.max(0, math.min(math.max(0, list.extent - tall), at + way * EDGE_SPEED * elapsed))
    if to ~= at then list.scroll:SetVerticalScroll(to) end
end

-- The held box follows the mouse; the others close up round the place it would take.
local function DragStep(_, elapsed)
    local drag = list.drag
    if not drag then return list.dragJob:Sleep() end
    local cursor = CursorY()
    EdgeScroll(cursor, elapsed)
    local box, boxes = drag.box, list.boxes
    local y = drag.from + (drag.cursor - cursor) + (ScrollAt() - drag.scroll)
    drag.y = math.max(0, math.min(list.extent - LIST_GAP - box.tall, y))
    local at = 1
    for i, other in ipairs(boxes) do
        if other == box then at = i end
    end
    local to = at
    while to > 1 and drag.y < boxes[to - 1].y + boxes[to - 1].tall / 2 do to = to - 1 end
    if to == at then
        while to < #boxes and drag.y + box.tall > boxes[to + 1].y + boxes[to + 1].tall / 2 do to = to + 1 end
    end
    if to ~= at then
        table.remove(boxes, at)
        table.insert(boxes, to, box)
        LayoutList()
    else
        PlaceBox(box, drag.y)
    end
end

local function DragStart(head)
    local box = head:GetParent()
    list.drag = { box = box, from = box.y, y = box.y, cursor = CursorY(), scroll = ScrollAt(), level = box:GetFrameLevel() }
    box:SetFrameLevel(list.drag.level + 20)
    list.dragJob:Wake()
end

local function DragStop()
    local drag = list.drag
    if not drag then return end
    list.drag, list.dropped = nil, GetTime()
    list.dragJob:Sleep()
    drag.box:SetFrameLevel(drag.level)
    SaveOrder()
    LayoutList()
end

local function HeadClick(head)
    -- The release that drops a box is no click on its head.
    if list.drag or list.dropped == GetTime() then return end
    Fold(head:GetParent().section.key)
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    LayoutList()
end

---------------------------------------------------------------- the page

local function ListBox(section)
    local box = ns.NewFrame("Frame", nil, list.child, ns.BACKDROP_TEMPLATE)
    ns.Backdrop(box, ns.BACKDROP.TIP12, LIST_BOX)
    local head = ns.NewFrame("Button", nil, box)
    head:SetPoint("TOPLEFT", box, "TOPLEFT", 4, -3)
    head:SetPoint("TOPRIGHT", box, "TOPRIGHT", -4, -3)
    head:SetHeight(LIST_HEAD - 5)
    head.icon = head:CreateTexture(nil, "ARTWORK")
    head.icon:SetSize(14, 14)
    head.icon:SetPoint("LEFT", head, "LEFT", 2, 0)
    local glow = head:CreateTexture(nil, "HIGHLIGHT")
    glow:SetTexture(ns.ART.PLUS_GLOW)
    glow:SetBlendMode("ADD")
    glow:SetAllPoints(head.icon)
    head.text = head:CreateFontString(nil, "ARTWORK")
    head.text:SetFontObject(ns.FONT_GOLD or "GameFontNormal")
    head.text:SetPoint("LEFT", head.icon, "RIGHT", 4, 0)
    head.text:SetText(section.label)
    head:SetScript("OnClick", HeadClick)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", DragStart)
    head:SetScript("OnDragStop", DragStop)
    box.head, box.section, box.rows, box.has = head, section, {}, {}
    for i = 1, #section.stats do box.rows[i] = Lines.Line(box) end
    return box
end

-- Filled while seen, and unseen on sheet open or before first show; while the game hides numbers, what it lets show.
function ns.UpdateStatList(opening)
    if not list then return end
    local seen = list.frame:IsVisible()
    if not seen and not opening and list.filled then return end
    local hidden = Lines.Withheld()
    for _, box in ipairs(list.boxes) do
        for i, entry in ipairs(box.section.stats) do
            box.has[i] = Lines.Fill(box.rows[i], entry, nil, hidden)
        end
    end
    list.filled = true
    if seen then LayoutList() else list.laid = false end
end

-- The stat page, made once on the given parent; the caller anchors it.
function ns.StatList(parent)
    if list then return list.frame end
    local frame = ns.NewFrame("Frame", nil, parent)
    local scroll = ns.NewFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    scroll:SetWidth(STATS_LIST_WIDTH)
    local child = ns.NewFrame("Frame", nil, scroll)
    child:SetSize(1, 1)
    scroll:SetScrollChild(child)
    scroll:EnableMouseWheel(true)
    -- The client's thin bar run by its own helper, dressed as the old one (arrows, knob, column art).
    local util = _G.ScrollUtil
    local ok, bar = pcall(ns.NewFrame, "EventFrame", nil, frame, "MinimalScrollBar")
    if ok and bar and bar.Track and util and util.InitScrollFrameWithScrollBar then
        ns.PlaceSidePanelScroll(bar, frame)
        util.InitScrollFrameWithScrollBar(scroll, bar)
        ns.StatOwnRange(scroll, bar, function() return list and list.extent or 0 end)
        scroll:SetPanExtent(LIST_ROW * 3)
    else
        if ok and bar then bar:Hide() end
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local over = math.max(0, child:GetHeight() - self:GetHeight())
            self:SetVerticalScroll(math.max(0, math.min(over, self:GetVerticalScroll() - delta * LIST_ROW * 3)))
        end)
    end
    list = { frame = frame, scroll = scroll, child = child, boxes = {} }
    frame.list = list
    for _, section in ipairs(Lines.Sections()) do
        if not section.resistances then
            local box = ListBox(section)
            list.boxes[#list.boxes + 1] = box
            box.usual = #list.boxes
        end
    end
    list.dragJob = ns.Sched.OnFrame(ns.NewFrame("Frame", nil, frame), { name = "statList.drag", every = 0, fn = DragStep, awake = false })
    scroll:SetScript("OnSizeChanged", LayoutList)
    frame:SetScript("OnShow", function() ns.UpdateStatList() end)
    frame:SetScript("OnHide", DragStop)
    return frame
end
