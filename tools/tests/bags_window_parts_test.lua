-- Offline test under Lua 5.4: the Bags entry of ClassicUI Forever Windows gets the window parts every other window has,
-- from the real UI/WindowLocks.lua and UI/WindowGrips.lua, on the bag window itself: a lock and a reset that are its
-- children, the lock beside its own X, and a size grip. The entry's frame is whichever bag window is in use; switched
-- (One bag off), the backpack gets parts of its own. An entry marked piece gets none: the bags are a window, not a piece.
-- Run from the addon root: lua tools/tests/bags_window_parts_test.lua (CI runs every tools/tests/*_test.lua).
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

-- The game's two bag windows, each with its own X; the entry's frame is the one in use.
local oneBag, backpack = Region(), Region()
oneBag.CloseButton, backpack.CloseButton = Region(oneBag), Region(backpack)
-- As the game's one bag: Close is its own method (ContainerFrameCombinedBagsMixin:Close), not a button.
function oneBag.Close() end
local inUse = oneBag
local bags = { key = "bags", name = "ContainerFrameCombinedBags", w = 192, h = 240, laid = true, frame = function() return inUse end }
local pieceFrame = Region()
local piece = { key = "calendar", name = "ForeverClassicUICalendarHome", piece = true }
local free = {}
local W = {
    WINDOWS = { bags, piece },
    IsFree = function(entry) return free[entry.key] == true end,
    SetFree = function(entry, on) free[entry.key] = on end,
    Refresh = Noop, Reset = Noop, PlaceAll = Noop, SaveFrom = Noop,
    PlaceOf = function() return nil end,
    StripOf = function() return nil end,
    Full = function() return false end,
    Worn = function() return true end,
    Ratio = function() return 1 end,
    DrawnSize = function(_, frame) return frame.w, frame.h end,
    Scales = function() return {} end,
    SizeKey = function(entry) return entry.key end,
}
local game = {
    UIParent = Region(),
    GameTooltip = { IsOwned = function() return false end, Hide = Noop },
    HUD_EDIT_MODE_RESET_POSITION = "Reset Position",
    InCombatLockdown = function() return false end,
    IsMouseButtonDown = function() return false end,
}
local attached = {}
local ns = setmetatable({
    L = setmetatable({}, { __index = function(_, k) return k end }),
    windowEdit = W,
    db = {},
    Safe = function(v) return v end,
    -- As UI/WindowList.lua's: the entry's frame function first.
    WindowFrame = function(entry)
        if entry.frame then return entry.frame() end
        return pieceFrame
    end,
    NewFrame = function(_, _, parent) return Region(parent) end,
    AttachTip = Noop,
    Sched = { AfterShow = Noop, OnMove = Noop, NextFrame = Noop,
        Attach = function(host, spec) attached[#attached + 1] = { host = host, name = spec.name } end,
        Job = function() return { Wake = Noop, Sleep = Noop } end },
    SetLevelIf = function(f, l) f.level = l end,
    SetShownIf = function(f, on) f.shown = on and true or false end,
    SetSizeIf = function(f, w, h) f.w, f.h = w, h return true end,
    SetPointIf = function(f, ...) f:SetPoint(...) end,
    MoverHolds = function() return false end,
    SizerBeside = function() return nil end,
    UICursor = function() return 0, 0 end,
}, { __index = function() return Noop end })

local env = setmetatable({}, { __index = function(_, k)
    if game[k] ~= nil then return game[k] end
    return _G[k]
end })
for _, path in ipairs({ "UI/WindowLocks.lua", "UI/WindowGrips.lua" }) do
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local source = handle:read("a")
    handle:close()
    assert(load(source, path, "t", env))(nil, ns)
end
-- As the module does it (PlaceAll): made, then synced.
local function Make()
    ns.MakeWindowLock(bags)
    ns.MakeWindowGrip(bags)
    ns.SyncWindowLocks()
end
local function Watched(host, name)
    for _, a in ipairs(attached) do
        if a.host == host and a.name == name then return true end
    end
    return false
end

-- One bag in use: its window carries the parts, as any window of ours does.
Make()
local lock, reset = ns.WindowLockButtons(oneBag)
Check(lock ~= nil and lock.parent == oneBag, "the one bag gets a lock, a child of the bag window itself")
Check(reset ~= nil and reset.parent == oneBag, "and a reset")
Check(lock ~= nil and lock.point ~= nil and lock.point[2] == oneBag.CloseButton, "the lock beside the bag window's own X")
Check(lock ~= nil and lock.normal ~= nil and lock.normal:find("Locked%-Up") ~= nil, "locked till clicked")
Check(Watched(oneBag, "windowLock"), "its title is watched for the mouse while the bag shows")
if lock then lock.scripts.OnClick(lock) end
Check(free.bags == true, "its click unlocks the bags (Movable anytime)")
local grip = ns.WindowGripButton(oneBag)
Check(grip ~= nil and grip.parent == oneBag and Watched(oneBag, "windowGrip"), "the one bag gets a size grip of its own")

-- One bag switched off: the backpack is the window, with parts of its own; the one bag's stay on it.
inUse = backpack
Make()
local packLock = ns.WindowLockButtons(backpack)
Check(packLock ~= nil and packLock ~= lock and packLock.parent == backpack, "the backpack gets its own lock once it is the window")
Check(packLock ~= nil and packLock.point[2] == backpack.CloseButton, "beside the backpack's own X")
Check(packLock ~= nil and packLock.normal ~= nil and packLock.normal:find("Unlocked%-Up") ~= nil, "showing the same switch: unlocked")
local packGrip = ns.WindowGripButton(backpack)
Check(packGrip ~= nil and packGrip ~= grip and packGrip.parent == backpack, "and its own size grip")
Make()
Check(ns.WindowLockButtons(backpack) == packLock and ns.WindowGripButton(backpack) == packGrip, "asked again: one lock and grip a window")

-- The bag skin fades every texture on the bag window's children but the kept ones (Bags.lua FadeArt): the lock, reset and
-- grip are children of the bag window now and must be kept, or their art goes with the client's.
local skin = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Bags/Bags.lua", "r"))
local skinSource = skin:read("a"):gsub("\r\n", "\n")
skin:close()
local function Piece(name)
    local from = skinSource:find("local function " .. name .. "(", 1, true)
    local to = from and skinSource:find("\nend\n", from, true)
    Check(from and to, "Bags.lua has " .. name)
    return from and to and skinSource:sub(from, to + 4) or ""
end
local function Texture()
    return { alpha = 1, IsObjectType = function(_, kind) return kind == "Texture" end, SetAlpha = function(self, a) self.alpha = a end }
end
local skinEnv = setmetatable({ B = { ownChildren = {} },
    ns = { IsWindowPiece = ns.IsWindowPiece,
        EachRegion = function(child, fn, a1) for _, region in ipairs(child.regions or {}) do fn(region, a1) end end } },
    { __index = _G })
local FadeChild = assert(load(Piece("FadeChildRegion") .. Piece("Kept") .. Piece("FadeChild") .. "\nreturn FadeChild", "skin", "t", skinEnv))()
local lockArt, gripArt, clientArt = Texture(), Texture(), Texture()
lock.regions, grip.regions = { lockArt }, { gripArt }
local clientChild = { regions = { clientArt } }
FadeChild(lock, oneBag, nil)
FadeChild(grip, oneBag, nil)
FadeChild(clientChild, oneBag, nil)
Check(lockArt.alpha == 1, "the bag skin's fade leaves the lock's art (a window piece is kept)")
Check(gripArt.alpha == 1, "and the grip's")
Check(clientArt.alpha == 0, "while a client child's art is still faded")

ns.MakeWindowLock(piece)
ns.MakeWindowGrip(piece)
Check(ns.WindowLockButtons("calendar") == nil and ns.WindowGripButton("calendar") == nil,
    "a piece gets no lock and no grip: the bags must not be one")

local list = assert(io.open(ROOT .. "/UI/WindowList.lua", "r"))
local text = list:read("a")
list:close()
Check(not text:match('key = "bags"[^}]*piece = true'), "the Bags entry in the list is not marked piece")
Check(text:find("frame = function() return ns.BagWindowFrame and ns.BagWindowFrame() or nil end", 1, true) ~= nil,
    "the Bags entry's frame is the bag window in use")
Check(text:find("if entry.frame then return entry.frame() end", 1, true) ~= nil, "ns.WindowFrame asks an entry's frame function")

if failed > 0 then
    print("bags_window_parts_test: " .. failed .. " failed")
    os.exit(1)
end
print("bags_window_parts_test: ok")
