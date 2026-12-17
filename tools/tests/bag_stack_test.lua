-- Offline test under Lua 5.4: the bag windows as one window of ClassicUI Forever Windows. The real Core/Hooks.lua,
-- Modules/ClassicUIForever_Bags/BankBags.lua and BagStack.lua run together over a client that opens and shuts bags only
-- through its own UpdateContainerFrameAnchors, as the game does: nothing here calls into our code to start a pass.
-- The entry's window is the bag window in use; unplaced and unsized nothing of ours moves a bag; placed or sized the other
-- open bags stand from it at its size; cleared, the bags stand by the game's rule again at once.
-- Run from the addon root: lua tools/tests/bag_stack_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end
local function Near(a, b) return a ~= nil and b ~= nil and math.abs(a - b) < 0.01 end

local function Read(path)
    local file = assert(io.open(ROOT .. "/" .. path, "rb"))
    local text = file:read("a")
    file:close()
    return text
end

------------------------------------------------------------------ frames: one point, a scale, a rect on the screen

local SCREEN_W, SCREEN_H = 1366, 768
local function At(l, r, t, b, point)
    local x = point:find("LEFT") and l or point:find("RIGHT") and r or (l + r) / 2
    local y = point:find("TOP") and t or point:find("BOTTOM") and b or (t + b) / 2
    return x, y
end
local writes = 0   -- every SetPoint or SetScale on a bag window
local function Frame(fw, fh)
    local f = { w = fw, h = fh, scale = 1, shown = true }
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:GetSize() return self.w, self.h end
    function f:GetScale() return self.scale end
    function f:SetScale(s) self.scale = s writes = writes + 1 end
    function f:GetEffectiveScale() return self.scale end
    function f:IsShown() return self.shown end
    function f:GetParent() return UIParent end
    function f:SetPoint(point, rel, relPoint, x, y) self.point = { point, rel, relPoint, x, y } writes = writes + 1 end
    function f:GetNumPoints() return self.point and 1 or 0 end
    function f:GetPoint() return table.unpack(self.point) end
    -- Screen rect: left, right, top, bottom.
    function f:Rect()
        local p = self.point
        local rl, rr, rt, rb = 0, SCREEN_W, SCREEN_H, 0
        if p[2] and p[2] ~= UIParent then rl, rr, rt, rb = p[2]:Rect() end
        local ax, ay = At(rl, rr, rt, rb, p[3])
        ax, ay = ax + p[4] * self.scale, ay + p[5] * self.scale
        local w, h = self.w * self.scale, self.h * self.scale
        local l = p[1]:find("LEFT") and ax or p[1]:find("RIGHT") and ax - w or ax - w / 2
        local b = p[1]:find("BOTTOM") and ay or p[1]:find("TOP") and ay - h or ay - h / 2
        return l, l + w, b + h, b
    end
    function f:GetLeft() return self.point and (self:Rect()) / self.scale end
    function f:GetRight() return self.point and select(2, self:Rect()) / self.scale end
    function f:GetTop() return self.point and select(3, self:Rect()) / self.scale end
    function f:GetBottom() return self.point and select(4, self:Rect()) / self.scale end
    return f
end

UIParent = Frame(SCREEN_W, SCREEN_H)
UIParent.point = { "BOTTOMLEFT", nil, "BOTTOMLEFT", 0, 0 }
function UIParent:GetEffectiveScale() return 1 end

------------------------------------------------------------------ the client: bags laid by its own rule, hooks as it runs them

local function Bag(w, h, combined)
    local bag = Frame(w, h)
    bag.shown = false
    if combined then function bag:IsCombinedBagContainer() return true end end
    return bag
end
ContainerFrameCombinedBags = Bag(420, 380, true)
ContainerFrame1, ContainerFrame2 = Bag(192, 240), Bag(192, 150)
local usingOne = false
ContainerFrameSettingsManager = { IsUsingCombinedBags = function() return usingOne end }
-- The game's list: the one bag first while it uses one, then every container frame.
function ContainerFrameUtil_EnumerateContainerFrames()
    local list = { ContainerFrame1, ContainerFrame2 }
    if usingOne then table.insert(list, 1, ContainerFrameCombinedBags) end
    return ipairs(list)
end
CONTAINER_OFFSET_Y = 85
function UpdateContainerFrameAnchors()
    local free, prev, head = SCREEN_H - 85, nil, nil
    for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
        if frame.shown then
            frame.scale = 1
            if not prev then
                frame.point = { "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -10, 85 }
                head = frame
            elseif free < frame:GetHeight() or (prev.IsCombinedBagContainer and prev:IsCombinedBagContainer()) then
                free = SCREEN_H - 85
                frame.point = { "BOTTOMRIGHT", head, "BOTTOMLEFT", -11, 0 }
                head = frame
            else
                frame.point = { "BOTTOMRIGHT", prev, "TOPRIGHT", 0, 8 }
            end
            prev, free = frame, free - frame:GetHeight()
        end
    end
end
function hooksecurefunc(name, fn)
    local original = _G[name]
    _G[name] = function(...)
        original(...)
        fn(...)
    end
end
C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemInfo = function() end }
Enum = { BagIndex = { Characterbanktab = -2, CharacterBankTab_1 = 6 } }

------------------------------------------------------------------ our side: the real hook helper, bank bags and stack

local place, sized, bagsOn, moving = nil, nil, true, nil
local ns = { bags = {}, EMPTY = {}, db = {} }
local B = ns.bags
local jobs, soon, partsMade = {}, {}, 0
function ns.IsSecret() return false end
function ns.MissingPiece() end
function ns.ModuleInForce(key) return key == "bags" and bagsOn end
function ns.WindowPlaced() return place ~= nil, place and place[1], place and place[2] end
function ns.WindowScale() return sized end
function ns.WindowMoving(frame) return moving == frame end
function ns.SetScaleIf(f, s) if f:GetScale() == s then return false end f:SetScale(s) return true end
function ns.IsAt() return false end
function ns.SetPointOnce(f, ...) f:SetPoint(...) end
function ns.EventFrame() return {} end
function ns.PlaceSavedWindows() partsMade = partsMade + 1 end
ns.Sched = {
    NextFrame = function(key, fn) soon[key] = fn end,
    Job = function(spec)
        local job = { spec = spec, awake = spec.awake ~= false }
        function job:Wake() self.awake = true end
        function job:Kick() end
        function job:Sleep() self.awake = false end
        function job:SetEvery(seconds) self.every = seconds end
        jobs[#jobs + 1] = job
        return job
    end,
}
-- The window module's part for the entry's window (UI/WindowHandles.lua Apply): its size, then its top left.
local function ModulePlaces(frame)
    if not frame.shown then return end
    frame.scale = sized or 1
    if place then frame.point = { "TOPLEFT", UIParent, "BOTTOMLEFT", place[1] / frame.scale, place[2] / frame.scale } end
end
-- One frame: the module's place of the entry's window, what was asked for the next frame, then every job awake.
local function Pass()
    if place or sized then ModulePlaces(ns.BagWindowFrame()) end
    local run = soon
    soon = {}
    for _, fn in pairs(run) do fn() end
    for _, job in ipairs(jobs) do
        if job.awake then job.spec.fn(job) end
    end
end
local function Open(bag) bag.shown = true UpdateContainerFrameAnchors() Pass() end
local function Shut(bag) bag.shown = false UpdateContainerFrameAnchors() Pass() end
for _, path in ipairs({ "Core/Hooks.lua", "Modules/ClassicUIForever_Bags/BankBags.lua", "Modules/ClassicUIForever_Bags/BagStack.lua" }) do
    assert(loadfile(ROOT .. "/" .. path))("ClassicUIForever", ns)
end
Check(B.StackSpots and B.LayStack and B.StackOwned and B.WakeStack and ns.LayBagStack and ns.BagStackSpot and ns.BagWindowFrame,
    "BagStack.lua defines its parts")
local stackJob = jobs[#jobs]

------------------------------------------------------------------ which window is the bags

Check(ns.BagWindowFrame() == ContainerFrame1, "separate bags: the entry's window is the backpack")
usingOne = true
Check(ns.BagWindowFrame() == ContainerFrameCombinedBags, "the game using one bag (its option, or a gamepad): the one bag")

------------------------------------------------------------------ unplaced and unsized: nothing of ours touches a bag

writes = 0
Open(ContainerFrameCombinedBags)
Check(writes == 0, "a bag opened by the game, nothing placed or sized: no write of ours on a bag")
Check(stackJob.awake == true and stackJob.every == 0.1, "while a bag is open the pass only looks, ten times a second")
Check(partsMade == 1, "the window in use is handed to the window module for its lock and grip (PlaceSavedWindows asked once)")
Shut(ContainerFrameCombinedBags)
Check(stackJob.awake == false, "every bag shut: the pass sleeps")
usingOne = false
Open(ContainerFrame1)
Check(partsMade == 2, "One bag switched off: the backpack is handed over for parts of its own")
Check(writes == 0, "still no write of ours on a bag")
local _, pr, _, pb = ContainerFrame1:Rect()
Check(Near(pr, SCREEN_W - 10) and Near(pb, 85), "the backpack stands where the game put it")
Shut(ContainerFrame1)

------------------------------------------------------------------ the stack's spots

local bag = { w = 192, h = 300 }
local spots = B.StackSpots({ bag, bag, bag }, 1000, 100, true, true, SCREEN_H)
Check(Near(spots[1][1], 1000) and Near(spots[1][2], 100), "the first window stands on the corner")
Check(Near(spots[2][1], 1000) and Near(spots[2][2], 408), "the second goes up the column, 8 over the first")
Check(Near(spots[3][1], 1000 - 192 - 11) and Near(spots[3][2], 100), "the third, past the screen's top, starts a column to the left")
spots = B.StackSpots({ bag, bag, bag }, 50, 700, false, false, SCREEN_H)
Check(Near(spots[2][1], 50) and Near(spots[2][2], 392), "from the top left the second goes down the column")
Check(Near(spots[3][1], 50 + 192 + 11) and Near(spots[3][2], 700), "from the top left a full column wraps to the right")
spots = B.StackSpots({ { w = 400, h = 200, combined = true }, { w = 192, h = 100 } }, 1000, 100, true, true, SCREEN_H)
Check(Near(spots[2][1], 1000 - 400 - 11), "after a combined bag the next window starts a new column")

------------------------------------------------------------------ whose stack

Check(B.StackOwned() == false, "unplaced and unsized: the game's stack")
sized = 1
Check(B.StackOwned() == false, "a size of 100%: still the game's stack")
sized = 0.8
Check(B.StackOwned() == true, "sized: the stack is ours")
sized, moving = nil, ContainerFrame1
Check(B.StackOwned() == true, "its window dragged by the title: the stack is ours while it moves")
moving, place = nil, { 100, 500 }
Check(B.StackOwned() == true, "placed: the stack is ours")
bagsOn = false
Check(B.StackOwned() == false, "the classic bags off: never ours")
bagsOn, place = true, nil

------------------------------------------------------------------ placed and sized: the other bags stand from the entry's window

sized, place = 0.75, { 1100, 300 }
Open(ContainerFrame1)
Open(ContainerFrame2)
Pass()
local l1, r1, t1 = ContainerFrame1:Rect()
local b1
Check(Near(l1, 1100) and Near(t1, 300) and Near(ContainerFrame1:GetScale(), 0.75), "the backpack on its place at its size (the window module's)")
Check(Near(ContainerFrame2:GetScale(), 0.75), "the second bag takes the backpack's size")
local _, r2, _, b2 = ContainerFrame2:Rect()
Check(Near(r2, r1) and Near(b2, t1 + 8), "a low right place: the second bag stands 8 over the backpack, right edges level")
place = { 40, 740 }
Pass()
Pass()
l1, _, _, b1 = ContainerFrame1:Rect()
local l2, _, t2 = ContainerFrame2:Rect()
Check(Near(l2, l1) and Near(t2, b1 - 8), "a high left place: the second bag hangs 8 under the backpack, left edges level")
-- The backpack shut, the second bag alone: it stands on the place at the size.
Shut(ContainerFrame1)
Pass()
l2, _, t2 = ContainerFrame2:Rect()
Check(Near(l2, 40) and Near(t2, 740) and Near(ContainerFrame2:GetScale(), 0.75), "the backpack shut: the open bag stands on the saved place at the saved size")

------------------------------------------------------------------ a position reset with a size kept: home at that size

Open(ContainerFrame1)
sized, place = 0.75, { 40, 740 }
Pass()
Pass()
-- The window's own reset button: the place cleared, then ns.LayPiece; the size stays.
place = nil
ns.LayBagStack("bags")
local _, hr, ht, hb = ContainerFrame1:Rect()
Check(Near(hr, SCREEN_W - 10) and Near(hb, 85) and Near(ContainerFrame1:GetScale(), 0.75),
    "a position reset with a size kept: the backpack on the game's corner at once, still 75%")
Pass()
Pass()
local _, hr2, _, hb2 = ContainerFrame2:Rect()
Check(Near(hr2, hr) and Near(hb2, ht + 8) and Near(ContainerFrame2:GetScale(), 0.75), "and the second bag over it at that size")

------------------------------------------------------------------ dropped by a drag: no one calls us, the pass sees it

Open(ContainerFrame1)
sized, place = nil, nil
ns.LayBagStack("bags")
Pass()
Check(stackJob.every == 0.1, "the game's stack again: the pass back to looking")
-- A drag's drop saves the place and nothing else (no LayPiece): the next look lays the others from it.
place = { 900, 400 }
Pass()
Pass()
local dl, dr, dt = ContainerFrame1:Rect()
local _, dr2, _, db2 = ContainerFrame2:Rect()
Check(Near(dl, 900) and Near(dt, 400) and Near(dr2, dr) and Near(db2, dt + 8), "a drop alone: the second bag stands on the dropped backpack")
Check(stackJob.every == 0, "and the stack is laid every frame while it is ours")

------------------------------------------------------------------ cleared: the game's rule again, at once

-- The window's own reset button: the place cleared, then ns.LayPiece.
sized, place = nil, nil
ns.LayBagStack("bags")
Pass()
_, r1, t1, b1 = ContainerFrame1:Rect()
b2 = select(4, ContainerFrame2:Rect())
Check(Near(ContainerFrame1:GetScale(), 1) and Near(ContainerFrame2:GetScale(), 1), "cleared: the bags' own size back")
Check(Near(r1, SCREEN_W - 10) and Near(b1, 85), "cleared: the backpack at the game's corner at once (10 in, 85 up)")
Check(ContainerFrame2.point[2] == ContainerFrame1 and ContainerFrame2.point[3] == "TOPRIGHT" and Near(b2, t1 + 8),
    "cleared: the second on the first by the game's own anchor")
-- The grip's right click clears a size and calls no one: the pass hands back by itself.
sized = 0.6
Pass()
Pass()
Check(Near(ContainerFrame2:GetScale(), 0.6), "sized by the grip: the second bag takes the size")
sized = nil
ContainerFrame1.scale = 1
Pass()
Check(Near(ContainerFrame2:GetScale(), 1) and ContainerFrame2.point[2] == ContainerFrame1, "the size cleared by the grip alone: handed back on the next look")
Shut(ContainerFrame1)
Shut(ContainerFrame2)
Check(stackJob.awake == false, "and with every bag shut the pass sleeps again")

------------------------------------------------------------------ the window module's side

local list = Read("UI/WindowList.lua")
Check(list:find('key = "bags", label = L["GROUP_BAGS"], name = "ContainerFrameCombinedBags", w = 192, h = 240, laid = true', 1, true) ~= nil,
    "the Bags entry is a window, laid by ns.LayPiece")
Check(list:find("frame = function() return ns.BagWindowFrame and ns.BagWindowFrame() or nil end", 1, true) ~= nil,
    "its frame is the bag window in use")
Check(not list:match('key = "bags"[^}]*piece = true'), "the Bags entry is not a piece (a piece gets no lock or grip)")
Check(list:find("if ns.LayBagStack then ns.LayBagStack(key) end", 1, true) ~= nil, "a reset or size step lays the stack again")
local handles = Read("UI/WindowHandles.lua")
Check(handles:find("if entry.piece or entry.laid then", 1, true) ~= nil, "a laid window's reset is ns.LayPiece")
Check(handles:find("if entry.spot then sx, sy = entry.spot(w, h) end", 1, true) ~= nil, "a shut laid window's box stands on its spot")
local watch = Read("Modules/ClassicUIForever_ActionBars/BandWatch.lua")
local anchor = watch:match("local function AnchorOpenBags%(%)(.-)\nend\n")
Check(anchor ~= nil and anchor:find("ns.BagStackOwned and ns.BagStackOwned() then return end", 1, true) ~= nil,
    "the band's bag anchoring returns while the stack is ours")
Check(Read("Modules/ClassicUIForever_Bags/ClassicUIForever_Bags.toc"):find("BagStack.lua", 1, true) ~= nil,
    "the Bags module loads BagStack.lua")
Check(Read("Modules/ClassicUIForever_Bags/BagStack.lua"):find("ForeverClassicUIBagsHome", 1, true) == nil,
    "no stand-in frame of ours: the parts are on the bag window")

if failed > 0 then
    print(failed .. " bag stack check(s) failed")
    os.exit(1)
end
print("bag stack: all checks passed")
