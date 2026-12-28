-- Offline test under Lua 5.4 for the cooldown manager's 1.x look (Modules/ClassicUIForever_UnitFrames/CooldownManager.lua):
-- icons square in the slot border, tracked bars as cast bars, each item dressed as the client's viewer hands it out and
-- nothing of ours written on the client's frames. The real file is loaded; the viewers act as CooldownViewer.lua's do.
-- Run from the addon root: lua tools/tests/cooldown_manager_test.lua (CI runs every tools/tests/*_test.lua).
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
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.01 end

-- A frame or region of the client: what is set on it is kept under names of the test's own (w_ fields).
local Widget = {}
Widget.__index = Widget
local function New(kind, name)
    return setmetatable({ w_kind = kind, w_name = name, w_shown = true, w_alpha = 1, w_w = 0, w_h = 0, w_points = {},
        w_regions = {}, w_masks = {} }, Widget)
end
function Widget:IsObjectType(kind) return self.w_kind == kind end
function Widget:GetName() return self.w_name end
function Widget:GetRegions() return table.unpack(self.w_regions) end
function Widget:GetAtlas() return self.w_atlas end
function Widget:SetAtlas(atlas) self.w_atlas, self.w_file, self.w_color = atlas, nil, nil end
function Widget:SetTexture(file) self.w_file, self.w_atlas = file, nil return true end
function Widget:SetColorTexture(r, g, b, a) self.w_color, self.w_atlas, self.w_file = { r, g, b, a }, nil, nil end
function Widget:SetTexCoord() end
function Widget:SetBlendMode(mode) self.w_blend = mode end
function Widget:SetDrawLayer() end
function Widget:ClearAllPoints() self.w_points = {} end
function Widget:SetAllPoints(rel) self.w_points = { { "ALL", rel } } end
-- As the client: a point set again replaces the one of that name.
function Widget:SetPoint(point, rel, relPoint, x, y)
    for i, p in ipairs(self.w_points) do
        if p[1] == point then self.w_points[i] = { point, rel, relPoint, x, y } return end
    end
    self.w_points[#self.w_points + 1] = { point, rel, relPoint, x, y }
end
function Widget:GetNumPoints() return #self.w_points end
function Widget:GetPoint(i) return table.unpack(self.w_points[i or 1] or {}) end
function Widget:SetSize(w, h) self.w_w, self.w_h = w, h end
function Widget:GetSize() return self.w_w, self.w_h end
function Widget:SetWidth(w) self.w_w = w end
function Widget:SetHeight(h) self.w_h = h end
function Widget:GetHeight() return self.w_h end
function Widget:Show() self.w_shown = true end
function Widget:Hide() self.w_shown = false end
function Widget:SetShown(on) self.w_shown = on and true or false end
function Widget:IsShown() return self.w_shown end
function Widget:SetAlpha(a) self.w_alpha = a end
function Widget:GetAlpha() return self.w_alpha end
function Widget:SetFontObject(font) self.w_font = font end
function Widget:GetNumMaskTextures() return #self.w_masks end
function Widget:GetMaskTexture(i) return self.w_masks[i] end
function Widget:AddMaskTexture(mask) self.w_masks[#self.w_masks + 1] = mask end
function Widget:RemoveMaskTexture(mask)
    for i, m in ipairs(self.w_masks) do
        if m == mask then table.remove(self.w_masks, i) return end
    end
end
function Widget:SetSwipeTexture(file) self.w_swipe = file end
function Widget:SetStatusBarTexture(file) self.w_fill.w_file = file end
function Widget:GetStatusBarTexture() return self.w_fill end
function Widget:SetStatusBarColor(r, g, b) self.w_barColor = { r, g, b } end
function Widget:CreateTexture()
    local tex = New("Texture")
    self.w_made = (self.w_made or 0) + 1
    return tex
end
local function Point(region, name)
    for _, p in ipairs(region.w_points) do
        if p[1] == name then return p end
    end
end

-- The client's item templates (CooldownViewer.xml): an icon under a round mask and a rounded overlay, a cooldown; the
-- bar item an icon frame, then a 19 tall status bar 2 past it with ground, pip, name and duration.
local function Icon(owner)
    local icon, overlay = New("Texture"), New("Texture")
    icon.w_masks[1] = New("MaskTexture")
    overlay.w_atlas = "UI-HUD-CoolDownManager-IconOverlay"
    owner.w_regions = { icon, overlay }
    owner.Icon = icon
    return icon, overlay
end
Enum = { CooldownViewerBarContent = { IconAndName = 0, IconOnly = 1, NameOnly = 2 } }
local function IconItem()
    local item = New("Frame")
    local icon = Icon(item)
    -- All three fill the item's box as the icon does (setAllPoints, the flash a point over it).
    icon:SetAllPoints(item)
    item.Cooldown, item.OutOfRange, item.CooldownFlash = New("Cooldown"), New("Texture"), New("Frame")
    item.Cooldown:SetAllPoints(item)
    item.OutOfRange:SetAllPoints(item)
    item.CooldownFlash:SetPoint("TOPLEFT", item, "TOPLEFT", 0, 1)
    item.CooldownFlash:SetPoint("BOTTOMRIGHT", item, "BOTTOMRIGHT", 0, 1)
    return item
end
local function BarItem()
    local item, iconFrame, bar = New("Frame"), New("Frame"), New("StatusBar")
    Icon(iconFrame)
    item.Icon, item.Bar = iconFrame, bar
    bar.w_h = 19
    bar.w_fill = New("Texture")
    bar.w_fill.w_atlas = "UI-HUD-CoolDownManager-Bar"
    bar.BarBG, bar.Pip, bar.Name, bar.Duration = New("Texture"), New("Texture"), New("FontString"), New("FontString")
    bar.BarBG.w_atlas, bar.Pip.w_atlas = "UI-HUD-CoolDownManager-Bar-BG", "UI-HUD-CoolDownManager-Bar-Pip"
    bar.Name.w_font, bar.Duration.w_font = "NumberFontNormal", "NumberFontNormal"
    bar:SetPoint("LEFT", iconFrame, "RIGHT", 2, 0)
    bar:SetPoint("RIGHT", item, "RIGHT", 0, 0)
    -- CooldownViewerBuffBarItemMixin:SetBarContent and SetBarWidth.
    function item:SetBarContent(content)
        if content == Enum.CooldownViewerBarContent.NameOnly then
            self.Icon:Hide()
            self.Bar:SetPoint("LEFT", self.Icon, "LEFT", 0, 0)
        else
            self.Icon:Show()
            self.Bar:SetPoint("LEFT", self.Icon, "RIGHT", 2, 0)
        end
    end
    function item:SetBarWidth(width) self:SetWidth(width) end
    return item
end

-- A viewer as CooldownViewerMixin: a pool whose active items it hands out through OnAcquireItemFrame on every layout.
local function Viewer(name, make)
    local viewer = New("Frame", name)
    local pool = { active = {} }
    function pool:EnumerateActive() return pairs(self.active) end
    viewer.itemFramePool = pool
    function viewer:OnAcquireItemFrame(item)
        if self.barContent then
            item:SetBarContent(self.barContent)
            item:SetBarWidth(self.baseBarWidth * self.barWidthScale)
        end
    end
    function viewer:RefreshLayout(count)
        local old = {}
        for item in pairs(pool.active) do old[#old + 1] = item end
        pool.active = {}
        for i = 1, count do
            local item = old[i] or make()
            pool.active[item] = true
            self:OnAcquireItemFrame(item)
        end
    end
    function viewer:First() return (next(pool.active)) end
    _G[name] = viewer
    return viewer
end
local essential, utility, buffs = Viewer("EssentialCooldownViewer", IconItem), Viewer("UtilityCooldownViewer", IconItem),
    Viewer("BuffIconCooldownViewer", IconItem)
local bars = Viewer("BuffBarCooldownViewer", BarItem)
bars.barContent, bars.baseBarWidth, bars.barWidthScale = Enum.CooldownViewerBarContent.IconAndName, 220, 1
-- BuffBarCooldownViewerMixin:SetBarContent: every active item told, no new layout.
function bars:SetBarContent(content)
    self.barContent = content
    for item in self.itemFramePool:EnumerateActive() do item:SetBarContent(content) end
end

function hooksecurefunc(owner, name, fn)
    local old = owner[name]
    owner[name] = function(...)
        old(...)
        fn(...)
    end
end

local modules = {}
local ns = { EMPTY = {}, db = {} }
function ns.IsSecret() return false end
function ns.AnySecret() return false end
function ns.MissingPiece(name) Check(false, "the client has no " .. tostring(name)) end
function ns.RegisterModule(key, mod) modules[key] = mod end
-- Art/ThemeLayers.lua's: the mask on or off the piece (and its theme layers, none here).
function ns.WearMask(piece, mask, on)
    if on then piece:AddMaskTexture(mask) else piece:RemoveMaskTexture(mask) end
end
function ns.EachRegion(frame, fn, a1) for _, region in ipairs({ frame:GetRegions() }) do fn(region, a1) end end
-- UI/Dress.lua's part read here: the art key, then the spec's size and points.
local function DressTex(tex, key, spec, rel)
    tex.w_key, tex.w_blend = key, spec.blend or tex.w_blend
    if spec.w then tex.w_w = spec.w end
    if spec.h then tex.w_h = spec.h end
    if spec.point then
        tex:ClearAllPoints()
        tex:SetPoint(spec.point, rel, spec.point, spec.x or 0, spec.y or 0)
        if spec.point2 then tex:SetPoint(spec.point2, rel, spec.point2, spec.x2 or 0, spec.y2 or 0) end
    end
    return tex
end
function ns.Dress(tex, key, spec, rel) return DressTex(tex, key, spec, rel) end
function ns.DressNew(parent, key, spec, rel) return DressTex(parent:CreateTexture(), key, spec, rel or parent) end
assert(loadfile(ROOT .. "/Core/Setters.lua"))("ClassicUIForever", ns)
assert(loadfile(ROOT .. "/Core/Hooks.lua"))("ClassicUIForever", ns)
local file = loadfile(ROOT .. "/Modules/ClassicUIForever_UnitFrames/CooldownManager.lua")
Check(file ~= nil, "the cooldown manager's file loads")
if file then file("ClassicUIForever", ns) end
local mod = modules.cooldownManager
Check(mod ~= nil and type(mod.apply) == "function" and type(mod.restore) == "function", "it registers as cooldownManager")

-- Every key on a client frame before we touch it: nothing may be added (a field of ours taints the client's reads).
local function Keys(t)
    local keys = {}
    for k in pairs(t) do keys[k] = true end
    return keys
end
local function NoNewKeys(t, before, what)
    for k in pairs(t) do
        -- w_ fields are this test's own notes on its stand-in frames.
        if not before[k] and not tostring(k):find("^w_") then Check(false, what .. " gained the field " .. tostring(k)) end
    end
end

if mod then
    -- One essential item is up before the look is turned on; the rest arrive through the client's layout after.
    essential:RefreshLayout(1)
    local early = essential:First()
    local earlyKeys, viewerKeys = Keys(early), Keys(essential)
    mod.apply()
    local icon, overlay = early.w_regions[1], early.w_regions[2]
    Check(icon:GetNumMaskTextures() == 0, "an item already up: its icon is square (the round mask is off)")
    Check(overlay:GetAlpha() == 0, "its rounded overlay is faded")
    Check(early.Cooldown.w_swipe == "Interface\\Buttons\\WHITE8X8", "its sweep is square")
    Check(early.w_made == 1, "it wears one border of ours")
    -- The client's mask showed the icon in 116/128 of its 50 box: our square one stands in that room, so two
    -- neighbours' borders clear each other as the client's icons do.
    local room = 50 * 6 / 128
    local iconTL, iconBR = Point(icon, "TOPLEFT"), Point(icon, "BOTTOMRIGHT")
    Check(iconTL and iconTL[2] == early and Near(iconTL[4], room) and Near(iconTL[5], -room) and Near(iconBR[4], -room)
        and Near(iconBR[5], room), "the square icon stands 2.3 inside its 50 box, where the client's mask showed it")
    local function Follows(piece, onto) return piece.w_points[1][1] == "ALL" and piece.w_points[1][2] == onto end
    Check(Follows(early.Cooldown, icon) and Follows(early.OutOfRange, icon), "its sweep and its out of range shade follow it there")
    Check(Point(early.CooldownFlash, "TOPLEFT")[2] == icon and Point(early.CooldownFlash, "TOPLEFT")[5] == 1, "and its use flash")
    -- Two neighbours: boxes 51 apart, each border reaching 39/36 of a 45.3 icon: a gap between them.
    Check(50 * 116 / 128 * 39 / 36 < 51 - 1, "two neighbours' borders clear each other")
    NoNewKeys(early, earlyKeys, "the item")
    NoNewKeys(essential, viewerKeys, "the viewer")

    local function Ring(viewer, size, what)
        viewer:RefreshLayout(2)
        local item = viewer:First()
        local made = item.w_made
        Check(made == 1, what .. ": an item handed out by the client wears one border (" .. tostring(made) .. ")")
        Check(item.w_regions[1]:GetNumMaskTextures() == 0 and item.w_regions[2]:GetAlpha() == 0, what .. ": square, overlay faded")
        viewer:RefreshLayout(2)
        Check(item.w_made == 1, what .. ": handed out again, still one border")
        return size
    end
    Ring(essential, 50, "essential")
    Ring(utility, 30, "utility")
    Ring(buffs, 40, "tracked buffs")

    -- Tracked bars: the cast bar's shape and art, the bar clear of the icon, the border fitted to the bar's width.
    bars:RefreshLayout(1)
    local item = bars:First()
    local bar, iconFrame = item.Bar, item.Icon
    Check(bar:GetHeight() == 13, "a tracked bar is 13 tall, as the cast bar (" .. tostring(bar:GetHeight()) .. ")")
    Check(bar.w_fill.w_file == "Interface\\TargetingFrame\\UI-StatusBar", "its fill is the old status bar art")
    Check(bar.w_barColor and Near(bar.w_barColor[1], 1) and Near(bar.w_barColor[2], 0.7) and Near(bar.w_barColor[3], 0), "gold, as a cast")
    Check(bar.BarBG.w_color and bar.BarBG.w_color[4] == 0.5 and bar.BarBG.w_points[1][1] == "ALL", "a dark ground under the whole bar")
    local pip = Point(bar.Pip, "CENTER")
    Check(bar.Pip.w_key == "castSpark" and bar.Pip.w_blend == "ADD" and pip[2] == bar.w_fill and pip[3] == "RIGHT" and pip[5] == 2,
        "the old spark at the fill's end, 2 up as the cast bar's")
    Check(bar.Name.w_font == "GameFontHighlightSmall" and bar.Duration.w_font == "GameFontHighlightSmall", "name and time in the old font")
    -- The border's opening stands 3 over the bar's middle: the bar 3 under its icon's, so the frame is level with it.
    local left, right = Point(bar, "LEFT"), Point(bar, "RIGHT")
    Check(left[2] == iconFrame and left[3] == "RIGHT" and left[4] == 13 and left[5] == -3,
        "the bar starts 13 past its icon, 3 under its middle (" .. tostring(left[4]) .. ", " .. tostring(left[5]) .. ")")
    Check(right[2] == item and right[4] == -10 and right[5] == -3, "and ends 10 short of the item's right, the end piece inside it")
    local nameL, nameR, time = Point(bar.Name, "TOPLEFT"), Point(bar.Name, "BOTTOMRIGHT"), Point(bar.Duration, "RIGHT")
    Check(nameL[4] == 10 and nameL[5] == 3 and nameR[4] == -27 and nameR[5] == 3, "the name inside the opening, 3 up in it")
    Check(time[4] == -10 and time[5] == 3 and #bar.Duration.w_points == 1, "the time at the opening's right, 3 up")
    Check(iconFrame.w_made == 1 and iconFrame.w_regions[1]:GetNumMaskTextures() == 0, "its icon is square in the slot border")
    Check(bar.w_made == 3, "the bar wears one cast border, in three pieces (" .. tostring(bar.w_made) .. ")")
    NoNewKeys(bars, Keys(bars), "the bar viewer")

    -- Name alone (the client's setting): no icon, the bar from the item's left; the client tells each item, no layout.
    bars:SetBarContent(Enum.CooldownViewerBarContent.NameOnly)
    left = Point(bar, "LEFT")
    Check(left[3] == "LEFT" and left[4] == 10 and left[5] == -3, "name only: the bar from the item's left, its end piece inside it")
    bars:SetBarContent(Enum.CooldownViewerBarContent.IconOnly)
    left = Point(bar, "LEFT")
    Check(left[3] == "RIGHT" and left[4] == 13 and left[5] == -3, "the icon back: 13 past it again, after the client's own 2")
    bars:RefreshLayout(1)
    Check(bar.w_made == 3 and iconFrame.w_made == 1, "handed out again: no second border")

    -- Turned off: what is on screen goes back to the client's look, and the reload is asked for.
    mod.restore()
    Check(ns.needsReload == true, "turned off: the reload is owed")
    Check(icon:GetNumMaskTextures() == 1 and overlay:GetAlpha() == 1, "turned off: the icon is round again under its overlay")
    Check(early.Cooldown.w_swipe == "Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe", "the client's sweep is back")
    Check(icon.w_points[1][1] == "ALL" and icon.w_points[1][2] == early and early.Cooldown.w_points[1][2] == early
        and early.OutOfRange.w_points[1][2] == early and Point(early.CooldownFlash, "TOPLEFT")[2] == early,
        "the icon fills its box again, its sweep, shade and flash with it")
    Check(bar:GetHeight() == 19 and bar.w_fill.w_file == "UI-HUD-CoolDownManager-Bar", "the bar is the client's again")
    Check(Point(bar, "LEFT")[4] == 2 and Point(bar, "LEFT")[5] == 0 and Point(bar, "RIGHT")[4] == 0, "2 past its icon and level, as the client lays it")
    Check(bar.Name.w_font == "NumberFontNormal" and Point(bar.Name, "TOPLEFT")[4] == 5 and Point(bar.Name, "TOPLEFT")[5] == 0
        and Point(bar.Duration, "RIGHT")[4] == -8, "the client's font and its words' places are back")
    local fresh
    essential:RefreshLayout(3)
    for other in essential.itemFramePool:EnumerateActive() do
        if not other.w_made then fresh = other end
    end
    Check(fresh ~= nil and fresh.w_regions[1]:GetNumMaskTextures() == 1, "an item handed out while off is left the client's")

    -- On again: dressed again, the borders made before used again.
    mod.apply()
    Check(icon:GetNumMaskTextures() == 0 and early.w_made == 1, "on again: square, the same one border")
    Check(bar:GetHeight() == 13 and bar.w_made == 3, "on again: the bar a cast bar, the same three pieces")
end

-- The borders' fit, from the file's own numbers: a ring 14/36 of the icon out and 1/36 down; the cast border's end
-- pieces at their own size on a bar of any width (30.5 past each end, 28 over the top), only the rails between stretched.
if mod then
    local madeFor = {}
    local realNew = ns.DressNew
    function ns.DressNew(parent, key, spec, rel)
        local tex = realNew(parent, key, spec, rel)
        madeFor[parent] = madeFor[parent] or {}
        table.insert(madeFor[parent], { tex = tex, spec = spec })
        return tex
    end
    -- The file took ns.DressNew at load: a fresh load for these last checks.
    modules.cooldownManager = nil
    assert(loadfile(ROOT .. "/Modules/ClassicUIForever_UnitFrames/CooldownManager.lua"))("ClassicUIForever", ns)
    local again = modules.cooldownManager
    local wide = Viewer("BuffBarCooldownViewer", BarItem)
    wide.barContent, wide.baseBarWidth, wide.barWidthScale = Enum.CooldownViewerBarContent.IconAndName, 220, 2
    local big = Viewer("EssentialCooldownViewer", IconItem)
    Viewer("UtilityCooldownViewer", IconItem)
    Viewer("BuffIconCooldownViewer", IconItem)
    again.apply()
    big:RefreshLayout(1)
    local ring = madeFor[big:First()][1].tex
    local tl, br = Point(ring, "TOPLEFT"), Point(ring, "BOTTOMRIGHT")
    local seen = 50 * 116 / 128
    Check(ring.w_key == "slotNormal" and Near(tl[4], -seen * 14 / 36) and Near(tl[5], seen * 14 / 36 - seen / 36),
        "a 50 box's ring: round the 45.3 icon, 17.6 out and 1.3 down")
    Check(Near(br[4], seen * 14 / 36) and Near(br[5], -seen * 14 / 36 - seen / 36), "its lower right the same way")
    wide:RefreshLayout(1)
    local wideBar = wide:First().Bar
    local pieces = madeFor[wideBar]
    Check(#pieces == 3, "a bar twice as wide: three pieces still")
    local leftEnd, rightEnd, rails = pieces[1], pieces[2], pieces[3]
    Check(leftEnd.tex.w_key == "castBorder" and leftEnd.tex.w_w == 64 and leftEnd.tex.w_h == 64 and leftEnd.spec.coords[2] == 0.25,
        "the left end piece: the art's first quarter at its own 64")
    Check(Near(Point(leftEnd.tex, "TOPLEFT")[4], -30.5) and Point(leftEnd.tex, "TOPLEFT")[5] == 28, "30.5 past the bar's left, 28 over its top")
    Check(rightEnd.tex.w_w == 64 and rightEnd.spec.coords[1] == 0.75 and Near(Point(rightEnd.tex, "TOPRIGHT")[4], 30.5)
        and Point(rightEnd.tex, "TOPRIGHT")[5] == 28, "the right end piece the same way at the bar's right")
    local railL, railR = Point(rails.tex, "TOPLEFT"), Point(rails.tex, "TOPRIGHT")
    Check(rails.spec.coords[1] == 0.25 and rails.spec.coords[2] == 0.75 and rails.tex.w_h == 64 and railL[2] == leftEnd.tex
        and railL[3] == "TOPRIGHT" and railR[2] == rightEnd.tex and railR[3] == "TOPLEFT", "the rails between the two ends, stretched to them")
end

if failed > 0 then
    print("cooldown manager: " .. failed .. " failures")
    os.exit(1)
end
print("cooldown manager: ok")
