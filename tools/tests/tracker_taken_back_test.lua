-- Offline test under Lua 5.4 for the game's quest tracker coming back over the Classic Era watch
-- (Modules/ClassicUIForever_Windows/QuestTracker.lua, "the client's tracker hidden"). A player: "When loading between
-- continents/zones, the default ingame quest tracker appears again on top of the Classic Era watch". The tracker is
-- parked under a hidden frame of ours; the game's Edit Mode hands every system its parent again whenever it updates
-- its layouts (EditModeSystemMixin:ApplySystemAnchor: the managed container's SetParent, or SetParent(UIParent) for a
-- placed one), and nothing parked it again.
-- The file's own section is run against a tracker, a managed container and Edit Mode's two calls as the client's
-- source has them; the hook goes through the real Core/Hooks.lua.
-- Run from the addon root: lua tools/tests/tracker_taken_back_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

local function Cut(path, from, to)
    local handle = assert(io.open(ROOT .. path, "r"))
    local source = handle:read("a")
    handle:close()
    local first = source:find(from, 1, true)
    local last = first and source:find(to, first, true)
    assert(first and last, path .. ": the code to test is in the file")
    return source:sub(first, last + #to - 1)
end

---------------------------------------------------------------- the game's side

local Frame = {}
Frame.__index = Frame
local function NewFrame(name, parent)
    return setmetatable({ name = name, parent = parent, shown = true, refs = {} }, Frame)
end
function Frame:GetName() return self.name end
function Frame:GetParent() return self.parent end
function Frame:SetParent(parent) self.parent = parent end
function Frame:IsShown() return self.shown end
function Frame:IsVisible()
    local frame = self
    while frame do
        if not frame.shown then return false end
        frame = frame.parent
    end
    return true
end
-- OnShow and OnHide fire as the frame's sight changes, as the game's do.
function Frame:Show()
    local was = self:IsVisible()
    self.shown = true
    if not was and self:IsVisible() and self.OnShow then self:OnShow() end
end
function Frame:Hide()
    local was = self:IsVisible()
    self.shown = false
    if was and self.OnHide then self:OnHide() end
end
function Frame:ClearAllPoints() end
function Frame:SetFrameRef(key, frame) self.refs[key] = frame end
function Frame:GetFrameRef(key) return self.refs[key] end

local UIParentFrame = NewFrame("UIParent")

-- Blizzard_ManagedFrameSystem: a shown frame in its default place is listed and takes the container as its parent.
local container = NewFrame("UIParentRightManagedFrameContainer", UIParentFrame)
container.showingFrames = {}
function container:UpdateFrame(frame)
    frame:ClearAllPoints()
    frame:SetParent(self)
end
function container:AddManagedFrame(frame)
    if not frame:IsShown() then return end
    self.showingFrames[frame] = frame
    self:UpdateFrame(frame)
end
function container:RemoveManagedFrame(frame) self.showingFrames[frame] = nil end
function container:UpdateManagedFrames()
    for _, frame in pairs(self.showingFrames) do self:UpdateFrame(frame) end
end

local tracker = NewFrame("ObjectiveTrackerFrame", container)
function tracker:OnShow() container:AddManagedFrame(self) end
function tracker:OnHide() container:RemoveManagedFrame(self) end
container.showingFrames[tracker] = tracker

-- EditModeSystemMixin:ApplySystemAnchor, for the tracker in its default place and for one the player placed.
local function EditModeDefault() container:AddManagedFrame(tracker) end
local function EditModePlaced()
    container:RemoveManagedFrame(tracker)
    tracker:SetParent(UIParentFrame)
end

---------------------------------------------------------------- our side

local inFight, calm, nextFrame, snippets = false, {}, {}, 0
local ns = { db = { questWatch = true } }
ns.IsSecret = function() return false end
ns.MissingPiece = function() end
ns.RegisterModule = function(key, def) if key == "hideObjectiveTracker" then ns.module = def end end
-- Core/Core.lua's rule: at once out of a fight, else kept by key for its end.
ns.WhenCalm = function(key, fn)
    if not inFight then return fn() end
    calm[key] = fn
end
ns.Sched = { NextFrame = function(key, fn) nextFrame[key] = fn end }
local function RunNextFrame()
    local due = nextFrame
    nextFrame = {}
    for _, fn in pairs(due) do fn() end
end
local function EndFight()
    inFight = false
    local due = calm
    calm = {}
    for _, fn in pairs(due) do fn() end
end

-- The engine's secure hook: ours runs after the frame's own method.
hooksecurefunc = function(frame, method, fn)
    local real = frame[method]
    frame[method] = function(...)
        real(...)
        fn(...)
    end
end
assert(loadfile(ROOT .. "/Core/Hooks.lua"))("ClassicUIForever", ns)

local env = setmetatable({
    ObjectiveTrackerFrame = tracker, UIParent = UIParentFrame,
    CreateFrame = function(_, _, parent)
        local frame = NewFrame(nil, parent)
        -- A secure handler's snippet: the tracker hidden or shown as the client's own code would.
        function frame:Execute(body)
            snippets = snippets + 1
            local target = self:GetFrameRef("tracker")
            if body:find("Hide", 1, true) then target:Hide() else target:Show() end
        end
        return frame
    end,
}, { __index = _G })
assert(load("local ns = ...\n" .. Cut("/Modules/ClassicUIForever_Windows/QuestTracker.lua", "local HIDE = [[",
    'ns.RegisterModule("hideObjectiveTracker", { apply = HideApply, restore = HideRestore })'),
    "@Modules/ClassicUIForever_Windows/QuestTracker.lua", "t", env))(ns)
assert(ns.module and ns.SyncGameTracker, "the section registers its module and its switch")

---------------------------------------------------------------- parked with the Era watch on

Check(tracker:IsVisible(), "before: the game's tracker is in sight")
ns.SyncGameTracker()
Check(not tracker:IsVisible() and tracker:GetParent() ~= container, "the Era watch on: the game's tracker is parked out of sight")
Check(container.showingFrames[tracker] == nil, "and off the game's list of frames it places")
-- The game shows its tracker on every update: still out of sight.
tracker:Show()
Check(not tracker:IsVisible(), "the game's own Show leaves it out of sight")

---------------------------------------------------------------- the report: Edit Mode updates its layouts

EditModeDefault()
Check(tracker:IsVisible(), "Edit Mode's update hands the tracker back to its container: in sight again, as the report")
RunNextFrame()
Check(not tracker:IsVisible() and tracker:GetParent() ~= container, "a frame on it is parked again")
Check(container.showingFrames[tracker] == nil, "and off the game's list, so its next placing pass leaves it parked")
container:UpdateManagedFrames()
Check(not tracker:IsVisible(), "the game's placing pass does not bring it back")
tracker:Show()

-- A tracker the player placed in Edit Mode goes to UIParent instead.
EditModePlaced()
Check(tracker:IsVisible(), "a placed tracker handed to UIParent is in sight again")
RunNextFrame()
Check(not tracker:IsVisible(), "and parked again a frame on")
tracker:Show()

-- The parking itself asks for nothing more.
RunNextFrame()
Check(next(nextFrame) == nil, "our own parking does not ask for another")

---------------------------------------------------------------- in a fight: at its end

inFight = true
EditModeDefault()
RunNextFrame()
Check(tracker:IsVisible(), "taken back in a fight: left alone until it ends (the tracker holds secure buttons)")
EndFight()
Check(not tracker:IsVisible(), "parked as the fight ends")
tracker:Show()

---------------------------------------------------------------- one hook, however often the option is applied

local before = snippets
ns.SyncGameTracker()
ns.SyncGameTracker()
ns.module.apply()
EditModeDefault()
RunNextFrame()
Check(snippets == before + 1, "applied three more times: one taking back is answered once (" .. (snippets - before) .. " hides run)")
tracker:Show()

---------------------------------------------------------------- the option off: the game's tracker is the game's

ns.db.questWatch = false
ns.SyncGameTracker()
Check(tracker:IsVisible() and tracker:GetParent() == container, "the Era watch off: the game's tracker is back under its own parent")
EditModePlaced()
RunNextFrame()
Check(tracker:IsVisible() and tracker:GetParent() == UIParentFrame, "and Edit Mode's later moves of it are left alone")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("tracker_taken_back_test: ok")
