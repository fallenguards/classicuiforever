-- Offline test under Lua 5.4: the game's party buff window (PartyMemberBuffTooltip) goes with the party frame it hangs
-- on (Modules/ClassicUIForever_Windows/Tooltips.lua PartyBuffsGone). The game shows it from a party frame's hover and
-- hides it at the hover's end; a frame hidden under the mouse sends no end, so leaving a group in a fight with the
-- mouse on a party member left the window up (the author's snip, 2026-12-03).
-- Run from the addon root: lua tools/tests/party_buffs_gone_test.lua (CI runs every tools/tests/*_test.lua).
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

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Windows/Tooltips.lua", "r"))
local source = handle:read("a"):gsub("\r\n", "\n")
handle:close()
local first = source:find("local function PartyBuffsGone()", 1, true)
local last = first and source:find("\nend)\n", first, true)
assert(first and last, "PartyBuffsGone and its login hook are in Tooltips.lua")

UIParent = { IsVisible = function() return true end }
local secret = {}
local attached, atLogin
local ns = {
    IsSecret = function(value) return value == secret end,
    EventFrame = function(event, fn) if event == "PLAYER_LOGIN" then atLogin = fn end end,
    Sched = { Attach = function(host, spec) attached = { host = host, spec = spec } end },
}
local function Member(visible)
    return { IsVisible = function() return visible end }
end
local anchor, hides, pointFails = Member(true), 0, false
PartyMemberBuffTooltip = {
    GetPoint = function()
        if pointFails then error("forbidden") end
        return "TOPLEFT", anchor, "TOPLEFT", 47, -30
    end,
    Hide = function() hides = hides + 1 end,
}
assert(load("local ns = ...\n" .. source:sub(first, last + 5), "@Modules/ClassicUIForever_Windows/Tooltips.lua"))(ns)

Check(attached == nil and type(atLogin) == "function", "nothing is hung on the window before login")
atLogin()
Check(attached and attached.host == PartyMemberBuffTooltip and attached.spec.every == 0 and type(attached.spec.fn) == "function",
    "at login the watch hangs on the window itself: it runs only while the window is up")
local Gone = attached.spec.fn

Gone()
Check(hides == 0, "its party frame in view: the window stays")
anchor = Member(false)
Gone()
Check(hides == 1, "its party frame hidden under the mouse: the window goes")
anchor, hides = UIParent, 0
Gone()
Check(hides == 0, "hung on the screen, not a party frame: left alone")
anchor = secret
Gone()
Check(hides == 0, "an answer the game keeps secret: left alone")
anchor, pointFails = Member(false), true
Check(pcall(Gone) and hides == 0, "a question the game refuses: no error, left alone")
pointFails = false
anchor = { IsVisible = function() error("forbidden object") end }
Check(pcall(Gone) and hides == 0, "a frame that refuses the question: no error, left alone")

-- No such window on this client: the login hook does nothing.
PartyMemberBuffTooltip, attached = nil, nil
atLogin()
Check(attached == nil, "a client without the window: nothing is hung")

if failed > 0 then
    print(string.format("party buffs gone: %d failed", failed))
    os.exit(1)
end
print("party buffs gone: ok")
