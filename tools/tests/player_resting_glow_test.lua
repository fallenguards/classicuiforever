-- Exercise both ways PlayerFrame shows the same gold / red pulse, with the real status keeper and toggle.
-- Run from the addon root: lua tools/tests/player_resting_glow_test.lua
-- luacheck: std lua54

local root = (arg[0]:match("^(.-)tools[/\\]tests[/\\]") or "")
local function noop() end
local function shown(t, on) t.shown = on end
local function alpha(t, a) t.alpha = a end
local function path(obj, ...)
    for i = 1, select("#", ...) do obj = obj and obj[select(i, ...)] end
    return obj
end

local resting, combat, thick, secret = true, false, false, {}
local function texture()
    return {
        shown = true, green = 0.88, alpha = 0.6,
        SetParent = noop, SetDesaturated = noop, SetBlendMode = noop,
        GetVertexColor = function(t) return 1, t.green, 0.1 end,
        SetVertexColor = function(t, _, g) t.green = g end,
        SetTexture = function(t, file) t.file = file end,
        IsShown = function(t) return t.shown end,
        GetAlpha = function(t) return t.alpha end,
        Hide = function(t) t.shown = false end,
    }
end
local status, rest, attack, ring = texture(), texture(), texture(), texture()
local frame = { PlayerFrameContainer = {}, fcui = { statusRing = ring }, PlayerFrameContent = {
    PlayerFrameContentMain = { StatusTexture = status }, PlayerFrameContentContextual = {} } }
local env = setmetatable({
    PlayerFrame = frame, IsResting = function() return resting end,
    UnitAffectingCombat = function() return combat end,
}, { __index = _G })
local keepers, toggles, pulse = {}, {}, nil
local uf = { active = true, frames = {}, On = function() return true end, Busy = function() return false end,
    Keeper = function(k, f) keepers[k] = f end, Thick = function() return thick and "name" or nil end,
    ThickSheet = noop, DressGlow = noop, BuildBars = function() return {}, {}, {} end, PlaceName = noop,
    PlaceLevel = noop, FadePvpCircle = noop, FadePvpBadges = noop, Update = noop }
local ns = {
    UF = uf, db = {}, NewFrame = noop, OnToggle = function(f) toggles[#toggles + 1] = f end,
    Path = path, IsSecret = function(v) return v == secret end, AnySecret = function(_, _, g) return g == secret end,
    DruidManaShown = function() return false end, Fade = noop, FadeCircles = noop, FadeKeys = noop,
    SetAlphaIf = alpha, SetShownIf = shown,
    Dress = function(t, file) if t then t:SetTexture(file) end end,
    DressNew = function(_, _, spec)
        return ({ rest = rest, attack = attack, statusRing = ring })[spec.own] or {}
    end,
    Sched = { OnFrame = function(_, job)
        pulse = job
        job.Wake, job.Sleep = noop, noop
        return job
    end },
}
assert(loadfile(root .. "Modules/ClassicUIForever_UnitFrames/PlayerFrame.lua", "t", env))("ClassicUIForever", ns)

local function toggle(key, value)
    ns.db[key] = value
    for _, fn in ipairs(toggles) do fn(key) end
end
local function check(want, what)
    keepers["player.status"]()
    pulse.fn(pulse)
    assert(rest.shown == (resting and not combat), what .. ": independent rest icon")
    if thick then
        assert(status.file == nil and ring.shown == want, what .. ": status ring")
        if want and status.green ~= secret then assert(ring.green == status.green and ring.alpha == status.alpha) end
    else
        assert((status.file == "playerStatus") == want and not ring.shown, what .. ": status texture")
    end
end

for _, mode in ipairs({ false, true }) do
    thick = mode
    uf.SkinPlayer()
    check(true, "default")
    toggle("hideRestGlow", true)
    check(false, "hide only resting gold")
    combat, status.green = true, 0
    check(true, "red attack even in a rested area")
    toggle("hideCombatGlow", true)
    check(false, "both disabled")
    combat, status.green = false, 0.88
    check(false, "back to rest")
    toggle("hideRestGlow", false)
    check(true, "combat switch leaves gold alone")
    resting, combat, status.green = false, true, 0
    check(false, "combat switch still works")
    toggle("hideCombatGlow", false)
    check(true, "restore red in combat")
    resting, combat, status.green = true, false, 0.88
    toggle("hideRestGlow", true)
    check(false, "back in town")
    resting = false
    check(true, "leaving town restores the file")
    local last = ring.green
    resting, status.green = true, secret
    check(true, "unknown colour is left alone")
    assert(ring.green == last, "never copy a secret colour")
    status.green = 0.88
    toggle("hideRestGlow", false)
    check(true, "restore gold")
end
print("player resting glow: ok")
