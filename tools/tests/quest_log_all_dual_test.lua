-- Offline test under Lua 5.4: the quest log's All button in the double pane (Modules/ClassicUIForever_Windows/
-- QuestLogAll.lua, QuestLogWindow.lua). It was the single pane's alone: the double pane hid it, so every zone had to
-- be shut by hand there (a player's ask). The double pane has the single pane's own tab, standing the same from the
-- list's top edge and the book (the author's word, 2026-12-08: a bare button in the header floated), the count box
-- past the tab and never over it, and a click shuts or opens every zone as in the single pane.
-- The real files are loaded against a stand-in client and the log is opened through ns.ShowQuestLog.
-- Run from the addon root: lua tools/tests/quest_log_all_dual_test.lua (CI runs every tools/tests/*_test.lua).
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

-- Anything this test does not care about: any field is one more, any call returns one, numbers made from it are 0.
local AnyMT = {}
local function Any() return setmetatable({}, AnyMT) end
AnyMT.__index = function(t, k)
    if type(k) ~= "string" then return nil end
    local v = Any()
    rawset(t, k, v)
    return v
end
AnyMT.__call = function() return Any() end
for _, op in ipairs({ "__add", "__sub", "__mul", "__div", "__mod", "__pow", "__unm", "__idiv" }) do
    AnyMT[op] = function() return 0 end
end
AnyMT.__concat = function(a, b)
    return (type(a) == "table" and "" or tostring(a)) .. (type(b) == "table" and "" or tostring(b))
end
AnyMT.__lt = function() return false end
AnyMT.__le = function() return false end
AnyMT.__len = function() return 0 end

-- A frame, texture or font string: points, shown, size, text and scripts kept as the client keeps them. A method this
-- test has no use for answers with an Any; a field never set is nil.
local M = {}
local RegionMT = { __index = function(_, k)
    local method = M[k]
    if method ~= nil then return method end
    if type(k) == "string" and k:match("^%u") then return function() return Any() end end
    return nil
end }
local function Region(kind, parent)
    return setmetatable({ _kind = kind, _parent = parent, _points = {}, _shown = true, _w = 0, _h = 0, _scripts = {} },
        RegionMT)
end
local function Fire(self, kind)
    for _, fn in ipairs(self._scripts[kind] or {}) do fn(self, "LeftButton") end
end
function M.SetPoint(self, ...) self._points[#self._points + 1] = { ... } end
function M.ClearAllPoints(self) self._points = {} end
function M.SetAllPoints(self, to) self._points = { { "ALL", to } } end
function M.Show(self)
    local was = self._shown
    self._shown = true
    if not was then Fire(self, "OnShow") end
end
function M.Hide(self)
    local was = self._shown
    self._shown = false
    if was then Fire(self, "OnHide") end
end
function M.SetShown(self, on) if on then self:Show() else self:Hide() end end
function M.IsShown(self) return self._shown end
function M.SetSize(self, w, h) self._w, self._h = w, h end
function M.SetWidth(self, w) self._w = w end
function M.SetHeight(self, h) self._h = h end
function M.GetWidth(self) return self._w end
function M.GetHeight(self) return self._h end
function M.SetText(self, text) self._text = text end
function M.GetText(self) return self._text end
-- Six wide a letter, color codes none.
function M.GetStringWidth(self)
    if type(self._text) ~= "string" then return 30 end
    return 6 * #(self._text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
function M.SetScript(self, kind, fn) self._scripts[kind] = { fn } end
function M.HookScript(self, kind, fn)
    local list = self._scripts[kind] or {}
    list[#list + 1] = fn
    self._scripts[kind] = list
end
function M.GetScript(self, kind) return self._scripts[kind] and self._scripts[kind][1] end
function M.CreateTexture(self) return Region("Texture", self) end
function M.CreateFontString(self) return Region("FontString", self) end
function M.GetObjectType(self) return self._kind end
function M.GetParent(self) return self._parent end
function M.SetChecked(self, on) self._checked = on end
function M.GetChecked(self) return self._checked end
function M.GetNormalTexture(self) return Region("Texture", self) end
function M.GetHighlightTexture(self) return Region("Texture", self) end
function M.GetCheckedTexture(self) return Region("Texture", self) end
function M.GetFrameLevel() return 1 end
function M.GetValue(self) return self._value or 0 end
function M.SetValue(self, value) self._value = value end
function M.GetMinMaxValues(self) return 0, self._range or 0 end
function M.SetRange(self, range) self._range = math.max(0, range) end

-- The log: two zones with a quest each. A shut zone lists its header alone, as the real list does.
local shut, shutCalls = {}, {}
local numQuests, logEmpty = 2, false
local ZONES = { { "Elwynn Forest", 101, "Wolves at the Door" }, { "Westfall", 102, "The Killing Fields" } }
local function Entries()
    local entries = {}
    if logEmpty then return entries end
    for _, zone in ipairs(ZONES) do
        entries[#entries + 1] = { isHeader = true, isCollapsed = shut[zone[1]] == true, title = zone[1] }
        if not shut[zone[1]] then entries[#entries + 1] = { questID = zone[2], title = zone[3], level = 10 } end
    end
    return entries
end

local refits = 0
local QL = setmetatable({
    active = true,
    CollectEntries = Entries,
    SetAllCollapsed = function(on)
        shutCalls[#shutCalls + 1] = on
        for _, zone in ipairs(ZONES) do shut[zone[1]] = on or nil end
    end,
    ToggleHeader = function() return false end,
    QuestInLog = function(id)
        for _, info in ipairs(Entries()) do
            if info.questID == id then return info end
        end
    end,
    FirstQuest = function() return 101 end,
    TagFor = function() return nil end,
    LevelColor = function() return 1, 0.82, 0 end,
    IsWatched = function() return false end,
    SetWatched = function() end,
    PartyOnQuest = function() return {} end,
    RefitSearch = function() refits = refits + 1 end,
}, { __index = function(_, k)
    if type(k) == "string" and k:match("^%u") then return function() return Any() end end
end })

local ns = setmetatable({
    QL = QL,
    db = { questLogDual = true },
    L = setmetatable({}, { __index = function(_, key) return key end }),
    ART = { CHECK = "check", MINUS = "minus", PLUS = "plus", PLUS_GLOW = "glow" },
    Sched = { OnFrame = function() return Any() end, NextFrame = function() end, Soon = function() end },
    NewFrame = function(kind, _, parent) return Region(kind, parent) end,
    DressNew = function(owner) return Region("Texture", owner) end,
    DialogClose = function(owner) return Region("Button", owner) end,
    PanelButton = function(owner) return Region("Button", owner) end,
    ClassicScrollBar = function(owner) return Region("Slider", owner) end,
    MapPad = function(owner) return Region("Button", owner) end,
    PadOf = function() return nil end,
    ClassicSlot = function() return 16, -116 end,
    QuestYellow = function() return 1, 0.82, 0 end,
    SetCollapseIcon = function(tex, collapsed) tex._collapsed = collapsed == true end,
}, { __index = function(_, k)
    if type(k) == "string" and k:match("^%u") then return function() return Any() end end
end })
function ns.DressPieces(owner, pieces, _, out)
    local made = {}
    for i, spec in ipairs(pieces) do
        made[i] = Region("Texture", owner)
        made[i]._w, made[i]._h, made[i]._spec = spec.w, spec.h, spec
    end
    if out == true then return made end
end
function ns.SetPointOnce(region, ...)
    region:ClearAllPoints()
    region:SetPoint(...)
end

local env = setmetatable({}, { __index = function(_, k)
    local real = _G[k]
    if real ~= nil then return real end
    return Any()
end })
rawset(env, "UIParent", Region("Frame"))
rawset(env, "CreateFrame", function(kind, name, parent)
    local frame = Region(kind, type(parent) == "table" and parent or nil)
    if name then rawset(env, name, frame) end
    return frame
end)
rawset(env, "InCombatLockdown", function() return false end)
rawset(env, "PlaySound", function() end)
rawset(env, "SOUNDKIT", {})
rawset(env, "GameTooltip", { IsOwned = function() return false end, Hide = function() end })
rawset(env, "QUESTS", "Quests")
rawset(env, "MAX_QUESTS", 25)
rawset(env, "C_QuestLog", {
    GetNumQuestLogEntries = function() return numQuests * 2, numQuests end,
    GetMaxNumQuestsCanAccept = function() return 25 end,
    GetSelectedQuest = function() return 0 end,
    SetSelectedQuest = function() end,
})

local function Load(path, label)
    local handle = io.open(ROOT .. "/" .. path, "r")
    if not handle then return false end
    local source = handle:read("a")
    handle:close()
    assert(load(source, "@" .. path, "t", env))("ClassicUIForever", ns)
    return true
end

-- One run of the files under a label word; returns the built log.
local function Open(allWord)
    rawset(env, "ALL", allWord)
    shut, shutCalls, numQuests, logEmpty, refits = {}, {}, 2, false, 0
    ns.db.questLogDual = true
    Load("Modules/ClassicUIForever_Windows/QuestLogAll.lua")
    assert(Load("Modules/ClassicUIForever_Windows/QuestLogWindow.lua"), "the quest log window's file")
    ns.ShowQuestLog()
    return QL.Frame()
end

-- The one point of a region: point, relative region, relative point, x, y.
local function Point(region)
    local p = region._points[1] or {}
    return p[1], p[2], p[3], p[4], p[5], #region._points
end

-- The tab's art in the window's own units, from the holder's and the button's points and the pieces' specs: left and
-- right edges, bottom; and how it stands from the list's top edge and the book's right edge (64 wide).
local function Tab(log)
    local all = log.allTab
    local _, _, _, x, y = Point(all)
    local _, _, _, bx, by = Point(all.button)
    local first = all.art and all.art[1] and all.art[1]._spec
    if type(x) ~= "number" or type(bx) ~= "number" or not first then return nil end
    local width = 0
    for _, tex in ipairs(all.art) do width = width + tex._w end
    local tab = { left = x + bx + first.x, top = y + by + first.y }
    tab.right, tab.bottom = tab.left + width, tab.top - first.h
    local _, _, _, _, listTop = Point(log.listArea)
    local _, _, _, bookLeft = Point(log.book)
    tab.overList, tab.pastBook = tab.bottom - listTop, tab.left - (bookLeft + 64)
    return tab
end

local doubleTab, countAt = nil, {}

local function Double(log, word)
    local all = log.allTab
    Check(log.dual == true, word .. ": the log opens in the double pane")
    Check(all:IsShown(), word .. ": All shows in the double pane")
    Check(type(all.art) == "table" and #all.art == 3, word .. ": the tab has its three pieces")
    for i, tex in ipairs(all.art or {}) do
        Check(tex:IsShown(), word .. ": the tab's piece " .. i .. " is up in the double pane, as in the single")
    end
    local point, rel, relPoint, _, _, count = Point(all)
    Check(count == 1 and point == "TOPLEFT" and rel == log and relPoint == "TOPLEFT", word .. ": All hangs on the window's corner")
    doubleTab = Tab(log)
    Check(doubleTab ~= nil, word .. ": the tab has a place")
    if not doubleTab then return end
    Check(all.button:GetWidth() == 40, word .. ": the tab's button has the single pane's width")
    -- The count box past the tab, on the header's line: its left end clear of the tab's right edge.
    local cp, crel, crelPoint, cx, cy, ccount = Point(log.countRight)
    Check(ccount == 1 and cp == "TOPLEFT" and crel == log and crelPoint == "TOPLEFT" and cy == -40,
        word .. ": the count box is on the header's line")
    local function BoxLeft() return (select(4, Point(log.countRight)) or 0) - log.countMiddle:GetWidth() - 8 end
    Check(type(cx) == "number" and BoxLeft() >= doubleTab.right + 2,
        word .. ": the count box starts past the tab (" .. tostring(BoxLeft()) .. ", the tab ends at " .. doubleTab.right .. ")")
    countAt[#countAt + 1] = cx
    -- The count reads as before (#164): its label in the font's gold, the numbers white, the log's own count shown.
    Check(log.count:GetText() == "Quests: |cffffffff2/25|r",
        word .. ": the count's label is the font's gold and its numbers white (" .. tostring(log.count:GetText()) .. ")")
    Check(log.countMiddle:GetWidth() == log.count:GetStringWidth(), word .. ": the count box is as wide as its text")
    -- The double pane's switch follows the count box.
    local _, srel = Point(log.dualToggle)
    Check(srel == log.countRight, word .. ": the Double pane switch follows the count box")
    Check(refits >= 1, word .. ": the search box is fitted again once the count box is placed")

    -- A count that grows a digit, and the fullest log, leave the box where it is and clear of the tab.
    for _, n in ipairs({ 12, 25, 3 }) do
        numQuests = n
        ns.ShowQuestLog()
        local _, _, _, nx = Point(log.countRight)
        Check(nx == cx, word .. ": the count box stays put at " .. n .. " quests (" .. tostring(cx) .. " then " .. tostring(nx) .. ")")
        Check(BoxLeft() >= doubleTab.right + 2, word .. ": the count box clears the tab at " .. n .. " quests (" .. tostring(BoxLeft()) .. ")")
        Check(log.count:GetText() == "Quests: |cffffffff" .. n .. "/25|r", word .. ": the count reads " .. n .. " of 25")
    end

    -- A click shuts every zone, the next opens them; the icon says which.
    local click = all.button and all.button:GetScript("OnClick")
    Check(type(click) == "function", word .. ": All has its click")
    if click then
        click(all.button, "LeftButton")
        Check(#shutCalls == 1 and shutCalls[1] == true, word .. ": a click with zones open shuts every zone")
        Check(#Entries() == #ZONES, word .. ": the list is its headers alone")
        Check(all.icon._collapsed == true, word .. ": the icon turns to plus once every zone is shut")
        Check(all:IsShown(), word .. ": All stays up with every zone shut")
        click(all.button, "LeftButton")
        Check(#shutCalls == 2 and shutCalls[2] == false, word .. ": the next click opens every zone")
        Check(all.icon._collapsed == false, word .. ": the icon turns back to minus")
    end

    -- No quests: nothing to shut.
    logEmpty = true
    ns.ShowQuestLog()
    Check(not all:IsShown(), word .. ": an empty log has no All in the double pane")
    logEmpty = false
    ns.ShowQuestLog()
    Check(all:IsShown(), word .. ": All is back with the quests")
end

local function Single(log, word)
    local all = log.allTab
    ns.QuestLogSetDual(false)
    Check(log.dual == false and all:IsShown(), word .. ": All shows in the single pane")
    for i, tex in ipairs(all.art or {}) do
        Check(tex:IsShown(), word .. ": the tab piece " .. i .. " is up in the single pane")
    end
    local _, rel, _, x, y = Point(all)
    Check(rel == log and x == 70 and y == -48, word .. ": All's tab is on the list's edge as before (" .. tostring(x) .. ", " .. tostring(y) .. ")")
    Check(all.button and all.button:GetWidth() == 40, word .. ": the tab's button keeps its width")
    -- The double pane's tab stood the same from the list's top edge and from the book as this one does.
    local singleTab = Tab(log)
    if singleTab and doubleTab then
        Check(doubleTab.overList == singleTab.overList, string.format("%s: the tab meets the list's top edge alike in both panes (%s over it in the double, %s in the single)",
            word, tostring(doubleTab.overList), tostring(singleTab.overList)))
        Check(doubleTab.pastBook == singleTab.pastBook, string.format("%s: the tab stands alike from the book in both panes (%s in the double, %s in the single)",
            word, tostring(doubleTab.pastBook), tostring(singleTab.pastBook)))
    else
        Check(false, word .. ": both panes' tabs have a place to compare")
    end
    local cp, crel, crelPoint, cx, cy = Point(log.countRight)
    Check(cp == "TOPRIGHT" and crel == log and crelPoint == "TOPRIGHT" and cx == -47 and cy == -41,
        word .. ": the single pane's count box is at the header's right end as before")
    local _, srel = Point(log.dualToggle)
    Check(srel == all, word .. ": the single pane's switch stays beside the tab")
    -- Back in the double pane the count box stands past the tab again.
    ns.QuestLogSetDual(true)
    local back, _, _, bx, by = Point(log.countRight)
    Check(log.dual == true and back == "TOPLEFT" and bx == countAt[#countAt] and by == -40,
        word .. ": back in the double pane the count box is past the tab again")
end

for _, word in ipairs({ "All", "Alle Gebiete zusammen" }) do
    local log = Open(word)
    Check(type(log) == "table" and type(log.allTab) == "table", word .. ": opening the quest log builds it with its All button")
    if type(log) == "table" and type(log.allTab) == "table" then
        Double(log, word)
        Single(log, word)
    end
end
-- The tab is as wide in any language, so the count box stands at the same spot whatever the word for All.
Check(#countAt == 2 and countAt[1] == countAt[2], "the count box stands at one spot whatever the tab's word ("
    .. tostring(countAt[1]) .. ", " .. tostring(countAt[2]) .. ")")

if failed > 0 then
    print("quest log all dual: " .. failed .. " failed")
    os.exit(1)
end
print("quest log all dual: ok")
