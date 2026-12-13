-- Offline test under Lua 5.4: the tracked check on a quest log row with a tag (Modules/ClassicUIForever_Windows/
-- QuestLogWindow.lua). His snip (2026-12-13, double pane): on a cut-off tracked title the check ran into "(Complete)".
-- The double pane is the 3.x log, whose QuestLogTitleButton_Resize leaves the title room for the tag and 4 and for a
-- shown check's width and 2, the check 2 past the title: clear of the tag. The single pane keeps Era 1.x's numbers
-- (the title yields 15 and the tag, the check 4 past it). The real file is loaded against a stand-in client.
-- Run from the addon root: lua tools/tests/quest_log_check_tag_test.lua (CI runs every tools/tests/*_test.lua).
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

-- A frame, texture or font string: points, shown, size, text and scripts kept as the client keeps them.
local M = {}
local RegionMT = { __index = function(_, k)
    local method = M[k]
    if method ~= nil then return method end
    if type(k) == "string" and k:match("^%u") then return function() return Any() end end
    return nil
end }
local made = {}
local function Region(kind, parent)
    local region = setmetatable({ _kind = kind, _parent = parent, _points = {}, _shown = true, _w = 0, _h = 0,
        _scripts = {} }, RegionMT)
    made[#made + 1] = region
    return region
end
function M.SetPoint(self, ...) self._points[#self._points + 1] = { ... } end
function M.ClearAllPoints(self) self._points = {} end
function M.SetAllPoints(self, to) self._points = { { "ALL", to } } end
-- Show and Hide run the region's OnShow and OnHide as the client does (the log fills its rows on show).
local function Fire(self, kind)
    for _, fn in ipairs(self._scripts[kind] or {}) do fn(self) end
end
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

-- One zone: a long tracked quest with a tag (cut off), a long one with a tag not tracked, a tracked one with no tag.
local LONG = "Craftsman's Writ: Practiced Engineer's Goggles And Other Things"
local QUESTS = {
    { questID = 201, title = LONG, tag = "Complete", watched = true },
    { questID = 202, title = LONG, tag = "Complete", watched = false },
    { questID = 203, title = LONG, watched = true },
}
local function Entries()
    local entries = { { isHeader = true, title = "Crafting" } }
    for _, q in ipairs(QUESTS) do entries[#entries + 1] = { questID = q.questID, title = q.title, level = 60 } end
    return entries
end
local function Quest(id)
    for _, q in ipairs(QUESTS) do if q.questID == id then return q end end
end

local QL = setmetatable({
    active = true,
    CollectEntries = Entries,
    ToggleHeader = function() return false end,
    QuestInLog = function(id)
        for _, info in ipairs(Entries()) do if info.questID == id then return info end end
    end,
    FirstQuest = function() return 201 end,
    TagFor = function(info) local q = Quest(info.questID) return q and q.tag end,
    LevelColor = function() return 1, 0.1, 0.1 end,
    IsWatched = function(id) local q = Quest(id) return q ~= nil and q.watched end,
    SetWatched = function() end,
    PartyOnQuest = function() return {} end,
    RefitSearch = function() end,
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
    SetCollapseIcon = function() end,
}, { __index = function(_, k)
    if type(k) == "string" and k:match("^%u") then return function() return Any() end end
end })
function ns.DressPieces(owner, pieces, _, out)
    local list = {}
    for i, spec in ipairs(pieces) do
        list[i] = Region("Texture", owner)
        list[i]._w, list[i]._h, list[i]._spec = spec.w, spec.h, spec
    end
    if out == true then return list end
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
    GetNumQuestLogEntries = function() return 4, 3 end,
    GetMaxNumQuestsCanAccept = function() return 25 end,
    GetSelectedQuest = function() return 0 end,
    SetSelectedQuest = function() end,
})

local path = "Modules/ClassicUIForever_Windows/QuestLogWindow.lua"
local handle = assert(io.open(ROOT .. "/" .. path, "r"))
local source = handle:read("a")
handle:close()
assert(load(source, "@" .. path, "t", env))("ClassicUIForever", ns)
ns.ShowQuestLog()

-- The shown row of a quest: its title's width, the check's x from the row's left, the tag's left edge, shown checks.
local function Row(id)
    for _, region in ipairs(made) do
        if region.check and region.info and region.info.questID == id and region:IsShown() then
            local p = region.check._points[1] or {}
            local tagLeft = region:GetWidth() - 2 - region.tag:GetStringWidth()
            return { text = region.text:GetWidth(), checkX = p[4], checkOn = region.check:IsShown(), tagLeft = tagLeft,
                tagged = region.tag:GetText() ~= "", w = region:GetWidth() }
        end
    end
end

local TAG_W = 6 * #"(Complete)"

-- The double pane (3.x): rows 296 wide.
local r = Row(201)
Check(r ~= nil and r.w == 296, "double pane: the tracked tagged quest has a row 296 wide")
if r then
    Check(r.checkOn, "double pane: the tracked quest shows its check")
    Check(r.text == 296 - 20 - (TAG_W + 4) - 18, "double pane: the cut-off title leaves room for the tag and the check ("
        .. tostring(r.text) .. ")")
    Check(r.checkX == 20 + r.text + 2, "double pane: the check stands 2 past the title (" .. tostring(r.checkX) .. ")")
    Check(r.checkX + 16 <= r.tagLeft, "double pane: the check ends before the tag starts (check ends at "
        .. tostring(r.checkX + 16) .. ", the tag starts at " .. tostring(r.tagLeft) .. ")")
end
r = Row(202)
Check(r ~= nil and not r.checkOn and r.text == 296 - 20 - (TAG_W + 4),
    "double pane: a tagged quest not tracked gives up no room for a check (" .. tostring(r and r.text) .. ")")
r = Row(203)
Check(r ~= nil and r.checkOn and not r.tagged and r.text == 296 - 20 - 18 and r.checkX + 16 <= r.w,
    "double pane: a tracked quest without a tag keeps its check inside the row (" .. tostring(r and r.text) .. ")")

-- The single pane (1.x): Era's own numbers, rows 300 wide.
ns.QuestLogSetDual(false)
r = Row(201)
Check(r ~= nil and r.w == 300, "single pane: the tracked tagged quest has a row 300 wide")
if r then
    Check(r.text == 275 - (TAG_W + 15), "single pane: the title yields 15 and the tag as in Era (" .. tostring(r.text) .. ")")
    Check(r.checkX == 20 + r.text + 4, "single pane: the check stands 4 past the title as in Era (" .. tostring(r.checkX) .. ")")
end

if failed > 0 then
    print("quest log check tag: " .. failed .. " failed")
    os.exit(1)
end
print("quest log check tag: ok")
