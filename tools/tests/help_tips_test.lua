-- Offline test under Lua 5.4 for Hide help tips (UI/HelpButtons.lua, Core/Core.lua KeyEffects): the game's pop-up
-- tips, the gold box with an arrow, as over the micro menu with talent points to spend (the author's ask, with a
-- picture, 2026-12-08). The box is the client's own hideHelptips setting: read from the game at every load and never
-- written then, written when the box is changed, followed when it changes elsewhere; a tip already up is faded and
-- deaf while the box is on and given back as it goes off. The game's tutorial pointers (retail's box over the talents
-- button: the author, 2026-12-08, with the box ticked and the pointer still up, "do i have to reload for this to take
-- affect or soemthing?") are no help tips and obey no setting: they are faded the same way, the ones up and each new one.
-- Run from the addon root: lua tools/tests/help_tips_test.lua (CI runs every tools/tests/*_test.lua).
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

-- The client: its settings, the event a write raises, and its pool of tips.
local cvars, writes, watchers = {}, {}, {}
local function SetGame(name, value)
    cvars[name] = value
    for _, fn in ipairs(watchers) do fn(nil, "CVAR_UPDATE", name, value) end
end
function wipe(t) for k in pairs(t) do t[k] = nil end end
local function Tip()
    local function Part() return { mouse = true, EnableMouse = function(self, on) self.mouse = on end } end
    local tip = Part()
    tip.alpha, tip.CloseButton, tip.OkayButton = 1, Part(), Part()
    function tip:SetAlpha(alpha) self.alpha = alpha end
    return tip
end
local active = {}
HelpTip = { framePool = { EnumerateActive = function() return pairs(active) end } }
-- The game shows a tip: one more in its pool of active tips.
function HelpTip:Show(tip) active[tip] = true end
-- A client without the game's setting (retail 12.x): a write of it is refused, a read is nil.
local noSetting = false
-- The game's tutorial pointers: a table of the ones in use, and its Show, which our hook follows.
local function Pointer(mouse)
    local function Part(on)
        return { mouse = on, EnableMouse = function(self, to) self.mouse = to end, IsMouseEnabled = function(self) return self.mouse end }
    end
    local frame = Part(mouse)
    frame.alpha, frame.Content = 1, Part(false)
    function frame:SetAlpha(alpha) self.alpha = alpha end
    return frame
end
TutorialPointerFrame = { InUseFrames = {}, NextID = 1 }
function TutorialPointerFrame:Show(frame)
    self.InUseFrames[self.NextID] = frame
    self.NextID = self.NextID + 1
    return self.NextID - 1
end
local hooks = 0

local modules, refreshed = {}, 0
local ns = setmetatable({
    db = {},
    GetCVar = function(name) return cvars[name] end,
    IsSecret = function() return false end,
    SetCVarOrHold = function(name, value)
        writes[#writes + 1] = { name, value }
        if not noSetting then SetGame(name, value) end
    end,
    RegisterModule = function(key, spec) modules[key] = spec end,
    HookMethod = function(owner, name, fn)
        local game = owner[name]
        hooks = hooks + 1
        owner[name] = function(...)
            local id = game(...)
            fn(...)
            return id
        end
        return true
    end,
    EventFrame = function(event, fn)
        for _, name in ipairs(type(event) == "table" and event or { event }) do
            if name == "CVAR_UPDATE" then watchers[#watchers + 1] = fn end
        end
        return { RegisterEvent = function() end, UnregisterAllEvents = function() end }
    end,
    RefreshOptionsWindow = function() refreshed = refreshed + 1 end,
}, { __index = function(_, key)
    if type(key) == "string" and key:match("^%u") then return function() end end
end })
assert(loadfile(ROOT .. "/UI/HelpButtons.lua"))("ClassicUIForever", ns)
local tips = modules.hideHelpTips
Check(type(tips) == "table" and type(tips.apply) == "function" and type(tips.restore) == "function", "the Hide help tips module is registered")

-- The line of Core/Core.lua that writes the game's setting as the box changes, run as written.
local core = assert(io.open(ROOT .. "/Core/Core.lua")):read("a")
local line = core:match('\n(    if key == "hideHelpTips" then [^\n]+)\n')
Check(line ~= nil, "Core.lua's KeyEffects holds the write for hideHelpTips")
local KeyEffect = assert(load("local key = ...\n" .. (line or ""), "KeyEffects", "t", setmetatable({ ns = ns }, { __index = _G })))
-- A click on the box: the setting, the write, then the options pass (the module's apply or restore).
local function Click(on)
    ns.db.hideHelpTips = on
    KeyEffect("hideHelpTips")
    if on then tips.apply() else tips.restore() end
end

if tips then
    -- A load with the game's tips on: the box reads off and nothing is written.
    cvars.hideHelptips = "0"
    tips.restore()
    Check(ns.db.hideHelpTips == false and #writes == 0, "at a load the box reads the game's setting (tips on) and writes nothing")
    -- A load of a player who turned the tips off themselves: the box reads on; their setting is not touched.
    cvars.hideHelptips = "1"
    ns.db.hideHelpTips = false
    tips.restore()
    Check(ns.db.hideHelpTips == true and #writes == 0 and cvars.hideHelptips == "1",
        "a player's own tips-off setting is kept at a load: the box reads on, nothing written")
    Check(refreshed >= 1, "the options window is told when the box changes under it")

    -- The box unticked, then ticked: the game's setting follows.
    Click(false)
    Check(cvars.hideHelptips == "0" and writes[#writes][1] == "hideHelptips" and writes[#writes][2] == "0", "unticked: the game's setting goes to 0")
    local up = Tip()
    active[up] = true
    Click(true)
    Check(cvars.hideHelptips == "1" and ns.db.hideHelpTips == true, "ticked: the game's setting goes to 1 and the box stays on")
    Check(up.alpha == 0 and up.mouse == false and up.CloseButton.mouse == false and up.OkayButton.mouse == false,
        "a tip already up is faded and takes no clicks, its buttons neither")
    Click(false)
    Check(up.alpha == 1 and up.mouse == true and up.CloseButton.mouse == true, "unticked again: that tip is back and takes clicks")

    -- Changed elsewhere (the game's settings, another addon): the box follows, and a tip up then is faded.
    local n = #writes
    SetGame("hideHelptips", "1")
    Check(ns.db.hideHelpTips == true and #writes == n and up.alpha == 0, "changed elsewhere: the box follows, the tip fades, nothing is written back")
    SetGame("hideHelptips", "0")
    Check(ns.db.hideHelpTips == false and up.alpha == 1, "and back")
    SetGame("mapFade", "1")
    Check(ns.db.hideHelpTips == false, "another setting's change leaves the box alone")

    -- The game's tutorial pointers. One up as the box is ticked goes at once; one shown later never appears; both come
    -- back as it is unticked, each part taking the mouse only if it did before.
    local first = Pointer(true)
    TutorialPointerFrame:Show(first)
    Check(first.alpha == 1, "with the box off a tutorial pointer is left alone")
    Click(true)
    Check(first.alpha == 0 and first.mouse == false, "ticked: the tutorial pointer already up is faded and takes no clicks")
    local second = Pointer(false)
    TutorialPointerFrame:Show(second)
    Check(second.alpha == 0, "a pointer the game shows while the box is on is faded as it shows")
    Check(hooks == 2, "the pointers' Show and the help tips' Show are each hooked once (" .. hooks .. ")")
    Click(false)
    Check(first.alpha == 1 and first.mouse == true and first.Content.mouse == false,
        "unticked: the pointers are back, the mouse as each part had it")
    Check(second.alpha == 1 and second.mouse == false, "a pointer that never took the mouse does not take it now")
    local third = Pointer(false)
    TutorialPointerFrame:Show(third)
    Check(third.alpha == 1, "with the box off again a new pointer shows")
    -- The game reuses a pointer it retired: still out of sight while the box is on, back when it goes off.
    Click(true)
    TutorialPointerFrame.InUseFrames = {}
    TutorialPointerFrame:Show(first)
    Check(first.alpha == 0 and hooks == 2, "a reused pointer stays out of sight while the box is on (" .. hooks .. " hooks)")
    SetGame("hideHelptips", "0")
    Check(first.alpha == 1, "and the game's setting turned off elsewhere gives the pointers back too")
    -- A client with no tutorial pointers at all: no error.
    local kept = TutorialPointerFrame
    TutorialPointerFrame = nil
    Check(pcall(Click, true) and pcall(Click, false), "a client without tutorial pointers: nothing breaks")
    TutorialPointerFrame = kept

    -- A client that does not know the setting: the box is left as it is, no error.
    cvars.hideHelptips = nil
    ns.db.hideHelpTips = true
    Check(pcall(tips.apply) and ns.db.hideHelpTips == true, "a client without the setting leaves the box as it is")

    -- Such a client (retail 12.x, the author's 2026-12-08: the option ticked, the talent points box drawn whole): the box
    -- alone decides. The tip and pointer up fade as it is ticked, one shown later fades as it shows, all come back.
    noSetting = true
    Click(false)
    wipe(active)
    TutorialPointerFrame.InUseFrames = {}
    local tip, pointer = Tip(), Pointer(true)
    active[tip] = true
    TutorialPointerFrame:Show(pointer)
    tips.restore()
    Check(ns.db.hideHelpTips == false and tip.alpha == 1 and pointer.alpha == 1, "no game setting, the box off: tips and pointers stay")
    Click(true)
    Check(cvars.hideHelptips == nil and ns.db.hideHelpTips == true, "no game setting: ticked, the box stays on (nothing reads it back off)")
    Check(tip.alpha == 0 and tip.mouse == false and pointer.alpha == 0 and pointer.mouse == false,
        "no game setting, the box on: the tip and the pointer up are faded and take no clicks")
    local later = Tip()
    HelpTip:Show(later)
    Check(later.alpha == 0 and later.mouse == false, "a help tip the game shows later is faded as it shows")
    local laterPointer = Pointer(true)
    TutorialPointerFrame:Show(laterPointer)
    Check(laterPointer.alpha == 0, "a pointer the game shows later is faded as it shows")
    tips.apply()
    Check(ns.db.hideHelpTips == true and tip.alpha == 0, "a load with no game setting keeps the box on and the tips faded")
    Click(false)
    Check(tip.alpha == 1 and later.alpha == 1 and pointer.alpha == 1 and laterPointer.alpha == 1 and tip.mouse == true,
        "unticked: every tip and pointer is back and takes clicks")
    local after = Tip()
    HelpTip:Show(after)
    Check(after.alpha == 1, "with the box off a new tip shows")
    noSetting = false
end

-- Another key's change writes nothing to the tips' setting.
local n = #writes
KeyEffect("hideHelpButtons")
Check(#writes == n, "another box's change does not write the tips' setting")

if failed > 0 then
    print("help tips: " .. failed .. " failed")
    os.exit(1)
end
print("help tips: ok")
