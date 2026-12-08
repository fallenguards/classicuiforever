-- Offline test under Lua 5.4: our minimap button's gryphon (Modules/ClassicUIForever_Minimap/MinimapButton.lua) is framed in its
-- file. A button gatherer's copy of the button reads the face's file alone, so a crop of ours never reached it: the
-- copy drew the gryphon small, low and leaning, the top third of its ring black (#329).
-- Run from the addon root: lua tools/tests/minimap_face_file_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failures = 0
local function Check(ok, what)
    if not ok then
        failures = failures + 1
        print("FAIL: " .. what)
    end
end

------------------------------------------------------------------ the button, built on a stub client

local noop = function() end
local function Stub(fields)
    return setmetatable(fields or {}, { __index = function() return noop end })
end

local named = {}
local function NewFrame(_, name)
    local frame = Stub({ CreateTexture = function(_, texName)
        local tex = Stub({ name = texName })
        if texName then named[texName] = tex end
        return tex
    end })
    if name then _G[name] = frame end
    return frame
end
CreateFrame = NewFrame
Minimap = NewFrame()

local dressed, apply = {}, nil
local ICON_FACE = { layer = "ARTWORK", coords = { 0.08, 0.92, 0.08, 0.92 }, w = 24, h = 24 }
local ns = Stub({
    L = setmetatable({}, { __index = function(_, key) return key end }),
    db = {}, PACKAGE = false, WindowPlaced = false, MinimapButtonBorder = false,
    RING_ICON_FACE = ICON_FACE, RING_HIGHLIGHT = {},
    Sched = Stub({ OnFrame = function() return Stub() end }),
    MM = Stub(),
    RegisterModule = function(key, spec) if key == "minimapButton" then apply = spec.apply end end,
    -- UI/RingArt.lua's: the face is a named texture, dressed by the button's own face function.
    RingLook = function(frame, face, name)
        local icon = frame:CreateTexture(name)
        face(icon)
        return icon
    end,
    Dress = function(tex, key, spec, _, _, _, _, _, coords)
        dressed[#dressed + 1] = { tex = tex, key = key, coords = coords or (spec and spec.coords) }
    end,
})
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Minimap/MinimapButton.lua"))("ClassicUIForever", ns)
Check(apply ~= nil, "the options button registers its module")
if apply then apply() end

local face
for _, call in ipairs(dressed) do
    if call.key == "gryphonIcon" then face = call end
end
Check(face ~= nil, "the options button wears the gryphon")
if face then
    Check(face.tex == named.ForeverClassicUIMinimapButtonIcon,
        "the face is the texture a gatherer looks up: ForeverClassicUIMinimapButtonIcon")
    local c = face.coords or {}
    Check(#c == 4 and c[1] == 0 and c[2] == 1 and c[3] == 0 and c[4] == 1,
        "the button shows the gryphon's file whole (a crop of ours never reaches a gatherer's copy); crop has "
        .. #c .. " values")
end

------------------------------------------------------------------ the file itself

local source = assert(io.open(ROOT .. "/Art/TextureData.lua", "r"))
local fileName = source:read("a"):match('gryphonIcon = "!([^"]+)"')
source:close()
Check(fileName ~= nil, "the gryphon's art is a file of ours")

-- Palettized BLP2: palette at 148, then the first mip's indices and its 8-bit alpha plane.
local function Lit(path)
    local file = io.open(path, "rb")
    if not file then return nil end
    local data = file:read("a")
    file:close()
    if data:sub(1, 4) ~= "BLP2" or data:byte(9) ~= 1 or data:byte(10) ~= 8 then return nil end
    local w, h, at = string.unpack("<I4", data, 13), string.unpack("<I4", data, 17), string.unpack("<I4", data, 21)
    local lit = { w = w, h = h, count = 0, upper = 0, top = h }
    for i = 0, w * h - 1 do
        local index, alpha = data:byte(at + 1 + i), data:byte(at + 1 + w * h + i)
        local b, g, r = data:byte(149 + index * 4, 151 + index * 4)
        if alpha >= 128 and math.max(r, g, b) >= 60 then
            local y = i // w
            lit.count = lit.count + 1
            if y < h / 2 then lit.upper = lit.upper + 1 end
            if y < lit.top then lit.top = y end
        end
    end
    return lit
end

local lit = fileName and Lit(ROOT .. "/media/" .. fileName .. ".blp")
Check(lit ~= nil, "media/" .. tostring(fileName) .. ".blp is there, palettized with an alpha plane")
if lit then
    Check(lit.count > 0 and lit.top < lit.h / 4, string.format(
        "the gryphon's head reaches the file's top quarter (its first lit row is %d of %d)", lit.top, lit.h))
    Check(lit.count > 0 and lit.upper / lit.count >= 1 / 3, string.format(
        "a third of the gryphon stands in the file's upper half (%d of %d lit pixels)", lit.upper, lit.count))
end

if failures > 0 then
    print(failures .. " FAILED")
    os.exit(1)
end
print("minimap_face_file_test: ok")
