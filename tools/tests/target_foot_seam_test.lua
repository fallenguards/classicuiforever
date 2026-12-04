-- Offline test under Lua 5.4: the target and focus frames' 1.x art is drawn in two, the game's own texture and under
-- it a strip of ours (Modules/ClassicUIForever_UnitFrames/TargetFrame.lua ART, ART_STRIP). The game draws that texture
-- off the pixel grid (its TargetFrame.xml: snapToPixelGrid="false" texelSnappingBias="0.0"); a texture we make goes on
-- the grid. Laid by two rules, the pieces parted by one row of pixels at some places on the screen: a line across the
-- frame's foot that came and went with where the frame stood (the author's snip, 2026-12-03: one see-through row the
-- art's whole width). A piece hung on another texture is laid as that one is (UI/Dress.lua SnapAs).
-- Run from the addon root: lua tools/tests/target_foot_seam_test.lua (CI runs every tools/tests/*_test.lua).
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
    local handle = assert(io.open(ROOT .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end

-- A stand-in texture: a new one is on the pixel grid, as the game makes them.
local function Texture(snap, bias)
    local tex = { shown = true, snap = snap ~= false, bias = bias or 1, sets = 0 }
    function tex:SetTexCoord(...) self.coords = { ... } end
    function tex:SetSize(w, h) self.w, self.h = w, h end
    function tex:ClearAllPoints() self.point = nil end
    function tex:SetPoint(...) self.point = { ... } end
    function tex:GetParent() return nil end
    function tex:Show() self.shown = true end
    function tex:Hide() self.shown = false end
    function tex:IsSnappingToPixelGrid() return self.snap end
    function tex:GetTexelSnappingBias() return self.bias end
    function tex:SetSnapToPixelGrid(on) self.snap, self.sets = on, self.sets + 1 end
    function tex:SetTexelSnappingBias(to) self.bias, self.sets = to, self.sets + 1 end
    return tex
end

-- The real dresser (UI/Dress.lua); our own textures are kept by name on their parent, as ns.OwnTexture keeps them.
local secret = {}
local ns = { EMPTY = {}, IsSecret = function(value) return value == secret end }
function ns.OwnTexture(parent, name)
    parent.fcui = parent.fcui or {}
    parent.fcui[name] = parent.fcui[name] or Texture()
    return parent.fcui[name]
end
function ns.SetTex(tex, key)
    tex.art = key
    return true
end
function ns.ArtLocked() return false end
assert(loadfile(ROOT .. "/UI/Dress.lua"))("ClassicUIForever", ns)

-- The file's own art specs, and the two lines that dress the art with them.
local source = Read("/Modules/ClassicUIForever_UnitFrames/TargetFrame.lua")
local specsFrom = assert(source:find("local ART_FOOT = 23", 1, true), "the art specs are in TargetFrame.lua")
local specsTo = assert(source:find("\n-- Under the portrait and frame art", specsFrom, true), "the art specs end at the flash's")
local FRAME_W, FRAME_H = 232, 100
local ART, ART_STRIP = assert(load("local FRAME_W, FRAME_H = ...\n" .. source:sub(specsFrom, specsTo) .. "return ART, ART_STRIP",
    "@Modules/ClassicUIForever_UnitFrames/TargetFrame.lua"))(FRAME_W, FRAME_H)
Check(source:find("    Dress(container.FrameTexture, sheet, ART, frame)\n    DressNew(container, sheet, ART_STRIP, container.FrameTexture)\n",
    1, true) ~= nil, "TargetFrame.lua dresses the art, then hangs the strip on the game's texture")

-- The game's texture as its XML makes it: off the grid.
local art = Texture(false, 0)
local container = { FrameTexture = art }
local frame = { TargetFrameContainer = container }
ns.Dress(art, "targetingFrame", ART, frame)
local strip = ns.DressNew(container, "targetingFrame", ART_STRIP, art)
Check(strip == container.fcui.artFoot, "the strip is the container's own artFoot")
Check(art.snap == false and art.bias == 0, "the game's texture is left as the game laid it")
Check(strip.snap == false, "the strip is off the pixel grid as the art over it is (on the grid: " .. tostring(strip.snap) .. ")")
Check(strip.bias == 0, "and its texels are held to the grid no more than the art's (" .. tostring(strip.bias) .. ")")
Check(strip.point and strip.point[1] == "TOPLEFT" and strip.point[2] == art and strip.point[3] == "BOTTOMLEFT"
    and strip.point[4] == 0 and strip.point[5] == 0, "it hangs from the art's foot with nothing between")
Check(strip.h == 23 and art.h == FRAME_H - 23 and math.abs(strip.coords[3] - art.coords[4]) < 1e-9,
    "its crop starts on the row the art's ends on")

-- The two as drawn: off the grid a piece covers the pixel rows whose centres lie in its span, so two that share an
-- edge leave no row out and draw none twice, wherever the frame stands and at any scale.
local function Rows(top, tall)
    local first, last = math.ceil(top - 0.5), math.ceil(top + tall - 0.5) - 1
    return first, last
end
local parted, doubled = 0, 0
for _, scale in ipairs({ 1, 0.9, 0.711, 0.64, 1.2, 1.3333 }) do
    for step = 0, 99 do
        local top = 300 + step / 100
        local _, artLast = Rows(top, art.h * scale)
        local stripFirst = Rows(top + art.h * scale, strip.h * scale)
        if stripFirst > artLast + 1 then parted = parted + 1 end
        if stripFirst <= artLast then doubled = doubled + 1 end
    end
end
Check(strip.snap == false and art.snap == false and parted == 0 and doubled == 0,
    "both off the grid: no row between them is left out or drawn twice (" .. parted .. " parted, " .. doubled .. " doubled)")

-- A second dress (each new target) sets nothing that already stands.
local sets = strip.sets
ns.DressNew(container, "targetingFrame", ART_STRIP, art)
Check(strip.sets == sets, "dressed again: nothing set a second time")

-- The game's texture on the grid (another build's XML): the strip follows it there too.
art.snap, art.bias = true, 1
ns.DressNew(container, "targetingFrame", ART_STRIP, art)
Check(strip.snap == true and strip.bias == 1, "the art on the grid: the strip on it as well")

-- A reading the game will not give: the strip is left as it stands.
art.snap, art.bias = false, secret
sets = strip.sets
ns.DressNew(container, "targetingFrame", ART_STRIP, art)
Check(strip.sets == sets and strip.snap == true and strip.bias == 1, "a secret reading: the strip is not touched")

-- Hung on a frame, or on nothing: a new texture keeps the grid.
local plain = ns.DressNew({}, "targetingFrame", { own = "piece", point = "TOPLEFT" }, { GetParent = function() end })
Check(plain.snap == true and plain.bias == 1 and plain.sets == 0, "hung on a frame: on the grid, as made")
local alone = ns.DressNew({ GetParent = function() end }, "targetingFrame", { own = "piece" })
Check(alone.snap == true and alone.sets == 0, "hung on nothing: on the grid, as made")

if failed > 0 then
    print(string.format("target foot seam: %d failed", failed))
    os.exit(1)
end
print("target foot seam: ok")
