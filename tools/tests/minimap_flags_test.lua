-- Offline tests for Modules/ClassicUIForever_Minimap/MinimapFlags.lua and QuestWatch.lua's stack under Lua 5.4: the flag carriers' frames at
-- Era's spot under the minimap (#371), placed out of a fight, handed back with the module off, and the quest watch under them.
-- Run from the addon root: lua tools/tests/minimap_flags_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local W, H = 1500, 850
local Frame = {}
Frame.__index = function(_, key) return Frame[key] or (key:match("^[A-Z]") and function() end) or nil end
local function NewFrame(t) return setmetatable(t or {}, Frame) end
function Frame:GetEffectiveScale() return self.scale or 1 end
function Frame:GetScale() return 1 end
function Frame:GetWidth() return W end
function Frame:GetHeight() return H end
function Frame:GetTop() return self.top end
function Frame:GetBottom() return self.bottom end
function Frame:GetRight() return self.right end
function Frame:IsVisible() return self.visible == true end
function Frame:ClearAllPoints() self.points = {} end
function Frame:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Frame:GetNumPoints() return #self.points end
function Frame:GetPoint(i) return table.unpack(self.points[i]) end
function CreateFrame() return NewFrame({ points = {} }) end

UIParent = NewFrame({ points = {} })
MinimapCluster = NewFrame({ bottom = H - 192, right = W })
local bossDefault, bossHooks = true, {}
BossTargetFrameContainer = NewFrame({ points = {} })
function BossTargetFrameContainer:IsInitialized() return true end
function BossTargetFrameContainer:IsInDefaultPosition() return bossDefault end
local column = NewFrame({ points = {} })
ArenaEnemyMatchFramesContainer = NewFrame({ points = { { "TOPRIGHT", column, "TOPRIGHT", -10, 0 } } })
for i = 1, 5 do _G["ArenaEnemyMatchFrame" .. i] = NewFrame({ points = {} }) end
DurabilityFrame = NewFrame({ points = {} })

local fight, held, soon, edges, onEvent = false, {}, {}, {}, nil
local watch
local ns = {
    MM = { active = true }, db = { questWatch = true }, TOGGLE_RADIO = {},
    IsSecret = function() return false end,
    WhenCalm = function(key, fn) if fight then held[key] = fn else fn() end end,
    EventFrame = function(_, fn) onEvent = onEvent or fn return NewFrame() end,
    HookMethod = function(_, method, fn) bossHooks[method] = fn end,
    OnEditMode = function() end, OnToggle = function() end, SyncGameTracker = function() end,
    NewFrame = function() return NewFrame({ points = {} }) end,
    SetPointOnce = function(f, ...) f:ClearAllPoints() f:SetPoint(...) end,
    PointsOf = function(f) local p = {} for i = 1, f:GetNumPoints() do p[i] = { f:GetPoint(i) } end return p end,
    PutPoints = function(f, p) f:ClearAllPoints() for _, v in ipairs(p) do f:SetPoint(table.unpack(v)) end end,
    RegisterModule = function(key, spec) if key == "questWatch" then watch = spec end end,
    Sched = {
        NextFrame = function(key, fn) soon[key] = fn end,
        OnVisible = function(host, _, fn) edges[host] = fn end,
    },
}
local function Load(path) assert(loadfile(ROOT .. "/" .. path))("ClassicUIForever", ns) end
Load("Core/EditMode.lua")
Load("Modules/ClassicUIForever_Minimap/MinimapFlags.lua")

local failures = 0
local function Check(ok, what) if not ok then failures = failures + 1 print("FAIL: " .. what) end end
local function Frames()
    local now = soon
    soon = {}
    for _, fn in pairs(now) do fn() end
end
local box = ArenaEnemyMatchFramesContainer
local function At(x, y)
    local p = box.points
    return #p == 1 and p[1][2] == UIParent and p[1][1] == "TOPRIGHT" and p[1][4] == x and p[1][5] == y
end
local function AtClient() return #box.points == 1 and box.points[1][2] == column and box.points[1][4] == -10 end

ns.MM.PlaceFlags() Frames()
Check(At(-100, -217), "Era's spot: 25 under the 192 tall cluster, 100 in from its right")

MinimapCluster.bottom = H - 288
onEvent() Frames()
Check(At(-100, -313), "a larger minimap pushes them down with it")

fight = true
MinimapCluster.bottom = H - 192
onEvent() Frames()
Check(At(-100, -313), "nothing moves in a fight")
fight = false
for _, fn in pairs(held) do fn() end
Check(At(-100, -217), "and it follows as the fight ends")

MinimapCluster.bottom = 20
onEvent() Frames()
Check(AtClient(), "a minimap at the screen's foot leaves them the client's spot")
MinimapCluster.bottom, MinimapCluster.right = H - 192, 192
onEvent() Frames()
Check(AtClient(), "so does one at the left edge")

MinimapCluster.right = W
onEvent() Frames()
Check(At(-100, -217), "back at the corner, Era's spot again")

bossDefault = false
BossTargetFrameContainer.points = { { "TOPRIGHT", UIParent, "TOPRIGHT", -300, -400 } }
bossHooks.OnDragStop() Frames()
Check(At(-300, -400), "Boss Frames moved in edit mode: at their spot")
BossTargetFrameContainer.scale = 0.5
bossHooks.OnDragStop() Frames()
Check(At(-150, -200), "Boss Frames at another scale: the same spot on screen")
BossTargetFrameContainer.scale = 1
BossTargetFrameContainer.points = { { "LEFT", UIParent, "LEFT", 40, 60 } }
BossTargetFrameContainer.top, BossTargetFrameContainer.right = 700, 290
bossHooks.OnDragStop() Frames()
Check(At(290 - W, 700 - H), "dropped, the client keeps it by its left side: still its top right corner")
bossDefault = true
bossHooks.ResetToDefaultPosition() Frames()
Check(At(-100, -217), "Boss Frames back at the default: Era's spot again")
ns.MM.active = false
ns.MM.PlaceFlags() Frames()
Check(AtClient(), "the module off: the client's own point back")

------------------------------------------------------------------ the quest watch

C_QuestLog = { GetNumQuestWatches = function() return 0 end }
local home
local create = CreateFrame
function CreateFrame(kind, name, ...)
    local f = create(kind, name, ...)
    if name == "ForeverClassicUIQuestWatch" then home = f end
    return f
end
Load("Modules/ClassicUIForever_Windows/QuestWatch.lua")
watch.apply()
local flag = ArenaEnemyMatchFrame2
local function WatchY() return home.points[1] and home.points[1][5] end
edges[DurabilityFrame]()
Check(WatchY() == -192, "the quest watch at Era's 192 with nothing over it: " .. tostring(WatchY()))
flag.visible, flag.bottom = true, H - 291
Check(edges[flag] ~= nil, "a carrier's frame is watched")
if edges[flag] then edges[flag]() Frames() end
Check(WatchY() == -301, "a flag carrier shown: the quest watch stands 10 under it: " .. tostring(WatchY()))
DurabilityFrame.visible, DurabilityFrame.bottom = true, H - 335
edges[DurabilityFrame]()
Check(WatchY() == -345, "the durability figure lower still: under that")
flag.visible, DurabilityFrame.visible = false, false
if edges[flag] then edges[flag]() Frames() end
Check(WatchY() == -192, "both gone: back at Era's spot")

if failures > 0 then print(failures .. " failed") os.exit(1) end
print("minimap_flags_test: all passed")
