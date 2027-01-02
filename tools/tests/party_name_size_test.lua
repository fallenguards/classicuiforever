-- lua tools/tests/party_name_size_test.lua
-- luacheck: std lua54
local root = (arg[0]:match("^(.*[/\\])tools[/\\]tests[/\\]") or "./")
local active, combat, families = {}, false, {}
local function noop() end
local function anchor(name, point, _, _, x, y)
    assert(not combat)
    name.point, name.x, name.y = point, x, y
end
local base = { chinese = 16 }
local function member(height)
    local original = { chinese = height }
    local name = { original = original, font = original, edits = 0, wrap = true, nonSpaceWrap = true, lines = 0 }
    function name:GetFontObject() return self.font end
    function name:GetFont() return "client", self.font.chinese, "OUTLINE" end
    function name.SetTextHeight() error("stretching a rasterized name produces jagged text") end
    function name:SetWidth(w) self.width = w end
    function name:SetHeight(h) self.height = h end
    function name:GetWidth() return self.width or 57 end
    function name:GetHeight() return self.height or 12 end
    function name:CanWordWrap() return self.wrap end
    function name:CanNonSpaceWrap() return self.nonSpaceWrap end
    function name:GetMaxLines() return self.lines end
    function name:SetWordWrap(value) self.wrap = value end
    function name:SetNonSpaceWrap(value) self.nonSpaceWrap = value end
    function name:SetMaxLines(value) self.lines = value end
    return { Name = name, GetFrameLevel = function() return 2 end }
end
local db = { partyNameSize = 0, unitNameSize = 13, partyValueSize = 11, unitFrameParty = true }
local party = { PartyMemberFramePool = { EnumerateActive = function() return pairs(active) end } }
local uf = { active = true, frames = {}, taken = {}, On = function() return db.unitFrameParty end,
    BarBg = noop, Host = noop, Update = noop, DressGlow = noop, HideHost = noop }
function uf.Busy()
    if combat then uf.combatPending = true end
    return combat
end
local ns = { UF = uf, db = db, SetPointOnce = anchor, SetPointIf = anchor, Dress = noop, FadeKeys = noop,
    Path = noop, DrainBronze = noop, UndrainBronze = noop, IsSecret = function() return false end,
    Near = function(a, b, tol) return math.abs(a - b) < tol end, Safe = function(v, fallback) return v or fallback end,
    CreateBar = function() return { SetStatusBarColor = noop } end }
function ns.FontFamily(font, size)
    assert(font == base and size >= 7 and size <= 18 and size == math.floor(size))
    families[size] = families[size] or { chinese = size }
    return families[size]
end
function ns.SetFontFamily(text, font)
    assert(not combat)
    text.font, text.edits = font, text.edits + 1
end
local env = setmetatable({ PartyFrame = party, GameFontNormalSmall = base,
    InCombatLockdown = function() return combat end }, { __index = _G })
assert(loadfile(root .. "Modules/ClassicUIForever_UnitFrames/PartyPetFrames.lua", "t", env))("ClassicUIForever", ns)
local first, second = member(16), member(11)
active[first], active[second] = true, true
uf.SkinParty()
local name = first.Name
assert(name.font.chinese == 10 and second.Name.font.chinese == 10, "classic 10 even on a large native Chinese font")
assert(name.point == "BOTTOMLEFT" and name.y == -18 and name.x == 49, "keep one point above the health bar")
for _, offset in ipairs({ -2, 0, 3 }) do
    db.partyNameSize = offset
    uf.SkinParty()
    assert(ns.PartyNameSize() == 10 + offset and name.font.chinese == ns.PartyNameSize(), "legacy values match the stepper")
end
local edits = name.edits
uf.SkinParty()
assert(name.edits == edits, "no compounding or repeated writes")
-- All three Blizzard party art layouts reapply a 56/57 point width after the first skin.
for _, width in ipairs({ 57, 56, 57 }) do
    name.width, name.wrap, name.nonSpaceWrap, name.lines = width, true, true, 0
    uf.KeepParty()
    assert(name.width == 0 and not name.wrap and not name.nonSpaceWrap and name.lines == 1,
        "无聊杀杀妖 must fit in a single auto-width line even after UpdateArt")
end
ns.SetPartyNameSize(11)
assert(name.font.chinese == 11 and db.partyNameSize == 1 and ns.PartyNameSize() == 11)
assert(db.unitNameSize == 13 and db.partyValueSize == 11, "other sizes stay independent")
name.font = base
uf.KeepParty()
assert(name.font.chinese == 11, "repair a font-only reset without relaying the party")
local third = member(14)
active[second], active[third] = nil, true
uf.SkinParty()
assert(third.Name.font.chinese == 11, "newly joined players use the saved size")
combat = true
uf.KeepParty()
assert(not uf.combatPending, "checking an unchanged name in combat must not queue a full redraw")
ns.SetPartyNameSize(99)
assert(uf.combatPending and db.partyNameSize == 8 and name.font.chinese == 11, "clamp and defer in combat")
combat = false
uf.SkinParty()
assert(name.font.chinese == 18 and name.y == -18, "the pending choice grows upwards")
ns.SetPartyNameSize(-99)
assert(name.font.chinese == 7 and name.y == -18)
ns.SetPartyNameSize(0)
assert(name.font.chinese == 10 and ns.PartyNameSize() == 10 and db.partyNameSize == 0, "click the number to reset")
ns.SetPartyNameSize(14)
db.unitFrameParty = false
uf.RestoreParty()
uf.SkinParty()
ns.SetPartyNameSize(12)
assert(name.font == name.original and second.Name.font == second.Name.original and third.Name.font == third.Name.original,
    "hand back active and pooled font objects")
assert(name.width == 57 and name.height == 12, "restore the original text box")
assert(name.wrap and name.nonSpaceWrap and name.lines == 0, "give back the client's original wrapping rules")

-- Clients without font families use the same file and flags at the requested point size.
db.unitFrameParty = true
active[third] = nil
ns.FontFamily = noop
function name:SetFont(file, size, flags)
    assert(file == "client" and flags == "OUTLINE" and not combat)
    self.font = { chinese = size }
end
uf.SkinParty()
assert(name.font.chinese == 12)
ns.SetPartyNameSize(7)
assert(name.font.chinese == 7 and db.partyNameSize == -3)
uf.RestoreParty()
assert(name.font == name.original)
print("party name size: real font families, legacy offsets, stable baseline, combat and reset OK")
