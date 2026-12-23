-- Offline test under Lua 5.4 for UI/PadMenu.lua: under the gamepad interface a drop down of ours never opens the game's
-- menu (opened in our name it taints the pad's key stack, and SetPreferredGamepadInteractTarget is refused); the same
-- picks open in our own list, picked, grayed, scrolled and shut as the game's menu does. With mouse and keyboard the
-- game's menu opens as ever. Loads the real UI/Menus.lua, UI/PadNav.lua and UI/PadMenu.lua and presses the button as the
-- game's OnMouseDown does.
-- Run from the addon root: lua tools/tests/pad_menu_test.lua (CI runs every tools/tests/*_test.lua).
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

------------------------------------------------------------------ the stub client

function InCombatLockdown() return false end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function PlaySound() end
SOUNDKIT = {}
local bindings = {}
function SetOverrideBindingClick(_, _, key, name) bindings[key] = name end
function ClearOverrideBindings() wipe(bindings) end
function GetBindingAction(key) return bindings[key] and ("CLICK " .. bindings[key] .. ":LeftButton") or "" end

local Frame = {}
Frame.__index = function(_, key) return Frame[key] or (key:match("^%u") and function() end) or nil end
local function New(kind, name, parent)
    local f = setmetatable({ kind = kind, name = name, parent = parent, kids = {}, scripts = {}, hooks = {}, shown = true,
        enabled = true, w = 100, h = 20 }, Frame)
    if parent then parent.kids[#parent.kids + 1] = f end
    if name then _G[name] = f end
    return f
end
function CreateFrame(kind, name, parent) return New(kind, name, parent) end
local function Run(self, script, ...)
    if self.scripts[script] then self.scripts[script](self, ...) end
    for _, fn in ipairs(self.hooks[script] or {}) do fn(self, ...) end
end
function Frame:SetScript(script, fn) self.scripts[script] = fn end
function Frame:GetScript(script) return self.scripts[script] end
function Frame:HookScript(script, fn)
    self.hooks[script] = self.hooks[script] or {}
    table.insert(self.hooks[script], fn)
end
function Frame:Show() if not self.shown then self.shown = true Run(self, "OnShow") end end
function Frame:Hide() if self.shown then self.shown = false Run(self, "OnHide") end end
function Frame:SetShown(on) if on then self:Show() else self:Hide() end end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown and (self.parent == nil or self.parent:IsVisible()) end
function Frame:GetName() return self.name end
function Frame:IsObjectType(kind) return self.kind == kind end
function Frame:IsProtected() return false end
function Frame:IsMouseEnabled() return true end
function Frame:IsMouseOver() return false end
function Frame:IsEnabled() return self.enabled end
function Frame:SetEnabled(on) self.enabled = on end
function Frame:SetSize(w, h) self.w, self.h = w, h end
function Frame:SetWidth(w) self.w = w end
function Frame:SetHeight(h) self.h = h end
function Frame:GetSize() return self.w, self.h end
function Frame:GetWidth() return self.w end
function Frame:GetFrameLevel() return 1 end
function Frame:GetStringWidth() return 7 * #(self.text or "") end
function Frame:SetText(text) self.text = text end
function Frame:SetFontObject(font) self.font = font end
function Frame:SetPoint(_, _, _, _, y) self.y = y or 0 end
function Frame:GetCenter() return 50, self.y or 0 end
function Frame:GetLeft() return 0 end
function Frame:GetTop() return self.y or 0 end
function Frame:CreateTexture() return New("Texture") end
function Frame:CreateFontString() return New("FontString") end
function Frame:Click() if self.enabled then Run(self, "OnClick", "LeftButton") end end

UIParent = New("Frame", "UIParent")
-- The game's own navigator, on a game window: ours yields to it but for the open list.
SmartNavigation = New("Frame", "SmartNavigation")

-- The game's menu descriptions, as Blizzard_Menu answers for them.
MenuResponse = { Open = 1, Refresh = 2, Close = 3, CloseAll = 4 }
MenuInputContext = { MouseButton = 1 }
MenuUtil = { GetElementText = function(pick) return pick.text end }
local function Element(text, isSelected, setSelected, data, radio)
    local e = { text = text }
    function e:IsRadio() return radio end
    function e:IsSelected() return isSelected(data) end
    function e:SetEnabled(on) self.on = on end
    function e:IsEnabled()
        if type(self.on) == "function" then return self.on(self) end
        return self.on ~= false
    end
    function e:SetOnEnter(fn) self.enter = fn end
    function e:HandleOnEnter(frame) if self.enter then self.enter(frame, self) end end
    function e:HandleOnLeave() end
    function e:Pick(context)
        assert(context, "no input context")
        if not self:IsEnabled() then return false end
        local answer = setSelected(data)
        return true, answer or (not radio and MenuResponse.Refresh or nil)
    end
    return e
end
local function Root()
    local root = { list = {} }
    function root:CreateRadio(text, isOn, set, data) return self:Insert(Element(text, isOn, set, data, true)) end
    function root:CreateCheckbox(text, isOn, set, data) return self:Insert(Element(text, isOn, set, data, false)) end
    function root:CreateDivider() return self:Insert({}) end
    function root:Insert(e) self.list[#self.list + 1] = e return e end
    function root:EnumerateElementDescriptions() return ipairs(self.list) end
    return root
end

-- The game's drop down button (Blizzard_Menu/DropdownButton.lua): a press toggles the menu through these methods.
local gameMenus = 0
local function Dropdown()
    local d = New("DropdownButton", nil, UIParent)
    function d:SetupMenu(fn) self.generator = fn self:GenerateMenu() end
    function d:GenerateMenu()
        if not self.generator then return end
        local root = Root()
        self.generator(self, root)
        self.description = root
        self.shownText = nil
        for _, e in ipairs(root.list) do
            if e.text and e:IsSelected() then self.shownText = self.shownText and self.shownText .. ", " .. e.text or e.text end
        end
    end
    function d:GetMenuDescription() return self.description end
    function d:OpenMenu() gameMenus = gameMenus + 1 self.menu = {} end
    function d:CloseMenu() self.menu = nil end
    function d:IsMenuOpen() return self.menu ~= nil end
    function d:Press() if self:IsMenuOpen() then self:CloseMenu() else self:OpenMenu() end end
    return d
end

------------------------------------------------------------------ the addon

local pad = true
local lists = {}
local ns = { EMPTY = {}, GamepadUI = function() return pad end, OnForever = function() return true end }
ns.IsSecret = function() return false end
ns.IsForbidden = function() return false end
ns.SafeCall = function(fn, ...) return pcall(fn, ...) end
ns.KeyProxy = function(name) return name end
ns.NewFrame = CreateFrame
ns.SetPointOnce = function(frame, ...) frame:SetPoint(...) end
ns.HookScriptOnce = function(frame, script, fn) frame:HookScript(script, fn) end
ns.SetTex = function() end
ns.RegisterEvents = function() end
ns.CloseOnEscape = function(frame) lists[#lists + 1] = frame end
ns.Sched = { NextFrame = function(_, fn) fn() end, Attach = function() end }
ns.EventFrame = function() end
ns.EachChild = function(frame, fn, a1) for _, child in ipairs(frame.kids) do fn(child, a1) end end
function ns.ClassicScrollBar(parent, _, onValue)
    local b = New("Slider", nil, parent)
    b.value, b.max = 0, 0
    function b:GetValue() return self.value end
    function b:SetValue(v)
        v = math.max(0, math.min(v, self.max))
        if v ~= self.value then self.value = v onValue(v) end
    end
    function b:SetRange(max) self.max = math.max(0, max) self:SetValue(self.value) end
    return b
end
for _, path in ipairs({ "UI/Menus.lua", "UI/PadNav.lua", "UI/PadMenu.lua" }) do
    assert(loadfile(ROOT .. "/" .. path))("ClassicUIForever", ns)
end

local function Rows()
    local out = {}
    local function Walk(f)
        for _, kid in ipairs(f.kids) do
            if kid.kind == "Button" and kid.label and kid.shown then out[#out + 1] = kid end
            Walk(kid)
        end
    end
    if lists[1] and lists[1].shown then Walk(lists[1]) end
    return out
end

------------------------------------------------------------------ the checks

-- The options window's objective tracker: one of four, one of them grayed, with a tooltip.
local picked, tipped = "stone", nil
local drop = Dropdown()
ns.SetupMenu(drop, function(_, root)
    for _, key in ipairs({ "stone", "watch", "game", "hidden" }) do
        local item = root:CreateRadio(key, function(k) return picked == k end, function(k) picked = k end, key)
        if key == "hidden" then item:SetEnabled(function() return false end) end
        item:SetOnEnter(function() tipped = key end)
    end
end)
Check(drop.shownText == "stone", "the box shows the pick in force")

drop:Press()
Check(gameMenus == 0, "gamepad interface: the game's menu is not opened")
Check(drop:IsMenuOpen(), "the drop down reads as open")
local rows = Rows()
Check(#rows == 4 and rows[2].label.text == "watch", "the same picks in the same order")
Check(rows[4].enabled == false and rows[4].label.font == "GameFontDisable", "a grayed pick is grayed")
Check(bindings.PADDDOWN ~= nil, "the d-pad moves in the list, over a game window that holds the pad")
Run(rows[2], "OnEnter")
Check(tipped == "watch", "a pick's own tooltip shows")
rows[2]:Click()
Check(picked == "watch" and drop.shownText == "watch", "a pick is set and the box shows it")
Check(not drop:IsMenuOpen() and #Rows() == 0, "a radio shuts the list")
Check(next(bindings) == nil, "the pad keys go back to the game as the list shuts")

drop:Press()
drop:Press()
Check(not drop:IsMenuOpen(), "a second press shuts it")

-- Boxes: a tick keeps the list open.
local on = { a = true }
local boxes = Dropdown()
ns.SetupMenu(boxes, function(_, root)
    root:CreateCheckbox("a", function(k) return on[k] == true end, function(k) on[k] = not on[k] end, "a")
    root:CreateDivider()
    root:CreateCheckbox("b", function(k) return on[k] == true end, function(k) on[k] = not on[k] end, "b")
end)
boxes:Press()
rows = Rows()
Check(#rows == 2, "a divider is no pick")
rows[2]:Click()
Check(on.b == true and boxes:IsMenuOpen(), "a box ticks and the list stays")
Check(Rows()[2].tick.shown and boxes.shownText == "a, b", "its tick and the box's text follow")
drop:Press()
Check(drop:IsMenuOpen() and not boxes:IsMenuOpen(), "another drop down takes the list")
drop:Hide()
Check(#Rows() == 0, "the list goes with its drop down")
drop:Show()

-- A zone list longer than the rows in sight.
local zone = 30
local zones = Dropdown()
ns.SetupMenu(zones, function(_, root)
    for i = 1, 40 do root:CreateRadio("zone " .. i, function(k) return zone == k end, function(k) zone = k end, i) end
end)
zones:Press()
rows = Rows()
Check(#rows == 16 and rows[16].label.text == "zone 30", "a long list opens at the pick in force")
Run(lists[1], "OnMouseWheel", -1)
Check(rows[16].label.text == "zone 31", "the wheel scrolls it")
ClassicUIForeverPaddown:Click()
Check(rows[16].label.text == "zone 32", "the d-pad scrolls it past the last row")
ClassicUIForeverPadClose:Click()
Check(not zones:IsMenuOpen(), "B shuts it")
Check(gameMenus == 0, "no menu of the game's was opened in all of it")

-- Mouse and keyboard: the game's own menu.
pad = false
drop:Press()
Check(gameMenus == 1 and drop:IsMenuOpen() and #Rows() == 0, "mouse and keyboard: the game's menu opens as before")
drop:Press()
Check(not drop:IsMenuOpen(), "and shuts as before")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("pad_menu_test: ok")
