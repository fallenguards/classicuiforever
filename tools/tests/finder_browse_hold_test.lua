-- Offline test under Lua 5.4 for a companion holding the group finder's Browse page in a wider window
-- (kit.HoldFinderBrowse): Modules/ClassicUIForever_Windows/GroupFinder.lua is loaded whole over stub frames and fitted.
-- "LFG - How It Should Be" sizes the finder to 995 x 593 on Browse while we cut it to Era's 354 x 440 ten times a second:
-- its panel squashed into ours and jumped on every pick. Its companion now lays Browse out in a double frame and tells
-- us its size; we size the window to it, hang the side tabs and close button off its edge, and leave the page's art and
-- eye to it. Create Listing, and Browse while nothing holds it, stay ours at Era's size.
-- Run from the addon root: lua tools/tests/finder_browse_hold_test.lua (CI runs every tools/tests/*_test.lua).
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

local function Noop() end
local Region
local regionMethods = {
    GetWidth = function(self) return self.w end,
    GetHeight = function(self) return self.h end,
    GetSize = function(self) return self.w, self.h end,
    SetSize = function(self, w, h) self.w, self.h = w, h end,
    IsShown = function(self) return self.shown end,
    IsVisible = function(self) return self.shown end,
    Show = function(self) self.shown = true end,
    Hide = function(self) self.shown = false end,
    SetShown = function(self, on) self.shown = on and true or false end,
    GetFrameLevel = function() return 1 end,
    GetPoint = function(self) return table.unpack(self.point or {}) end,
    GetName = function(self) return self.name end,
    CreateTexture = function() return Region() end,
    IsMouseEnabled = function() return true end,
}
-- Widget calls are no-ops; keys that are not calls (a page's NineSlice, Inset) are absent.
local VERBS = { "Set", "Get", "Clear", "Enable", "Hook", "Register", "Unregister", "Is", "Create", "Raise", "Lower" }
local function Call(k)
    for _, verb in ipairs(VERBS) do
        if k:sub(1, #verb) == verb then return Noop end
    end
end
Region = function(name, w, h)
    return setmetatable({ name = name, w = w or 0, h = h or 0, shown = true, own = {} },
        { __index = function(_, k) return regionMethods[k] or Call(k) end })
end

local finder = Region("LFGParentFrame", 338, 424)
local browse, listing = Region("LFGBrowseFrame"), Region("LFGListingFrame")
local close = Region("LFGParentFrameCloseButton")
local game = { LFGParentFrame = finder, LFGBrowseFrame = browse, LFGListingFrame = listing,
    LFGParentFrameCloseButton = close, LFGParentFramePortrait = Region() }

local S = { FinderOnOwnWho = function() return false end, FinderWhoOwn = function() return true end }
setmetatable(S, { __index = function() return Noop end })
local module
local ns = {
    social = S,
    db = {},
    Sched = setmetatable({}, { __index = function() return Noop end }),
    SafeCall = function(fn, ...) return fn(...) end,
    RegisterModule = function(_, mod) module = mod end,
    NewFrame = function() return Region() end,
    OwnTexture = function(frame, key)
        frame.own[key] = frame.own[key] or Region()
        return frame.own[key]
    end,
    SetSizeIf = function(region, w, h) region.w, region.h = w, h end,
    SetShownIf = function(region, on) if region then region.shown = on and true or false end end,
    SetPointOnce = function(region, ...) region.point = { ... } end,
    IsAt = function() return false end,
    Once = function(frame, key)
        frame.once = frame.once or {}
        if frame.once[key] then return false end
        frame.once[key] = true
        return true
    end,
    Safe = function(v, d) if v == nil then return d end return v end,
    ERA_EYE_FRAMES = 32,
}
setmetatable(ns, { __index = function() return Noop end })

local env = setmetatable({ _G = game }, { __index = function(_, k)
    if game[k] ~= nil then return game[k] end
    if k == "InCombatLockdown" then return function() return false end end
    if k == "unpack" then return table.unpack end
    return _G[k]
end })
local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Windows/GroupFinder.lua", "r"))
local source = handle:read("a")
handle:close()
assert(load(source, "GroupFinder", "t", env))(nil, ns)
assert(module and module.apply, "the module registered")
Check(ns.GroupFinderActive() == false, "our finder off: said so to its activity menu")
module.apply()
Check(ns.GroupFinderActive() == true, "our finder on: said so to its activity menu")

local function Fit() ns.FitGroupFinder() end
local function Sheets(page)
    local shown = 0
    for i = 1, 3 do
        if page.own["eraSheet" .. i] and page.own["eraSheet" .. i].shown then shown = shown + 1 end
    end
    return shown
end
local function CloseX() return close.point and close.point[4] end
local origin = ns.FinderOrigin()

------------------------------------------------------------------ nothing holds Browse: ours, Era's size

browse.shown, listing.shown = true, false
Fit()
Check(finder.w == 354 and finder.h == 440, "Browse ours: the window at Era's size")
Check(Sheets(browse) == 3, "Browse ours: our Era sheets drawn")
Check(CloseX() == 326, "Browse ours: the close button in Era's socket")

------------------------------------------------------------------ a companion holds Browse

local holding = true
ns.social.HoldFinderBrowse(function() if holding then return 684, 476 end end)
Fit()
Check(finder.w == 684 and finder.h == 476, "held: the window at the companion's size, not Era's")
Check(origin.w == 684 and origin.h == 476, "held: the art box as wide, so the side tabs hang off its edge")
Check(Sheets(browse) == 0, "held: our Era sheets off the page (its double frame is the art)")
Check(CloseX() == 684 - 28, "held: the close button in the frame's right corner")

-- The host sizes the window to its own Browse; FitFinder puts ours back at once.
finder:SetSize(995, 593)
ns.FitGroupFinder()
Check(finder.w == 684 and finder.h == 476, "the host's own size taken back at once")

------------------------------------------------------------------ Create Listing stays ours

browse.shown, listing.shown = false, true
Fit()
Check(finder.w == 354 and finder.h == 440, "Create Listing: Era's size while a companion holds Browse")
Check(CloseX() == 326, "Create Listing: the close button back in Era's socket")
Check(origin.w == 354, "Create Listing: the side tabs back at Era's edge")

------------------------------------------------------------------ the companion lets go (its panel off)

browse.shown, listing.shown = true, false
holding = false
Fit()
Check(finder.w == 354 and finder.h == 440, "let go: Browse back at Era's size")
Check(Sheets(browse) == 3, "let go: our Era sheets drawn again")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("finder_browse_hold_test: ok")
