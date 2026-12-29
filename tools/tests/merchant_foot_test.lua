-- Offline test under Lua 5.4 for the vendor window's foot (Modules/ClassicUIForever_Windows/MerchantFoot.lua, called by
-- PanelAfters.lua's merchant dressing): the Sell Junk button as an Era slot, gone with Hide Sell Junk button, and the
-- buyback slot with nothing drawn over it (Hide buyback arrow, on by default), at Era's spot when no junk button stands
-- before it. The real files are loaded and the client's own fill and repair update are what move the buttons.
-- Run from the addon root: lua tools/tests/merchant_foot_test.lua (CI runs every tools/tests/*_test.lua).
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

-- A frame or region of the client: its points, size, shown flag and alpha kept as set.
local Widget = {}
Widget.__index = Widget
local function New(kind, layer)
    return setmetatable({ kind = kind, layer = layer, shown = true, alpha = 1, w = 0, h = 0, points = {}, regions = {} }, Widget)
end
function Widget:IsObjectType(kind) return self.kind == kind end
function Widget:GetDrawLayer() return self.layer end
function Widget:GetRegions() return table.unpack(self.regions) end
function Widget:ClearAllPoints() self.points = {} end
function Widget:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Widget:GetNumPoints() return #self.points end
function Widget:GetPoint(i) return table.unpack(self.points[i or 1] or {}) end
function Widget:SetSize(w, h) self.w, self.h = w, h end
function Widget:GetSize() return self.w, self.h end
function Widget:SetWidth(w) self.w = w end
function Widget:GetWidth() return self.w end
function Widget:SetHeight(h) self.h = h end
function Widget:Show() self.shown = true end
function Widget:Hide() self.shown = false end
function Widget:SetShown(on) self.shown = on and true or false end
function Widget:IsShown() return self.shown end
function Widget:SetAlpha(a) self.alpha = a end
function Widget:GetAlpha() return self.alpha end
function Widget:SetWordWrap(on) self.wrap = on end
function Widget:SetMaxLines(n) self.lines = n end
function Widget:SetTexture(file) self.file = file end
function Widget:SetTexCoord() end
function Widget:HookScript() end

-- The client's vendor window as its XML lays it: a 36 junk button with its socket 13 left and 14 up, the buyback slot 30
-- in from item10's left with the undo arrow's frame over its item button.
MerchantFrame = New("Frame")
MerchantFrame.selectedTab = 1
MerchantItem10 = New("Frame")
MerchantItem10:SetSize(153, 44)
local junk, socket, icon = New("Button"), New("Texture", "BACKGROUND"), New("Texture", "BORDER")
junk:SetSize(36, 36)
junk:SetPoint("BOTTOMRIGHT", MerchantFrame, "BOTTOMLEFT", 160, 33)
socket:SetPoint("TOPLEFT", junk, "TOPLEFT", -13, 14)
junk.Icon, junk.regions = icon, { socket, icon }
MerchantSellAllJunkButton = junk
MerchantBuyBackItem = New("Frame")
MerchantBuyBackItem:SetPoint("TOPLEFT", MerchantItem10, "BOTTOMLEFT", 30, -53)
MerchantBuyBackItemItemButton = New("Button")
MerchantBuyBackItemItemButton.UndoFrame = New("Frame")
MerchantBuyBackItem.ItemButton = MerchantBuyBackItemItemButton
MerchantBuyBackItemName = New("FontString")
MerchantBuyBackItemName:SetSize(70, 35)
MerchantBuyBackItemNameFrame = New("Texture", "BACKGROUND")
MerchantBuyBackItemSlotTexture = New("Texture", "BACKGROUND")
MerchantBuyBackItemName:SetPoint("LEFT", MerchantBuyBackItemSlotTexture, "RIGHT", -5, 2)
-- The price line: in the client's XML hidden, filled by its code at every wares fill and never shown.
MerchantBuyBackItemMoneyFrame = New("Frame")
MerchantBuyBackItemMoneyFrame:Hide()
local sold, soldPrice = 0, 1234
function GetNumBuybackItems() return sold end
function GetBuybackItemInfo(i) if i > 0 and i == sold then return "Linen Cloth", 132889, soldPrice end end
function MoneyFrame_SetMaxDisplayWidth(frame, width) frame.maxWidth = width end
function MoneyFrame_Update(name, price) _G[name].price = price end

-- The client's code for the two: a vendor that repairs nothing re-anchors junk, the wares fill shows it by the game's rule.
local junkAllowed = true
C_MerchantFrame = { IsSellAllJunkEnabled = function() return junkAllowed end }
function MerchantFrame_UpdateRepairButtons()
    MerchantSellAllJunkButton:SetPoint("BOTTOMRIGHT", MerchantFrame, "BOTTOMRIGHT", -148, 33)
end
function MerchantFrame_UpdateMerchantInfo()
    MerchantFrame_UpdateRepairButtons()
    if sold > 0 then MoneyFrame_Update("MerchantBuyBackItemMoneyFrame", soldPrice) end
    MerchantBuyBackItem:Show()
    MerchantSellAllJunkButton:SetShown(C_MerchantFrame.IsSellAllJunkEnabled())
end
function MerchantFrame_UpdateBuybackInfo()
    MerchantBuyBackItem:Hide()
    MerchantSellAllJunkButton:Hide()
end
function hooksecurefunc(name, fn)
    local old = _G[name]
    _G[name] = function(...)
        old(...)
        fn(...)
    end
end

local toggles, db = {}, {}
local ns, P = { db = db, EMPTY = {}, L = setmetatable({}, { __index = function(_, k) return k end }) }, { after = {} }
ns.panels = P
function ns.IsSecret() return false end
function ns.AnySecret() return false end
function ns.MissingPiece(name) Check(false, "the client has no " .. tostring(name)) end
function ns.OnToggle(fn) toggles[#toggles + 1] = fn end
function ns.EachRegion(frame, fn) for _, region in ipairs({ frame:GetRegions() }) do fn(region) end end
for _, stub in ipairs({ "FadeTextures", "EraTabRow", "ShowInsetBorder", "Dress", "EachChild", "SetTex" }) do
    ns[stub] = function() end
end
function ns.DressNew() return New("Texture") end
ns.Sched = setmetatable({}, { __index = function() return function() end end })
assert(loadfile(ROOT .. "/Core/Setters.lua"))("ClassicUIForever", ns)
assert(loadfile(ROOT .. "/Core/Hooks.lua"))("ClassicUIForever", ns)
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/PanelAfters.lua"))("ClassicUIForever", ns)
local foot = loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/MerchantFoot.lua")
if foot then foot("ClassicUIForever", ns) end

-- The setting ticked in the options window: saved, then every listener told its key.
local function Tick(key, on)
    db[key] = on
    for _, fn in ipairs(toggles) do fn(key) end
end

local function At(region, point, rel, relPoint, x, y)
    local p = region.points[1]
    return #region.points == 1 and p[1] == point and p[2] == rel and p[3] == relPoint and p[4] == x and p[5] == y
end

local after = P.after.MerchantFrame
Check(type(after) == "function", "the merchant dressing loads")
if type(after) == "function" then
    -- The window opens on its wares: the client fills it, then it is dressed.
    MerchantFrame_UpdateMerchantInfo()
    after(MerchantFrame)

    local w, h = junk:GetSize()
    Check(w == 37 and h == 37, "the junk button is an Era slot, 37 (" .. w .. " x " .. h .. ")")
    Check(At(junk, "BOTTOMLEFT", MerchantFrame, "BOTTOMLEFT", 176, 33), "the junk button stands past the divider")
    Check(At(socket, "TOPLEFT", junk, "TOPLEFT", -13, 13), "its socket is 13 out from its top left, as the wares' sockets")
    Check(MerchantBuyBackItemItemButton.UndoFrame:GetAlpha() == 0, "nothing is drawn over the buyback slot by default")
    Check(junk:IsShown(), "the junk button shows by default")
    Check(At(MerchantBuyBackItem, "TOPLEFT", MerchantItem10, "BOTTOMLEFT", 44, -53), "the buyback slot stands clear of the junk button")
    Check(MerchantBuyBackItemName:GetWidth() == 153 - 44 - 46 - 3, "the buyback name ends inside the column (" ..
        MerchantBuyBackItemName:GetWidth() .. ")")

    -- The client's repair update moves junk to its own spot; ours again right after.
    MerchantFrame_UpdateRepairButtons()
    Check(At(junk, "BOTTOMLEFT", MerchantFrame, "BOTTOMLEFT", 176, 33), "after the client's repair update the junk button is back")

    -- Hide Sell Junk button, ticked with the window up.
    Tick("hideSellJunk", true)
    Check(not junk:IsShown(), "Hide Sell Junk button: the button is gone at once")
    Check(At(MerchantBuyBackItem, "TOPLEFT", MerchantItem10, "BOTTOMLEFT", 0, -53), "with it gone the buyback slot is at Era's spot")
    Check(MerchantBuyBackItemName:GetWidth() == 153 - 46 - 3, "and its name has the room (" .. MerchantBuyBackItemName:GetWidth() .. ")")
    MerchantFrame_UpdateMerchantInfo()
    Check(not junk:IsShown(), "the client's next fill shows it; it stays gone")
    Check(At(MerchantBuyBackItem, "TOPLEFT", MerchantItem10, "BOTTOMLEFT", 0, -53), "and the buyback slot keeps Era's spot")
    Check(MerchantBuyBackItemItemButton.UndoFrame:GetAlpha() == 0, "the buyback slot stays clear over a fill")

    -- Unticked: back at once, where the game allows it.
    Tick("hideSellJunk", false)
    Check(junk:IsShown(), "unticked on the wares tab: the button is back at once")
    Check(At(MerchantBuyBackItem, "TOPLEFT", MerchantItem10, "BOTTOMLEFT", 44, -53), "and the buyback slot is clear of it again")
    Tick("hideSellJunk", true)
    MerchantFrame.selectedTab = 2
    MerchantFrame_UpdateBuybackInfo()
    Tick("hideSellJunk", false)
    Check(not junk:IsShown(), "unticked on the buyback tab: the client keeps it hidden there")
    MerchantFrame.selectedTab = 1
    junkAllowed = false
    MerchantFrame_UpdateMerchantInfo()
    Tick("hideSellJunk", true)
    Tick("hideSellJunk", false)
    Check(not junk:IsShown(), "unticked where the game does not offer selling all junk: it stays hidden")
    -- Another setting ticked changes nothing here.
    junkAllowed = true
    MerchantFrame_UpdateMerchantInfo()
    Tick("panelMail", false)
    Check(junk:IsShown() and At(junk, "BOTTOMLEFT", MerchantFrame, "BOTTOMLEFT", 176, 33), "another setting's tick leaves the foot alone")
    -- Hide buyback arrow unticked with the window up: the game's arrow is back at once and stays over a fill.
    Tick("hideBuybackArrow", false)
    Check(MerchantBuyBackItemItemButton.UndoFrame:GetAlpha() == 1, "Hide buyback arrow unticked: the arrow is back at once")
    MerchantFrame_UpdateMerchantInfo()
    Check(MerchantBuyBackItemItemButton.UndoFrame:GetAlpha() == 1, "and it stays over the client's fill")
    Check(junk:IsShown(), "the arrow's setting leaves the junk button as it was")
    Tick("hideBuybackArrow", true)
    Check(MerchantBuyBackItemItemButton.UndoFrame:GetAlpha() == 0, "ticked again: gone at once")

    -- Era's price line. Nothing sold: no price, the name on Era's line. One item sold: its price shows under the name,
    -- no wider than the name's room, and goes again as the last sold item is bought back.
    local money, name = MerchantBuyBackItemMoneyFrame, MerchantBuyBackItemName
    Check(not money:IsShown(), "nothing sold: no price line")
    Check(At(name, "LEFT", MerchantBuyBackItemSlotTexture, "RIGHT", -5, 10), "the buyback name stands on Era's line, 10 up")
    sold = 1
    MerchantFrame_UpdateMerchantInfo()
    Check(money:IsShown(), "an item sold: its price shows under the name")
    Check(money.price == 1234, "the price is the sold item's (" .. tostring(money.price) .. ")")
    Check(money.maxWidth == name:GetWidth() + 4, "the price keeps to the name's room (" .. tostring(money.maxWidth) .. ")")
    Tick("hideSellJunk", true)
    Check(money.maxWidth == 153 - 46 - 3 + 4, "with the junk button gone the price has the wider room (" .. tostring(money.maxWidth) .. ")")
    Tick("hideSellJunk", false)
    sold = 0
    MerchantFrame_UpdateMerchantInfo()
    Check(not money:IsShown(), "bought back: the price line goes with the item")
end

if failed > 0 then
    print("merchant foot: " .. failed .. " failures")
    os.exit(1)
end
print("merchant foot: ok")
