-- Offline test under Lua 5.4 for other addons' extras on our quest log (Modules/ClassicUIForever_Windows/QuestLogGuests.lua, #293).
-- A leveling guide marks the picked quest on Era's quest log: it hooks Era's selection call as it loads and hangs its
-- mark on Era's detail page. Forever has neither name and our log had none, so no mark showed. The real file is loaded
-- against a stand-in client, and a guide addon written like that one (the name tested as it loads, then hooked; the page
-- read by name on every call; the quest read from the log line) must end with its mark shown on our page for a guide
-- quest and hidden for any other. The Wowhead link row is checked the same way, against the other addon's saved picks.
-- Run from the addon root: lua tools/tests/quest_log_guests_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

local function Source(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a")
    handle:close()
    return text
end

------------------------------------------------------------------ a stand-in client

-- The log: line -> entry, as C_QuestLog.GetInfo answers.
local LOG = {
    { title = "Durotar", isHeader = true },
    { title = "Sarkoth", questID = 101 },
    { title = "Vile Familiars", questID = 102 },
    { title = "The Barrens", isHeader = true },
    { title = "Plainstrider Menace", questID = 103 },
}

-- One client per case: its own globals, so a name taken in one case is free in the next.
local function Client(taken)
    local G = {}
    for k, v in pairs(taken or {}) do G[k] = v end
    local function NewRegion(kind, name, parent)
        local f = { kind = kind, name = name, parent = parent, shown = true, text = "", scripts = {}, points = {} }
        function f:GetName() return self.name end
        function f:GetParent() return self.parent end
        function f:Show() self.shown = true end
        function f:Hide() self.shown = false end
        function f:IsShown() return self.shown end
        function f:SetShown(on) self.shown = on and true or false end
        function f:SetText(text) self.text = tostring(text or "") end
        function f:GetText() return self.text end
        function f:GetStringWidth() return 7 * #self.text end
        function f:SetWidth(w) self.width = w end
        function f:GetWidth() return self.width end
        function f:SetHeight(h) self.height = h end
        function f:SetSize(w, h) self.width, self.height = w, h end
        function f:SetFontObject(font) self.font = font end
        function f:SetAutoFocus(on) self.autoFocus = on end
        function f:SetFocus() self.focus = true end
        function f:ClearFocus() self.focus = false end
        function f:HasFocus() return self.focus == true end
        function f:EnableMouse(on) self.mouse, self.presses = on, on end
        function f:SetMouseClickEnabled(on) self.presses = on end
        function f:SetAlpha(alpha) self.alpha = alpha end
        function f:SetJustifyH(side) self.justify = side end
        function f:SetWordWrap(on) self.wrap = on end
        function f:HighlightText(from, to) self.picked = not (from == 0 and to == 0) end
        function f:ClearAllPoints() self.points = {} end
        function f:SetPoint(...) self.points[#self.points + 1] = { ... } end
        -- As the client: a pointer script set on a frame makes it take the pointer, presses too.
        function f:SetScript(script, fn)
            self.scripts[script] = fn
            if script == "OnEnter" or script == "OnLeave" or script:find("^OnMouse") then self.mouse, self.presses = true, true end
        end
        function f:IsForbidden() return false end
        function f:SetNormalTexture(tex) self.normal = tex end
        function f:CreateFontString(_, _, font)
            local text = NewRegion("FontString", nil, self)
            text.font = font
            return text
        end
        if name then G[name] = f end
        return f
    end
    G.CreateFrame = function(kind, name, parent)
        if name and name:find("$parent", 1, true) then name = name:gsub("%$parent", parent and parent.name or "") end
        return NewRegion(kind, name, parent)
    end
    G.C_QuestLog = {
        GetInfo = function(index)
            local entry = LOG[index]
            return entry and { title = entry.title, isHeader = entry.isHeader == true, questID = entry.questID } or nil
        end,
        GetLogIndexForQuestID = function(questID)
            for i, entry in ipairs(LOG) do
                if entry.questID == questID then return i end
            end
        end,
        GetTitleForQuestID = function(questID)
            for _, entry in ipairs(LOG) do
                if entry.questID == questID then return entry.title end
            end
        end,
    }
    G.locale = "enUS"
    G.GetLocale = function() return G.locale end
    -- The client's hook: the name is replaced by a wrapper that runs the old function, then the hook.
    G.hooksecurefunc = function(name, hook)
        local old = G[name]
        G[name] = function(...)
            old(...)
            hook(...)
        end
    end
    G._G = G
    return setmetatable(G, { __index = _G }), NewRegion
end

-- Our file in that client. The window's own calls are noted; the tooltip is the text its spec gives.
local function LoadOurs(G)
    local picks, tips = {}, {}
    local ns = {
        QL = { Select = function(questID) picks[#picks + 1] = questID end },
        L = { WELCOME_COPY_PROMPT = "%s\n\nPress Ctrl+C to copy" },
        NewFrame = function(kind, name, parent) return G.CreateFrame(kind, name, parent) end,
        SafeCall = function(fn, ...) return pcall(fn, ...) end,
        SetPointOnce = function(region, ...)
            region:ClearAllPoints()
            region:SetPoint(...)
        end,
        HideTip = function()
            tips[#tips + 1] = "hidden"
            tips.owner = nil
        end,
        -- The client this case runs on: Forever unless the case says retail.
        OnForever = function() return G.retail ~= true end,
    }
    -- As UI/Dialogs.lua: the spec kept on the widget, its two scripts set.
    function ns.ShowTip(widget)
        local spec = widget.fcuiTip
        tips[#tips + 1] = spec and spec.text(widget) or false
        tips.owner, tips.anchor = widget, spec and spec.anchor
    end
    G.GameTooltip = { IsOwned = function(_, widget) return tips.owner == widget end }
    function ns.AttachTip(widget, spec)
        widget.fcuiTip = spec
        widget:SetScript("OnEnter", ns.ShowTip)
        widget:SetScript("OnLeave", ns.HideTip)
    end
    local path = "Modules/ClassicUIForever_Windows/QuestLogGuests.lua"
    assert(load(Source(path), "@" .. path, "t", G))("ClassicUIForever", ns)
    return ns.QL, picks, tips
end

-- A guide addon as the real one is written: the mark's button is made once on the page it finds by name, and shows
-- for a quest in its guide.
local function LoadGuide(G, inGuide)
    local guide = { calls = {} }
    local function UpdateQuestButton(index)
        guide.calls[#guide.calls + 1] = index
        local anchor = G.QuestLogExDetailScrollChildFrame or G.QuestLogDetailScrollChildFrame
        if not anchor or anchor:IsForbidden() then return end
        local button = guide.button
        if not button then
            button = G.CreateFrame("Button", "$parentRXP", anchor)
            button:SetSize(32, 32)
            button:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", 0, 0)
            guide.button = button
        end
        local info = G.C_QuestLog.GetInfo(index)
        local questID = info and info.questID
        if questID and inGuide[questID] then button:Show() else button:Hide() end
    end
    if G.QuestLog_SetSelection then
        guide.hooked = true
        G.hooksecurefunc("QuestLog_SetSelection", UpdateQuestButton)
    end
    return guide
end

------------------------------------------------------------------ the guide's mark on our page

do
    local G, NewRegion = Client()
    Check(G.QuestLog_SetSelection == nil and G.QuestLogDetailScrollChildFrame == nil, "Forever has neither Era name")
    local QL, picks = LoadOurs(G)
    Check(type(G.QuestLog_SetSelection) == "function", "our file names Era's selection call as it loads")
    Check(QL.PageName() == "QuestLogDetailScrollChildFrame", "our page takes Era's name while nothing holds it")

    -- The guide loads after ours, the window is built at its first opening.
    local guide = LoadGuide(G, { [101] = true, [103] = true })
    Check(guide.hooked, "a guide addon loading after ours finds the name and hooks it")
    local window = NewRegion("Frame", "ForeverClassicUIQuestLog")
    local page = G.CreateFrame("Frame", QL.PageName(), window)
    Check(G.QuestLogDetailScrollChildFrame == page, "the page made under that name is the one the guide finds")

    QL.Guests(window, 101)
    Check(guide.calls[1] == 2, "the picked quest is told by its log line (2, got " .. tostring(guide.calls[1]) .. ")")
    Check(guide.button ~= nil and guide.button.parent == page, "the guide's mark is made on our page")
    Check(guide.button and guide.button.name == "QuestLogDetailScrollChildFrameRXP", "and named after the page, as on Era")
    Check(guide.button and guide.button:IsShown(), "a guide quest picked: the mark shows")

    QL.Guests(window, 102)
    Check(guide.button and not guide.button:IsShown(), "a quest of no guide picked: the mark hides")
    QL.Guests(window, 103)
    Check(guide.calls[#guide.calls] == 5 and guide.button:IsShown(), "the next guide quest: told by its line, the mark shows")

    local told = #guide.calls
    QL.Guests(window, 103)
    QL.Guests(window, 103)
    Check(#guide.calls == told, "the same pick drawn again (a log event, a timer) is not told again")
    QL.GuestsGone()
    QL.Guests(window, 103)
    Check(#guide.calls == told + 1, "the log shut and opened tells the pick again, as Era's opening does")

    QL.Guests(window, nil)
    Check(guide.calls[#guide.calls] == 0 and not guide.button:IsShown(), "an empty log tells line 0: the mark hides")
    Check(#picks == 0, "our own telling picks nothing in the log (" .. #picks .. ")")

    -- Another addon calling the name, as it would Era's.
    G.QuestLog_SetSelection(3)
    Check(#picks == 1 and picks[1] == 102, "another addon's call of the name picks that line's quest in our log")
    G.QuestLog_SetSelection(1)
    G.QuestLog_SetSelection(99)
    G.QuestLog_SetSelection(nil)
    Check(#picks == 1, "a header, a line past the log and no line pick nothing (" .. #picks .. ")")
end

-- A hook that fails does not leave our telling stuck: the next call from outside still picks.
do
    local G, NewRegion = Client()
    local QL, picks = LoadOurs(G)
    G.hooksecurefunc("QuestLog_SetSelection", function() error("a guide's own error") end)
    local window = NewRegion("Frame", "ForeverClassicUIQuestLog")
    Check(pcall(QL.Guests, window, 101), "a failing hook does not break our page's pass")
    pcall(G.QuestLog_SetSelection, 3)
    Check(#picks == 1 and picks[1] == 102, "after a failing hook, a call from outside still picks its quest")
end

-- Another quest log already holds the names: ours leaves them alone and never calls theirs.
do
    local theirs = 0
    local theirPage = { name = "theirs" }
    local G, NewRegion = Client({ QuestLog_SetSelection = function() theirs = theirs + 1 end,
        QuestLogDetailScrollChildFrame = theirPage })
    local held = G.QuestLog_SetSelection
    local QL = LoadOurs(G)
    Check(G.QuestLog_SetSelection == held, "a selection call another addon holds stays theirs")
    Check(QL.PageName() == nil, "our page takes no name while another holds Era's")
    QL.Guests(NewRegion("Frame", "ForeverClassicUIQuestLog"), 101)
    Check(theirs == 0, "and ours never calls it (" .. theirs .. ")")
    Check(G.QuestLogDetailScrollChildFrame == theirPage, "their page keeps its name")
end

------------------------------------------------------------------ the Wowhead link row

-- The row is ours in the title bar: a label the client cuts with three dots, and a box out of sight for Ctrl+C.
local function Link(window)
    for _, child in ipairs(window.kids) do
        if child.label then return child end
    end
end

-- The stand-in draws 7 a letter: the title "Quest Log" is 63 wide, centered on the window.
local TITLE, LINK_X, GAP = "Quest Log", 78, 10
local function TitleLeft(window) return (window:GetWidth() - 7 * #window.title:GetText()) / 2 end
-- Where the row's two ends stand from the window's left, read from its anchor on the title and its width.
local function Ends(window, link)
    local point = link.points[1] or {}
    local left = TitleLeft(window) + (point[4] or 0)
    return left, left + (link.width or 0), point
end

do
    local G, NewRegion = Client()
    local made = G.CreateFrame
    local window = NewRegion("Frame", "ForeverClassicUIQuestLog")
    window.kids = {}
    window.width = 384
    window.title = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    window.title:SetText(TITLE)
    G.CreateFrame = function(kind, name, parent)
        local f = made(kind, name, parent)
        if parent == window then window.kids[#window.kids + 1] = f end
        return f
    end
    local QL, _, tips = LoadOurs(G)

    QL.Guests(window, 101)
    Check(Link(window) == nil, "without the other addon, no link row is made")
    G.LeaPlusDB = { ShowWowheadLinks = "Off" }
    QL.Guests(window, 102)
    Check(Link(window) == nil, "its Wowhead links off: no link row")

    G.LeaPlusDB = { ShowWowheadLinks = "On", WowheadLinkComments = "Off" }
    QL.Guests(window, 101)
    local link = Link(window)
    Check(link ~= nil and link:IsShown(), "its Wowhead links on: the row shows for the picked quest")
    if link then
        local label, box = link.label, link.box
        local url = "https://wowhead.com/forever/quest=101"
        Check(label:GetText() == url, "the link is the quest's page (" .. label:GetText() .. ")")

        -- In the title bar: on the title's line, from past the book to a gap before the title.
        local left, right, point = Ends(window, link)
        Check(#link.points == 1 and point[1] == "LEFT" and point[2] == window.title and point[3] == "LEFT" and point[5] == 0,
            "the row stands on the title's own line")
        Check(left == LINK_X, "single pane: it starts past the book (78 from the window's left, got " .. left .. ")")
        Check(7 * #url > TitleLeft(window) - GAP - LINK_X, "(the single pane's room is shorter than this link)")
        Check(right == TitleLeft(window) - GAP, "a link longer than the room ends a gap before the title (ends at " .. right
            .. ", the title starts at " .. TitleLeft(window) .. ")")
        Check(label.wrap == false and #label.points == 2 and label.justify == "LEFT",
            "the label keeps to the row's width on one line, so the client ends a cut link in three dots")
        Check(box.alpha == 0 and box.mouse == false, "the box that holds the link for copying is out of sight and takes no pointer")
        Check(link.mouse == true and link.presses == false, "the row takes the pointer alone: a press reaches the window under it")

        -- Pointed at: lit, the whole link picked with the keys, and a tip that names the quest and the cut link whole.
        link.scripts.OnEnter(link)
        Check(box.focus == true and box.picked == true and box:GetText() == url,
            "pointed at, the whole link is picked and takes Ctrl+C, the part past the dots too")
        Check(label.font == "GameFontHighlight", "pointed at, the link lights")
        Check(tips[#tips] == "Sarkoth\n" .. url .. "\n\nPress Ctrl+C to copy",
            "a cut link's tip names the quest and the whole link (" .. tostring(tips[#tips]) .. ")")
        Check(tips.anchor == "ANCHOR_TOPLEFT", "the tip stands over the title bar, off the log")
        box:SetText("https://wowhead.com/forever/quest=10")
        box.scripts.OnTextChanged(box, true)
        Check(box:GetText() == url, "typed over, the link comes back whole")
        link.scripts.OnLeave(link)
        Check(box.focus == false and box.picked == false and tips[#tips] == "hidden" and label.font == "GameFontNormal",
            "left, it lets the keys go and rests")

        -- The log shut while pointed at: no leave comes, the hiding rests it.
        link.scripts.OnEnter(link)
        link.scripts.OnHide(link)
        Check(box.focus == false and label.font == "GameFontNormal" and tips.owner == nil, "hidden while pointed at, it rests too")
        -- Another widget's tip up as the row hides stays up.
        tips.owner = window
        local count = #tips
        link.scripts.OnHide(link)
        Check(#tips == count and tips.owner == window, "a tip that is not the row's is left alone")
        tips.owner = nil

        -- The double pane: a wider window, the title further right, more room.
        window.dual, window.width = true, 680
        QL.Guests(window, 102)
        url = "https://wowhead.com/forever/quest=102"
        left, right = Ends(window, link)
        Check(label:GetText() == url, "the next pick: its link (" .. label:GetText() .. ")")
        Check(left == LINK_X and right == TitleLeft(window) - GAP,
            "double pane: from past the book to a gap before the title (" .. left .. " to " .. right .. ")")

        G.LeaPlusDB.WowheadLinkComments = "On"
        G.locale = "deDE"
        QL.Guests(window, 103)
        Check(label:GetText() == "https://wowhead.com/forever/de/quest=103#comments",
            "the client's language and the comments pick, as its own link (" .. label:GetText() .. ")")

        -- Retail has no Forever section, and its language goes in front.
        G.retail = true
        QL.Guests(window, 101)
        Check(label:GetText() == "https://de.wowhead.com/quest=101#comments",
            "on retail the language leads the site (" .. label:GetText() .. ")")
        G.locale = "enUS"
        G.LeaPlusDB.WowheadLinkComments = "Off"
        QL.Guests(window, 102)
        url = "https://wowhead.com/quest=102"
        Check(label:GetText() == url, "on retail in English: the plain site (" .. label:GetText() .. ")")

        -- That one fits the double pane's room: whole, a hair over its own width, its tip the quest alone.
        left, right = Ends(window, link)
        Check(left == LINK_X and link.width == 7 * #url + 2 and right < TitleLeft(window) - GAP,
            "a link that fits is as wide as its text and a hair (" .. tostring(link.width) .. ")")
        link.scripts.OnEnter(link)
        Check(tips[#tips] == "Vile Familiars\n\nPress Ctrl+C to copy", "a whole link's tip names the quest (" .. tostring(tips[#tips]) .. ")")
        link.scripts.OnLeave(link)

        -- The pick changing while pointed at: the box holds the new link, picked whole.
        link.scripts.OnEnter(link)
        box.picked = false
        QL.Guests(window, 103)
        Check(box:GetText() == "https://wowhead.com/quest=103" and box.picked == true,
            "a new pick while pointed at: the new link is the one picked for Ctrl+C")
        link.scripts.OnLeave(link)
        G.retail = nil

        -- A client language with a long title: the double pane still has room, the single pane has none before it.
        window.title:SetText(("Quest Log "):rep(3))
        QL.Guests(window, 101)
        left, right = Ends(window, link)
        Check(link:IsShown() and left == LINK_X and right == (680 - 210) / 2 - GAP,
            "a longer title: the link ends its gap before that title (" .. right .. ")")
        window.dual, window.width = false, 384
        QL.Guests(window, 101)
        Check(not link:IsShown(), "a title that leaves room for no more than the dots: no link")
        window.title:SetText(TITLE)
        QL.Guests(window, 101)
        Check(link:IsShown(), "the room back: the link is back")

        QL.Guests(window, nil)
        Check(not link:IsShown(), "an empty log: the row hides")
        QL.Guests(window, 101)
        Check(link:IsShown(), "a quest again: the row is back")
        G.LeaPlusDB.ShowWowheadLinks = "Off"
        QL.Guests(window, 101)
        Check(not link:IsShown(), "the option off: the row hides")
    end
end

------------------------------------------------------------------ the window's calls

local windowSource = Source("Modules/ClassicUIForever_Windows/QuestLogWindow.lua")
Check(windowSource:find('ns.NewFrame("Frame", QL.PageName(), detail)', 1, true) ~= nil, "the window makes its page under the name")
local at = windowSource:find("function UpdateAll()", 1, true)
local detailAt = at and windowSource:find("    UpdateDetail()\n    QL.Guests(frame, selectedID)\nend", at, true)
Check(detailAt ~= nil and detailAt - at < 1400, "every full pass tells the pick after the page is written")
at = windowSource:find("local function LogHidden()", 1, true)
local goneAt = at and windowSource:find("QL.GuestsGone()", at, true)
Check(goneAt ~= nil and goneAt - at < 500, "the log's hiding forgets what was told")
local toc = Source("Modules/ClassicUIForever_Windows/ClassicUIForever_Windows.toc")
local guestsAt, windowAt = toc:find("QuestLogGuests.lua", 1, true), toc:find("QuestLogWindow.lua", 1, true)
Check(guestsAt ~= nil and windowAt ~= nil and guestsAt < windowAt, "the guests file loads before the window")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("quest_log_guests_test: ok")
