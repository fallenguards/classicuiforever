-- Offline test under Lua 5.4 for the Appearances page's search (#360): with its setting on, the search box takes the
-- slot drop down's place and hands its text to the game's own wardrobe search (the game's Appearances window's way: its
-- answer comes in the slot's list itself), the slots move into the Filter menu, and the search is let go as the page or
-- window goes, as the game's. Off, the drop down stands in the box's place as before.
-- The real Modules/ClassicUIForever_Windows/CollectionsWindow.lua, CollectionsFilters.lua and CollectionsAppearances.lua run on stub
-- frames and a stub wardrobe that searches as the game does.
-- Run from the addon root: lua tools/tests/appearance_search_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

-- Stub frames: shown state, scripts and text kept; any other method (a capitalised key) a no-op giving another stub
-- (calls chain); a field nobody set reads nil, as on a frame.
local Frame = {}
local function Fake()
    return setmetatable({ shown = true, scripts = {} }, Frame)
end
Frame.__index = function(_, key)
    local method = rawget(Frame, key)
    if method then return method end
    if type(key) == "string" and key:match("^%u") then return function() return Fake() end end
end
function Frame:Show()
    if self.shown then return end
    self.shown = true
    if self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Frame:Hide()
    if not self.shown then return end
    self.shown = false
    if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Frame:SetShown(on) if on then self:Show() else self:Hide() end end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown end
function Frame:SetScript(name, fn) self.scripts[name] = fn end
function Frame:GetScript(name) return self.scripts[name] end
function Frame:HookScript() end
function Frame:SetText(text)
    self.text = text
    if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, true) end
end
function Frame:GetText() return self.text or "" end
function Frame:IsMouseOver() return false end
function Frame:GetFrameLevel() return 1 end

-- The game's wardrobe: head (1) and back (3) looks; a search set on a category answers in that category's list.
local NAMES = { [101] = "Iron Helm", [102] = "Silk Hood", [103] = "Bronze Helm", [104] = "Leather Cap",
    [301] = "Red Cloak", [302] = "Helm Crest Cape" }
local OF = { [1] = { 101, 102, 103, 104 }, [3] = { 301, 302 } }
local wardrobe = { calls = {} }
local function Log(what) wardrobe.calls[#wardrobe.calls + 1] = what end
C_TransmogCollection = {
    GetCategoryAppearances = function(category)
        local out = {}
        for i, id in ipairs(OF[category] or {}) do
            local text = wardrobe.text and wardrobe.category == category and wardrobe.text:lower()
            if not text or NAMES[id]:lower():find(text, 1, true) then
                out[#out + 1] = { visualID = id, isCollected = true, uiOrder = i }
            end
        end
        return out
    end,
    GetAppearanceSources = function(id)
        return { { sourceID = id * 10, itemID = id, name = NAMES[id], isCollected = true, sourceType = 1 } }
    end,
    GetCategoryInfo = function() return nil end,
    GetCollectedShown = function() return true end,
    GetUncollectedShown = function() return true end,
    GetClassFilter = function() return 1 end,
    GetNumTransmogSources = function() return 0 end,
    IsValidTransmogSource = function() return false end,
    SetSearchAndFilterCategory = function(category)
        wardrobe.category = category
        Log("category " .. category)
    end,
    SetSearch = function(kind, text)
        wardrobe.text = text
        Log("search " .. kind .. " " .. text)
        return true
    end,
    ClearSearch = function(kind)
        wardrobe.text = nil
        Log("clear " .. kind)
        return true
    end,
    EndSearch = function() Log("end") end,
}
Enum = { TransmogCollectionType = { Head = 1, Wand = 12, Last = 13 }, TransmogType = { Appearance = 0 },
    TransmogModification = { Main = 0 }, TransmogSearchType = { Items = 1 } }
C_Item = { GetItemIconByID = function() return 1 end }
C_SpecializationInfo = { GetAllClassIDs = function() return {} end }
C_MountJournal = { GetMountIDs = function() return {} end }
CreateFrame = function() return Fake() end
UIParent, GameTooltip, SOUNDKIT = Fake(), Fake(), {}
PlaySound, GameTooltip_Hide = function() end, function() end
InCombatLockdown = function() return false end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end

local toggles, events, apply = {}, {}, nil
local db = { collAppearanceSearch = true }
local ns = setmetatable({
    L = setmetatable({}, { __index = function(_, key) return key end }),
    db = db, EMPTY = {}, padSession = false,
    GameText = function(_, key) return key end,
    IsSecret = function() return false end,
    OnForever = function() return true end,
    DbTable = function(key)
        db[key] = db[key] or {}
        return db[key]
    end,
    OnToggle = function(fn) toggles[#toggles + 1] = fn end,
    RegisterModule = function(_, spec) apply = spec.apply end,
    WindowOpeners = function() return function() end end,
    RegisterEvents = function(_, list) for _, event in ipairs(list) do events[event] = true end end,
    EventFrame = function() return Fake() end,
    SearchBox = function()
        local box = Fake()
        box.hint, box.clear = Fake(), Fake()
        return box
    end,
    SideTabsFor = function() return {} end,
    Sched = { NextFrame = function(_, fn) fn() end, OnFrame = function() return Fake() end },
}, { __index = function() return function() return Fake() end end })

local function Load(path)
    assert(loadfile(ROOT .. "/" .. path))("ClassicUIForever", ns)
end
Load("Modules/ClassicUIForever_Windows/CollectionsWindow.lua")
Load("Modules/ClassicUIForever_Windows/CollectionsFilters.lua")
local CW = ns.collections
CW.BuildFoot, CW.FootShown = function() end, function() end
-- A page of named things on the first tab (the mounts' place): searched by name in the window, as ever.
CW.AddPage({ key = "mounts", tab = 1, icon = 1, tip = { "MOUNTS", "MOUNTS" },
    List = function() return { { id = 1, name = "Helm Strider" }, { id = 2, name = "Grey Wolf" } } end,
    Show = function() end, Action = function() end })
Load("Modules/ClassicUIForever_Windows/CollectionsAppearances.lua")
local page = CW.pages[4]
Check(page and page.key == "appearances" and page.Search ~= nil, "the Appearances page searches through the game")
Check(type(CW.FilterSub) == "function" and type(CW.AllShown) == "function", "the filter helpers load from their own file")
apply()

local W = CW.State()
local function Shown()
    local ids = {}
    for _, entry in ipairs(W.shown) do ids[#ids + 1] = entry.id end
    return table.concat(ids, ",")
end
local function Toggle(key, value)
    db[key] = value
    for _, fn in ipairs(toggles) do fn(key) end
end
local function SlotRow(entries)
    for _, entry in ipairs(entries) do
        if entry[1] == "COLL_SLOT" then return entry end
    end
end

ns.ShowCollections("appearances")
Check(W.current == page and W.searchBox:IsShown() and not W.picker:IsShown(),
    "Appearances opened: the search box where the slot drop down stood")
Check(events.TRANSMOG_SEARCH_UPDATED == true, "the page listens for the game's search answers")
Check(Shown() == "101,102,103,104", "no search: every head look listed")

W.searchBox:SetText("helm")
Check(wardrobe.category == 1 and wardrobe.text == "helm", "typing hands the text to the game's search, on the slot shown")
Check(Shown() == "101,103", "the list is the game's answer (names read only as drawn are not needed)")

local slot = SlotRow(page.FilterEntries(function() W.page = 1 CW.Refresh() end))
Check(slot ~= nil and type(slot.sub) == "function", "the Filter menu holds the slots")
local rows = slot.sub()
local back
for _, row in ipairs(rows) do
    if row[1] == "BACKSLOT" then back = row end
end
Check(back ~= nil and back.radio() == false, "the slots are radio rows, Back not picked yet")
back.pick()
Check(wardrobe.category == 3 and wardrobe.text == "helm" and back.radio(), "picking Back searches Back")
Check(Shown() == "302", "Back's list is the game's answer for helm")

wardrobe.calls = {}
W.frame:Hide()
Check(wardrobe.text == nil and table.concat(wardrobe.calls, ";") == "clear 1;end",
    "the window shut: the game's search let go, as its own window does")
W.frame:Show()
Check(wardrobe.text == "helm" and wardrobe.category == 3 and Shown() == "302", "opened again: the box's text searches again")

ns.ShowCollections("mounts")
Check(wardrobe.text == nil, "another page: the game's search let go")
Check(Shown() == "1", "a named page is still searched by name in the window")
ns.ShowCollections("appearances")
Check(wardrobe.text == "helm" and Shown() == "302", "back on Appearances: searched again")

W.searchBox:SetText("")
Check(wardrobe.text == nil and Shown() == "301,302", "the box emptied: the search cleared, the slot listed whole")

-- The setting off: the drop down as before, the slots out of the Filter menu.
W.searchBox:SetText("cloak")
Toggle("collAppearanceSearch", false)
Check(W.picker:IsShown() and not W.searchBox:IsShown() and W.searchBox:GetText() == "" and wardrobe.text == nil,
    "setting off: the slot drop down back, the box emptied and the game's search let go")
Check(SlotRow(page.FilterEntries(function() end)) == nil, "setting off: no slots in the Filter menu")
Check(Shown() == "301,302", "setting off: the slot listed whole")
Toggle("collAppearanceSearch", true)
Check(W.searchBox:IsShown() and not W.picker:IsShown(), "setting on again: the search box back")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("appearance_search_test: ok")
