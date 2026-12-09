-- Offline test under Lua 5.4 for the nameplates' "Cast bar" option (Modules/ClassicUIForever_Nameplates/NamePlates.lua
-- CastOurs). A player's report 2026-12-09: our nameplate cast bar overlapped another nameplate addon's (both dress the
-- game's one cast bar). Off, nothing of ours touches a plate's cast bar or its place: the game and that addon have it.
-- It turns at the next /reload (Core/Defaults.lua RELOAD_KEYS), so it is never half undone.
-- Run from the addon root: lua tools/tests/plate_cast_release_test.lua (CI runs every tools/tests/*_test.lua).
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

local function Read(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end

local source = Read("Modules/ClassicUIForever_Nameplates/NamePlates.lua")
local last = source:find("-- From our passes, never a client hook", 1, true)
assert(last, "the layout code is in the file")
local chunk = source:sub(1, last - 1) .. "\nreturn NP, Layout, LayCast, CastLayout"

local function Region()
    local r = { alpha = 1 }
    for _, m in ipairs({ "Hide", "Show", "SetShown", "SetIgnoreParentAlpha", "SetColorTexture", "SetAllPoints",
        "SetDrawLayer", "SetText", "SetTextColor", "SetSize", "SetTexture", "SetAtlas", "SetPoint", "ClearAllPoints",
        "SetWidth", "SetJustifyH", "SetVertexColor", "SetBlendMode", "SetMinMaxValues", "SetValue" }) do
        r[m] = function() end
    end
    function r:GetAlpha() return self.alpha end
    function r:SetAlpha(a) self.alpha = a end
    return r
end

-- Every write our code makes, by the region it touches.
local writes = {}
local function Wrote(region)
    if type(region) == "table" then writes[region] = (writes[region] or 0) + 1 end
end
local castOurs = true
local function Own(frame, key)
    Wrote(frame)
    frame.fcui = frame.fcui or {}
    frame.fcui[key] = frame.fcui[key] or Region()
    return frame.fcui[key]
end
local ns = {
    db = {},
    Dress = function(region) Wrote(region) end,
    DressNew = function(parent, _, spec) return Own(parent, spec.own) end,
    FadeKeys = function(owner, keys, alpha)
        Wrote(owner)
        for _, key in ipairs(keys) do if owner[key] then owner[key]:SetAlpha(alpha or 0) end end
    end,
    IsSecret = function() return false end,
    IsForbidden = function() return false end,
    OnToggle = function() end,
    OwnTexture = function(frame, key) return Own(frame, key) end,
    GetCVar = function() return "1" end,
    Path = function() end,
    SkullLevel = function() return false end,
    ModuleSetting = function() return false end,
    ModuleInForce = function(key) if key == "plateCastBar" then return castOurs end return true end,
}
for _, name in ipairs({ "SetTwoPointsIf", "SetBarColorIf", "SetSizeIf", "SetPointIf", "SetAlphaIf", "SetScaleIf",
    "SetPointOnce", "SetShownIf" }) do
    ns[name] = function(region) Wrote(region) end
end
local env = setmetatable({ GetTime = function() return 0 end, wipe = function(t) for k in pairs(t) do t[k] = nil end end },
    { __index = _G })
local NP, Layout, LayCast, CastLayout = assert(load(chunk, "plates", "t", env))(nil, ns)
NP.active = true
NP.ClassColor = function() end
NP.TextShadow = function() end
NP.NameSize = function() end

local function Plate()
    local fill = Region()
    local health = { GetStatusBarTexture = function() return fill end, bgTexture = Region(), selectedBorder = Region() }
    function health:CreateFontString() return Region() end
    function health:CreateTexture() return Region() end
    local cast = { Background = Region(), Border = Region(), Icon = Region(), Text = Region(), casting = true }
    local castContainer = { castBar = cast }
    local container = { healthBar = health }
    return { HealthBarsContainer = container, CastBarsContainer = castContainer, selectionHighlight = Region() },
        cast, castContainer, container
end

-- Off: the plate is still ours, its cast bar and its place are not.
castOurs = false
local unitFrame, cast, castContainer, container = Plate()
Layout(unitFrame)
LayCast(castContainer, unitFrame)
CastLayout(unitFrame)
Check(writes[container] ~= nil, "off: the health bar is still ours")
Check(writes[cast] == nil and cast.fcui == nil, "off: nothing of ours written to the plate's cast bar ("
    .. tostring(writes[cast]) .. ")")
Check(writes[castContainer] == nil, "off: its container keeps the game's place, scale and size")
Check(cast.Border.alpha == 1 and cast.Background.alpha == 1, "off: the game's own cast art stays as drawn")

-- On (the default): dressed as before.
castOurs = true
writes = {}
unitFrame, cast, castContainer = Plate()
Layout(unitFrame)
Check(writes[cast] ~= nil and cast.fcui ~= nil and cast.fcui.castBorder ~= nil, "on: the plate's cast bar wears our look")
Check(writes[castContainer] ~= nil, "on: its container laid in our chain")
Check(cast.Border.alpha == 0, "on: the game's own cast border faded")

-- The rest of the file keeps its hands off too: cast events, the icon toggle and the restore.
Check(source:find("if not CastOurs() then return end\n        local unitFrame = unit and PlateFor(unit)", 1, true) ~= nil,
    "off: cast events relay nothing")
Check(source:find('key == "plateCastBeside" and CastOurs()', 1, true) ~= nil, "off: the icon toggle lays no cast bar")
Check(source:find('local cast = ours and ns.Path(unitFrame, "CastBarsContainer", "castBar") or nil', 1, true) ~= nil,
    "off: the restore leaves the cast bar alone")
local defaults = Read("Core/Defaults.lua")
Check(defaults:find("plateCastBar = true,", 1, true) ~= nil, "on by default")
Check(defaults:find('plateCastBar = { on = L["CORE_PLATE_CAST_BARS_TAKE"], off = L["CORE_PLATE_CAST_BARS_KEEP"] }', 1, true) ~= nil,
    "it turns either way at the next /reload, never half undone")

if failed > 0 then
    print(string.format("plate cast release: %d failed", failed))
    os.exit(1)
end
print("plate cast release: ok")
