-- Offline test under Lua 5.4 for a lock on another addon's window that shares a window's spot (UI/WindowLocks.lua
-- ns.MakePartnerLock, kit FinderWindowLock): LFG Forever's window, on the group finder's spot, had no lock or reset
-- while the finder's pages had both (2026-12-06). Its lock is the finder's switch, its reset sends both home.
-- Run from the addon root: lua tools/tests/partner_lock_test.lua (CI runs every tools/tests/*_test.lua).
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
local methods = {
    SetPoint = function(self, point, rel, relPoint, x, y) self.point = { point, rel, relPoint, x or 0, y or 0 } end,
    SetSize = function(self, w, h) self.w, self.h = w, h end,
    GetWidth = function(self) return self.w end,
    GetHeight = function(self) return self.h end,
    Show = function(self) self.shown = true end,
    Hide = function(self) self.shown = false end,
    IsShown = function(self) return self.shown end,
    SetShown = function(self, on) self.shown = on and true or false end,
    IsMouseOver = function() return false end,
    GetFrameLevel = function(self) return self.level or 1 end,
    SetFrameLevel = function(self, l) self.level = l end,
    SetScript = function(self, name, fn) self.scripts[name] = fn end,
    GetScript = function(self, name) return self.scripts[name] end,
    SetNormalTexture = function(self, tex) self.normal = tex end,
    CreateTexture = function() return Region() end,
}
Region = function(parent)
    return setmetatable({ parent = parent, scripts = {}, shown = true, w = 32, h = 32 },
        { __index = function(_, k)
            if methods[k] then return methods[k] end
            for _, verb in ipairs({ "Set", "Clear", "Enable", "Register" }) do
                if k:sub(1, #verb) == verb then return Noop end
            end
        end })
end

------------------------------------------------------------------ the window edit pieces it reads

local finderFrame = Region()
local entry = { key = "groupFinder", name = "LFGParentFrame" }
local free, resets, homes = false, 0, {}
local W = {
    WINDOWS = { entry },
    IsFree = function() return free end,
    SetFree = function(_, on) free = on end,
    Refresh = function() end,
    Reset = function() resets = resets + 1 end,
    PlaceOf = function() return { 1, 2 } end,
    StripOf = function() return nil end,
    Full = function() return false end,
    Worn = function() return true end,
}
local finderX = Region()
local game = {
    UIParent = Region(),
    GameTooltip = { IsOwned = function() return false end },
    LFGParentFrameCloseButton = finderX,
    HUD_EDIT_MODE_RESET_POSITION = "Reset Position",
    C_Texture = nil,
}
local ns = setmetatable({
    L = setmetatable({}, { __index = function(_, k) return k end }),
    windowEdit = W,
    db = {},
    Safe = function(v) return v end,
    WindowFrame = function() return finderFrame end,
    NewFrame = function(_, _, parent) return Region(parent) end,
    AttachTip = Noop,
    Sched = { Attach = Noop, AfterShow = Noop, OnMove = Noop, NextFrame = Noop },
    SetLevelIf = function(f, l) f.level = l end,
    SetShownIf = function(f, on) f.shown = on and true or false end,
    SetSizeIf = function(f, w, h) f.w, f.h = w, h return true end,
    SetPointIf = function(f, ...) f:SetPoint(...) end,
    MoverHolds = function() return false end,
    SizerBeside = function() return nil end,
    FinderPartnerHome = function(frame) homes[#homes + 1] = frame end,
}, { __index = function() return Noop end })

local env = setmetatable({}, { __index = function(_, k)
    if game[k] ~= nil then return game[k] end
    return _G[k]
end })
local handle = assert(io.open(ROOT .. "/UI/WindowLocks.lua", "r"))
local source = handle:read("a")
handle:close()
assert(load(source, "WindowLocks", "t", env))(nil, ns)
assert(ns.MakePartnerLock, "the partner lock is offered")

------------------------------------------------------------------ LFG Forever's window

local window = Region()
window.CloseButton = Region(window)
ns.MakePartnerLock(entry, window)
local lock, reset = ns.WindowLockButtons(window)
Check(lock and lock.parent == window, "its window carries a lock of its own")
Check(reset and reset.parent == window, "and a reset")
Check(lock and lock.point and lock.point[2] == window.CloseButton, "the lock beside its own close button")
Check(lock and lock.normal and lock.normal:find("Locked%-Up"), "locked while the finder's spot is locked")
lock.scripts.OnClick(lock)
Check(free == true, "its lock unlocks the finder's spot (one switch for both)")
reset.scripts.OnClick(reset)
Check(resets == 1, "its reset sends the finder home")
Check(homes[1] == window, "and its window to the finder's new spot")

-- A window with no close button of its own: never placed by the finder's X.
local bare = Region()
ns.MakePartnerLock(entry, bare)
local bareLock = ns.WindowLockButtons(bare)
Check(bareLock and bareLock.point and bareLock.point[2] == bare, "no X of its own: on its own corner, not the finder's X")

-- Asked twice: one lock.
ns.MakePartnerLock(entry, window)
Check(select(1, ns.WindowLockButtons(window)) == lock, "one lock per window")

if failed > 0 then
    print("partner_lock_test: " .. failed .. " failed")
    os.exit(1)
end
print("partner_lock_test: ok")
