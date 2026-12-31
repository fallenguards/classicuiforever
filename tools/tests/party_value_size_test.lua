-- lua tools/tests/party_value_size_test.lua
-- luacheck: std lua54
local root = (arg[0]:match("^(.*[/\\])tools[/\\]tests[/\\]") or "./") .. "Modules/ClassicUIForever_UnitFrames/"
local function font(file, size, flags)
    local obj = {}
    function obj.GetFont() return file, size, flags end
    function obj.SetFont(_, f, s, o) file, size, flags = f, s, o end
    return obj
end
local env = setmetatable({ TextStatusBarText = font("client", 9, ""), NumberFontNormal = font("classic", 14, "OUTLINE") },
    { __index = _G })
env._G = env
function env.CreateFont(name) env[name] = font() return env[name] end
local modules = {}
local ns = { RegisterModule = function(k, m) modules[k] = m end }
assert(loadfile(root .. "StatusFont.lua", "t", env))("ClassicUIForever", ns)
ns.db = { partyValueSize = 0, partyNameSize = 2, unitNameSize = 11 }
local function check(obj, file, size, flags)
    local f, s, o = obj:GetFont()
    assert(f == file and s == size and o == flags, tostring(f) .. " at " .. tostring(s))
end
local party, pet = env.ForeverClassicUISmallBarText, env.ForeverClassicUIPetBarText
assert(ns.PartyValueSize() == 9)
modules.classicStatusFont.apply()
assert(ns.PartyValueSize() == 10, "display the current default, not the saved zero")
check(party, "classic", 10, "OUTLINE")
check(pet, "classic", 14, "OUTLINE")
ns.SetPartyValueSize(13)
check(party, "classic", 13, "OUTLINE")
check(pet, "classic", 13, "OUTLINE")
check(env.TextStatusBarText, "classic", 14, "OUTLINE")
assert(ns.db.partyNameSize == 2 and ns.db.unitNameSize == 11, "name sizes stay independent")
modules.classicStatusFont.restore()
check(party, "client", 13, "")
check(pet, "client", 13, "")
check(env.TextStatusBarText, "client", 9, "")
ns.SetPartyValueSize(99)
assert(ns.db.partyValueSize == 18)
ns.SetPartyValueSize(-2)
assert(ns.db.partyValueSize == 7)
ns.SetPartyValueSize(0)
check(party, "client", 9, "")
check(pet, "client", 9, "")
modules.classicStatusFont.apply()
check(party, "classic", 10, "OUTLINE")
check(pet, "classic", 14, "OUTLINE")
ns.db.partyValueSize = 12
modules.classicStatusFont.apply()
check(party, "classic", 12, "OUTLINE")
check(pet, "classic", 12, "OUTLINE")
-- The live layouts feed the same offsets to the regular and hover texts.
local calls, classic = {}, true
local function noop() end
local function bar() return { SetSize = noop, GetStatusBarTexture = noop, SetStatusBarColor = noop } end
local function frame() return { SetSize = noop, GetFrameLevel = function() return 2 end } end
local member = frame()
member.HealthBarContainer, member.ManaBar, member.unit = { HealthBar = bar() }, bar(), "party1"
env.PartyFrame = { PartyMemberFramePool = { EnumerateActive = function() return pairs({ [member] = true }) end } }
env.PetFrame, env.PetFrameHealthBar, env.PetFrameManaBar = frame(), bar(), bar()
ns.UF = { active = true, frames = {}, taken = {}, On = function() return true end, Busy = function() return false end,
    BarBg = noop, Host = noop, Update = noop, DressGlow = noop, KeepBar = noop, Cover = noop, AttachOverlays = noop,
    BarTexts = function(_, _, _, _, offsets, _, _, unit, power)
        calls[unit .. (power and "Power" or "Health")] = offsets
    end }
ns.SetPointOnce, ns.SetLevelIf, ns.SetBarFill, ns.Fade, ns.Dress, ns.DrainBronze = noop, noop, noop, noop, noop, noop
ns.CreateBar, ns.ClassicFonts = bar, function() return classic end
ns.OwnFrame = function() return { SetAllPoints = noop } end
ns.Path = function(obj, ...)
    for i = 1, select("#", ...) do obj = obj and obj[select(i, ...)] end
    return obj
end
assert(loadfile(root .. "PartyPetFrames.lua", "t", env))("ClassicUIForever", ns)
ns.SetPartyValueSize(18)
for _, kind in ipairs({ "party1", "pet" }) do
    local health, power = calls[kind .. "Health"], calls[kind .. "Power"]
    assert(env[health.font] == (kind == "party1" and party or pet) and health.font == power.font)
    for i = 1, 3 do
        assert(power[i][3] < -5 and health[i][3] == 0, "large values clear the other row")
    end
end
ns.SetPartyValueSize(0)
assert(calls.party1Power[1][3] == 0 and calls.petPower[1][3] == -5, "original positions after a reset")
classic = false
ns.SetPartyValueSize(13)
assert(env[calls.petHealth.font] == party and env[calls.petPower.font] == party)
assert(calls.petPower[1][3] < 0)
ns.SetPartyValueSize(0)
assert(calls.petPower[1][3] == 0)
print("party and pet health and power sizes: ok")
