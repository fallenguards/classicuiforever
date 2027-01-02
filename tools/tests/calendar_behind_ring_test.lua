-- Offline test under Lua 5.4 for the calendar hidden behind day and night (#288): the real MinimapCalendar.lua and
-- MinimapDiel.lua. Era's calendar art and its day/night art are one ring (50 x 50, the ring 3 to 44): drawn at the day/night
-- picture's size and scale, the swap under the mouse keeps the border and the size. It was drawn at the game's smaller
-- day/night frame, under the mouse's blue glow.
-- Run from the addon root (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end
local function Near(a, b) return a and b and math.abs(a - b) < 0.01 end

-- A frame or region: scale, size and parent as the client keeps them.
local function Region(parent, w, h)
    local r = { parent = parent, scale = 1, w = w or 0, h = h or 0, alpha = 1, shown = true, scripts = {} }
    function r:SetParent(p) self.parent = p end
    function r:GetParent() return self.parent end
    function r:SetScale(s) self.scale = s end
    function r:GetScale() return self.scale end
    function r:GetEffectiveScale() return self.scale * (self.parent and self.parent:GetEffectiveScale() or 1) end
    function r:SetSize(w, h) self.w, self.h = w, h end
    function r:GetSize() return self.w, self.h end
    function r:GetWidth() return self.w end
    function r:SetHitRectInsets(l, rt, t, b) self.insets = { l, rt, t, b } end
    function r:SetAlpha(a) self.alpha = a end
    function r:GetAlpha() return self.alpha end
    function r:Show() self.shown = true end
    function r:Hide() self.shown = false end
    function r:SetShown(on) self.shown = on end
    function r:IsShown() return self.shown end
    function r:HookScript(name, fn) self.scripts[name] = fn end
    function r:CreateTexture() return Region(self) end
    function r:SetAllPoints() end
    function r:SetFrameLevel() end
    return r
end

local root = Region(nil)
local scaled = Region(root)
local dielHome = Region(scaled, 50, 50)
dielHome.scale = 0.8                       -- the day/night piece sized down in edit mode
local diel = Region(dielHome, 31, 31)      -- the game's own day/night frame
local tod = Region(dielHome, 50, 50)       -- Era's picture on its home
local button = Region(root, 40, 40)
local glow, normal, pushed = Region(button), Region(button), Region(button)
function button:GetHighlightTexture() return glow end
function button:GetNormalTexture() return normal end
function button:GetPushedTexture() return pushed end

local fadeTo, parts, discSize = {}, {}, nil
local MM = { scaled = scaled, tod = tod, ShowState = function() return "show" end, HeaderOffsets = function() return 0, 0 end,
    ToggleShown = function() return false end }
local ns = {
    MM = MM, db = { calendarBehind = true },
    OnToggle = function() end,
    Once = function(f, key) if f[key] then return false end f[key] = true return true end,
    FadeTo = function(obj, alpha) fadeTo[obj] = alpha obj.alpha = alpha end,
    SetAlphaIf = function(obj, alpha) obj.alpha = alpha end,
    SetLevelIf = function() end, SetPointOnce = function(f, point, to, toPoint, x, y) f.point = { point, to, toPoint, x, y } end,
    MinimapShow = function() end, RingPoint = function() end,
    MinimapDiscMask = function() return { SetSize = function(_, w) discSize = w end } end,
    MinimapButtonDisc = function(tex, _, part) parts[tex] = part end,
    EventFrame = function() return {} end,
}
local world = setmetatable({ GameTimeFrame = button, MinimapCluster = { DielFrame = diel },
    CreateFrame = function(_, _, parent) return Region(parent) end }, { __index = _G })
rawset(world, "_G", world)
for _, file in ipairs({ "MinimapDiel.lua", "MinimapCalendar.lua" }) do
    assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Minimap/" .. file, "t", world))("ClassicUIForever", ns)
end
local cluster = { DielFrame = diel }

-- Behind day and night, the calendar's home sized up in edit mode: neither size has a say in the art.
MM.PlaceCalendar(cluster, Region(scaled), 5)
local box = button.parent
box.scale = 1.25
MM.PlaceCalendar(cluster, Region(scaled), 5)
MM.CutCalendarRing(button)
local seen, todSeen = button.w * button:GetEffectiveScale(), tod.w * tod:GetEffectiveScale()
Check(Near(seen, todSeen), "behind: the calendar is drawn as large as the day/night picture (" .. seen .. " and " .. todSeen .. ")")
Check(button.point and button.point[1] == "CENTER" and button.point[2] == box and button.point[4] == 0, "on its middle")
Check(box.point and box.point[2] == diel, "its home on the day/night")
local target = (button.w - button.insets[1] - button.insets[2]) * button:GetEffectiveScale()
Check(Near(target, box.w * box:GetEffectiveScale()), "the mouse's target stays the game's day/night frame (" .. target .. ")")
Check(glow.alpha == 0, "no blue glow over the ring while it shows under the mouse")
Check(parts[normal] == "hideBorderDayNight" and parts[glow] == "hideBorderDayNight", "its ring follows the day/night's border choice")
Check(Near(discSize, 27), "cut to the day/night's own disc when that border is hidden (" .. tostring(discSize) .. ")")
Check(button.alpha == 0, "unseen until the mouse is on it")

-- The mouse on it and off again.
button.scripts.OnEnter(button)
Check(fadeTo[button] == 1 and fadeTo[tod] == 0, "the mouse on it: the calendar in, the day/night out")
button.scripts.OnLeave(button)
Check(fadeTo[button] == 0 and fadeTo[tod] == 1, "the mouse off: the day/night back")

-- The ring spot is as it was: its own size, its own border choice, its glow.
ns.db.calendarBehind = false
MM.PlaceCalendar(cluster, Region(scaled), 5)
MM.CutCalendarRing(button)
Check(button.w == 40 and Near(button.scale, 0.7), "on the ring: its own size under the day/night")
Check(glow.alpha == 1 and parts[normal] == "hideBorderCalendar" and Near(discSize, 40 * 34 / 50), "its own glow, border choice and disc")
os.exit(failed == 0 and 0 or 1)
