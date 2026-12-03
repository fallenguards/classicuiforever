-- Offline test under Lua 5.4: the target and focus frames' 1.x art is drawn in two (the game's texture ends 23 short,
-- a strip of ours draws the rest: Modules/ClassicUIForever_UnitFrames/TargetFrame.lua ART, ART_STRIP). As the unit
-- frames step aside (RestoreTargetLike: the module or its row turned off, the session running on) the strip is hidden,
-- so the art above it is made whole in the same step. Left split, the frame stood with its foot cut off until the
-- next load (the author's snip, 2026-12-03).
-- Run from the addon root: lua tools/tests/target_art_restore_test.lua (CI runs every tools/tests/*_test.lua).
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

-- The real dresser (UI/Dress.lua) on stand-in textures.
local ns = { EMPTY = {} }
assert(loadfile(ROOT .. "/UI/Dress.lua"))("ClassicUIForever", ns)
local function Texture()
    local tex = { shown = true }
    function tex:SetTexCoord(...) self.coords = { ... } end
    function tex:SetSize(w, h) self.w, self.h = w, h end
    function tex:ClearAllPoints() self.point = nil end
    function tex:SetPoint(...) self.point = { ... } end
    function tex:GetParent() return nil end
    function tex:Show() self.shown = true end
    function tex:Hide() self.shown = false end
    return tex
end

-- The file's own art specs and its step-aside function.
local source = Read("/Modules/ClassicUIForever_UnitFrames/TargetFrame.lua")
local specsFrom = assert(source:find("local ART_FOOT = 23", 1, true), "the art specs are in TargetFrame.lua")
local specsTo = assert(source:find("\n-- Under the portrait and frame art", specsFrom, true), "the art specs end at the flash's")
local fnFrom = assert(source:find("local function RestoreTargetLike(frame)", 1, true), "RestoreTargetLike is in TargetFrame.lua")
local fnTo = assert(source:find("\nend\n", fnFrom, true))
local FRAME_W, FRAME_H = 232, 100
local UF = { frames = {} }
ns.Unfade, ns.Path = function() end, function() return nil end
local RestoreTargetLike, ART = assert(load("local ns, UF, Dress, FRAME_W, FRAME_H, HideOwnPvp, HideHost = ...\n"
    .. source:sub(specsFrom, specsTo) .. source:sub(fnFrom, fnTo + 4) .. "return RestoreTargetLike, ART",
    "@Modules/ClassicUIForever_UnitFrames/TargetFrame.lua"))(ns, UF, ns.Dress, FRAME_W, FRAME_H, function() end, function() end)

-- A dressed target frame: the game's texture cut 23 short, the strip under it.
local art, foot = Texture(), Texture()
local frame = { TargetFrameContainer = { FrameTexture = art, fcui = { artFoot = foot } } }
ns.Dress(art, nil, ART, frame)
Check(art.h == FRAME_H - 23 and math.abs(art.coords[4] - (FRAME_H - 23) / 128) < 1e-9, "dressed: the game's texture ends 23 short")
UF.frames[frame] = { unit = "target" }

RestoreTargetLike(frame)
Check(foot.shown == false, "stepped aside: the strip is hidden")
Check(art.h == FRAME_H and art.w == FRAME_W, "and the art above it has its whole height again (" .. tostring(art.h) .. ")")
Check(art.coords and art.coords[3] == 0 and art.coords[4] == 0.78125, "its crop runs to the sheet's foot ("
    .. tostring(art.coords and art.coords[4]) .. ")")
Check(UF.frames[frame] == nil, "the frame is no longer ours")

-- A frame with no strip (a boss frame, or one never dressed): its art is not touched.
local plain = Texture()
local boss = { TargetFrameContainer = { FrameTexture = plain } }
UF.frames[boss] = { unit = "boss1" }
RestoreTargetLike(boss)
Check(plain.coords == nil and plain.h == nil, "no strip: the art is left as it is")

if failed > 0 then
    print(string.format("target art restore: %d failed", failed))
    os.exit(1)
end
print("target art restore: ok")
