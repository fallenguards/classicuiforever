-- Offline tests for Modules/ClassicUIForever_Minimap/MinimapFlagPreview.lua under Lua 5.4: edit mode's Boss Frames box holds five flag carriers at the
-- very spot the real ones take, at the default, dragged and dropped, and gives the client's preview back on leaving (#371).
-- Run from the addon root: lua tools/tests/minimap_flag_preview_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

------------------------------------------------------------------ a client that lays frames out

local W, H = 1500, 850
local Frame = {}
Frame.__index = function(_, key) return Frame[key] or (key:match("^[A-Z]") and key ~= "Selection" and key ~= "Label" and function() end) or nil end
local made = {}
local function New(parent) local f = setmetatable({ points = {}, parent = parent, w = 0, h = 0, alpha = 1 }, Frame) made[#made + 1] = f return f end
function Frame:GetEffectiveScale() return 1 end
function Frame:SetSize(w, h) self.w, self.h = w, h end
function Frame:ClearAllPoints() self.points = {} end
function Frame:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Frame:GetNumPoints() return #self.points end
function Frame:GetPoint(i) return table.unpack(self.points[i]) end
function Frame:SetFrameStrata(s) self.strata = s end
function Frame:SetAlpha(a) self.alpha = a end
function Frame:CreateTexture() return New(self) end
function Frame:CreateFontString() return New(self) end
function Frame:Rect()
    if self == UIParent then return 0, W, 0, H end
    local l, r, b, t
    for _, p in ipairs(self.points) do
        local pl, pr, pb, pt = p[2]:Rect()
        local x = (p[3]:find("LEFT") and pl or p[3]:find("RIGHT") and pr or (pl + pr) / 2) + (p[4] or 0)
        local y = (p[3]:find("TOP") and pt or p[3]:find("BOTTOM") and pb or (pb + pt) / 2) + (p[5] or 0)
        if p[1]:find("LEFT") then l = x elseif p[1]:find("RIGHT") then r = x end
        if p[1]:find("TOP") then t = y elseif p[1]:find("BOTTOM") then b = y end
        if not p[1]:find("TOP") and not p[1]:find("BOTTOM") then t = y + self.h / 2 end
    end
    l = l or r - self.w
    r = r or l + self.w
    t = t or b + self.h
    b = b or t - self.h
    return l, r, b, t
end
function Frame:GetLeft() return (self:Rect()) end
function Frame:GetRight() return (select(2, self:Rect())) end
function Frame:GetBottom() return (select(3, self:Rect())) end
function Frame:GetTop() return (select(4, self:Rect())) end
function Frame:GetWidth() local l, r = self:Rect() return r - l end
function Frame:GetHeight() local _, _, b, t = self:Rect() return t - b end
function CreateFrame(_, _, parent) return New(parent) end
function InCombatLockdown() return false end

UIParent = New()
FACTION_ALLIANCE, FACTION_HORDE = "Alliance", "Horde"
MinimapCluster = New()
MinimapCluster:SetSize(192, 192)
MinimapCluster:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 0, 0)
ArenaEnemyMatchFramesContainer = New()
ArenaEnemyMatchFramesContainer:SetSize(112, 74)
ArenaEnemyMatchFramesContainer:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -15, -260)
local boss = New()
BossTargetFrameContainer = boss
boss:SetSize(250, 355)
boss:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -5, -260)
boss.Selection = New(boss)
local pick, default = boss.Selection, true
function boss:IsInitialized() return true end
function boss:IsInDefaultPosition() return default end

local editing, soon, methods, scripts, edges = false, {}, {}, {}, {}
EditModeManagerFrame = { IsEditModeActive = function() return editing end }
local forever = true
local ns = {
    MM = { active = true },
    IsSecret = function() return false end,
    OnForever = function() return forever end,
    WhenCalm = function(_, fn) fn() end,
    EventFrame = function() return New() end,
    OnEditMode = function(fn) edges[#edges + 1] = fn end,
    NewFrame = function(_, _, parent) return New(parent) end,
    SetPointOnce = function(f, ...) f:ClearAllPoints() f:SetPoint(...) end,
    PointsOf = function(f) local p = {} for i = 1, f:GetNumPoints() do p[i] = { f:GetPoint(i) } end return p end,
    PutPoints = function(f, p) f:ClearAllPoints() for _, v in ipairs(p) do f:SetPoint(table.unpack(v)) end end,
    HookMethod = function(_, method, fn) methods[method] = methods[method] or {} table.insert(methods[method], fn) end,
    HookScriptOnce = function(f, script, fn) scripts[f] = scripts[f] or {} scripts[f][script] = fn end,
    Sched = { NextFrame = function(key, fn) soon[key] = fn end },
}
for _, path in ipairs({ "Core/EditMode.lua", "Modules/ClassicUIForever_Minimap/MinimapFlags.lua",
    "Modules/ClassicUIForever_Minimap/MinimapFlagPreview.lua" }) do
    assert(loadfile(ROOT .. "/" .. path))("ClassicUIForever", ns)
end

local failures = 0
local function Check(ok, what) if not ok then failures = failures + 1 print("FAIL: " .. what) end end
local function Frames() local now = soon soon = {} for _, fn in pairs(now) do fn() end end
local function Call(method) for _, fn in ipairs(methods[method] or {}) do fn(boss) end Frames() end
local function Edge(on) editing = on for _, fn in ipairs(edges) do fn() end Frames() end
local function First() for _, f in ipairs(made) do if f.parent and f.parent.parent == pick and f.w == 112 then return f end end end
-- The first sample's top right corner against the real carriers' box.
local function Same()
    local f, box = First(), ArenaEnemyMatchFramesContainer
    return f and math.abs(f:GetTop() - box:GetTop()) < 0.01 and math.abs(f:GetRight() - box:GetRight()) < 0.01
end
local function Round() local f = First() return pick:GetLeft() < f:GetLeft() and pick:GetTop() > f:GetTop()
    and pick:GetWidth() < 140 and pick:GetHeight() < 220 end

ns.MM.PlaceFlags() Frames()
Check(First() == nil and boss.alpha == 1, "outside edit mode there is no preview")
Edge(true)
Check(Same(), "at the default, the sample stands where the real carriers do")
Check(Round(), "the box is fitted round them")
local samples, lowest = 0, nil
for _, f in ipairs(made) do
    if f.parent == First().parent then samples, lowest = samples + 1, f:GetBottom() end
end
Check(samples == 5 and lowest == First():GetTop() - 200, "five of them, as the client's own preview, 10 apart (" .. samples .. ")")
Check(lowest > pick:GetBottom(), "the last one stands inside the box")
Check(First().parent.strata == "LOW" and pick.alpha == 1, "the samples lie under the box's tint")
Check(boss.alpha == 0, "the client's sample bosses are unseen")

local x, y = First():GetRight(), First():GetTop()
scripts[pick].OnMouseDown()
Check(First():GetRight() == x and First():GetTop() == y, "a press moves nothing on screen")
Check(boss:GetRight() == x and boss:GetTop() == y, "and Boss Frames' own corner is under it for the drag")

boss.isDragging = true
Call("OnDragStart")
boss:ClearAllPoints()
boss:SetPoint("LEFT", UIParent, "LEFT", 200, 40)
Check(First():GetRight() == boss:GetRight() and First():GetTop() == boss:GetTop(), "dragged, the sample goes with it")
x, y = First():GetRight(), First():GetTop()
boss.isDragging, default = false, false
Call("OnSystemPositionChange") Call("OnDragStop")
Check(First():GetRight() == x and First():GetTop() == y, "dropped, the sample stays where it was let go")
Check(Same(), "and the real carriers are at that very spot")
boss:SetSize(1, 1)
ns.SetPointOnce(boss, "TOPRIGHT", UIParent, "TOPRIGHT", x - W, y - H)
Edge(false)
Check(boss.alpha == 1, "out of edit mode a real boss shows again")
Check(ArenaEnemyMatchFramesContainer:GetRight() == x and ArenaEnemyMatchFramesContainer:GetTop() == y,
    "saved, with no boss shown: the carriers keep the spot")

default = true
boss:SetSize(250, 355)
ns.SetPointOnce(boss, "TOPRIGHT", UIParent, "TOPRIGHT", -5, -260)
Edge(true)
scripts[pick].OnMouseDown()
Edge(false)
Check(boss:GetTop() == H - 260 and boss:GetRight() == W - 5, "pressed and never dragged: Boss Frames goes back to the client's spot")

if failures > 0 then print(failures .. " failed") os.exit(1) end
print("minimap_flag_preview_test: all passed")
