-- Offline test under Lua 5.4 for a side window opened from our code in a fight, the Communities window first (the
-- author, 2026-11-27: it opened as the game's own, in the middle of the screen, not ours in the social window's place).
-- Three causes, each tested on the real code:
--   UI/WindowPanels.lua ns.ShowPanel: the window kept the game's own anchor (the middle of the screen) or the spot our
--     guild notes copy parked it at; only a window with no anchor got the row's start, and the fight lay moves only
--     windows on the row's line.
--   UI/GameSpot.lua: the window's side ("left") was asked of the number reader, which gives no word, so the check
--     above never matched in the game (his fight of 2026-11-27 11:58: Communities at the middle, 352,640, the social
--     window at the row's start, 16,737). The readers here are the real ones, on the game's registration.
--   Windows/WindowChrome.lua P.Reborder: the game lays its own border again at each open and ours refused in any
--     fight, a plain window too.
--   Modules/ClassicUIForever_Windows/GuildNoteBridge.lua DropGhost: the unseen copy was put away through the game's panel call, which does
--     nothing for an addon in a fight, so the window still stood shown and the open stopped there.
-- Run from the addon root: lua tools/tests/fight_open_look_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local function Cut(path, from, to)
    local handle = assert(io.open(ROOT .. path, "r"))
    local source = handle:read("a")
    handle:close()
    local first = source:find(from, 1, true)
    local at = first and source:find(to or from, first, true)
    local last = at and source:find("\nend", at, true)
    assert(first and last, path .. ": the code to test is in the file")
    return source:sub(first, last + 3)
end

local fight = true
UIParent = { GetWidth = function() return 1365 end }
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function InCombatLockdown() return fight end

---------------------------------------------------------------- the spot

local held, placed = false, false
-- As Forever registers it (Blizzard_UIParentPanelManager UIPanelWindows.lua): no attribute on the frame.
UIPanelWindows = { CommunitiesFrame = { area = "left", pushable = 1, whileDead = 1 } }
local spot = { Safe = function(v, fallback) if v == nil then return fallback end return v end }
assert(loadfile(ROOT .. "/UI/GameSpot.lua"))("ClassicUIForever", spot)
local eraHost = {}
local ns = {
    windowRawShown = {},
    windowParts = { eraHost = eraHost, Seen = function() return true end, Locked = function() return false end,
        SheetGap = function() return 32 end, BlockSpan = function() return 16, 354 end, ERA_X = -16, ERA_Y = 12 },
    MoverTakes = function() return held end, MoverHolds = function() return held end,
    FramePlaced = function() return placed end, GameWindowOffRow = function() return false end,
    WindowRowShift = function() return 0, 0 end, WindowRatio = function() return 1 end,
    GameXOffset = function() return 0 end, GamePanelWidth = function() return 338 end,
    GamePanelValue = spot.GamePanelValue, GamePanelArea = spot.GamePanelArea,
    GameRow = function() return 16, -116 end,
    AnySecret = function() return false end, GamepadUI = function() return false end,
    NoteWindowOpened = function() end, LayWindowsNow = function() end, NewFrame = function() return {} end,
    CloseOnEscape = function() end,
    SetPointOnce = function(frame, ...)
        frame:ClearAllPoints()
        frame:SetPoint(...)
    end,
}
assert(loadfile(ROOT .. "/UI/WindowRow.lua"))("ClassicUIForever", ns)
assert(loadfile(ROOT .. "/UI/WindowPanels.lua"))("ClassicUIForever", ns)

local function Window(points)
    local f = { points = points, shown = false, protected = false }
    function f:GetName() return "CommunitiesFrame" end
    function f:GetAttribute(name) return self.attributes and self.attributes[name] end
    function f:IsShown() return self.shown end
    function f:IsProtected() return self.protected end
    function f:Show() self.shown = true end
    function f:GetNumPoints() return #self.points end
    function f:GetPoint(i)
        local p = self.points[i]
        if p then return p[1], p[2], p[3], p[4], p[5] end
    end
    function f:ClearAllPoints() self.points = {} end
    function f:SetPoint(point, rel, relPoint, x, y) self.points[#self.points + 1] = { point, rel, relPoint, x, y } end
    return f
end
local function AtRowStart(f)
    local p = f.points[1]
    return #f.points == 1 and p[1] == "TOPLEFT" and p[2] == UIParent and p[3] == "TOPLEFT" and p[4] == 16 and p[5] == -116
end
local function Open(points)
    local f = Window(points)
    held, placed = false, false
    UIPanelWindows.CommunitiesFrame.area = "left"
    return f
end

local f = Open({ { "CENTER", UIParent, "CENTER", 0, 0 } })
Check(ns.ShowPanel(f) and f.shown and AtRowStart(f), "the game's own anchor, the middle of the screen: opened at the row's start")
f = Open({ { "TOPLEFT", UIParent, "TOPRIGHT", 40, 0 } })
Check(ns.ShowPanel(f) and AtRowStart(f), "parked past the screen's right by our notes copy: opened at the row's start")
f = Open({})
Check(ns.ShowPanel(f) and AtRowStart(f), "no anchor yet: the row's start, as before")
f = Open({ { "TOPLEFT", UIParent, "TOPLEFT", 400, -116 } })
ns.ShowPanel(f)
Check(f.points[1][4] == 400, "already on the row's line: its anchor is left for the lay")
f = Open({ { "TOPLEFT", eraHost, "TOPLEFT", 0, -104 } })
ns.ShowPanel(f)
Check(f.points[1][2] == eraHost, "on our Era anchor at the same corner: left alone")
f = Open({ { "CENTER", UIParent, "CENTER", 0, 0 } })
held = true
ns.ShowPanel(f)
Check(f.points[1][1] == "CENTER", "a window mover holds it: its place is the mover's")
f = Open({ { "CENTER", UIParent, "CENTER", 0, 0 } })
placed = true
ns.ShowPanel(f)
Check(f.points[1][1] == "CENTER", "the player placed it: left there")
f = Open({ { "CENTER", UIParent, "CENTER", 0, 0 } })
UIPanelWindows.CommunitiesFrame.area = "center"
ns.ShowPanel(f)
Check(f.points[1][1] == "CENTER", "a window the game centers: left in the middle")
f = Open({ { "CENTER", UIParent, "CENTER", 0, 0 } })
UIPanelWindows.CommunitiesFrame = nil
ns.ShowPanel(f)
Check(f.points[1][1] == "CENTER", "a window the game's row does not know: left in the middle")
f.shown, f.attributes = false, { ["UIPanelLayout-area"] = "left" }
Check(ns.ShowPanel(f) and AtRowStart(f), "its side given by the frame's own attribute: opened at the row's start")
UIPanelWindows.CommunitiesFrame = { area = "left", pushable = 1, whileDead = 1 }
Check(spot.GamePanelValue(f, "pushable") == 1 and spot.GamePanelValue(f, "area") == nil,
    "the number reader gives the push order and no word for the side")
f = Open({ { "CENTER", UIParent, "CENTER", 0, 0 } })
f.protected = true
Check(ns.ShowPanel(f) == false and not f.shown and f.points[1][1] == "CENTER", "a protected window in a fight: not touched")

-- The social window while its tabs' pads stand for the fight stays under them: the lay leaves it.
f = Open({ { "TOPLEFT", UIParent, "TOPLEFT", 400, -116 } })
f.shown = true
ns.windowRawShown[f] = true
ns.LayFightRaw({ game = {}, ours = {} })
Check(ns.FightLaid(f), "a window opened here in a fight is laid with the row")
ns.FightPinned = function(frame) return frame == f end
ns.LayFightRaw({ game = {}, ours = {} })
Check(not ns.FightLaid(f), "the social window with its fight pads standing is not: it stays under them")
ns.FightPinned = nil

---------------------------------------------------------------- the look

local P = { active = true, windowOpts = {} }
local dressed = 0
local Reborder = assert(load("local P, NineSlice, PlaceTitle, PlaceBacking = ...\n" .. Cut("/Windows/WindowChrome.lua",
    "function P.Reborder(") .. "\nreturn P.Reborder", "@Windows/WindowChrome.lua", "t",
    setmetatable({ InCombatLockdown = function() return fight end }, { __index = _G })))(P, function()
        dressed = dressed + 1
        return { left = 0 }
    end, function() end, function() end)
local plain = Window({})
Check(Reborder(plain, false) == true and dressed == 1, "a plain window opened in a fight: our border goes back over the game's")
local locked = Window({})
locked.protected = true
Check(Reborder(locked, false) == false and dressed == 1, "a protected window in a fight: its border waits the fight out")
fight = false
Check(Reborder(locked, false) == true and dressed == 2, "out of a fight: dressed, as before")
fight = true

---------------------------------------------------------------- the unseen copy

local calls = {}
local copy = Window({})
copy.shown = true
function copy:SetAttribute() end
function copy:SetSize() end
function copy:SetAlpha() end
local bridge = { ghost = true, keep = { alpha = 1, width = 322, height = 406 }, rows = {} }
local bridgeNs = { guildGhost = true, HidePanel = function(frame)
    calls[#calls + 1] = "ours"
    frame.shown = false
    return true
end }
local DropGhost = assert(load("local ns, bridge, HidePads, ParkDetail, ClientDetail = ...\n" .. Cut(
    "/Modules/ClassicUIForever_Windows/GuildNoteBridge.lua", "local function DropGhost()") .. "\nreturn DropGhost", "@Modules/ClassicUIForever_Windows/GuildNoteBridge.lua", "t",
    setmetatable({ CommunitiesFrame = copy, wipe = wipe, HideUIPanel = function() calls[#calls + 1] = "the game's" end },
        { __index = _G })))(bridgeNs, bridge, function() end, function() end, function() end)
DropGhost()
Check(calls[1] == "ours" and #calls == 1 and not copy.shown,
    "the unseen copy is put away through our own close, which works in a fight, not the game's panel call")
Check(bridgeNs.guildGhost == nil and bridge.ghost == nil, "and it no longer counts as the copy")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("fight_open_look_test: ok")
