-- Offline test under Lua 5.4 for the talents and Legacy windows' points box (Modules/ClassicUIForever_Windows/
-- TalentWindow.lua, #288): it wears the quest log's count box, not the dialog border shrunk to 24 tall. The window's
-- own builder runs with our real art helpers (UI/Dress.lua), entered through ns.TalentWindow.
-- Run from the addon root: lua tools/tests/talent_points_box_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

local INPUT = "Interface\\Common\\Common-Input-Border"

local PIECE = { Left = true, Middle = true, Right = true }

-- A frame or region: unknown methods do nothing and hand back a number, the art's calls are kept.
local made = {}
local function Region(kind, parent)
    local r = { kind = kind, parent = parent, points = {}, scripts = {} }
    function r:SetTexture(file) self.file = file return true end
    function r:SetTexCoord(...) self.coords = { ... } end
    function r:SetSize(w, h) self.w, self.h = w, h end
    function r:SetWidth(w) self.w = w end
    function r:SetHeight(h) self.h = h end
    function r:ClearAllPoints() self.points = {} end
    function r:SetPoint(point, rel, relPoint, x, y) self.points[#self.points + 1] = { point, rel, relPoint, x, y } end
    function r:SetScript(name, fn) self.scripts[name] = fn end
    function r:GetParent() return self.parent end
    function r:CreateTexture(_, layer) local t = Region("Texture", self) t.layer = layer return t end
    function r:CreateFontString(_, layer) local t = Region("FontString", self) t.layer = layer return t end
    setmetatable(r, { __index = function(_, key)
        if type(key) == "string" and key:match("^%u") and not PIECE[key] then return function() return 0 end end
    end })
    made[#made + 1] = r
    return r
end

local ns = {
    L = setmetatable({}, { __index = function(_, k) return k end }),
    IsSecret = function() return false end, ArtLocked = function() return false end,
    OnForever = function() return true end,
    NewFrame = function(kind, _, parent) return Region(kind, parent) end,
    PanelButton = function(parent) return Region("Button", parent) end,
    DrainBronze = function(tex, grey) tex.grey = grey end, INPUT_GREY = 0.85,
    SetTex = function(tex, key) return tex:SetTexture(key) end,
    SetFile = function(tex, key) return tex:SetTexture(key) end,
}
ns.DrainInput = function(box) ns.EachKey(box, ns.KEYS.LMR, ns.DrainBronze, ns.INPUT_GREY) end
-- Any other helper: a call that hands back a region.
setmetatable(ns, { __index = function(_, key)
    if type(key) == "string" and key:match("^%u%l") then return function(parent) return Region(key, parent) end end
end })
UIParent = Region("Frame")
C_Traits, SOUNDKIT = {}, {}
setmetatable(_G, { __index = function(_, key)
    if key == "CreateFrame" then return function(kind, _, parent) return Region(kind, parent) end end
end })

assert(loadfile(ROOT .. "/UI/Dress.lua"))("ClassicUIForever", ns)
ns.TileTex = function(tex) return tex end
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/TalentWindow.lua"))("ClassicUIForever", ns)

local frame = ns.TalentWindow("Test", { refresh = function() end, learn = function() end })
local box = frame.pointsBox
Check(box ~= nil, "the window has its points box")
local left, middle, right = rawget(box, "Left"), rawget(box, "Middle"), rawget(box, "Right")
Check(left and middle and right, "the box is a cap, a middle and a cap")
if left and middle and right then
    for name, tex in pairs({ left = left, middle = middle, right = right }) do
        Check(tex.file == INPUT, "the " .. name .. " is the quest counter's art")
        Check(tex.h == 20 or name == "middle", "the " .. name .. " is the art's own 20 tall")
        Check(tex.grey == 0.85, "the " .. name .. " is silver, as every input box")
    end
    Check(left.w == 8 and right.w == 8, "the caps keep their own width, never stretched")
    Check(middle.h == 20 and #middle.points == 2, "the middle runs between the caps")
    Check(frame.points.layer == "OVERLAY" and left.layer ~= "OVERLAY", "the text draws over the box")
end

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("talent_points_box_test: ok")
