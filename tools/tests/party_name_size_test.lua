-- lua tools/tests/party_name_size_test.lua
-- luacheck: std lua54
local root = (arg[0]:match("^(.*[/\\])tools[/\\]tests[/\\]") or "./")
local active, combat = {}, false
local function noop() end
local function anchor(name, _, _, _, _, y) name.y = y end
local function member(height)
    local name = { height = height, edits = 0 }
    function name:GetFont() return "client", self.height, "OUTLINE" end
    function name:SetTextHeight(h)
        assert(not combat)
        self.height, self.edits = h, self.edits + 1
    end
    function name:SetWidth(w) self.width = w end
    return { Name = name, GetFrameLevel = function() return 2 end }
end
local db = { partyNameSize = 0, unitNameSize = 13, unitFrameParty = true }
local party = { PartyMemberFramePool = { EnumerateActive = function() return pairs(active) end } }
local uf = { active = true, frames = {}, taken = {}, On = function() return db.unitFrameParty end,
    Busy = function() return combat end, BarBg = noop, Host = noop, Update = noop, DressGlow = noop, HideHost = noop }
local ns = { UF = uf, db = db, SetPointOnce = anchor, SetPointIf = anchor, Dress = noop, FadeKeys = noop,
    Path = noop, DrainBronze = noop, UndrainBronze = noop, IsSecret = function() return false end,
    Near = function(a, b, tol) return math.abs(a - b) < tol end,
    CreateBar = function() return { SetStatusBarColor = noop } end }
local env = setmetatable({ PartyFrame = party }, { __index = _G })
assert(loadfile(root .. "Modules/ClassicUIForever_UnitFrames/PartyPetFrames.lua", "t", env))("ClassicUIForever", ns)
local first, second = member(9), member(11)
active[first], active[second] = true, true
uf.SkinParty()
assert(first.Name.edits == 0 and first.Name.y == -7, "the default keeps the client's size and spot")
ns.SetPartyNameSize(3)
assert(first.Name.height == 12 and second.Name.height == 14 and db.unitNameSize == 13, "only party names grow")
assert(first.Name.y == -4 and first.Name.width == 0, "extra height grows up, clear of the health bar")
uf.SkinParty()
assert(first.Name.edits == 1 and second.Name.height == 14, "no drift or repeated resize")
local third = member(10)
active[second], active[third] = nil, true
uf.SkinParty()
assert(third.Name.height == 13, "a new member gets the saved size")
combat = true
ns.SetPartyNameSize(99)
assert(db.partyNameSize == 8 and first.Name.height == 12, "clamped and deferred in combat")
combat = false
uf.SkinParty()
assert(first.Name.height == 17, "the next skin applies the pending choice")
first.Name.height = 10
uf.SkinParty()
assert(first.Name.height == 18, "a new client font becomes the base")
ns.SetPartyNameSize(-99)
assert(first.Name.height == 8 and first.Name.y == -7, "small names stay in the original spot")
ns.SetPartyNameSize(0)
assert(first.Name.height == 10 and third.Name.height == 10, "zero restores each size")
ns.SetPartyNameSize(4)
db.unitFrameParty = false
uf.RestoreParty()
uf.SkinParty()
ns.SetPartyNameSize(2)
assert(first.Name.height == 10 and first.Name.y == -7 and second.Name.height == 11, "hand back active and pooled names")
print("party name size: ok")
