-- Offline test under Lua 5.4 for chat tabs and the typing box frame on hover (#376): the real Core/Util.lua and
-- ChatHover.lua. With the typing box open for a whisper in a battleground or raid the game keeps the box's shown state
-- and place from addons; the hover check tested those readings and stopped after the errors.
-- Run from the addon root (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

-- A kept reading: the game refuses a test of it, which plain Lua cannot; a reading made after one was tested is counted.
local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
local asked = {}
local function Region(kind)
    local r = { kind = kind, alpha = 1 }
    function r:IsObjectType(k) return k == self.kind end
    return r
end
-- A chat window or its typing box: each reading is what the test sets, and is counted.
local function Widget(name)
    local w = { name = name, read = { IsVisible = false, IsMouseOver = false, HasFocus = false }, regions = {} }
    for _, method in ipairs({ "IsVisible", "IsMouseOver", "HasFocus" }) do
        w[method] = function(self)
            asked[#asked + 1] = name .. ":" .. method
            return self.read[method]
        end
    end
    function w:GetRegions() return table.unpack(self.regions) end
    return w
end

local chat, box, tab = Widget("chat"), Widget("box"), Widget("tab")
local tabText, boxEdge = Region("FontString"), Region("Texture")
tab.regions, box.regions = { tabText }, { boxEdge }
chat.editBox, chat.isDocked = box, false

local active, job
local ns = {
    EMPTY = {}, db = { hideChatButtons = true, hideChatButtonsHover = true },
    MM = { ShowState = function() return "hover" end },
    FadeTo = function(region, alpha) region.alpha = alpha end,
    OnToggle = function() end,
    Sched = { Job = function(spec)
        job = { fn = spec.fn, Wake = function() end, Sleep = function() end }
        return job
    end },
}
local handler
local world = setmetatable({
    issecretvalue = function(v) return v == SECRET end,
    CHAT_FRAMES = { "ChatFrame1" }, ChatFrame1 = chat, ChatFrame1Tab = tab, ChatFrame1EditBox = box,
    ChatFrameUtil = { GetActiveWindow = function() return active end },
    CreateFrame = function()
        return { SetScript = function(_, _, fn) handler = fn end, RegisterEvent = function() end,
            UnregisterAllEvents = function() end }
    end,
}, { __index = _G })
rawset(world, "_G", world)
assert(loadfile(ROOT .. "/Core/Util.lua", "t", world))("ClassicUIForever", ns)
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Chat/ChatHover.lua", "t", world))("ClassicUIForever_Chat", ns)

-- The game's own calls: the login event, then the hover check's turn on the scheduler.
handler(nil, "PLAYER_LOGIN")
local function Turn(chatRead, boxRead, inUse)
    chat.read, box.read, active = chatRead, boxRead, inUse and box or nil
    asked = {}
    local ok, err = pcall(job.fn)
    return ok, err
end
-- A reading made on a widget after its shown state came back kept means that kept value was tested.
local function TestedKept(name)
    local seen = false
    for _, what in ipairs(asked) do
        if what == name .. ":IsVisible" then seen = true elseif seen and what:find("^" .. name .. ":") then return true end
    end
    return false
end

local PLAIN_AWAY = { IsVisible = true, IsMouseOver = false, HasFocus = false }
local CLOSED = { IsVisible = false, IsMouseOver = false, HasFocus = false }
local KEPT = { IsVisible = SECRET, IsMouseOver = SECRET, HasFocus = SECRET }

Turn(PLAIN_AWAY, CLOSED, false)
Check(tabText.alpha == 0 and boxEdge.alpha == 0, "the mouse away and the typing box closed: tab and box frame faded")

Turn({ IsVisible = true, IsMouseOver = true, HasFocus = false }, CLOSED, false)
Check(tabText.alpha == 1 and boxEdge.alpha == 1, "the mouse over the chat window: tab and box frame shown")

Turn(PLAIN_AWAY, { IsVisible = true, IsMouseOver = false, HasFocus = true }, true)
Check(tabText.alpha == 1 and boxEdge.alpha == 1, "the typing box in use: tab and box frame shown")

local ok = Turn(PLAIN_AWAY, KEPT, true)
Check(ok and not TestedKept("box"), "a whisper reply where the box is kept from addons: no kept reading is tested")
Check(tabText.alpha == 1 and boxEdge.alpha == 1, "  and the box in use still shows tab and box frame")

ok = Turn(PLAIN_AWAY, KEPT, false)
Check(ok and not TestedKept("box"), "that box closed again, still kept from addons: no kept reading is tested")
Check(tabText.alpha == 0 and boxEdge.alpha == 0, "  and tab and box frame fade again")

Turn(PLAIN_AWAY, { IsVisible = true, IsMouseOver = SECRET, HasFocus = false }, false)
Check(tabText.alpha == 0 and boxEdge.alpha == 0, "a box whose place alone is kept, not in use: tab and box frame faded")

ok = Turn(KEPT, CLOSED, false)
Check(ok and not TestedKept("chat"), "a chat window kept from addons: no kept reading is tested")
Check(tabText.alpha == 0 and boxEdge.alpha == 0, "  and tab and box frame stay faded")

Turn(PLAIN_AWAY, KEPT, false)
Check(ns.ChatButtonFaded("all") == true, "Hide chat buttons on hover: the buttons stay faded beside a kept box not in use")
Turn(PLAIN_AWAY, KEPT, true)
Check(ns.ChatButtonFaded("all") == false, "  and show beside a kept box in use")

-- A client without the game's note of the box in use reads the box as before.
world.ChatFrameUtil = nil
Turn(PLAIN_AWAY, { IsVisible = true, IsMouseOver = false, HasFocus = true }, false)
Check(tabText.alpha == 1 and boxEdge.alpha == 1, "no note of the box in use from the game: a focused box still shows them")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("all checks passed")
