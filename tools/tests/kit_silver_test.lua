-- Offline test under Lua 5.4 for the companion kit's silver calls (Core/API.lua): a companion's input boxes and client
-- art (LFG - How It Should Be's level boxes and the finder's settings gear) in Era silver whatever the theme, through
-- the same drains our own search boxes wear.
-- Run from the addon root: lua tools/tests/kit_silver_test.lua (CI runs every tools/tests/*_test.lua).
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

local drained, inputs = {}, {}
local ns = { social = {}, INPUT_GREY = 0.85, RED_STATES = {},
    DrainBronze = function(region, grey) drained[region] = grey end,
    DrainInput = function(box) inputs[box] = true end }
local env = setmetatable({}, { __index = _G })
assert(loadfile(ROOT .. "/Core/API.lua", "t", env))(nil, ns)
local kit
env.ForeverClassicUI_AttachSkin(function(k) kit = k end)

local box, gear = {}, {}
Check(type(kit.DrainInput) == "function" and type(kit.Silver) == "function", "the kit offers DrainInput and Silver")
if kit.DrainInput then kit.DrainInput(box) end
if kit.Silver then kit.Silver(gear) end
Check(inputs[box], "an input box drained as our own search boxes are")
Check(drained[gear] == 0.85, "a piece of client art drained to the input grey")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("kit_silver_test: ok")
