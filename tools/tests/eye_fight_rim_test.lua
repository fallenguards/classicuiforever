-- Offline test under Lua 5.4 for the queue eye in a fight:
-- Modules/ClassicUIForever_Minimap/MinimapEye.lua is loaded whole over stub frames. The game lays
-- its eye at its own spot (off our rim) whenever it lays its pieces again; out of a fight our
-- catch on the eye puts it back before the draw. In a fight nothing of ours wrote the eye, so with
-- the interface hidden and shown there (the game lays its pieces as it comes back) the eye, and
-- the group finder icon that rides it while not queued, stood at the game's spot till the fight's
-- end. Now the last pass's spot and scale are written again in the fight, with no read of the map;
-- an eye the game locks in a fight is left to the fight's end.
-- Run from the addon root: lua tools/tests/eye_fight_rim_test.lua (CI runs every *_test.lua).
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
local inFight, unreadable = false, false
local depth, deepest = 0, 0
-- The game's own writes are never refused; ours are, in a fight, on a frame the game locks and on
-- anything hung on it (its children, here). A refused write is an error on the player's screen:
-- here it stops the test.
local gameWrites, refused = false, 0
local function Write(frame, what)
    if not inFight or gameWrites then return end
    local at = frame
    while at do
        if at.locked then
            refused = refused + 1
            error("refused in a fight: " .. what .. " on " .. tostring(frame.name or "a frame hung on the eye"), 3)
        end
        at = at.parent
    end
end

-- A frame with real points, scale and children. As in the client, a child hung between this frame
-- and the screen's corner resizes when this frame's place changes, and its OnSizeChanged runs
-- before the draw (here: at once, the worst case for a catch that writes). A frame with no point
-- has no place: nothing resizes until it has one again.
local function Frame(name, parent)
    local f = { name = name, parent = parent, points = {}, scale = 1, scripts = {}, shown = true, level = 1, kids = {},
        pointWrites = 0, clears = 0, scaleWrites = 0 }
    function f:GetName() return self.name end
    function f:GetParent() return self.parent end
    function f:SetParent(to) Write(self, "SetParent") self.parent = to end
    function f:GetScale() return self.scale end
    function f:SetScale(scale) Write(self, "SetScale") self.scale, self.scaleWrites = scale, self.scaleWrites + 1 end
    function f:GetEffectiveScale() return self.scale * (self.parent and self.parent:GetEffectiveScale() or 1) end
    function f:GetNumPoints() return #self.points end
    function f:GetPoint(i)
        local p = self.points[i]
        if p then return table.unpack(p) end
    end
    function f:Moved()
        local p = self.points[1]
        if not p then return end
        local place = string.format("%s %s %s %.3f %.3f", tostring(p[1]), tostring(p[2]), tostring(p[3]), p[4] or 0, p[5] or 0)
        if place == self.place then return end
        self.place = place
        for _, kid in ipairs(self.kids) do
            local fn = kid.scripts.OnSizeChanged
            if fn and #kid.points > 0 then
                depth = depth + 1
                deepest = math.max(deepest, depth)
                assert(depth < 30, "the catch runs away")
                -- A script of ours, run from inside the game's write: its own writes are ours.
                local game = gameWrites
                gameWrites = false
                fn(kid)
                gameWrites = game
                depth = depth - 1
            end
        end
    end
    function f:ClearAllPoints()
        Write(self, "ClearAllPoints")
        self.points, self.clears = {}, self.clears + 1
    end
    function f:SetPoint(...)
        Write(self, "SetPoint")
        self.points[#self.points + 1] = { ... }
        self.pointWrites = self.pointWrites + 1
        self:Moved()
    end
    function f:SetScript(script, fn) self.scripts[script] = fn end
    function f:IsShown() return self.shown end
    function f:Show() Write(self, "Show") self.shown = true end
    function f:Hide() Write(self, "Hide") self.shown = false end
    function f:GetFrameLevel() return self.level end
    function f:SetFrameLevel(level) Write(self, "SetFrameLevel") self.level = level end
    function f:IsProtected() return self.locked == true, false end
    if parent then parent.kids[#parent.kids + 1] = f end
    return setmetatable(f, { __index = function(_, k)
        if type(k) == "string" and (k:find("^Set") or k:find("^Enable")) then return function(self) Write(self, k) end end
        if type(k) == "string" and (k:find("^Register") or k:find("^Hook")) then return Noop end
    end })
end

local UIParent = Frame("UIParent")
local Minimap = Frame("Minimap", UIParent)
Minimap.scale = 1.2
function Minimap:GetWidth() return 140 end
function Minimap:GetCenter() return 900, 700 end
-- The map's size and place are not read in a fight by anything this test runs.
for _, read in ipairs({ "GetEffectiveScale", "GetWidth", "GetCenter" }) do
    local real = Minimap[read]
    Minimap[read] = function(...)
        if inFight then error("the map's " .. read .. " read in a fight") end
        return real(...)
    end
end
local eye = Frame("QueueStatusButton", UIParent)

local MM = { active = true }
local ns = {
    L = setmetatable({}, { __index = function(_, k) return k end }),
    MM = MM,
    band = {},
    db = { eyeSnapMinimap = true },
    EditMode = { state = false },
    Sched = setmetatable({ Job = function() return { Wake = Noop, Kick = Noop, Sleep = Noop } end },
        { __index = function() return Noop end }),
    ERA_EYE = { coords = {} },
    ERA_EYE_FRAMES = 32,
    OnForever = function() return true end,
    Safe = function(v, d) if v == nil then return d end return v end,
    InDefaultPosition = function(frame) return frame.placed ~= true end,
    RingLook = function() return {} end,
    -- Core/Setters.lua's, without the secret reads: one point, at this spot; nil when it cannot be
    -- read.
    IsAt = function(region, point, rel, relPoint, x, y, tol)
        if unreadable or region:GetNumPoints() ~= 1 then return nil end
        local p, r, rp, px, py = region:GetPoint(1)
        return p == point and r == rel and rp == relPoint and math.abs(px - x) <= tol and math.abs(py - y) <= tol
    end,
    SetPointOnce = function(region, ...)
        region:ClearAllPoints()
        region:SetPoint(...)
    end,
    SetSizeIf = function(region, w, h) region:SetSize(w, h) end,
    SetAlphaIf = function(region, alpha) region:SetAlpha(alpha) end,
    SetScaleIf = function(region, scale, tol)
        if math.abs(region:GetScale() - scale) <= (tol or 1e-6) then return false end
        region:SetScale(scale)
        return true
    end,
}
-- Minimap.lua's, on a round map.
function ns.RingPoint(frame, degrees, radius, k)
    local a = math.rad(degrees)
    ns.SetPointOnce(frame, "CENTER", Minimap, "CENTER", math.cos(a) * radius / k, math.sin(a) * radius / k)
end
setmetatable(ns, { __index = function() return Noop end })

local env = setmetatable({
    QueueStatusButton = eye,
    Minimap = Minimap,
    UIParent = UIParent,
    CreateFrame = function(_, name, parent) return Frame(name, parent) end,
    InCombatLockdown = function() return inFight end,
    GetTime = function() return 0 end,
    Enum = {},
}, { __index = _G })
local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Minimap/MinimapEye.lua", "r"))
local source = handle:read("a")
handle:close()
assert(load(source, "MinimapEye", "t", env))(nil, ns)
assert(MM.PlaceEye and MM.WatchEye, "the eye's pass and watch are the module's")

-- The game lays its eye: its own spot by its own minimap's edge, as its default anchor code writes
-- it.
local GAME_X, GAME_Y = -68, -68
local function GameLays()
    gameWrites = true
    eye:ClearAllPoints()
    eye:SetPoint("CENTER", Minimap, "CENTER", GAME_X, GAME_Y)
    gameWrites = false
end
local function At(x, y)
    local p, rel, rp, px, py = eye:GetPoint(1)
    return eye:GetNumPoints() == 1 and p == "CENTER" and rel == Minimap and rp == "CENTER"
        and math.abs(px - x) < 0.01 and math.abs(py - y) < 0.01
end

------------------------------------------------------------------ out of a fight: as before

MM.WatchEye()
MM.PlaceEye()
local _, _, _, rimX, rimY = eye:GetPoint(1)
local rimScale = eye.scale
Check(rimX ~= nil and not At(GAME_X, GAME_Y) and math.abs(rimScale - 1.2) < 0.001, "out of a fight the eye is on the rim, at the map's scale")
GameLays()
Check(At(rimX, rimY), "out of a fight: laid by the game, back on the rim before the draw")

------------------------------------------------------------------ a fight: the interface hidden and shown

inFight = true
GameLays()
Check(At(rimX, rimY), "in a fight: laid by the game as the interface comes back, the eye is back on the rim before the draw")
-- The game's own size with it: the rim's offsets count in the eye's scale, so both are written.
eye:SetScale(1)
GameLays()
Check(At(rimX, rimY) and math.abs(eye.scale - rimScale) < 0.001, "in a fight: the game's size and spot, both ours again")
-- The watch's look (it wakes on the eye's move) finds it off the rim: the same.
eye.points, eye.place = { { "CENTER", Minimap, "CENTER", GAME_X, GAME_Y } }, nil
MM.PlaceEye()
Check(At(rimX, rimY), "in a fight: the watch's pass puts it back too")
-- On the rim already: nothing written.
local points, clears, scales = eye.pointWrites, eye.clears, eye.scaleWrites
MM.PlaceEye()
MM.PlaceEye()
Check(eye.pointWrites == points and eye.clears == clears and eye.scaleWrites == scales, "in a fight: a pass over an eye on the rim writes nothing")
Check(deepest <= 4, "the catch settles at once (deepest " .. deepest .. ")")

-- Its place unreadable in the fight: written all the same, once per move, never in a loop.
unreadable, deepest = true, 0
points = eye.pointWrites
GameLays()
unreadable = false
Check(At(rimX, rimY), "in a fight, its place unreadable: on the rim")
Check(eye.pointWrites - points <= 4 and deepest <= 4, "unreadable: a few writes, no loop (" .. (eye.pointWrites - points) .. " writes, deepest " .. deepest .. ")")

-- The game locks the eye in a fight: nothing of ours is written, on the eye or on what hangs on it
-- (our look over it, the catch): a refused write is an error on the player's screen. The fight's
-- end puts it back as before.
eye.locked = true
points, clears, scales = eye.pointWrites, eye.clears, eye.scaleWrites
GameLays()
Check(At(GAME_X, GAME_Y), "locked in a fight: left where the game laid it")
Check(eye.pointWrites == points + 1 and eye.clears == clears + 1 and eye.scaleWrites == scales, "locked: the game's own write is the only one")
MM.PlaceEye()
Check(At(GAME_X, GAME_Y) and eye.pointWrites == points + 1, "locked: the watch's pass leaves it too")
Check(refused == 0, "locked: no write of ours was refused (" .. refused .. ")")
inFight, eye.locked = false, false
MM.PlaceEye()
Check(At(rimX, rimY), "the fight over: the full pass puts it back on the rim")

------------------------------------------------------------------ Snap to minimap off: the game's place stands

ns.db.eyeSnapMinimap, eye.placed = false, true
MM.PlaceEye()
inFight = true
points = eye.pointWrites
GameLays()
Check(At(GAME_X, GAME_Y) and eye.pointWrites == points + 1, "Snap to minimap off: in a fight the eye stays where the game lays it")
inFight = false

------------------------------------------------------------------ the module off

ns.db.eyeSnapMinimap, eye.placed = true, false
MM.PlaceEye()
MM.active = false
inFight = true
GameLays()
Check(At(GAME_X, GAME_Y), "our minimap off: the catch leaves the game's eye alone in a fight")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("eye_fight_rim_test: all checks passed")
