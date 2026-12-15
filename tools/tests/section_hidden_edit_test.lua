-- Offline test under Lua 5.4 for a hidden latency bar and key ring in edit mode (Modules/ClassicUIForever_ActionBars/
-- BandSection.lua, Band.lua B.PieceOff): as a hidden gryphon, off the band whether edit mode is open or not, so the bars
-- no longer move as it opens and shuts (the author, 2026-12-14: "why are my bars moving from edit mode to exiting edit
-- mode? ... why don't they act like gryphons"). In edit mode each shows a faded box right of the band, or at the place it
-- was dragged to, the box the one place that brings it back; shut, nothing of it shows. A shown piece is as before.
-- The real section file is loaded; the band and client are stubbed.
-- Run from the addon root: lua tools/tests/section_hidden_edit_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

local function Frame()
    local f = { shown = true, alpha = 1, points = {}, scripts = {}, mouse = true }
    function f.Show(self) self.shown = true end
    function f.Hide(self) self.shown = false end
    function f.SetShown(self, v) self.shown = v and true or false end
    function f.IsShown(self) return self.shown end
    function f.SetAlpha(self, a) self.alpha = a end
    function f.GetAlpha(self) return self.alpha end
    function f.ClearAllPoints(self) self.points = {} end
    function f.SetPoint(self, ...) self.points[#self.points + 1] = { ... } end
    function f.SetAllPoints(self, other) self.points = { { "ALL", other } } end
    function f.SetSize(self, w, h) self.w, self.h = w, h end
    function f.SetClampedToScreen() end
    function f.SetMovable() end
    function f.CreateTexture() return Frame() end
    function f.SetScript(self, k, fn) self.scripts[k] = fn end
    function f.EnableMouse(self, v) self.mouse = v end
    function f.IsMouseEnabled(self) return self.mouse end
    function f.SetFrameLevel() end
    function f.IsProtected() return false end
    return f
end

local editing = false
local db = { hideLatencyBar = false, hideKeyRing = false }
local art = Frame()
-- The section on the band while both show: latency at 600, the key ring beside it.
local plan = { tailStart = 600, tailU0 = 0, tailU1 = 45, width = 700 }
local B = {
    BAND_H = 43, BAND_RUN = {}, PIECES = { [5] = { key = "keyRing", band = { 0, 1 } } }, art = art,
    TAIL_WINDOW = 7, TAIL_SLOT = 31, KEYRING_W = 18, KEYRING_H = 18, shape = {},
}
function B.CurrentPlan() return plan end
function B.Seat() end
-- The real rule, as Band.lua has it: hidden by its box, edit mode or not.
local band = assert(io.open(ROOT .. "/Modules/ClassicUIForever_ActionBars/Band.lua")):read("a")
local rule = band:match("function B%.PieceOff%(key%)\n(.-)\nend\n")
Check(rule ~= nil, "B.PieceOff is found")
local env = setmetatable({ ns = { EditMode = { Live = function() return editing end } } }, { __index = _G })
env.ns.db = db
B.PieceOff = assert(load("local key = ...\n" .. (rule or ""), "PieceOff", "t", env))
function B.TailParts() return not B.PieceOff("hideLatencyBar"), not B.PieceOff("hideKeyRing") end
function B.KeyRingWithBags() return false end
function B.BagsFarEnd() return nil end
function B.BagsColumn() return nil end
function B.SelectionHandle(home) local h = Frame() h.home = home return h end
local latencyHome   -- the latency bar's home: the one given a tube
function B.MakeTube(home) latencyHome = home return Frame() end
function B.PlaceTube() end
function B.ReagentSquished() return false end
function B.ReagentSeen() end

local keyRing = Frame()
_G.KeyRingButton = keyRing
function B.KeyButton() return keyRing end
_G.UIParent = Frame()
_G.CreateFrame = function() return Frame() end
_G.InCombatLockdown = function() return false end

local ns = {
    L = setmetatable({}, { __index = function(_, k) return k end }), band = B, db = db,
    EditMode = { Live = function() return editing end, TakePick = function() end, GamePicked = function() return false end },
    Dress = function() end, SetLevelIf = function() end, SetScaleIf = function() end,
    SetAlphaIf = function(region, a) region:SetAlpha(a) end,
    SetPointOnce = function(region, ...) region:ClearAllPoints() region:SetPoint(...) end,
    SetPointIf = function(region, ...) region:ClearAllPoints() region:SetPoint(...) end,
    IsAt = function() return false end,
    ValidPlace = function(pos) return type(pos) == "table" end,
    Sched = { OnVisible = function() end, NextFrame = function() end,
        Attach = function() return { Wake = function() end, Sleep = function() end } end },
    SkinKeyRing = function() end, UnskinKeyRing = function() end, UnskinBagButton = function() end,
    SkinBagButton = function() end, AttachTip = function() end,
}
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandSection.lua"))("ClassicUIForever", ns)

local function Plan()
    local latency, key = B.TailParts()
    plan.tailStart = (latency or key) and 600 or nil
    return latency, key
end
local function Lay()
    Plan()
    B.LaySection(5)
end

-- Both shown, edit mode shut, then open: on the band, nothing changes.
Lay()
local latency, key = Plan()
Check(latency and key, "both shown: on the band")
editing = true
Lay()
local latency2, key2 = Plan()
Check(latency2 and key2 and keyRing:IsShown(), "both shown, edit mode open: on the band as before")

-- Both hidden: off the band with edit mode shut and open alike, so the bars do not move.
db.hideLatencyBar, db.hideKeyRing = true, true
editing = false
Lay()
local shutL, shutK = Plan()
editing = true
Lay()
local openL, openK = Plan()
Check(not shutL and not shutK and not openL and not openK, "hidden: off the band in and out of edit mode alike")
Check(not keyRing:IsShown(), "hidden, edit mode open: the key itself stays hidden")
local lh, kh = latencyHome, B.KeyRingHome()
Check(lh and lh:IsShown() and lh.alpha == 0.5, "hidden, edit mode open: the latency bar's box shows, faded")
Check(kh and kh:IsShown() and kh.alpha == 0.5, "hidden, edit mode open: the key ring's box shows, faded")
local lp, kp = lh and lh.points[1], kh and kh.points[1]
Check(lp and lp[1] == "BOTTOMLEFT" and lp[2] == art and lp[3] == "BOTTOMRIGHT" and lp[4] == 104,
    "the latency bar's box right of the band's right gryphon")
Check(kp and kp[2] == art and kp[3] == "BOTTOMRIGHT" and kp[4] == 134, "the key ring's box beside it")
Check(kh and kh.handle.points[1] and kh.handle.points[1][2] == kh, "the key ring's box covers its faded cut, not the key")

-- Dragged somewhere while hidden: its faded box stands there.
db.keyRingPos = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 300, y = 400 }
Lay()
kp = kh.points[1]
Check(kp and kp[2] == UIParent and kp[4] == 300 and kp[5] == 400 and kh.alpha == 0.5, "a hidden piece's box at its own place")
db.keyRingPos = nil

-- Edit mode shut: nothing of a hidden piece shows.
editing = false
Lay()
Check(not lh:IsShown() and not kh:IsShown() and not keyRing:IsShown(), "edit mode shut: a hidden piece's box goes too")

-- Shown again: on the band, at full alpha.
db.hideLatencyBar, db.hideKeyRing = false, false
editing = true
Lay()
Check(keyRing:IsShown() and kh.alpha == 1, "shown again: the key ring back, unfaded")

-- #205: the key ring off the band with its Hide Bar Art is the key itself, no cut of art; its hidden box the same.
db.keyRingArtHidden = true
db.keyRingPos = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 300, y = 400 }
Lay()
Check(kh.w == 18 and kh.h == 18 and not kh.art:IsShown() and keyRing:IsShown(),
    "#205: a key ring off the band with its art hidden is the key itself")
db.hideKeyRing = true
Lay()
Check(kh.w == 18 and kh.h == 18 and not kh.art:IsShown() and kh.alpha == 0.5 and not keyRing:IsShown(),
    "#205: hidden, its faded box the key's size, no art")
db.hideKeyRing, db.keyRingArtHidden, db.keyRingPos = false, false, nil

if failed > 0 then
    print(string.format("section hidden edit: %d failed", failed))
    os.exit(1)
end
print("section hidden edit: ok")
