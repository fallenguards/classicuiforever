-- Offline test under Lua 5.4: Era's bank bags (Modules/ClassicUIForever_Bags/BankBags.lua), the bank's own grid and its
-- bag slots' clicks with them (Modules/ClassicUIForever_Windows/Bank.lua), and an install from before keeping the one grid.
-- Run from the addon root: lua tools/tests/bank_bags_test.lua (CI runs every tools/tests/*_test.lua).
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
local function Read(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a")
    handle:close()
    return text
end

------------------------------------------------------------------ the stub client

local Frame = {}
Frame.__index = Frame
local function NewFrame(kind, name, parent, template)
    local f = setmetatable({ kind = kind, name = name, parent = parent, template = template, shown = true, scale = 1,
        scripts = {}, w = 0, h = 0, mouse = true }, Frame)
    if parent then
        parent.kids = parent.kids or {}
        parent.kids[#parent.kids + 1] = f
    end
    return f
end
function Frame:Hide()
    local was = self.shown
    self.shown = false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Frame:Show()
    local was = self.shown
    self.shown = true
    if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Frame:IsShown() return self.shown end
function Frame:SetShown(on) if on then self:Show() else self:Hide() end end
function Frame:SetScript(k, fn) self.scripts[k] = fn end
function Frame:SetID(id) self.id = id end
function Frame:GetID() return self.id end
function Frame:GetName() return self.name end
function Frame:SetSize(w, h) self.w, self.h = w, h end
function Frame:GetWidth() return self.w end
function Frame:GetHeight() return self.h end
function Frame:SetScale(s) self.scale = s end
function Frame:GetScale() return self.scale end
function Frame:GetEffectiveScale() return self.scale end
function Frame:SetAllPoints() end
function Frame:SetPoint(...) self.point = { ... } end
function Frame:ClearAllPoints() self.point = nil end
function Frame:SetFrameStrata() end
function Frame:SetToplevel() end
function Frame:EnableMouse(on) self.mouse = on end
function Frame:IsMouseEnabled() return self.mouse end
function Frame:RegisterForClicks() end
function Frame:RegisterForDrag() end
function Frame:SetHighlightTexture() end
function Frame:SetFrameLevel(l) self.level = l end
function Frame:GetFrameLevel() return self.level or 1 end
function Frame:UnregisterAllEvents() self.listening = false end
function Frame:CreateTexture()
    local tex = {}
    function tex:SetSize() end
    function tex:SetPoint() end
    function tex:SetTexture(t) self.texture = t end
    function tex:SetShown(on) self.shown = on end
    return tex
end
function Frame:CreateFontString()
    local fs = {}
    function fs:SetPoint() end
    function fs:SetWidth() end
    function fs:SetJustifyH() end
    function fs:SetText(t) self.text = t end
    return fs
end

local FIRST_TAB, BAG_SLOTS = 6, 5
Enum = { BagIndex = { Characterbanktab = BAG_SLOTS, CharacterBankTab_1 = FIRST_TAB }, BankType = { Character = 0, Account = 2 } }
local sizes = { [FIRST_TAB] = 28, [FIRST_TAB + 1] = 16, [FIRST_TAB + 2] = 14 }
local fighting = false
local picked = {}
C_Container = {
    GetContainerNumSlots = function(bag) return sizes[bag] or 0 end,
    GetContainerItemInfo = function(bag, slot)
        if bag == BAG_SLOTS then return { itemName = "Bag " .. slot, iconFileID = 1000 + slot } end
    end,
    PickupContainerItem = function(bag, slot) picked[#picked + 1] = bag .. ":" .. slot end,
}
C_Item = { GetItemNameByID = function() return nil end }
C_Bank = { FetchPurchasedBankTabData = function()
    return { { ID = FIRST_TAB }, { ID = FIRST_TAB + 1 }, { ID = FIRST_TAB + 2 } }
end }
function InCombatLockdown() return fighting end
GameTooltip = { GetOwner = function() return nil end }
UIParent = NewFrame("Frame")
function UIParent:GetTop() return 800 end
function UIParent:GetRight() return 1400 end
CONTAINER_SPACING, CONTAINER_OFFSET_Y = 4, 70
local portraits = {}
function SetPortraitToTexture(tex, icon) portraits[#portraits + 1] = icon end
local gameBags = {}
function ContainerFrameUtil_EnumerateContainerFrames()
    local i = 0
    return function()
        i = i + 1
        if gameBags[i] then return i, gameBags[i] end
    end
end
local function GameBag(right, top, bottom, left)
    local f = NewFrame("Frame")
    function f:GetRight() return right end
    function f:GetTop() return top end
    function f:GetBottom() return bottom end
    function f:GetLeft() return left end
    return f
end

------------------------------------------------------------------ the addon

local events, hooks, calm, filled, laidLists = {}, {}, {}, {}, {}
local ns = {
    EMPTY = {},
    NewFrame = NewFrame,
    SetShownIf = function(f, on) f:SetShown(on) end,
    SetPointOnce = function(f, ...) f:ClearAllPoints() f:SetPoint(...) end,
    SkinCloseButton = function() end,
    CloseOnEscape = function() end,
    RegisterEvents = function(f) f.listening = true end,
    EventFrame = function(list, fn)
        local f = NewFrame("Frame")
        f.handler = fn
        for _, e in ipairs(list) do events[e] = fn end
        return f
    end,
    HookGlobal = function(name, fn) hooks[name] = fn end,
    Sched = { NextFrame = function(_, fn) fn() end },
    WhenCalm = function(key, fn) calm[key] = fn end,
    FillOwnSlot = function(button, bag) filled[#filled + 1] = bag .. ":" .. button:GetID() end,
    bags = {
        DrawOwnBag = function(frame, size, sheet) frame.sheet = sheet frame:SetSize(192, 100 + size) return size % 4 == 2 end,
        LayOwnSlots = function(frame, list, count) laidLists[#laidLists + 1] = { list = { table.unpack(list, 1, count) }, n = count } end,
    },
}
assert(load(Read("Modules/ClassicUIForever_Bags/BankBags.lua"), "BankBags", "t", _G))("ClassicUIForever_Bags", ns)

------------------------------------------------------------------ the bag windows

ns.ToggleBankBag(2)
local win
for _, kid in ipairs(UIParent.kids) do
    if kid.name and kid.name:find("^ForeverClassicUIBankBag") then win = kid end
end
Check(win ~= nil and win.shown, "the second bank bag slot opens a window of ours")
local holder = win and win.kids[1]
Check(holder and holder:GetID() == FIRST_TAB + 1, "its holder carries the bag number the template reads off its parent")
local slots = holder and holder.kids or {}
Check(#slots == 16, "a slot per place in the bag (" .. #slots .. ")")
local clean, template = true, true
for i, button in ipairs(slots) do
    if rawget(button, "bagID") ~= nil or button:GetID() ~= i then clean = false end
    if button.template ~= "ContainerFrameItemButtonTemplate" or button.kind ~= "ItemButton" then template = false end
end
Check(clean, "each slot's number set as its id, no bag number written on the button (its click would read it as ours)")
Check(template, "slots from the game's item button template, so a right-click moves the item as its own bag does")
local laid = laidLists[#laidLists]
Check(laid and laid.n == 16 and laid.list[1] == slots[16] and laid.list[16] == slots[1],
    "laid as the game lays a bag: the last slot first, at the foot")
Check(#filled == 16 and filled[1] == (FIRST_TAB + 1) .. ":1", "every slot filled from its bag")
Check(portraits[#portraits] == 1002, "the bag's own icon in the ring")
Check(win.sheet == "bagComponentsBank", "drawn on the bank's own bag sheet, as Era's bank bags (" .. tostring(win.sheet) .. ")")
ns.ToggleBankBag(2)
Check(not win.shown, "its slot again shuts it")
Check(ns.BankBagShown(2) == false, "and it reads as shut")

-- Made ahead as the bank opens, so one opened in a fight there has its slots.
events.BANKFRAME_OPENED(nil, "BANKFRAME_OPENED")
fighting = true
ns.ToggleBankBag(3)
Check(ns.BankBagShown(3) and next(calm) == nil, "opened in a fight with its slots made as the bank opened")
ns.ToggleBankBag(3)
fighting = false

-- A bag never made, in a fight: opened once the fight is over.
sizes[FIRST_TAB + 3] = 12
fighting = true
ns.ToggleBankBag(4)
Check(not ns.BankBagShown(4) and calm["bankBags.open." .. (FIRST_TAB + 3)] ~= nil, "a fight with its slots unmade waits it out")
fighting = false
calm["bankBags.open." .. (FIRST_TAB + 3)]()
Check(ns.BankBagShown(4), "and opens it then")

-- The stack: after the game's bags, up their column while they fit, then a new column left of its foot.
gameBags = { GameBag(1300, 400, 100, 1108) }
ns.CloseBankBags()
ns.ToggleBankBag(2)
local first = win.point
Check(first and first[1] == "BOTTOMRIGHT" and first[4] == 1300 and first[5] == 404,
    "the first one on top of the game's column (" .. tostring(first and first[4]) .. ", " .. tostring(first and first[5]) .. ")")
ns.ToggleBankBag(3)
local second
for _, kid in ipairs(UIParent.kids) do
    if kid ~= win and kid.name and kid.name:find("^ForeverClassicUIBankBag") and kid.shown then second = kid end
end
Check(second and second.point[4] == 1300 and second.point[5] == 404 + win.h + 4, "the next one above it")
sizes[FIRST_TAB + 4] = 300
ns.ToggleBankBag(5)
local third
for _, kid in ipairs(UIParent.kids) do
    if kid.name and kid.shown and kid.bag == FIRST_TAB + 4 then third = kid end
end
Check(third and third.point[4] == 1108 - 11 and third.point[5] == 100, "one past the screen's top starts a column left of the foot ("
    .. tostring(third and third.point[4]) .. ", " .. tostring(third and third.point[5]) .. ")")

-- Classic Bank Bags gets these windows for as long as the classic bags are on.
local given, told = nil, 0
ClassicBankBags = { SetClassicWindows = function(w) given = w end, Changed = function() told = told + 1 end }
local bagsOn = true
ns.ModuleSetting = function() return bagsOn end
events.PLAYER_LOGIN(nil, "PLAYER_LOGIN")
Check(given and given.On() == true and given.IsShown(2) == true, "Classic Bank Bags is handed our windows")
given.Toggle(2)
Check(told == 1 and not ns.BankBagShown(2), "it shuts one of them and hears of it")
given.Toggle(2)
bagsOn = false
Check(given.On() == false, "the classic bags off: its own windows again")
ClassicBankBags = nil

-- A bag taken out of its slot shuts its window; the bank shut shuts them all.
sizes[FIRST_TAB + 2] = 0
second.events.handler(nil, "BAG_CONTAINER_UPDATE")
Check(not second.shown, "its bag taken out: its window shuts")
events.BANKFRAME_CLOSED(nil, "BANKFRAME_CLOSED")
Check(not win.shown and not third.shown, "the bank shut shuts every bank bag")
Check(hooks.UpdateContainerFrameAnchors ~= nil, "the game's bags laid again lays ours again")

-- Open All Bags at the bank: every bought bag opened in slot order, one already open left open.
sizes[FIRST_TAB + 2] = 14
ns.ToggleBankBag(3)
ns.OpenBankBags()
local opens = ns.bags.BankBagOrder()
Check(ns.BankBagShown(2) and ns.BankBagShown(3), "Open All Bags opens every bought bank bag")
Check(#opens == 2 and opens[1].bag == FIRST_TAB + 2 and opens[2].bag == FIRST_TAB + 1,
    "one already open stays open, the rest join the stack after it")
ns.OpenBankBags()
Check(ns.BankBagShown(2) and ns.BankBagShown(3) and #opens == 2, "a second open all shuts none")
ns.CloseBankBags()

------------------------------------------------------------------ the bank's grid and bag slots (Bank.lua)

local bank = Read("Modules/ClassicUIForever_Windows/Bank.lua")
local function Cut(from, to)
    local a = assert(bank:find(from, 1, true), from)
    local b = assert(bank:find(to, a, true), to)
    return bank:sub(a, b - 1)
end
local opened, db = {}, { bankBags = true, bags = true, hideBankTabs = true }
local bns = {
    db = db, EMPTY = {}, NewFrame = NewFrame, HideTip = function() end,
    ModuleSetting = function(key) return db[key] end,
    SetFrameAlphaIf = function(f, a) f.alpha = a end,
    ToggleBankBag = function(slot) opened[#opened + 1] = slot end,
    BankBagShown = function(slot) return slot == 2 end,
}
local env = setmetatable({ ns = bns, wipe = function(t) for k in pairs(t) do t[k] = nil end end,
    GetContainerNumSlots = C_Container.GetContainerNumSlots }, { __index = _G })
local code = Cut("local sized = setmetatable", "local function Fit(") .. Cut("local order, byKey, laid", "local function LayGrid(")
    .. Cut("local BAG_SLOTS = ", "-- Full size under the item columns") .. Cut("local function AfterPageTabs", "-- Everything the client")
    .. "\nreturn SlotOrder, Pad, Relight, AfterPageTabs, PadClick, order"
local SlotOrder, Pad, Relight, AfterPageTabs, PadClick, order = assert(load(code, "bank", "t", env))()

local function Button(tab, slot)
    local b = NewFrame("Button")
    function b:GetBankTabID() return tab end
    function b:GetContainerSlotID() return slot end
    return b
end
local function Pool(list)
    return { EnumerateActive = function()
        local i = 0
        return function() i = i + 1 return list[i] end
    end }
end
local buttons = {}
for slot = 1, 28 do buttons[#buttons + 1] = Button(FIRST_TAB, slot) end
for slot = 1, 16 do buttons[#buttons + 1] = Button(FIRST_TAB + 1, slot) end
local panel = { itemButtonPool = Pool(buttons), purchasedBankTabData = { { ID = FIRST_TAB }, { ID = FIRST_TAB + 1 } } }
sizes[FIRST_TAB + 1], sizes[FIRST_TAB + 2] = 16, 14

SlotOrder(panel, true)
Check(#order == 28, "Era's bags: the bank shows its own 28 slots (" .. #order .. ")")
Check(buttons[29].alpha == 0 and buttons[29].mouse == false and buttons[1].alpha ~= 0,
    "the bags' slots stowed, faded and deaf, the bank's own untouched")
SlotOrder(panel, false)
Check(#order == 44 and buttons[29].alpha == 1 and buttons[29].mouse == true, "the option off: every bag's slots join the bank's again")

local frame = NewFrame("Frame")
function frame:GetActiveBankType() return Enum.BankType.Character end
local tabs = {}
for page = 1, 2 do tabs[page] = NewFrame("Frame") tabs[page].bankType, tabs[page].pageNumber = Enum.BankType.Character, page end
local warband = NewFrame("Frame")
warband.bankType, warband.pageNumber = Enum.BankType.Account, 2
frame.bankPageTabPool = Pool({ tabs[1], tabs[2], warband })
AfterPageTabs(frame)
Check(tabs[1].alpha == 0 and tabs[2].alpha == 0 and warband.alpha ~= 0,
    "Hide bank side tabs (on by default): the character bank's page tabs go; the account bank's stay")
db.hideBankTabs = false
AfterPageTabs(frame)
Check(tabs[1].alpha == 1 and tabs[2].alpha == 0, "Hide bank side tabs off: its first page tab back, the second still gone")
db.hideBankTabs = true
db.bags = false
AfterPageTabs(frame)
Check(tabs[2].alpha == 1 and tabs[2].mouse == true, "with the classic bags off the game's one grid and its page tabs come back")
db.bags = true

CursorHasItem = function() return false end
local pad = Pad(frame, 2)
pad.bought = true
PadClick(pad)
Check(opened[1] == 2, "a click on a bought bag slot opens its bag")
CursorHasItem = function() return true end
PadClick(pad)
Check(#opened == 1 and picked[#picked] == BAG_SLOTS .. ":2", "a click holding a bag puts it in the slot instead")
CursorHasItem = function() return false end
pad.scripts.OnDragStart(pad)
Check(picked[#picked] == BAG_SLOTS .. ":2", "a drag takes the bag out")
local unbought = Pad(frame, 3)
unbought.bought = false
PadClick(unbought)
Check(#opened == 1, "an unbought slot opens nothing")

-- Classic Bank Bags installed: Era's bank whichever bags are on, its windows opened.
local theirs = {}
env.ClassicBankBags = { Toggle = function(slot) theirs[#theirs + 1] = slot end, IsShown = function(slot) return slot == 3 end }
env._G = env
db.bags = false
SlotOrder(panel, true)
AfterPageTabs(frame)
Check(tabs[2].alpha == 0, "with Classic Bank Bags the bank keeps to its own slots though the classic bags are off")
PadClick(pad)
Check(#theirs == 1 and theirs[1] == 2 and #opened == 1, "and a bag slot opens its window, not ours")
local mark = NewFrame("Button")
mark.bagSlotID, mark.HighlightTexture = 3, mark:CreateTexture()
frame.itemButtonBagPool = Pool({ mark })
Relight(frame)
Check(mark.HighlightTexture.shown == true, "a window of its lights the slot")
env.ClassicBankBags, env._G, db.bags = nil, nil, true

local lit = { NewFrame("Button"), NewFrame("Button") }
lit[1].bagSlotID, lit[2].bagSlotID = 2, 3
for _, b in ipairs(lit) do b.HighlightTexture = b:CreateTexture() end
frame.itemButtonBagPool = Pool(lit)
Relight(frame)
Check(lit[1].HighlightTexture.shown == true and lit[2].HighlightTexture.shown == false, "an open bank bag lights its slot, as Era's")

-- Open All Bags (ToggleAllBags, any key bound to it) at the bank: the bank bags follow the game's bags.
local calls = {}
local aenv = setmetatable({ ns = {
    ModuleSetting = function(key) return db[key] end,
    ToggleBankBag = function() end,
    OpenBankBags = function() calls[#calls + 1] = "open" end,
    CloseBankBags = function() calls[#calls + 1] = "close" end,
}, NUM_CONTAINER_FRAMES = 3, ContainerFrame_AllowedToOpenBags = function() return true end }, { __index = _G })
local AfterAllBags = assert(load(Cut("local function EraOn", "-- Faded and deaf")
    .. Cut("local function GameBagShown", "function ns.SkinBank") .. "\nreturn AfterAllBags", "allbags", "t", aenv))()
local bankFrame = NewFrame("Frame")
local bankType = Enum.BankType.Character
function bankFrame:GetActiveBankType() return bankType end
aenv.BankFrame, aenv._G = bankFrame, aenv
for i = 1, 3 do aenv["ContainerFrame" .. i] = NewFrame("Frame") aenv["ContainerFrame" .. i].shown = false end
local function Press(gameOpen)
    for i = 1, 3 do aenv["ContainerFrame" .. i].shown = gameOpen and i <= 2 end
    calls = {}
    AfterAllBags()
    return calls[1]
end
Check(Press(true) == "open", "the game's bags opened by it: every bank bag opens with them")
Check(Press(false) == "close", "the game's bags shut by it: the bank bags shut too")
aenv.ContainerFrameCombinedBags = NewFrame("Frame")
Check(Press(false) == "open", "the one bag counts as the game's bags open")
aenv.ContainerFrameCombinedBags = nil
bankType = Enum.BankType.Account
Check(Press(true) == nil, "the account bank showing: the bank bags left alone")
bankType = Enum.BankType.Character
db.bankBags = false
Check(Press(true) == nil, "bank bags as bags off: nothing")
db.bankBags = true
bankFrame.shown = false
Check(Press(true) == nil, "away from the bank: nothing")
bankFrame.shown = true
db.bags = false
Check(Press(true) == nil, "the classic bags off: the game's one grid, nothing to open")
aenv.ClassicBankBags = { OpenAll = function() calls[#calls + 1] = "their open" end,
    CloseAll = function() calls[#calls + 1] = "their close" end }
Check(Press(true) == "their open" and Press(false) == "their close",
    "Classic Bank Bags installed, the classic bags off: Open All Bags takes its windows along")
aenv.ClassicBankBags, db.bags = nil, true
aenv.ContainerFrame_AllowedToOpenBags = function() return false end
Check(Press(false) == nil, "the game refused to toggle its bags: nothing")
Check(bank:find('if ns.OnForever() then ns.HookGlobal("ToggleAllBags", AfterAllBags) end', 1, true) ~= nil,
    "hooked on the client's ToggleAllBags, on Forever only (retail's bank tabs are no bags)")
local bagsCode = Read("Modules/ClassicUIForever_Bags/BankBags.lua")
local opener = false
for _, name in ipairs({ "OpenBag(", "OpenBackpack(", "OpenAllBags(", "ToggleBag(", "ToggleBackpack(", "ContainerFrame_GenerateFrame(" }) do
    if bank:find(name, 1, true) or bagsCode:find(name, 1, true) then opener = name end
end
Check(not opener, "the game's bags never opened from the bank's code (an addon's open taints every later one): "
    .. tostring(opener))

------------------------------------------------------------------ the upgrade

local up = Read("Core/Upgrades.lua")
local ua = assert(up:find("function ns.BankBagsOn", 1, true))
local ub = up:find("\nend\n", ua, true)
local function Upgrade(db, saved)
    local uns = { db = db }
    assert(load(up:sub(ua, ub + 4), "upgrade", "t", setmetatable({ ns = uns }, { __index = _G })))()
    uns.BankBagsOn(saved)
    return db
end
local old = Upgrade({ dbVersion = 39, profiles = { a = {} } }, 39)
Check(old.bankBags == nil and old.profiles.a.bankBags == nil and old.dbVersion == 41,
    "an install from before takes the default: Era's bank bags on")
local dev = Upgrade({ dbVersion = 40, bankBags = false, profiles = { a = { bankBags = false }, b = { bankBags = true } } }, 40)
Check(dev.bankBags == nil and dev.profiles.a.bankBags == nil, "a save the dropped step wrote off takes the default again")
Check(dev.profiles.b.bankBags == true and dev.dbVersion == 41, "a profile's own on stays; dbVersion 41")
local defaults = Read("Core/Defaults.lua")
Check(defaults:find("bankBags = true,", 1, true) ~= nil, "every install opens bank bags as bags")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("bank_bags_test: all checks passed")
