-- Offline test under Lua 5.4 for the group finder's comment box (Create Listing, under a category's activities):
-- Modules/ClassicUIForever_Windows/GroupFinder.lua is loaded whole over stub frames and fitted.
-- The client sizes the box's typing room once, as the box loads, from the frame's width then: 18 narrower than the frame
-- (the scroll bar's room), and its hint text as wide as the frame. This client loads the frame 394 wide; we cut the frame
-- to Era's 285 and left the typing room at 376, so a typed line ran 91 on past the box's edge, out of sight, before it
-- wrapped. All three widths are ours now, as the loader would have made them on Era's frame.
-- Run from the addon root: lua tools/tests/finder_comment_wrap_test.lua (CI runs every tools/tests/*_test.lua).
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
local writes = 0
local regionMethods = {
    GetWidth = function(self) return self.w end,
    GetHeight = function(self) return self.h end,
    GetSize = function(self) return self.w, self.h end,
    SetSize = function(self, w, h) self.w, self.h = w, h end,
    SetWidth = function(self, w)
        if self.refuses then error("the client refused the write") end
        self.w, writes = w, writes + 1
    end,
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

-- The client's loader for this box (UIPanelInputScrollFrame_OnLoad), on the width its page gives the frame.
local LOADER_BAR_ROOM = 18
local function LoadComment(width)
    local comment = Region("LFGListingComment", width, 47)
    comment.EditBox = Region(nil, 1, 1)
    comment.EditBox.Instructions = Region()
    comment.EditBox.w = comment:GetWidth() - LOADER_BAR_ROOM
    comment.EditBox.Instructions.w = comment:GetWidth()
    return comment
end

-- The addon loaded fresh on a Create Listing page whose comment loaded `width` wide, and fitted once (its first pass).
-- shape: what this box differs by, made before that pass.
local function Load(width, shape)
    local finder, listing = Region("LFGParentFrame", 338, 424), Region("LFGListingFrame")
    local comment = width and LoadComment(width)
    local loaded = comment and { room = comment.EditBox.w, hint = comment.EditBox.Instructions.w }
    if shape then shape(comment) end
    local activity = Region()
    activity.Comment = comment
    activity.PlayStyleDropdown = Region(nil, 150, 24)
    listing.ActivityView = activity
    local browse = Region("LFGBrowseFrame")
    browse.shown = false
    local game = { LFGParentFrame = finder, LFGBrowseFrame = browse, LFGListingFrame = listing,
        LFGParentFrameCloseButton = Region("LFGParentFrameCloseButton"), LFGParentFramePortrait = Region(),
        GameFontHighlightSmall = Region() }
    local S = { FinderOnOwnWho = function() return false end, FinderWhoOwn = function() return true end }
    setmetatable(S, { __index = function() return Noop end })
    local module
    local world = { comment = comment, activity = activity, loaded = loaded, reports = 0, skinned = 0 }
    local ns = {
        social = S,
        db = {},
        Sched = setmetatable({}, { __index = function() return Noop end }),
        -- The addon's own: an error is reported and the caller goes on.
        SafeCall = function(fn, ...)
            local ok, err = pcall(fn, ...)
            if not ok then world.reports = world.reports + 1 end
            return ok, err
        end,
        RegisterModule = function(_, mod) module = mod end,
        NewFrame = function() return Region() end,
        OwnTexture = function(frame, key)
            frame.own[key] = frame.own[key] or Region()
            return frame.own[key]
        end,
        Near = function(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= 1e-4 end,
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
        -- Made on the page's first pass only, after the comment box is fitted.
        SkinScrollBarsUnder = function(under) if under == activity then world.skinned = world.skinned + 1 end end,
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
    module.apply()
    world.Fit = function() ns.FitGroupFinder() end
    return world
end

-- A line as the client lays it: it breaks at the typing room's width and the frame shows only its own, so this many
-- letters at a line's end are typed out of sight (6 units a letter at the box's small font).
local LETTER = 6
local function LettersOutOfSight(comment)
    local past = comment.EditBox.w - comment.w
    return past > 0 and math.ceil(past / LETTER) or 0
end

------------------------------------------------------------------ this client's box: loaded 394 wide, cut to Era's 285

local world = Load(394)
local comment = world.comment
Check(world.loaded.room == 376 and world.loaded.hint == 394, "the box as the client loads it here")
Check(comment.w == 285, "the frame at Era's width (" .. tostring(comment.w) .. ")")
Check(LettersOutOfSight(comment) == 0,
    LettersOutOfSight(comment) .. " letters at each line's end typed out of sight before the line wraps")
Check(comment.EditBox.w == comment.w - LOADER_BAR_ROOM,
    "the typing room as the loader makes it on a frame this wide, clear of the scroll bar (" .. tostring(comment.EditBox.w) .. ")")
Check(comment.EditBox.Instructions.w == comment.w,
    "the hint text wraps at the frame's width, not past it (" .. tostring(comment.EditBox.Instructions.w) .. ")")
Check(world.reports == 0, "nothing reported")

-- Laid again ten times a second while the window shows: nothing written once it fits.
writes = 0
world.Fit()
world.Fit()
Check(writes == 0, "a pass over a fitted box writes nothing (" .. writes .. " writes)")

-- Sized back by anything (the loader's numbers again): the next pass cuts all three again.
comment.w, comment.EditBox.w, comment.EditBox.Instructions.w = 394, 376, 394
world.Fit()
Check(comment.w == 285 and comment.EditBox.w == 267 and comment.EditBox.Instructions.w == 285, "sized back: all three cut again")

-- The state the old cut left (the frame right, the typing room at the loaded width) is put right too, one by one.
comment.w, comment.EditBox.w, comment.EditBox.Instructions.w = 285, 376, 285
world.Fit()
Check(comment.EditBox.w == 267, "the frame already cut, the typing room not: cut")
comment.w, comment.EditBox.w, comment.EditBox.Instructions.w = 285, 267, 394
world.Fit()
Check(comment.EditBox.Instructions.w == 285, "the frame and room right, the hint text not: cut")

------------------------------------------------------------------ Era's box: loaded 285 wide, nothing to do

writes = 0
world = Load(285)
Check(writes == 1, "a box loaded at Era's width: one write, the row above the list (" .. writes .. ")")
Check(world.comment.w == 285 and world.comment.EditBox.w == 267 and world.comment.EditBox.Instructions.w == 285,
    "a box loaded at Era's width stays as the loader made it")
Check(world.activity.PlayStyleDropdown.w ~= 150, "the row above the list is laid on that page too")

------------------------------------------------------------------ a box of another shape

-- No typing room under the key: the frame is still cut, nothing reported.
world = Load(394, function(box) box.EditBox = nil end)
Check(world.comment.w == 285 and world.reports == 0, "a frame without the typing room's key: cut, no error")

-- No hint text: the frame and the typing room are cut.
world = Load(394, function(box) box.EditBox.Instructions = nil end)
Check(world.comment.w == 285 and world.comment.EditBox.w == 267 and world.reports == 0, "no hint text: the other two cut")

-- No comment box at all: the page is dressed without it.
world = Load(nil)
Check(world.reports == 0 and world.skinned == 1, "a page without the box: dressed, no error")

------------------------------------------------------------------ a write the client refuses stays in the box

-- The typing room is the client's own entry for the posted text. Should it refuse our width, the report is one line and
-- the rest of the page (the row above the list, the scroll bars' art: made on the first pass only) is still dressed.
world = Load(394, function(box) box.EditBox.refuses = true end)
Check(world.reports == 1, "the refused write is reported, once a pass (" .. world.reports .. ")")
Check(world.comment.w == 285, "refused: the frame is cut all the same")
Check(world.activity.PlayStyleDropdown.w ~= 150, "refused: the row above the list is laid")
Check(world.skinned == 1, "refused: the first pass's art is made")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("finder_comment_wrap_test: all checks passed")
