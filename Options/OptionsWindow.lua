local _, ns = ...
local L = ns.L

-- The /fcui options window: the pages down the left (the toggles' groups, then Profiles, FAQ and Support), the picked
-- one on the right; typing in the search lists the matches from every page. The game's settings page shows this same
-- window, moved in and scaled to its room.

local O = ns.options
local TITLE = O.TITLE
local EMPTY = ns.EMPTY
local ROW, INDENT = O.ROW, O.INDENT
local WIDTH, COLUMNS = 800, 2
local SIDE_X, SIDE_W = 20, 166
local PANE_X, PANE_TOP = 196, 34
local PANE_W = WIDTH - PANE_X - 20
local NAV_ROW, NAV_TOP, SEARCH_Y, NAV_INSET = 18, 64, 38, 12
-- The sidebar's least foot: the full list runs past it; a package's few pages would leave a strip of a window.
local MIN_BOTTOM = 440
-- The game's settings' home page: its search row over the list, and the page it stands for.
local HOME_HEAD, HOME = 30, {}
-- The list inside the page box: under its title row, clear of the scroll bar.
local LIST_X, LIST_TOP = PANE_X + 12, PANE_TOP + 38
local LIST_W = PANE_W - 40
local NOTE_GAP = 8
-- A toggles page's foot: its Toggle none and Default toggles, the list ending above them; its own search at the top.
local PAGE_FOOT, PAGE_FOOT_Y, PAGE_SEARCH_W = 32, 9, 190
local LINE_COLOR = { 0.47, 0.47, 0.47, 0.63 }
-- The 1.x options boxes: the tooltip edge in grey over a dark fill.
local BOX_LOOK = { bg = { 0.15, 0.15, 0.15, 0.85 }, bgFirst = true, base = { 0.6, 0.6, 0.6, 1 } }
O.LINE_COLOR, O.BOX_LOOK = LINE_COLOR, BOX_LOOK
local TOPLEVEL = { toplevel = true }
local HIGHLIGHT = "Interface\\QuestFrame\\UI-QuestTitleHighlight"
-- After the toggles' pages, the reading pages: title key and builder.
local PANES = { { "OPTWIN_TAB_PROFILES", "ProfilesPane" }, { "OPTWIN_TAB_FAQ", "FaqPane" }, { "OPTWIN_TAB_SUPPORT", "SupportPane" } }

local window, embedded

-- keys: the toggles touched (nil: every one). Bulk writes skip ToggleChanged's per-key side effects on purpose; the
-- reload ask runs before Refresh reads it.
local function Finish()
    ns.ApplyAll()
    ns.AskReloadIfNeeded()
    if window then window:Refresh(true) end
end

local function TurnOff(keys)
    -- The page's buttons leave the edit mode boxes' options (layout) to their layouts.
    for _, entry in ipairs(ns.TOGGLES) do
        local key = entry[1]
        if (not keys or keys[key]) and not entry.layout and O.InNone(key) then ns.db[key] = false end
    end
    -- A radio pick that is a classic piece: the game's own choice instead.
    for _, key in ipairs(O.NONE_PICKS) do
        if not keys or keys[key] then
            for _, other in ipairs(ns.TOGGLE_RADIO[key] or EMPTY) do ns.db[other] = other == key end
        end
    end
    Finish()
end

-- numbers: the number rows to put back too, through their setters so they apply live.
local function Reset(keys, numbers)
    ns.ResetToggles(keys)
    for _, row in ipairs(numbers) do row.reset() end
    Finish()
end

local function NumberRows(rows, page)
    local out = {}
    for _, row in ipairs(rows) do
        if row.reset and (not page or row.page == page) then out[#out + 1] = row end
    end
    return out
end

-- Toggle none and Default toggles for every page: the interface size's box in their confirms (#181). Toggle none's
-- while Era's size we set still stands; Default toggles' while the interface stands at another size than Era's.
local confirmNone = O.BoxConfirm("ForeverClassicUINoneConfirm", L["OPTWIN_ALL_NONE_CONFIRM"], L["OPTWIN_NONE_SCALE"],
    L["OPTWIN_NONE_SCALE_TIP"])
local function ConfirmNone()
    confirmNone(ns.EraScaleOurs and ns.EraScaleOurs() or false, function(scale)
        TurnOff(nil)
        if scale then ns.EraScaleGiveBack() end
    end)
end

local confirmReset = O.BoxConfirm("ForeverClassicUIResetConfirm", L["OPTWIN_ALL_RESET_CONFIRM"],
    function() return L["OPTWIN_RESET_SCALE"]:format(ns.EraScalePercent() or 90) end, L["OPTWIN_RESET_SCALE_TIP"])
local function ConfirmReset()
    confirmReset(ns.EraScaleWanted and ns.EraScaleWanted() or false, function(scale)
        Reset(nil, window and NumberRows(window.built.rows) or EMPTY)
        if scale then ns.UseEraScale() end
    end)
end
-- A page's own: data holds its keys (and number rows for the reset); the text names the page.
ns.Popup("FCUI_PAGE_NONE", {
    text = L["OPTWIN_PAGE_NONE_CONFIRM"],
    button1 = OKAY,
    button2 = CANCEL,
    OnAccept = function(_, data) TurnOff(data.keys) end,
})
ns.Popup("FCUI_PAGE_RESET", {
    text = L["OPTWIN_PAGE_RESET_CONFIRM"],
    button1 = OKAY,
    button2 = CANCEL,
    OnAccept = function(_, data) Reset(data.keys, data.numbers) end,
})

local function Tip(region, label, tooltip)
    region.label, region.tooltip = label, tooltip
    ns.AttachTip(region, O.OPTION_TIP)
end

-- Every page's buttons: label, tooltip, popup.
local ALL_BUTTONS = {
    { "OPTWIN_TOGGLE_NONE", "OPTWIN_TURNS_EVERY_PIECE_OF_THE", ConfirmNone },
    { "OPTWIN_RESET_TOGGLES", "OPTWIN_PUTS_EVERY_CHECKBOX_AND_NUMBER", ConfirmReset },
    { "OPTWIN_RESET_WINDOWS", "OPTWIN_PUTS_EVERY_WINDOW_BACK", "FCUI_WINDOWS_RESET" },
}
local function AllPagesButton(parent, spec, width)
    local button = ns.PanelButton(parent, L[spec[1]], width)
    button:SetScript("OnClick", function()
        if type(spec[3]) == "function" then spec[3]() else StaticPopup_Show(spec[3]) end
    end)
    Tip(button, L[spec[1]], L[spec[2]])
    return button
end

-- Drawn on host (a box), placed from the window's corner.
local function Line(host, frame, x, y, w)
    local line = host:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(unpack(LINE_COLOR))
    line:SetSize(w, 1)
    line:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
    return line
end

-- A page's name in the list: gold, white with the quest log's highlight while picked. inset: a nested page's (NAV_INSET).
local function NavButton(box, frame, label, y, onClick, inset)
    local button = ns.NewFrame("Button", nil, box)
    button:SetSize(SIDE_W - 12, NAV_ROW)
    button:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDE_X + 6, -y)
    local text = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("LEFT", button, "LEFT", 8 + (inset or 0), 0)
    text:SetText(label)
    button:SetFontString(text)
    button:SetHighlightTexture(HIGHLIGHT, "ADD")
    button:SetScript("OnClick", onClick)
    function button:SetPicked(on)
        text:SetFontObject(on and "GameFontHighlight" or "GameFontNormal")
        if on then self:LockHighlight() else self:UnlockHighlight() end
    end
    return button
end

-- The toggles' pages in list order: the Windows page (the table's first), its module's other pages under it
-- (nested[page]), then the other modules' pages as the table has them.
local function Pages()
    local module, pages, nested, rest = nil, {}, {}, {}
    for _, entry in ipairs(ns.TOGGLES) do
        local page = entry.group
        if page == O.MASTER_PAGE then module = entry.module end
        if page and (page == O.MASTER_PAGE or (module ~= nil and entry.module == module)) then
            pages[#pages + 1], nested[page] = page, page ~= O.MASTER_PAGE or nil
        elseif page then
            rest[#rest + 1] = page
        end
    end
    for _, page in ipairs(rest) do pages[#pages + 1] = page end
    return pages, nested
end

-- The page list as wide as its longest name in the game's language (Italian runs long); the window grows as much.
local function FitNames(frame, pages, nested)
    local probe = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local widest = 0
    local function Fit(name, inset)
        probe:SetText(name)
        widest = math.max(widest, probe:GetStringWidth() + inset)
    end
    for _, name in ipairs(pages) do Fit(name, nested[name] and NAV_INSET or 0) end
    for _, spec in ipairs(PANES) do Fit(L[spec[1]], 0) end
    probe:Hide()
    local extra = math.max(0, math.ceil(widest - (SIDE_W - 26)))
    SIDE_W, PANE_X, WIDTH = SIDE_W + extra, PANE_X + extra, WIDTH + extra
    LIST_X = PANE_X + 12
end

-- The pages' names down the list from y: the Windows page, its module's pages nested under it, a line, then the other
-- modules' pages. Returns the y under the last.
local function LayPages(box, frame, pages, nested, y)
    for i, page in ipairs(pages) do
        frame.nav[page] = NavButton(box, frame, page, y, function() frame:ShowPage(page) end, nested[page] and NAV_INSET)
        y = y + NAV_ROW
        if (page == O.MASTER_PAGE or nested[page]) and not (pages[i + 1] and nested[pages[i + 1]]) then
            Line(box, frame, SIDE_X + 10, y + 4, SIDE_W - 20)
            y = y + 9
        end
    end
    return y
end

-- The left side: search, then the pages' box with its All pages buttons at the foot. Returns its height.
local function Sidebar(frame, pages, nested)
    local search = ns.SearchBox(frame, SIDE_W - 14, L["OPTWIN_SEARCH_TOGGLES"])
    search:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDE_X + 8, -SEARCH_Y)
    frame.search = search

    local box = ns.NewFrame("Frame", nil, frame, "BackdropTemplate")
    ns.Backdrop(box, ns.BACKDROP.TIP16, BOX_LOOK)
    box:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDE_X, -NAV_TOP)
    box:SetWidth(SIDE_W)
    frame.navBox = box
    frame.nav = {}
    local y = NAV_TOP + 9
    y = LayPages(box, frame, pages, nested, y)
    Line(box, frame, SIDE_X + 10, y + 4, SIDE_W - 20)
    y = y + 9
    for _, spec in ipairs(PANES) do
        local name = L[spec[1]]
        frame.nav[name] = NavButton(box, frame, name, y, function() frame:ShowPage(name) end)
        y = y + NAV_ROW
    end
    -- A short page list (a standalone package's): the All pages block at the foot of a window of fair height.
    y = math.max(y, MIN_BOTTOM - 26 * (#ALL_BUTTONS + 1))
    -- All pages: its name in the middle of the line, the line broken round it.
    y = y + 9
    local head = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    head:SetPoint("CENTER", frame, "TOPLEFT", SIDE_X + SIDE_W / 2, -y)
    head:SetText(L["OPTWIN_ALL_PAGES"])
    local half = head:GetStringWidth() / 2 + 6
    Line(box, frame, SIDE_X + 10, y, SIDE_W / 2 - half - 10)
    Line(box, frame, SIDE_X + SIDE_W / 2 + half, y, SIDE_W / 2 - half - 10)
    y = y + 11
    for _, spec in ipairs(ALL_BUTTONS) do
        AllPagesButton(box, spec, SIDE_W - 20):SetPoint("TOPLEFT", frame, "TOPLEFT", SIDE_X + 10, -y)
        y = y + 26
    end
    box:SetHeight(y + 6 - NAV_TOP)
    return y + 6
end

-- The list's top under a reading page's header (headH), down to the box's foot, less a toggles page's buttons (foot).
local function FitList(frame, headH, foot)
    local list = frame.list
    ns.SetPointOnce(list, "TOPLEFT", frame, "TOPLEFT", LIST_X, -(LIST_TOP + headH))
    list:SetSize(LIST_W, frame.listBottom - LIST_TOP - headH - (foot or 0))
end

-- The window's foot (bottom): the page box and its list down to it.
local function SetFoot(frame, bottom)
    frame:SetHeight(bottom + 20)
    frame.pageBox:SetHeight(bottom - PANE_TOP)
    frame.listBottom = bottom - 8
end

-- The right side: the page's box, its title, the page's own Toggle none and Reset toggles, the scrolling list; its foot
-- level with the sidebar's (bottom).
local function PageArea(frame, bottom)
    local box = ns.NewFrame("Frame", nil, frame, "BackdropTemplate")
    ns.Backdrop(box, ns.BACKDROP.TIP16, BOX_LOOK)
    box:SetPoint("TOPLEFT", frame, "TOPLEFT", PANE_X, -PANE_TOP)
    box:SetSize(PANE_W, bottom - PANE_TOP)
    frame.pageBox = box
    local title = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", box, "TOPLEFT", 14, -12)
    frame.pageTitle = title
    local reset = ns.PanelButton(box, L["OPTWIN_RESET_TOGGLES"], 110)
    reset:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -12, PAGE_FOOT_Y)
    reset:SetScript("OnClick", function()
        local data = { keys = frame:PageKeys(), numbers = NumberRows(frame.built.rows, frame.page) }
        StaticPopup_Show("FCUI_PAGE_RESET", frame.page, nil, data)
    end)
    Tip(reset, L["OPTWIN_RESET_TOGGLES"], L["OPTWIN_PAGE_RESET_TIP"])
    local none = ns.PanelButton(box, L["OPTWIN_TOGGLE_NONE"], 110)
    none:SetPoint("RIGHT", reset, "LEFT", -6, 0)
    none:SetScript("OnClick", function() StaticPopup_Show("FCUI_PAGE_NONE", frame.page, nil, { keys = frame:PageKeys() }) end)
    Tip(none, L["OPTWIN_TOGGLE_NONE"], L["OPTWIN_PAGE_NONE_TIP"])
    frame.pageButtons = { none, reset }
    -- This page's own search, where its buttons stood: only its rows (the sidebar's searches every page).
    local find = ns.SearchBox(box, PAGE_SEARCH_W, L["OPTWIN_SEARCH_PAGE"])
    find:SetPoint("TOPRIGHT", box, "TOPRIGHT", -16, -10)
    frame.pageSearch = find
    -- A module page's switch (Core/Modules.lua): its state and one button, between the title and the page's search.
    local switch = ns.PanelButton(box, L["OPTWIN_TURN_OFF"], 90)
    switch:SetPoint("RIGHT", find, "LEFT", -12, 0)
    switch:SetScript("OnClick", function() O.ModuleClick(frame) end)
    Tip(switch, L["MODULE_SWITCH"], L["MODULE_SWITCH_TIP"])
    -- Two lines at most; its width and the title's room are fitted per page (Options/ModuleSwitch.lua FitTitle).
    local state = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    state:SetPoint("RIGHT", switch, "LEFT", -8, 0)
    state:SetJustifyH("RIGHT")
    state:SetMaxLines(2)
    frame.moduleSwitch, frame.moduleState = switch, state
    frame.stateRight = 16 + PAGE_SEARCH_W + 12 + 90 + 8 -- the box's right edge to the state's: search, button, gaps
    -- The game's settings' home page (its ClassicUI Forever entry): every page's buttons in the header, the search
    -- under it, a line while it is empty.
    frame.homeButtons = {}
    for i = #ALL_BUTTONS, 1, -1 do
        local button = AllPagesButton(box, ALL_BUTTONS[i], 110)
        local prev = frame.homeButtons[#frame.homeButtons]
        if prev then button:SetPoint("RIGHT", prev, "LEFT", -6, 0) else button:SetPoint("TOPRIGHT", box, "TOPRIGHT", -12, -7) end
        button:Hide()
        frame.homeButtons[#frame.homeButtons + 1] = button
    end
    frame.homeHint = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.homeHint:SetPoint("TOPLEFT", frame, "TOPLEFT", LIST_X + 4, -(LIST_TOP + HOME_HEAD))
    frame.homeHint:SetText(L["OPTWIN_SETTINGS_HOME"])
    frame.homeHint:Hide()

    -- Where a reading page puts its caption and buttons, over its list.
    local top = ns.NewFrame("Frame", nil, box)
    top:SetPoint("TOPLEFT", frame, "TOPLEFT", LIST_X, -LIST_TOP)
    top:SetSize(LIST_W, 1)
    frame.pageTop = top
    -- A toggles page's note (O.PAGE_NOTES) over its rows, the list under it.
    local note = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    note:SetPoint("TOPLEFT", top, "TOPLEFT", 4, 0)
    note:SetPoint("TOPRIGHT", top, "TOPRIGHT", -4, 0)
    note:SetJustifyH("LEFT")
    note:Hide()
    frame.pageNote = note
    local list = ns.NewFrame("ScrollFrame", nil, box)
    list:SetClipsChildren(true)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) frame.listBar:SetValue(frame.listBar:GetValue() - delta * ROW) end)
    local child = ns.NewFrame("Frame", nil, list)
    child:SetSize(LIST_W, 1)
    list:SetScrollChild(child)
    frame.list, frame.listChild = list, child
    frame.listBottom = bottom - 8
    FitList(frame, 0)
    frame.listBar = ns.ClassicScrollBar(box, list, function(value) list:SetVerticalScroll(value) end)
    frame.listBar.hideWhenIdle = true
end

-- Word starts in name, keywords or page title first, tooltip only when nothing matched those. A page shows its rows, each
-- top-level row and its own with them a block for the columns; searching shows every page's matches with the boxes above
-- them, each page under its title, matches lit; pageOnly: a page's own search, its matches laid as the page lays them.
local function Blocks(built, text, page, pageOnly, moduled)
    local words = {}
    for word in text:gmatch("%S+") do words[#words + 1] = word:gsub("%p", "%%%0") end
    local level, best = {}, 0
    for _, row in ipairs(built.rows) do
        level[row] = #words > 0 and ns.OptionMatchLevel(row, words) or 0
        if level[row] > best then best = level[row] end
    end
    local matched = {}
    for _, row in ipairs(built.rows) do matched[row] = best > 0 and level[row] == best end
    local searching = text ~= ""
    local hit = ns.OptionSearchHits(built.rows, matched, built.parentOf, searching, words)
    local across = searching and not pageOnly
    local blocks, byPage, count = {}, {}, 0
    local function NewBlock(head)
        local block = { head = head, rows = head and 1 or 0 }
        blocks[#blocks + 1] = block
        count = count + block.rows
        return block
    end
    local function Push(block, row)
        block[#block + 1] = row
        block.rows = block.rows + 1
        count = count + 1
    end
    -- On a page a sub-heading starts a block of its own, so the columns may split before it.
    local function AddKids(block, key)
        for _, other in ipairs(built.kids[key] or EMPTY) do
            if hit[other.key] then
                if other.sub and not across then block = NewBlock() end
                Push(block, other)
                block = AddKids(block, other.key)
            end
        end
        return block
    end
    -- A page's top-level heading keeps the rows after it in its block, so the columns never split a heading from them.
    local section, header
    for _, row in ipairs(built.rows) do
        local shown = hit[row.key] and (across or row.page == page) and not (row.hideIf and row.hideIf())
        if not shown then
            row:Hide()
        elseif row.header and not across and not moduled then
            -- The page's own switch (Gamepad's): beside the title, its rows the page's blocks, split at headings. On a
            -- module page the header holds the module's switch, so this one stands first in the list.
            header = row
            section = AddKids(NewBlock(), row.key)
        elseif not row.parent then
            -- Searching: one block per page under its title; a page: one per top-level row, or per heading's run.
            local block = across and byPage[row.page] or (not across and not row.sub and section)
            if not block then
                block = NewBlock(across and built.heads[row.page] or nil)
                if across then byPage[row.page] = block end
            end
            Push(block, row)
            local last = AddKids(block, row.key)
            if not across and (row.sub or section) then section = last end
        end
    end
    return blocks, count, matched, header
end

local function Clean(box) return ((box:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")) end

local function PlaceRows(frame)
    if not frame.built then return end
    local built = frame.built
    local text, own = Clean(frame.search), Clean(frame.pageSearch)
    local pageOnly = text == "" and own ~= ""
    if pageOnly then text = own end
    local blocks, count, matched, header = Blocks(built, text, frame.page, pageOnly, frame.pageModule ~= nil)
    for _, head in pairs(built.heads) do head:Hide() end
    -- Column-major, whole blocks in order: split where the taller column is shortest.
    local split, shortest, before = #blocks, math.huge, 0
    for i = 0, #blocks do
        if i > 0 then before = before + blocks[i].rows end
        local taller = math.max(before, count - before)
        if taller < shortest then split, shortest = i, taller end
    end
    local colW = LIST_W / COLUMNS
    local column, row, per = 0, 0, 0
    local child = frame.listChild
    local function Put(at, region, x)
        ns.SetPointOnce(region, "TOPLEFT", child, "TOPLEFT", column * colW + x, -at * ROW)
        region.listAt = at
        region:Show()
        if region.keyLow then O.ShowMatch(region, text ~= "" and matched[region] == true) end
    end
    for i, block in ipairs(blocks) do
        if column < COLUMNS - 1 and i == split + 1 and row > 0 then column, row = column + 1, 0 end
        if block.head then
            Put(row, block.head, 0)
            row = row + 1
        end
        for _, region in ipairs(block) do
            Put(row, region, (region.depth or 0) * INDENT)
            row = row + 1
        end
        if row > per then per = row end
    end
    child:SetHeight(math.max(1, per * ROW))
    frame.listBar:SetRange(math.max(0, per * ROW - frame.list:GetHeight()), ROW)
    -- The header row stands on the page's box (the list clips its own), and goes back to the list for a search.
    for _, other in ipairs(built.rows) do
        if other.header and other ~= header and other:GetParent() ~= child then other:SetParent(child) end
    end
    if header then
        if header:GetParent() ~= frame.pageBox then header:SetParent(frame.pageBox) end
        ns.SetPointOnce(header, "LEFT", frame.pageTitle, "RIGHT", 16, 0)
        header:Show()
    end
end

-- What the right side shows: a toggles page, a reading page, or the search's matches from every page. keepScroll: a
-- refresh after a toggle stays where the player is; a new page, a search or an open starts at the top (#197).
local function Show(frame, keepScroll)
    local searching = (frame.search:GetText() or "") ~= ""
    local home = frame.page == HOME
    local pane = not searching and frame.panes[frame.page]
    frame.search.hint:SetShown(not searching)
    frame.search.clear:SetShown(searching)
    frame.pageTitle:SetText(searching and (_G.SEARCH or L["OPTWIN_SEARCH_TOGGLES"]) or home and TITLE or frame.page)
    local toggles = not searching and not pane and not home
    for _, button in ipairs(frame.pageButtons) do button:SetShown(toggles) end
    local titleDrop = O.ModuleHeader(frame, toggles) or 0
    ns.SetPointOnce(frame.pageTop, "TOPLEFT", frame, "TOPLEFT", LIST_X, -(LIST_TOP + titleDrop))
    local own = frame.pageSearch:GetText() or ""
    frame.pageSearch:SetShown(toggles)
    frame.pageSearch.hint:SetShown(own == "")
    frame.pageSearch.clear:SetShown(own ~= "")
    for _, button in ipairs(frame.homeButtons) do button:SetShown(home) end
    frame.homeHint:SetShown(home and not searching)
    for name, other in pairs(frame.panes) do
        other:SetShown(other == pane)
        other.child:SetShown(other == pane)
        if frame.nav[name] then frame.nav[name]:SetPicked(name == frame.page and not searching) end
    end
    for name, button in pairs(frame.nav) do
        if not frame.panes[name] then button:SetPicked(name == frame.page and not searching) end
    end
    local note = not searching and not pane and not home and O.PAGE_NOTES[frame.page]
    frame.pageNote:SetText(note or "")
    frame.pageNote:SetShown(note and true or false)
    FitList(frame, (pane and pane.headH or home and HOME_HEAD or note and math.ceil(frame.pageNote:GetStringHeight()) + NOTE_GAP or 0)
        + titleDrop, toggles and PAGE_FOOT or 0)
    local child = pane and pane.child or frame.listChild
    if frame.list:GetScrollChild() ~= child then frame.list:SetScrollChild(child) end
    frame.listChild:SetShown(not pane)
    if not keepScroll then frame.listBar:SetValue(0) end
    if pane then pane:Refresh() else PlaceRows(frame) end
    -- The range clamps the bar's value; the list follows it even when the value did not change.
    if keepScroll then frame.list:SetVerticalScroll(frame.listBar:GetValue()) end
end

-- The game's settings show this window on its subcategory page (nil: our entry, the home page with the search), the
-- contents at the host's left on the game's own panel. Its bare left strip lies over the game's list: no mouse there.
local function Embed(frame, host, page)
    O.IntoHost(frame, host)
    frame.navBox:Hide()
    frame.pageBox:SetBackdrop(nil)
    frame:EnableMouse(false)
    frame.search:SetShown(page == nil)
    ns.SetPointOnce(frame.search, "TOPLEFT", frame.pageTop, "TOPLEFT", 4, 0)
    -- Scaled to the room's width, the page down to its foot as the game's own pages run.
    local shift = PANE_X - SIDE_X
    local scale = math.min(1, (host:GetWidth() or WIDTH) / (WIDTH - shift))
    if scale <= 0 then scale = 1 end
    frame:SetScale(scale)
    local roomH = host:GetHeight() or 0
    SetFoot(frame, roomH > 0 and math.max(PANE_TOP + 120, roomH / scale - 20) or frame.standBottom)
    ns.SetPointOnce(frame, "TOPLEFT", host, "TOPLEFT", -shift, 0)
    frame:Show()
    frame:ShowPage(page or HOME)
end

local function StandAlone(frame)
    frame.navBox:Show()
    ns.Backdrop(frame.pageBox, ns.BACKDROP.TIP16, BOX_LOOK)
    frame:EnableMouse(true)
    frame.search:Show()
    ns.SetPointOnce(frame.search, "TOPLEFT", frame, "TOPLEFT", SIDE_X + 8, -SEARCH_Y)
    if frame.page == HOME then frame.page = Pages()[1] end
    O.OutOfHost(frame)
    SetFoot(frame, frame.standBottom)
end

-- Every row's box from the settings (this window's and a standalone piece's).
function O.RefreshRows(built)
    local parentOf = built.parentOf
    for _, row in ipairs(built.rows) do
        -- Done by another toggle (offBy): checked and grayed, as it is in force. Held off (ns.HoldOffWhile): unchecked.
        local doneBy = O.OffByOn(row.offBy)
        local heldOff = ns.KeyHeldOffReason ~= nil and ns.KeyHeldOffReason(row.setting or row.key) ~= nil
        row:SetChecked(not heldOff and (doneBy or ns.db[row.setting or row.key] ~= false))
        -- Disabled and grayed under any parent that is off.
        local on, up = not (row.needs and ns.db[row.needs] == false), row.parent
        -- A module addon's rows while it does not run this session (its switch: the list, Core/Modules.lua).
        if heldOff or ns.ModuleKeyOff(row.setting or row.key) then on = false end
        -- parentOff: under its parent for when that is unchecked (its grayWhen grays it while checked).
        if row.parentOff then up = parentOf[up] end
        while up do
            if ns.db[up] == false or ns.ModuleKeyOff(up) or (ns.KeyHeldOffReason and ns.KeyHeldOffReason(up)) then on = false break end
            up = parentOf[up]
        end
        if on and ((ns.BarRowHeld and ns.BarRowHeld(row.setting or row.key)) or doneBy or (row.grayWhen and ns.db[row.grayWhen] == true)
            or (row.grayIf and row.grayIf())) then on = false end
        row:SetEnabled(on)
        -- A button row's label keeps the button's own fonts.
        if not row.button then row.text:SetFontObject(on and (row.font or "GameFontHighlight") or "GameFontDisable") end
    end
end

-- The options dialog (this window's and a standalone piece's): its title and close, and a dark fill under the old
-- see-through backdrop to keep the list readable; chrome: what the game's settings panel shows instead.
function O.OptionsFrame(title)
    -- HIGH, not DIALOG: on edit mode's strata its panel backing drew over our boxes.
    local frame = O.DialogWindow("ForeverClassicUIOptions", 0, "HIGH", TOPLEVEL)
    local fill = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    fill:SetColorTexture(0.03, 0.03, 0.03, 0.45)
    fill:SetPoint("TOPLEFT", frame, "TOPLEFT", 11, -12)
    fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 11)
    frame.header, frame.title = ns.DialogHeader(frame, title)
    frame.close = ns.DialogClose(frame, function() frame:Hide() end)
    frame.chrome = { fill, frame.header, frame.title, frame.close }
    return frame
end

-- Onto the game's settings panel (host) without the dialog's edge, title and close; and back on its own.
function O.IntoHost(frame, host)
    for _, region in ipairs(frame.chrome) do region:Hide() end
    frame:SetBackdrop(nil)
    frame:RegisterForDrag()
    frame:SetParent(host)
    frame:SetFrameStrata(host:GetFrameStrata())
    frame:SetFrameLevel(host:GetFrameLevel() + 1)
end

function O.OutOfHost(frame)
    for _, region in ipairs(frame.chrome) do region:Show() end
    ns.Backdrop(frame, ns.BACKDROP.DIALOG)
    frame:RegisterForDrag("LeftButton")
    frame:SetParent(UIParent)
    frame:SetFrameStrata("HIGH")
    frame:SetScale(1)
    ns.SetPointOnce(frame, "CENTER", UIParent, "CENTER", 0, 0)
end

local function Build()
    local frame = O.OptionsFrame(TITLE)

    local pages, nested = Pages()
    FitNames(frame, pages, nested)
    local bottom = Sidebar(frame, pages, nested)
    frame:SetSize(WIDTH, bottom + 20)
    frame.standBottom = bottom
    PageArea(frame, bottom)
    frame.built = O.BuildRows(frame.listChild, LIST_W / COLUMNS)
    local function SetRange(h) frame.listBar:SetRange(math.max(0, h - frame.list:GetHeight()), ROW) end
    frame.panes = {}
    for _, spec in ipairs(PANES) do
        O.BuildPause()
        frame.panes[L[spec[1]]] = O[spec[2]](frame.pageBox, frame.pageTop, frame.list, SetRange)
    end
    frame.page = pages[1]
    function O.ShowPage(page) frame:ShowPage(page) end

    function frame:ShowPage(page)
        self.page = page
        -- A page's own search is that page's: a new page starts whole.
        if self.pageSearch:GetText() ~= "" then self.pageSearch:SetText("") end
        if self.search:GetText() ~= "" then self.search:SetText("") else Show(self) end
    end
    -- This page's toggles, drop groups' items included.
    function frame:PageKeys()
        local keys = {}
        for _, row in ipairs(self.built.rows) do
            if row.page == self.page then
                if row.toggle then keys[row.setting or row.key] = true end
                for _, key in ipairs(row.keys or EMPTY) do keys[key] = true end
            end
        end
        return keys
    end
    function frame:Lay() Show(self) end
    frame.search:SetScript("OnTextChanged", function() Show(frame) end)
    frame.pageSearch:SetScript("OnTextChanged", function() Show(frame) end)

    function frame:Refresh(keepScroll)
        O.RefreshRows(self.built)
        Show(self, keepScroll)
    end
    frame:SetScript("OnShow", function(self) self:Refresh() end)
    frame:HookScript("OnHide", function() if ns.SetMeterPanning then ns.SetMeterPanning(false) end end)
    -- After SetScript, which would wipe its OnShow hooks; inside the game's settings its own Escape closes it.
    ns.CloseOnEscape(frame, nil, function() return not embedded end)
    return frame
end

-- One row lit on its page, scrolled to it (EasyFind's search opens here); one setting's row, searched by its label.
local function ShowRow(frame, row)
    frame:ShowPage(row.page)
    O.ShowMatch(row, true)
    frame.listBar:SetValue(math.max(0, ((row.listAt or 1) - 1) * ROW))
end

local function OpenAt(frame, key)
    for _, entry in ipairs(ns.TOGGLES) do
        if entry[1] == key then
            frame.search:SetText(entry[2])
            return
        end
    end
end

-- The window in use: this one, or a standalone piece's one page (Options/PieceWindow.lua puts its own here).
O.Window = { Build = Build, Embed = Embed, StandAlone = StandAlone, ShowRow = ShowRow, OpenAt = OpenAt }

-- The build runs in a coroutine of ours, pausing between rows: EasyFind's feed lets frames go at those pauses, and any
-- other caller finishes it at once (never a second window beside a half-built one).
local function BuildStep()
    O.building = O.building or coroutine.create(O.Window.Build)
    local ok, built = coroutine.resume(O.building)
    if not ok then
        O.building = nil
        error(built, 0)
    end
    if coroutine.status(O.building) == "dead" then window, O.building = built, nil end
end

local function Window()
    while not window do BuildStep() end
    return window
end

function O.Embedded() return embedded ~= nil end

-- Out of the game's settings to stand alone, shown.
local function ShowAlone()
    local frame = Window()
    if embedded ~= nil then
        embedded = nil
        O.Window.StandAlone(frame)
    end
    frame:Show()
    return frame
end

-- The game's settings: its ClassicUI Forever entry (page nil) and a subcategory per page, each a canvas the window
-- moves into while it shows.
local canvases = {}
function ns.OptionsCanvas(page)
    local key = page or HOME
    if canvases[key] then return canvases[key] end
    local canvas = CreateFrame("Frame", page == nil and "ForeverClassicUIOptionsCanvas" or nil, UIParent)
    canvas:Hide()
    canvas:SetScript("OnShow", function(self)
        embedded = self
        O.Window.Embed(Window(), self, page)
    end)
    canvas:SetScript("OnHide", function(self)
        -- Another page's canvas may have taken the window first.
        if embedded ~= self then return end
        embedded = nil
        O.Window.StandAlone(window)
        window:Hide()
    end)
    canvases[key] = canvas
    return canvas
end

-- The pages in list order, the game's settings' subcategories: the toggles' groups, then the reading pages.
function ns.OptionsPageNames()
    local names = Pages()
    for _, spec in ipairs(PANES) do names[#names + 1] = L[spec[1]] end
    return names
end

-- A toggle changed from outside the window.
function ns.RefreshOptionsWindow()
    if window and window:IsShown() then window:Refresh(true) end
end

-- Shown inside the game's settings: out to stand alone, open; else open or shut.
function ns.OpenOptions()
    if embedded == nil and window and window:IsShown() then
        window:Hide()
        return
    end
    ShowAlone()
end

function ns.OpenOptionsRow(row) O.Window.ShowRow(ShowAlone(), row) end

local function Choices(row)
    local list = {}
    if row.choices.relabel then row.choices.relabel() end
    for _, choice in ipairs(row.choices) do list[#list + 1] = { value = choice.key, label = choice.label } end
    return list
end

-- The control EasyFind draws in its result row, working through the window's own paths: a box's flip, a stepper's
-- setter, a drop group's pick, a button's press. A drop-down of several boxes stays a plain row.
local function Control(row)
    local key = row.setting or row.key
    if row.toggle then
        local radio = row.radio
        return { kind = radio and "radio" or "check", tooltip = row.tooltip,
            get = function() return ns.db[key] ~= false end,
            set = function(on) ns.db[key] = (radio or on) and true or false ns.ToggleChanged(key) end }
    elseif row.step then
        local step = row.step
        return { kind = "slider", tooltip = row.tooltip, min = step.low, max = step.high, step = 1,
            get = step.get or function() return tonumber(ns.db[key]) or step.low end,
            set = function(value)
                step.set(math.max(step.low, math.min(step.high, math.floor(value + 0.5))))
                if row.Sync then row:Sync() end
            end }
    elseif row.choices and row.apply then
        return { kind = "choice", tooltip = row.tooltip, choices = Choices(row),
            get = function() return ns.db[key] end, set = function(value) row.apply(key, value) end }
    elseif row.choices then
        return { kind = "choice", tooltip = row.tooltip, choices = Choices(row),
            get = function()
                for _, choice in ipairs(row.choices) do
                    if ns.db[choice.key] == true then return choice.key end
                end
            end,
            set = function(value) ns.db[value] = true ns.ToggleChanged(value) end }
    elseif row.button then
        return { kind = "button", tooltip = row.tooltip, press = function() row.button:Click() end }
    end
end

-- The window's setting rows for EasyFind's search: label, page, the words our own search knows and the control it
-- draws in the row; headings, a windows list's copies (their words blanked) and rows hidden on this client left out.
function ns.OptionsIndexRowsOf(rows, pause)
    local out = {}
    for _, row in ipairs(rows) do
        if pause then pause() end
        if row.label and row.page and row.keyLow ~= "" and not (row.hideIf and row.hideIf()) then
            local words = {}
            for word in row.keyLow:gmatch("%S+") do words[#words + 1] = word end
            out[#out + 1] = { name = row.label, path = row.page, keywords = words, control = Control(row),
                key = row.setting or row.key, open = function() ns.OpenOptionsRow(row) end }
        end
    end
    return out
end
-- EasyFind's feed, run in its login slices: the window built and its rows walked a piece at a time (older EasyFind has
-- no checkpoint and takes it whole).
function ns.OptionsIndexRows()
    local Checkpoint = EasyFind.API.SliceCheckpoint
    while not window do
        BuildStep()
        if Checkpoint then Checkpoint() end
    end
    return ns.OptionsIndexRowsOf(window.built.rows, Checkpoint)
end

-- Open on one toggle (a chat link's "here"), its row lit.
function ns.OpenOptionsAt(key) O.Window.OpenAt(ShowAlone(), key) end
