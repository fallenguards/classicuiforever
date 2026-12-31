-- Offline test under Lua 5.4 for the battleground ready box as Era's popup (Modules/ClassicUIForever_Windows/
-- BattlegroundReady.lua). A player: "The 'Your battleground is ready!' popup doesn't look consistent with the rest of
-- the classic UI. It seems to still be styled with the default UI theme (e.g. the borders)." The author, after a
-- first dress kept the game's layout in the old box: "isnt the era look like this" (Era's CONFIRM_BATTLEFIELD_ENTRY
-- popup: one line naming the battleground, Enter Battle and Hide side by side, the old dialog box).
-- Loads the real Core/Util.lua, Core/Gamepad.lua, Core/Scheduler.lua, Core/Setters.lua, Core/Hooks.lua, the Art
-- files, UI/Dress.lua, UI/Dialogs.lua, UI/Controls.lua, UI/EditModeLook.lua and the file itself over a stub client;
-- the box is built as the client's XML has it and shown by the game's own PVPReadyDialog_Display, as in game.
-- Run from the addon root: lua tools/tests/pvp_ready_dialog_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

unpack = table.unpack

------------------------------------------------------------------ the stub client

function issecretvalue() return false end
function GetTime() return 100 end
C_Timer = { After = function() end }
function geterrorhandler() return function(msg) error(msg, 0) end end
function InCombatLockdown() return false end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
BackdropTemplateMixin = {}
-- The engine's secure hook on a global function: ours runs after it.
function hooksecurefunc(name, fn)
    local real = _G[name]
    _G[name] = function(...)
        real(...)
        fn(...)
    end
end
-- Forever's words under Era's name (seen in game): the name green, on a line of its own.
CONFIRM_BATTLEFIELD_ENTRY = "You are now eligible to enter the battle:\n\n|cff20ff20%s|r"
BATTLEGROUND_IS_READY = "Your Battleground is ready!"
ENTER_BATTLE, ENTER_LFG, HIDE = "Enter Battle", "Enter", "Hide"
StaticPopupDialogs = {}

local Region = {}
local RegionMT = { __index = Region }

local function NewRegion(kind, parent, layer, sublevel)
    local r = setmetatable({
        _kind = kind, _parent = parent, _alpha = 1, _points = {}, _shown = true,
        _level = parent and (parent._level or 0) + 1 or 1, _regions = {}, _children = {}, _scripts = {},
        _layer = layer, _sub = sublevel, _mouse = true, _states = {},
    }, RegionMT)
    if parent then
        local list = (kind == "Texture" or kind == "FontString") and parent._regions or parent._children
        list[#list + 1] = r
    end
    return r
end

function Region:IsObjectType(t)
    if t == "Frame" then return self._kind ~= "Texture" and self._kind ~= "FontString" end
    return self._kind == t
end
function Region:GetObjectType() return self._kind end
function Region:IsForbidden() return false end
function Region:GetParent() return self._parent end
function Region:SetTexture(path)
    self._tex, self._atlas = path, nil
    return true
end
function Region:GetTexture() return self._tex end
function Region:SetAtlas(atlas) self._atlas, self._tex = atlas, nil end
function Region:GetAtlas() return self._atlas end
function Region:SetTexCoord(...) self._coords = { ... } end
function Region:GetTexCoord() local c = self._coords or { 0, 1, 0, 1 } return c[1], c[2], c[3], c[4] end
function Region:SetSize(w, h) self._w, self._h = w, h end
function Region:SetWidth(w) self._w = w end
function Region:SetHeight(h) self._h = h end
function Region:GetWidth() return self._w or 0 end
function Region:GetHeight() return self._h or 0 end
function Region:GetSize() return self._w or 0, self._h or 0 end
function Region:ClearAllPoints() self._points = {} end
function Region:SetPoint(point, rel, relPoint, x, y) self._points[#self._points + 1] = { point, rel, relPoint, x, y } end
function Region:SetAllPoints(rel) self._points = { { "ALL", rel } } end
function Region:GetNumPoints() return #self._points end
function Region:GetPoint(i) local p = self._points[i] if p then return p[1], p[2], p[3], p[4], p[5] end end
function Region:SetDrawLayer(layer, sub) self._layer, self._sub = layer, sub end
function Region:GetDrawLayer() return self._layer, self._sub end
function Region:SetBlendMode(mode) self._blend = mode end
function Region:GetBlendMode() return self._blend or "BLEND" end
function Region:SetVertexColor(...) self._vertex = { ... } end
function Region:GetVertexColor() local v = self._vertex or { 1, 1, 1, 1 } return v[1], v[2], v[3], v[4] end
function Region:SetDesaturated(on) self._desat = on end
function Region:IsDesaturated() return self._desat == true end
function Region:SetAlpha(a) self._alpha = a end
function Region:GetAlpha() return self._alpha end
function Region:Show() self._shown = true end
function Region:Hide() self._shown = false end
function Region:IsShown() return self._shown end
function Region:IsVisible() return self._shown end
function Region:SetShown(on) self._shown = on and true or false end
function Region:SetHorizTile() end
function Region:SetVertTile() end
function Region:GetHorizTile() return false end
function Region:GetVertTile() return false end
function Region:SetText(t) self._text = t end
function Region:GetText() return self._text end
function Region:GetStringWidth() return #(self._text or "") * 6 end
function Region:SetFontObject(f) self._font = f end
-- Wrapped at 290 as the game wraps: 6 per letter, 12 a line.
function Region:GetStringHeight()
    local w = self._w and self._w > 0 and self._w or 1000
    local lines = 0
    for part in ((self._text or "") .. "\n"):gmatch("([^\n]*)\n") do lines = lines + math.max(1, math.ceil(#part * 6 / w)) end
    return lines * 12
end
function Region:SetNormalFontObject(f) self._normalFont = f end
function Region:SetHighlightFontObject(f) self._highlightFont = f end
function Region:SetDisabledFontObject(f) self._disabledFont = f end
function Region:CreateTexture(_, layer, _, sublevel) return NewRegion("Texture", self, layer, sublevel) end
function Region:CreateFontString(_, layer, font)
    local fs = NewRegion("FontString", self, layer)
    fs._font = font
    return fs
end
function Region:CreateMaskTexture() return NewRegion("MaskTexture", self) end
function Region:AddMaskTexture(mask) self._mask = mask end
function Region:RemoveMaskTexture() self._mask = nil end
function Region:GetRegions() return table.unpack(self._regions) end
function Region:GetChildren() return table.unpack(self._children) end
function Region:GetNumChildren() return #self._children end
function Region:EnableMouse(on) self._mouse = on end
function Region:IsMouseEnabled() return self._mouse end
function Region:SetFrameLevel(l) self._level = l end
function Region:GetFrameLevel() return self._level end
function Region:SetScript(name, fn) self._scripts[name] = fn end
function Region:GetScript(name) return self._scripts[name] end
function Region:HookScript() end
function Region:SetHitRectInsets() end
function Region:RegisterEvent() end
function Region:UnregisterEvent() end
function Region:UnregisterAllEvents() end
function Region:RegisterUnitEvent() end
function Region:IsEnabled() return true end
function Region:GetName() return self._name end
function Region:SetColorTexture(...) self._color = { ... } end

-- Button state textures, made on first set as the client does.
for _, state in ipairs({ "Normal", "Pushed", "Disabled", "Highlight", "Checked", "DisabledChecked" }) do
    Region["Set" .. state .. "Texture"] = function(self, path)
        local tex = self._states[state]
        if not tex then
            tex = NewRegion("Texture", self)
            self._states[state] = tex
        end
        if path ~= nil then tex:SetTexture(path) end
        return true
    end
    Region["Get" .. state .. "Texture"] = function(self) return self._states[state] end
    Region["Set" .. state .. "Atlas"] = function(self, atlas)
        Region["Set" .. state .. "Texture"](self, nil)
        self._states[state]:SetAtlas(atlas)
    end
end
function Region:GetFontString() return nil end

local Backdrop = {}
function Backdrop:SetBackdrop(info) self.backdropInfo = info end
function Backdrop:SetBackdropColor(...) self._bg = { ... } end
function Backdrop:GetBackdropColor() local c = self._bg or { 1, 1, 1, 1 } return c[1], c[2], c[3], c[4] end
function Backdrop:SetBackdropBorderColor(...) self._edgeColor = { ... } end
function Backdrop:GetBackdropBorderColor() local c = self._edgeColor or { 1, 1, 1, 1 } return c[1], c[2], c[3], c[4] end

function CreateFrame(kind, _, parent, template)
    local frame = NewRegion(kind or "Frame", parent)
    frame._template = template
    if type(template) == "string" and template:find("BackdropTemplate", 1, true) then
        for k, v in pairs(Backdrop) do frame[k] = v end
    end
    return frame
end

UIParent = CreateFrame("Frame")

---------------------------------------------------------------- the game's box (PVPHelper.xml)

local NINE = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge",
    "LeftEdge", "RightEdge" }

-- UIPanelButtonTemplate: three slices of the client's red art, its click the game's own.
local function PanelButton(parent, text, onClick)
    local button = CreateFrame("Button", nil, parent)
    for _, key in ipairs({ "Left", "Middle", "Right" }) do
        button[key] = button:CreateTexture(nil, "BACKGROUND")
        button[key]:SetAtlas("128-RedButton-" .. key)
    end
    button:SetSize(115, 22)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local clicks = {}
local box = CreateFrame("Frame", nil, UIParent)
box._name = "PVPReadyDialog"
box:SetSize(306, 210)
box:Hide()
box.Border = CreateFrame("Frame", nil, box)
for _, key in ipairs(NINE) do
    box.Border[key] = box.Border:CreateTexture(nil, "BORDER")
    box.Border[key]:SetAtlas("UI-Frame-DiamondMetal-" .. key)
end
box.Border.Bg = box.Border:CreateTexture(nil, "BACKGROUND", nil, -5)
box.Border.Bg:SetColorTexture(0, 0, 0, 0.8)
box.background = box:CreateTexture(nil, "BACKGROUND", nil, 2)
box.label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
box.bottomArt = box:CreateTexture(nil, "OVERLAY")
box.bottomArt:SetAtlas("UI-LFG-DividerLine")
box.roleDescription = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightExtraSmall")
box.roleDescription:SetText("Your Role")
box.roleLabel = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
box.closeButton = CreateFrame("Button", nil, box)
box.closeButton:SetSize(20, 20)
box.closeButton:SetPoint("TOPRIGHT", box, "TOPRIGHT", -1, -1)
for _, state in ipairs({ { "Normal", "RedButton-MiniCondense" }, { "Pushed", "RedButton-MiniCondense-pressed" },
    { "Disabled", "RedButton-MiniCondense-disabled" }, { "Highlight", "RedButton-Highlight" } }) do
    box.closeButton["Set" .. state[1] .. "Atlas"](box.closeButton, state[2])
end
box.closeButton:SetScript("OnClick", function() clicks[#clicks + 1] = "hide" box:Hide() end)
box.enterButton = PanelButton(box, "Enter", function() clicks[#clicks + 1] = "enter" end)
box.leaveButton = PanelButton(box, "Leave Queue", function() clicks[#clicks + 1] = "leave" end)
box.leaveButton:SetPoint("BOTTOMLEFT", box, "BOTTOM", 7, 25)
box.roleIcon = CreateFrame("Frame", nil, box)
box.roleIcon.texture = box.roleIcon:CreateTexture(nil, "ARTWORK")
box.instanceInfo = CreateFrame("Frame", nil, box)
box.instanceInfo.underline = box.instanceInfo:CreateTexture(nil, "BACKGROUND")
box.instanceInfo.name = box.instanceInfo:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
PVPReadyDialog = box

-- PVPReadyDialog_Display as the client has it: its writes on the box, then the box shown.
function PVPReadyDialog_Display(self, index, displayName, isRated, queueType, gameType, role)
    self.activeIndex = index
    local height = 150
    if role then
        height = height + 20
        self.roleDescription:Show()
        self.roleLabel:Show()
        self.roleIcon:Show()
        self.roleLabel:SetText(role)
    else
        self.roleDescription:Hide()
        self.roleLabel:Hide()
        self.roleIcon:Hide()
    end
    self.leaveButton:Show()
    self.background:SetTexCoord(0, 1, 0, 1)
    self.background:SetTexture("Interface\\LFGFrame\\UI-PVP-BACKGROUND-Horde")
    self.label:SetText(BATTLEGROUND_IS_READY)
    if isRated then self.leaveButton:Hide() end
    self.enterButton:ClearAllPoints()
    if self.leaveButton:IsShown() then
        self.enterButton:SetPoint("BOTTOMRIGHT", self, "BOTTOM", -7, 25)
    else
        self.enterButton:SetPoint("BOTTOM", self, "BOTTOM", 0, 25)
    end
    self.instanceInfo:Show()
    height = height + 40
    self.instanceInfo.name:SetText(displayName)
    self:SetHeight(height)
    self:Show()
end

------------------------------------------------------------------ the addon

GetLocale = GetLocale or function() return "enUS" end
local ns = { db = { bronzeTheme = false }, PassReads = function(fn) return fn end }
local modules = {}
function ns.RegisterModule(key, mod) modules[#modules + 1] = { key = key, mod = mod } end
function ns.OnToggle() end
function ns.SafeCall(fn, ...) return fn(...) end
function ns.WhenCalm(_, fn) return fn() end
function ns.OwnTexture(frame, key, layer, sublevel)
    frame.fcui = frame.fcui or {}
    local tex = frame.fcui[key]
    if not tex then
        tex = frame:CreateTexture(nil, layer or "ARTWORK", nil, sublevel or 0)
        frame.fcui[key] = tex
    end
    return tex
end

local function Load(path)
    local chunk, err = loadfile(ROOT .. "/" .. path)
    if not chunk then error(err) end
    chunk("ClassicUIForever", ns)
end

Load("Core/Localization.lua")
Load("Locales/enUS.lua")
Load("Locales/enUS_Windows.lua")
Load("Core/Util.lua")
Load("Core/Gamepad.lua")
Load("Core/Scheduler.lua")
Load("Core/Setters.lua")
Load("Core/Hooks.lua")
Load("Art/ThemeArt.lua")
Load("Art/TextureData.lua")
Load("Art/ThemeParts.lua")
Load("Art/Textures.lua")
Load("Art/Bronze.lua")
Load("Art/ThemeFlat.lua")
Load("Art/ThemeLayers.lua")
Load("UI/Dress.lua")
Load("UI/Dialogs.lua")
Load("UI/Controls.lua")
Load("UI/EditModeLook.lua")
Load("Modules/ClassicUIForever_Windows/BattlegroundReady.lua")

local function Pass(which)
    for _, entry in ipairs(modules) do
        if entry.key == "gameMenu" then entry.mod[which]() end
    end
end

------------------------------------------------------------------ the harness

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

-- Our old dialog box: a backdrop of ours on the box's border, shown.
local function OldBox()
    for _, child in ipairs(box.Border._children) do
        local info = child.backdropInfo
        if info and info.edgeFile == ns.ART.DIALOG_BORDER and child._shown then return child end
    end
end
-- Our one line: a font string of ours on our frame over the box, in sight.
local GAME_FRAMES = {}
local function EraLine()
    if not next(GAME_FRAMES) then
        for _, key in ipairs({ "Border", "closeButton", "enterButton", "leaveButton", "roleIcon", "instanceInfo" }) do
            GAME_FRAMES[box[key]] = true
        end
    end
    for _, child in ipairs(box._children) do
        if child._kind == "Frame" and child._shown and not GAME_FRAMES[child] then
            for _, region in ipairs(child._regions) do
                if region._kind == "FontString" and region._shown and region._text then return region end
            end
        end
    end
end
local function Faded(keys, alpha)
    for _, key in ipairs(keys) do
        if box[key]:GetAlpha() ~= alpha then return false end
    end
    return true
end
local GAME_PARTS = { "background", "bottomArt", "label", "roleDescription", "roleLabel", "roleIcon", "instanceInfo" }
local PANEL_UP = ns.ART.PANEL_BUTTON .. "Up"

------------------------------------------------------------------ before: the game's own layout

PVPReadyDialog_Display(box, 1, "Warsong Gulch", false, "BATTLEGROUND", nil, "Damage")
Check(OldBox() == nil and box:GetWidth() == 306 and box:GetHeight() == 210 and box.leaveButton:IsShown(),
    "before: the game's box, its title, role line and Leave Queue (as the report)")

------------------------------------------------------------------ the classic look on

Pass("apply")
local line = EraLine()
Check(OldBox() ~= nil, "the box stands in the old dialog box")
Check(line and line:GetText() == "You are now eligible to enter Warsong Gulch, choose an action:",
    "Era's one line names the battleground: " .. tostring(line and line:GetText()))
Check(Faded(GAME_PARTS, 0), "the game's title, name, role line and icon, picture and divider are out of sight")
Check(not box.leaveButton:IsShown(), "no Leave Queue, as Era's popup (the queue's eye leaves the queue)")
local enter, hide = box.enterButton, box.closeButton
Check(enter:GetText() == "Enter Battle" and enter:GetWidth() == 128 and enter:GetHeight() == 21,
    "the game's Enter is Era's Enter Battle, 128 x 21")
Check(hide._text == "Hide" and hide:GetWidth() == 128 and hide:GetHeight() == 21, "the game's minus is Era's Hide, 128 x 21")
local ep, hp = enter._points[1], hide._points[1]
Check(ep and ep[1] == "TOPRIGHT" and ep[2] == line and ep[3] == "BOTTOM" and ep[4] == -6 and ep[5] == -8,
    "Enter Battle under the line, its right edge 6 left of the middle")
Check(hp and hp[1] == "LEFT" and hp[2] == enter and hp[3] == "RIGHT" and hp[4] == 13, "Hide 13 beside it")
Check(enter:GetNormalTexture():GetTexture() == PANEL_UP and hide:GetNormalTexture():GetTexture() == PANEL_UP,
    "both in the old red button art")
Check(box:GetWidth() == 320 and box:GetHeight() == 16 + line:GetStringHeight() + 8 + 21 + 16,
    "the box at Era's popup size: 320 wide, as high as its line and buttons need (" .. box:GetHeight() .. ")")

------------------------------------------------------------------ the game shows the box again

PVPReadyDialog_Display(box, 2, "Arathi Basin", false, "BATTLEGROUND", nil, "Healer")
line = EraLine()
Check(line and line:GetText():find("Arathi Basin", 1, true) ~= nil and box:GetWidth() == 320 and not box.leaveButton:IsShown()
    and enter._points[1][2] == line, "the game's next showing lays it its way: Era's again, the new battleground named")
Check(Faded(GAME_PARTS, 0) and OldBox() ~= nil, "still in the old box, the game's parts still out of sight")

------------------------------------------------------------------ its buttons stay the game's

enter:GetScript("OnClick")(enter)
hide:GetScript("OnClick")(hide)
Check(clicks[1] == "enter" and clicks[2] == "hide" and not box:IsShown(), "Enter Battle and Hide run the game's own clicks")

------------------------------------------------------------------ the classic look off

PVPReadyDialog_Display(box, 3, "Warsong Gulch", false, "BATTLEGROUND", nil, "Damage")
Pass("restore")
Check(OldBox() == nil and EraLine() == nil and Faded(GAME_PARTS, 1), "turned off: no old box, no line of ours, the game's parts back")
Check(box:GetWidth() == 306 and box:GetHeight() == 210 and box.leaveButton:IsShown(), "the game's size and Leave Queue back")
ep, hp = enter._points[1], hide._points[1]
Check(enter:GetText() == "Enter" and enter:GetWidth() == 115 and ep[1] == "BOTTOMRIGHT" and ep[4] == -7 and ep[5] == 25,
    "Enter back at its own size and place")
Check(hide:GetWidth() == 20 and hp[1] == "TOPRIGHT" and hide._text == ""
    and hide:GetNormalTexture():GetAtlas() == "RedButton-MiniCondense"
    and hide:GetPushedTexture():GetAtlas() == "RedButton-MiniCondense-pressed", "the minus back in the corner, the game's art")
Pass("apply")
Check(EraLine() ~= nil and box:GetWidth() == 320 and OldBox() ~= nil, "on again while it shows: Era's again")


------------------------------------------------------------------ translated and untranslated clients

for _, locale in ipairs({ "zhCN", "zhTW" }) do
    ns.LOCALE = locale
    Load("Locales/" .. locale .. "_Windows.lua")
    PVPReadyDialog_Display(box, 4, "阿拉希盆地", false, "BATTLEGROUND", nil, "Damage")
    line = EraLine()
    Check(line and line:GetText() == ns.L["WIN_BATTLEGROUND_READY"]:format("阿拉希盆地"), locale .. " ready line")
end

ns.LOCALE = "ruRU"
PVPReadyDialog_Display(box, 4, "Alterac Valley", false, "BATTLEGROUND", nil, "Damage")
line = EraLine()
Check(line and line:GetText() == "You are now eligible to enter the battle:\n\n|cff20ff20Alterac Valley|r", "the game's own sentence there")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("pvp_ready_dialog_test: ok")
