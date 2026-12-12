local _, ns = ...

-- The 1.x Who tab. Takes /who results over from the client's own window while on.

local S = ns.social
local IsSecret, Safe = ns.IsSecret, ns.Safe

local active = false
local panel, tab
local results = {}
local sort = { field = "name", reverse = false }
local clientWho -- LFGWhoListFrame from its first sighting: a global frame is never replaced
local whoShown -- runs the send-away as if the client's list had just shown

-- Classic Era's header widths; x is each row text's start, under its header.
local COLUMNS = {
    { key = "name", label = NAME or "Name", x = 4, w = 83, justify = "LEFT" },
    { key = "zone", label = ZONE or "Zone", x = 87, w = 105, justify = "LEFT" },
    { key = "level", label = LEVEL_ABBR or "Lvl", x = 192, w = 32, justify = "LEFT" },
    { key = "class", label = CLASS or "Class", x = 224, w = 92, justify = "LEFT" },
}

-- The second column is zone, guild or race, picked from its header's arrow; it shows and sorts by it.
local WHO_FIELDS = {
    { key = "zone", label = ZONE or "Zone" },
    { key = "guild", label = GUILD or "Guild" },
    { key = "race", label = _G.RACE or "Race" },
}
local SCROLL_DOWN = "Interface/ChatFrame/UI-ChatIcon-ScrollDown-"
-- Foot buttons (Classic Era: 85, 120, 120 wide at 7, 92, 212 from the window's left; the panel starts 8 in).
local WHO_REFRESH_BUTTON_X = -1
local WHO_REFRESH_BUTTON_WIDTH = 85
local WHO_ADD_FRIEND_BUTTON_X = 84
local WHO_ADD_FRIEND_BUTTON_WIDTH = 120
local WHO_GROUP_INVITE_BUTTON_X = 204
local WHO_GROUP_INVITE_BUTTON_WIDTH = 120
local WHO_BUTTONS_Y = -7
local FIELD_ARROW = { set = "file", highlightSet = "raw", add = true }
-- Era's common-dropdown-classic-textholder (the wide one: the small one ovals out over a plate this wide), round a 24 tall button.
local HOLDER_COORDS, HOLDER_BUTTON_H = { 0.38672, 0.81641, 0.00391, 0.16406 }, 24

local function WhoField()
    local want = ns.db and ns.db.whoColumn
    for _, field in ipairs(WHO_FIELDS) do
        if field.key == want then return field end
    end
    return WHO_FIELDS[1]
end

local function Collect()
    wipe(results)
    if not (C_FriendList and C_FriendList.GetNumWhoResults and C_FriendList.GetWhoInfo) then return 0 end
    local ok, shown, total = pcall(C_FriendList.GetNumWhoResults)
    if not ok then return 0 end
    shown = Safe(shown, 0) or 0
    for i = 1, shown do
        local fine, info = pcall(C_FriendList.GetWhoInfo, i)
        if fine and type(info) == "table" and info.fullName and not IsSecret(info.fullName) then
            results[#results + 1] = {
                name = info.fullName,
                guild = Safe(info.fullGuildName, ""),
                zone = Safe(info.area, ""),
                level = Safe(info.level, 0),
                class = Safe(info.classStr, ""),
                classFile = Safe(info.filename, nil),
                race = Safe(info.raceStr, ""),
            }
        end
    end
    -- Sorted here: the client's sort re-announces the list and flashes its who window.
    local key = sort.field or "name"
    if key == "zone" then key = WhoField().key end
    local reverse = sort.reverse
    table.sort(results, function(a, b)
        local x, y = a[key], b[key]
        if x == y then x, y = a.name, b.name end
        if type(x) == "string" then x, y = x:lower(), tostring(y):lower() end
        if reverse then return x > y end
        return x < y
    end)
    return Safe(total, shown) or shown
end

---------------------------------------------------------------- the list

local function UpdateRows()
    if not panel then return end
    local offset = ns.ListOffset(panel.bar)
    local shown = S.RowCount(panel)
    local key = WhoField().key
    for i, row in ipairs(panel.rows) do
        local entry = i <= shown and results[offset + i] or nil
        if entry then
            -- Selected by list position, not by name.
            S.ShowRow(row, entry, entry[key] or "", entry.level, entry.class, entry.classFile, panel.selected == offset + i)
        else
            S.HideRow(row)
        end
    end
    panel.bar:SetRange(math.max(0, #results - shown))
end

local function SelectedEntry()
    return panel and panel.selected and results[panel.selected]
end

local function UpdateButtons()
    if not panel then return end
    local entry = SelectedEntry()
    panel.add:SetEnabled(entry and true or false)
    panel.invite:SetEnabled(entry and true or false)
end

-- The client writes its own title back on its updates, so this runs from there too.
local function DressWindow()
    if FriendsFrameTitleText then FriendsFrameTitleText:SetText(WHO_LIST or "Who List") end
end

local function Refresh()
    if not panel or not panel:IsShown() then return end
    local total = Collect()
    panel.found:SetText(format(WHO_NUM_RESULTS or "%d People Found", total or #results))
    DressWindow()
    UpdateRows()
    UpdateButtons()
end

local function ShowRowMenu(entry) S.ShowPlayerMenu(panel, entry) end

local function Row_OnClick(self, button)
    if not self.entry then return end
    for i, entry in ipairs(results) do
        if entry == self.entry then panel.selected = i end
    end
    UpdateRows()
    UpdateButtons()
    if button == "RightButton" and self.entry.name ~= UnitName("player") then
        ShowRowMenu(self.entry)
    end
end

-- Forever's surnames cut names short: over a cut one, the whole name (and the middle column, when that is cut too).
local function Row_OnEnter(self)
    local entry = self.entry
    local nameCut, fieldCut = entry and self.Name:IsTruncated(), entry and self.Zone:IsTruncated()
    if not (nameCut or fieldCut) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(entry.name, 1, 0.82, 0)
    if fieldCut then GameTooltip:AddLine(self.Zone:GetText(), 1, 1, 1) end
    GameTooltip:Show()
end

local function Header_OnClick(self)
    S.ToggleSort(sort, self.key)
    Refresh()
end

local function HideRowMenu()
    local menu = S.playerMenu
    if menu and menu:IsShown() then menu:Hide() end
end

-- The client's who window (in the group finder) opens itself on results; closed while ours is up.
local function CloseClientWhoWindow()
    local who = clientWho or _G["LFGWhoListFrame"]
    clientWho = who
    local parent = _G["LFGParentFrame"]
    -- Only when ours is up to replace it.
    if not (FriendsFrame and FriendsFrame:IsVisible()) then return end
    -- Never turned from here: that marked the finder's page ours, refusing its opens in a fight.
    if who and who:IsShown() and parent and parent:IsShown() then
        ns.HidePanel(parent)
        -- Its opening re-laid the social window at the game's spot: ours goes back now, not with the window watch.
        if ns.windowEdit then ns.windowEdit.PlaceAll() end
    end
end

-- The client's panels in the window, hidden while the who list is up.
local hidden = { key = "fcuiWhoHidden", swept = "fcuiWhoSwept", pending = false }
S.SettleFrame(hidden)

local function HideBlizzardPanels()
    CloseClientWhoWindow()
    S.HidePanels(hidden, panel)
end

local function ShowBlizzardPanels()
    S.ShowPanels(hidden)
end

local function SelectOurTab(on)
    if not tab then return end
    S.SelectFriendsTab(tab, on)
end

-- Ours back in front after the client's list (WHO_LIST_UPDATE) and each panel swap.
local function FrontAgain()
    if active and panel and panel:IsShown() then
        HideBlizzardPanels()
        SelectOurTab(true)
        DressWindow()
    end
end

---------------------------------------------------------------- the panel

-- Sorted by this field; the second column sorts as "zone" whatever it shows.
local function SortedBy(key)
    if key == "class" then return sort.field == "class" end
    return sort.field == "zone" and WhoField().key == key
end

-- A field's row (#200): a click sorts by it, race, zone and guild shown in the second column first; clicked again,
-- the other way. Its filters open beside it as before; the headers still sort too.
local function FieldRow(header, label, key, filters)
    return { label, sub = filters, radio = function() return SortedBy(key) end, pick = function()
        if SortedBy(key) then
            sort.reverse = not sort.reverse
        else
            if key ~= "class" then
                ns.db.whoColumn = key
                if header.Text then header.Text:SetText(WhoField().label) end
            end
            sort.field, sort.reverse = key == "class" and "class" or "zone", false
        end
        Refresh()
    end }
end

local function FilterEntries(header)
    local classes, races, zones = S.WhoFilterLists()
    return {
        FieldRow(header, CLASS or "Class", "class", classes),
        FieldRow(header, _G.RACE or "Race", "race", races),
        FieldRow(header, ZONE or "Zone", "zone", zones),
        FieldRow(header, GUILD or "Guild", "guild"),
    }
end

-- The filter arrow on the second column's plate.
local function FieldArrow(header, column)
    if column.key ~= "zone" then return end
    if header.Text then header.Text:SetText(WhoField().label) end
    -- Era's dropdown box round the plate: its text holder, shadow margins scaled to the plate's height.
    local holder = header:CreateTexture(nil, "ARTWORK", nil, -8)
    ns.SetTex(holder, "dropdownClassic")
    holder:SetTexCoord(unpack(HOLDER_COORDS))
    local k = header:GetHeight() / HOLDER_BUTTON_H
    holder:SetPoint("TOPLEFT", header, "TOPLEFT", -9 * k, 8 * k)
    holder:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 8 * k, -9 * k)
    local arrow = ns.NewFrame("Button", nil, header)
    arrow:SetSize(22, 22)
    arrow:SetPoint("RIGHT", header, "RIGHT", 1, 0)
    ns.DressStates(arrow, SCROLL_DOWN .. "Up", SCROLL_DOWN .. "Down", nil, ns.ART.HILIGHT, FIELD_ARROW)
    local menu
    arrow:SetScript("OnClick", function()
        if not menu then
            menu = ns.TreeMenu(FilterEntries(header))
            menu:Follow(panel)
        end
        menu:Toggle(header)
    end)
end

-- The bar runs the pane's full height, down beside the count to the search line.
local function Build()
    local host = FriendsFrame
    if not host then return end
    panel = S.NewPanel(host, "ClassicUIForeverWhoPanel")

    -- The foot as Classic Era lays it: Refresh, Add Friend, Group Invite at its widths, each from the panel's left.
    panel.add = ns.PanelButton(panel, ADD_FRIEND or "Add Friend", WHO_ADD_FRIEND_BUTTON_WIDTH)
    panel.add:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", WHO_ADD_FRIEND_BUTTON_X, WHO_BUTTONS_Y)
    panel.refresh = ns.PanelButton(panel, REFRESH or "Refresh", WHO_REFRESH_BUTTON_WIDTH)
    panel.refresh:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", WHO_REFRESH_BUTTON_X, WHO_BUTTONS_Y)
    panel.refresh:SetScript("OnClick", function()
        S.SendWho(panel.query and panel.query:GetText())
    end)

    panel.add:SetScript("OnClick", function()
        local entry = SelectedEntry()
        if entry then S.AddFriend(entry.name) end
    end)

    panel.invite = ns.PanelButton(panel, GROUP_INVITE or "Group Invite", WHO_GROUP_INVITE_BUTTON_WIDTH)
    panel.invite:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", WHO_GROUP_INVITE_BUTTON_X, WHO_BUTTONS_Y)
    panel.invite:SetScript("OnClick", function()
        local entry = SelectedEntry()
        if entry then S.Invite(entry.name) end
    end)

    -- No stone bar over the buttons (the search line's border is the line);
    -- kept invisible as the list foot's anchor.
    panel.divider = ns.StoneBar(panel)
    panel.divider:SetAlpha(0)
    panel.divider:SetPoint("BOTTOM", panel.refresh, "TOP", 0, 3)
    S.Span(panel.divider, host)

    local headerRow = S.HeaderRow(panel, host, COLUMNS, Header_OnClick, FieldArrow)
    panel.listBox = S.ListBox(panel, host, headerRow, panel.divider)

    panel.found = panel.listBox:CreateFontString(nil, "ARTWORK")
    panel.found:SetFontObject(ns.FONT_GOLD_SMALL or "GameFontNormalSmall")
    panel.found:SetPoint("BOTTOM", panel.listBox, "BOTTOM", 0, 19)

    -- The old query line: a who search without the slash command.
    S.SearchLine(panel, function(self)
        S.SendWho(self:GetText())
        self:ClearFocus()
    end)

    -- Era's inset runs down round the search line to the buttons.
    panel.insetFoot = panel.refresh
    S.ScrollRows(panel, panel.found, 2, UpdateRows, COLUMNS, Row_OnClick, S.PlaceListBar)
    for _, row in ipairs(panel.rows) do
        row:HookScript("OnEnter", Row_OnEnter)
        row:HookScript("OnLeave", ns.HideTip)
    end

    panel:SetScript("OnShow", function()
        -- Results come to this window, not the chat frame.
        if C_FriendList and C_FriendList.SetWhoToUi then pcall(C_FriendList.SetWhoToUi, true) end
        Refresh()
    end)
    panel:SetScript("OnHide", function()
        if C_FriendList and C_FriendList.SetWhoToUi then pcall(C_FriendList.SetWhoToUi, false) end
    end)

    -- Results fill ours while it is up; a result alone never opens it. Other addons ask the server quietly (one every
    -- half minute or so: our window kept popping up, #297), and the game opens its own list only when asked
    -- (ShowWhoPanel, its finder's Who page shown), which ours takes below.
    ns.EventFrame("WHO_LIST_UPDATE", function()
        -- Who left in the game's finder (our finder off): its own page answers.
        if not active or S.WhoInFinder() or not panel:IsVisible() then return end
        HideBlizzardPanels()
        DressWindow()
        Refresh()
        -- The client shows its list on this event too; ours goes back in front next frame.
        ns.Sched.NextFrame("who.front", FrontAgain)
    end)
    -- The client asking for its who list (a /who with more results than chat takes): ours instead.
    if type(_G.ShowWhoPanel) == "function" then
        ns.HookGlobal("ShowWhoPanel", function()
            if not active or S.WhoInFinder() then return end
            ns.OpenWhoList()
            HideBlizzardPanels()
        end)
    end
    -- /who, the Who key or a finder reopened on its Who page shows the client's list: sent away before it draws (#127).
    ns.AttachWhenLoaded(function()
        local who = _G["LFGWhoListFrame"]
        if not who then return false end
        clientWho = who
        whoShown = ns.Sched.AfterShow(who, "who.sendAway", function()
            if not active or S.WhoInFinder() then return end
            ns.OpenWhoList()
            HideBlizzardPanels()
        end)
        return true
    end)
end

---------------------------------------------------------------- the tabs

local function ShowWho()
    if not panel then return end
    -- The finder those tabs open is Forever's alone.
    if ns.OnForever() then
        S.BuildWhoFinderTabs(FriendsFrame, panel)
        S.SyncWhoFinderTabs()
    end
    ns.HideGuildRoster()
    HideBlizzardPanels()
    panel:Show()
    SelectOurTab(true)
    DressWindow()
    Refresh()
end

local function HideWho()
    if not panel then return end
    HideRowMenu()
    panel:Hide()
    SelectOurTab(false)
    ShowBlizzardPanels()
    ns.RestoreFriendsTitle()
end
ns.HideWhoList = HideWho

-- Public API (Core/API.lua): our Who panel, nil until built.
function ns.WhoPanel() return panel end

function ns.OpenWhoList()
    if not active or not FriendsFrame then return false end
    if not panel then Build() end
    if not ns.ShowPanel(FriendsFrame) then return false end
    ShowWho()
    return true
end

local function OnClientTab() if active then HideWho() end end
local function OnSocialShow() if active then S.PlaceTabs() end end
local function OnSocialHide() if panel then HideWho() end end
-- The client swaps its own panel in by name; ours goes back over it.
local SOCIAL_HOOKS = { tabClick = OnClientTab, showSubFrame = FrontAgain, update = FrontAgain,
    onShow = OnSocialShow, onHide = OnSocialHide }

local function BuildTab()
    local host = FriendsFrame
    if not host or tab then return end
    tab = S.NewTab(host, "ClassicUIForeverWhoTab", 91, WHO or "Who")
    S.whoTab = tab
    SelectOurTab(false)
    tab:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
        if active then ShowWho() else S.OpenFinderWho() end
    end)
    S.HookFriendsFrame(host, SOCIAL_HOOKS)
end

-- Forever's social window has no Who tab of the game's: with our list off ours stays, opening its Who page instead.
local function StandsIn() return not FRIEND_TAB_WHO end

local function StandIn()
    if active or not StandsIn() then return end
    BuildTab()
    if not tab then return end
    tab:SetShown(not S.WhoTabHidden())
    S.WatchSocialWho(tab, true)
    S.PlaceTabs()
end

-- The first tab says Contacts on this client; 1.x said Friends.
local function RenameFirstTab()
    local first = _G["FriendsFrameTab1"]
    if not first or not first.SetText then return end
    first:SetText(FRIENDS or "Friends")
    ns.FitBottomTab(first)
end

-- The module's switch, its only writer. Turned on over the client's list: sent away as if it had just shown.
local function SetActive(on)
    active = on
    if on and whoShown and clientWho and clientWho:IsVisible() then whoShown() end
end

local function Apply()
    SetActive(true)
    if not FriendsFrame then ns.MissingPiece("FriendsFrame") return end
    -- Never during a fight: see ns.WhenCalm.
    ns.WhenCalm("social", function()
        if not active then return end
        if not panel then Build() end
        BuildTab()
        RenameFirstTab()
        if tab then
            tab:SetShown(not S.WhoTabHidden())
            S.WatchSocialWho(tab, false)
            S.ClientWhoTab(true)
        end
        S.PlaceTabs()
        S.UseOpener("whoList", true)
    end)
end

local function Restore()
    SetActive(false)
    HideWho()
    S.UseOpener("whoList", false)
    if FriendsFrame and StandsIn() then
        ns.WhenCalm("social.whoStandIn", StandIn)
    elseif tab then
        tab:Hide()
    end
    if S.ClientWhoTab(S.WhoTabHidden()) then S.PlaceTabs() end
end

-- In a fight too: only widget calls (the game's tab takes its mouse back after it).
ns.OnToggle(function(key)
    if key ~= "hideWhoTab" and key ~= "finderWhoInSocial" then return end
    local hidden = S.WhoTabHidden()
    if active or StandsIn() then
        if not tab then return end
        tab:SetShown(not hidden)
    elseif not S.ClientWhoTab(hidden) then
        return
    end
    S.PlaceTabs()
end)

ns.RegisterModule("whoList", { apply = Apply, restore = Restore })
