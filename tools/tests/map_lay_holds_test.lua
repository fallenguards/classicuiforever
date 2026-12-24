-- Offline test under Lua 5.4: the classic world map's lay holds whatever another addon has hung on the quest details,
-- and a lay that does not hold rests (Modules/ClassicUIForever_WorldMap/WorldMapClassic.lua Lay, Laid, FrameLaid, Pass;
-- WorldMapFightLay.lua). A seamless map addon gives the quest details a second anchor (their foot on the list's) and
-- the details' text one too: two anchors set a frame's height, so the height the lay asked was never read back. The
-- lay then ran every frame, in a fight too, and the map wore the game's own border and navigation bar in place of
-- the Classic header (the author's snips and the dev addon's map probe, 2026-12-03).
-- And the refit (the map hidden and shown from a snippet, for the client to fit its picture again) follows only a lay
-- that changed the picture's box: after the game's own size at an opening it made the map "bounce" with that addon.
-- Run from the addon root: lua tools/tests/map_lay_holds_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

-- Frames that work their size out as the game does: an edge is where an anchor puts it, and a size set by hand
-- counts only on an axis that has no two opposite anchors.
local SCREEN_W, SCREEN_H = 1517, 853.3
local Frame = {}
Frame.__index = Frame
local function New(parent, w, h)
    return setmetatable({ parent = parent, w = w or 0, h = h or 0, points = {}, scale = 1, shown = true, level = 10 }, Frame)
end
local Rect
local function Spot(rel, relPoint)
    local l, t, r, b = Rect(rel)
    local x = relPoint:find("LEFT") and l or relPoint:find("RIGHT") and r or (l + r) / 2
    local y = relPoint:find("TOP") and t or relPoint:find("BOTTOM") and b or (t + b) / 2
    return x, y
end
Rect = function(frame)   -- left, top, right, bottom: y up from the screen's foot
    if frame.screen then return 0, SCREEN_H, SCREEN_W, 0 end
    local l, t, r, b
    for _, p in ipairs(frame.points) do
        local x, y = Spot(p[2], p[3])
        x, y = x + p[4], y + p[5]
        if p[1]:find("LEFT") then l = l or x elseif p[1]:find("RIGHT") then r = r or x end
        if p[1]:find("TOP") then t = t or y elseif p[1]:find("BOTTOM") then b = b or y end
    end
    if l and not r then r = l + frame.w elseif r and not l then l = r - frame.w elseif not l then l, r = 0, frame.w end
    if t and not b then b = t - frame.h elseif b and not t then t = b + frame.h elseif not t then t, b = frame.h, 0 end
    return l, t, r, b
end
function Frame:SetPoint(point, rel, relPoint, x, y)
    if rel == "$parent" then rel = self.parent end
    for i, p in ipairs(self.points) do
        if p[1] == point then
            self.points[i] = { point, rel, relPoint, x or 0, y or 0 }
            return
        end
    end
    self.points[#self.points + 1] = { point, rel, relPoint, x or 0, y or 0 }
end
function Frame:ClearAllPoints() self.points = {} end
function Frame:GetNumPoints() return #self.points end
function Frame:GetPoint(i)
    local p = self.points[i]
    if p then return p[1], p[2], p[3], p[4], p[5] end
end
function Frame:SetSize(w, h) self.w, self.h = w, h end
function Frame:SetWidth(w) self.w = w end
function Frame:SetHeight(h) self.h = h end
function Frame:GetWidth()
    local l, _, r = Rect(self)
    return r - l
end
function Frame:GetHeight()
    local _, t, _, b = Rect(self)
    return t - b
end
function Frame:GetSize() return self:GetWidth(), self:GetHeight() end
function Frame:GetLeft() return (Rect(self)) end
function Frame:GetTop() return (select(2, Rect(self))) end
function Frame:GetRight() return (select(3, Rect(self))) end
function Frame:GetBottom() return (select(4, Rect(self))) end
function Frame:SetScale(k) self.scale = k end
function Frame:GetScale() return self.scale end
function Frame:GetParent() return self.parent end
function Frame:IsShown() return self.shown end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:GetFrameLevel() return self.level end
function Frame:SetFrameLevel(level) self.level = level end
function Frame:SetAlpha() end
function Frame:GetAlpha() return 1 end
function Frame:IsMaximized() return false end
function Frame:GetMapID() return 1416 end
function Frame:IsProtected() return false end
function Frame:IsMouseEnabled() return false end
function Frame:SetFrameRef(name, frame) self.refs = self.refs or {} self.refs[name] = frame end
function Frame:GetFrameRef(name) return self.refs and self.refs[name] end
function Frame:SetAttribute(name, value) self.attrs = self.attrs or {} self.attrs[name] = value end
function Frame:GetAttribute(name) return self.attrs and self.attrs[name] end
function Frame:SetAllPoints() end
function Frame:HookScript(script, fn)
    self.hooks = self.hooks or {}
    self.hooks[script] = self.hooks[script] or {}
    table.insert(self.hooks[script], fn)
end
local snippetLays, refits, afterLay = 0, 0, nil
function Frame:Execute(body)
    assert(load("local self = ...\n" .. body, "snippet"))(self)
    if body:find("map:Hide(true)", 1, true) then refits = refits + 1 end
    if body:find("canvas:ClearAllPoints", 1, true) then
        snippetLays = snippetLays + 1
        if afterLay then afterLay() end
    end
end

-- The game's map as it opens: its own window size, the picture and the pane in it, the quest details on their one
-- anchor (Blizzard_UIPanels_Game QuestMapFrame.xml: 308 x 502, TOPRIGHT, 1 down), their text 5 in and 43 down.
UIParent = New(nil)
UIParent.screen = true
local map, canvas, pane, quests, details, text
local function GameMap()
    map = New(UIParent, 702 + 333, 534)
    map:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116)
    canvas = New(map)
    canvas:SetPoint("TOPLEFT", map, "TOPLEFT", 2, -67)
    canvas:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", -336, 2)
    pane = New(map)
    pane:SetPoint("TOPRIGHT", map, "TOPRIGHT", -3, -25)
    pane:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", -3, 3)
    pane.w = 333
    quests = New(pane)
    quests:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
    quests:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -22, 9)
    details = New(quests, 308, 502)
    details:SetPoint("TOPRIGHT", quests, "TOPRIGHT", 0, -1)
    text = New(details, 298, 430)
    text:SetPoint("TOPLEFT", details, "TOPLEFT", 5, -43)
    details.ScrollFrame = text
    quests.DetailsFrame, pane.QuestsFrame, pane.DetailsFrame = details, quests, details
    map.ScrollContainer, map.QuestLog, map.BorderFrame, map.TitleCanvasSpacerFrame = canvas, pane, New(map), New(map)
    WorldMapFrame = map
end
-- The other addon's stretch, its two calls as its file makes them (once a session).
local function Stretch()
    details:SetPoint("BOTTOMRIGHT", quests, "BOTTOMRIGHT", 0, -6)
    text:SetPoint("BOTTOMLEFT", details, "BOTTOMLEFT", 5, 29)
end

local now, fight, errors = 0, false, {}
function GetTime() return now end
function InCombatLockdown() return fight end
function geterrorhandler() return function(message) errors[#errors + 1] = tostring(message) end end
function CreateFrame(_, _, parent) return New(parent) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
local layers   -- the map's art layers, for the client's fit (nil: none read, the fit is taken as right)
C_Map = { GetMapArtLayers = function() return layers end, GetMapInfo = function() return nil end }
Enum = { UIMapType = { Continent = 2 } }
unpack = table.unpack

local function Quiet() end
local function Stub(fields)
    return setmetatable(fields or {}, { __index = function() return Quiet end })
end
function Frame:CreateTexture() return Stub() end
function Frame:CreateFontString() return Stub() end
local pass, onVisible, onEvent
local function Load(combined)
    snippetLays, refits, afterLay, errors, now, fight, layers = 0, 0, nil, {}, 0, false, nil
    onEvent = nil
    GameMap()
    local border = New(map, 1046.9, 543.1)
    local ns
    ns = Stub({
        db = { mapNavClassic = true, worldMap = true },
        ready = true,
        panels = Stub({ CLOSE_SIZE = 32 }),
        L = setmetatable({}, { __index = function(_, key) return key end }),
        ModuleInForce = function() return true end,
        GamepadUI = function() return false end,
        WindowPlaced = function() return true end,
        WindowGripRoom = function() return 0 end,
        AnySecret = function() return false end,
        NewFrame = function(_, _, parent) return New(parent) end,
        -- The setters' own: the points cleared, then the one set (Core/Setters.lua).
        SetPointOnce = function(region, ...)
            region:ClearAllPoints()
            region:SetPoint(...)
        end,
        -- The large map's numbers, as the probe read them on the author's screen.
        MapLarge = Stub({
            SHEET_H = 768,
            Picture = function() return 7.6, 48.7, 704.4, 513.1 end,
            Size = function(paneW) return paneW and 1046.9 or 716.9, 543.1 end,
            Pane = function(paneW) return 709.2, 48.7, 709.2 + paneW, 513.1 end,
            Frame = function() return border end,
        }),
        MapCombined = Stub(combined), MapOptions = Stub(),
        Sched = {
            Attach = function(_, spec) pass = spec.fn end,
            OnVisible = function(_, _, fn) onVisible = fn end,
            NextFrame = Quiet,
        },
        EventFrame = function(_, fn)
            local before = onEvent
            onEvent = before and function(...) before(...) fn(...) end or fn
        end,
        AttachWhenLoaded = function(fn) assert(fn(), "the map's pieces are there to attach to") end,
    })
    assert(loadfile(ROOT .. "/Modules/ClassicUIForever_WorldMap/WorldMapFightLay.lua"))("ClassicUIForever_WorldMap", ns)
    local fightLay, fightLays = ns.LayMapInFight, 0
    ns.LayMapInFight = function(t)
        fightLays = fightLays + 1
        fightLay(t)
        if afterLay then afterLay() end
    end
    assert(loadfile(ROOT .. "/Modules/ClassicUIForever_WorldMap/WorldMapClassic.lua"))("ClassicUIForever_WorldMap", ns)
    return ns, function() return fightLays end
end
local function Passes(n)
    for _ = 1, n do
        now = now + 0.016
        pass()
    end
end
local function Asked()
    return details:GetNumPoints() == 1 and math.abs(details:GetHeight() - 463.5) < 0.5 and text:GetNumPoints() == 1
        and math.abs(map:GetWidth() - 1046.9) < 0.5 and math.abs(canvas:GetWidth() - 696.8) < 0.5
end

-- 1. The game's own layout: one lay, the Classic look on, nothing more each frame.
local ns = Load()
Passes(5)
Check(ns.ClassicMapBorder() ~= nil, "the game's own layout: the map wears the Classic header")
Check(snippetLays == 1 and Asked(), "laid once, and not again while it holds (" .. snippetLays .. " lays)")

-- 2. The other addon's stretch on the details, the map opened out of a fight.
ns = Load()
Stretch()
details:SetHeight(300)
Check(math.abs(details:GetHeight() - 300) > 1, "the stand-in: two anchors set the details' height, a height set by hand does not")
details:SetHeight(502)
Passes(5)
Check(ns.ClassicMapBorder() ~= nil, "the details stretched by another addon: the map still wears the Classic header")
Check(snippetLays == 1 and Asked(), "one lay puts the details on their one anchor at the height asked ("
    .. snippetLays .. " lays, details " .. details:GetNumPoints() .. " anchors " .. string.format("%.1f", details:GetHeight()) .. " tall)")
Check(#errors == 0, "nothing reported")

-- 3. The same, the map opened in a fight: our code lays it once, not every frame.
local fightLays
ns, fightLays = Load()
Stretch()
fight = true
Passes(30)
Check(ns.ClassicMapBorder() ~= nil, "in a fight too the map wears the Classic header")
Check(fightLays() == 1 and snippetLays == 0 and Asked(), "laid once by our code in the fight (" .. fightLays() .. " lays in 30 frames)")

-- 4. A part that will not hold (the anchor hung again after every lay): the lay rests, says so once, and the look
-- stays on, the window, the picture and the pane being as asked.
ns = Load()
afterLay = Stretch
Passes(120)
Check(snippetLays == 10, "a lay that does not hold rests after ten in a row (" .. snippetLays .. " in 120 frames)")
Check(#errors == 1 and errors[1]:find("quest details", 1, true) ~= nil, "the part that did not hold is reported once: "
    .. tostring(errors[1]))
Check(ns.ClassicMapBorder() ~= nil, "and the Classic header stays on: it hangs on the window, picture and pane alone")
onVisible(false)
onVisible(true)
Passes(120)
Check(snippetLays == 20 and #errors == 1, "the map shut and shown: ten more tries, no second report (" .. snippetLays .. ")")
afterLay = nil
onEvent()
Passes(5)
Check(snippetLays == 21 and Asked(), "left alone after a fight's end: one lay and it holds (" .. snippetLays .. ")")

-- 5. The same in a fight: it rests there too, with no report in the fight.
fightLays = select(2, Load())
afterLay = Stretch
fight = true
Passes(120)
Check(fightLays() == 10 and #errors == 0, "in a fight it rests after ten and reports nothing there (" .. fightLays() .. ")")

-- 6. The game's own size at an opening leaves the picture's box as laid: no refit follows, whatever another addon
-- has made of the canvas's base scale. A lay that does change the box with the map up is still refitted, once.
ns = Load()
layers = { { layerWidth = 1002, layerHeight = 668 } }
Passes(1)
canvas.baseScale = math.min(canvas:GetWidth() / 1002, canvas:GetHeight() / 668)   -- the client's fit as the map opens
Passes(3)
Check(snippetLays == 1 and refits == 0, "the first lay, the client's fit the box's own: no refit (" .. refits .. ")")
map:SetSize(1035, 534)      -- the game's own size as it opens the map
canvas.baseScale = 0.065    -- another addon's zoom levels: never the box's fit
Passes(4)
Check(snippetLays == 2 and math.abs(map:GetWidth() - 1046.9) < 0.5 and math.abs(canvas:GetWidth() - 696.8) < 0.5,
    "the window is laid at our size again, the picture's box as it was (" .. snippetLays .. " lays)")
Check(refits == 0, "that lay did not change the box: the map is not hidden and shown (" .. refits .. " refits)")
ns.db.mapNavClassic, ns.db.mapNavNone = false, true   -- Era's small map: another box
Passes(4)
Check(math.abs(canvas:GetWidth() - 580) < 0.5 and refits == 1,
    "a lay that changes the box with the map up is refitted once (" .. refits .. ", box " .. canvas:GetWidth() .. ")")

-- 7. The combined layout scales the picture's box through a drag, a hundredth of its share a step, so that no refit
-- is owed till the drag ends (WorldMapCombined.lua PictureBox). A scale a hundredth off is not held; a lay that
-- changes the scale alone arms no refit; the drag's end, the box at another size, arms one.
local boxR, boxB, boxK = 420, 360, 1
ns = Load({ PictureBox = function() return 20, 60, boxR, boxB, 900, 600, boxK end })
ns.db.mapQuestCombined = true
layers = { { layerWidth = 1002, layerHeight = 668 } }
canvas.baseScale = 0.065
Passes(4)
Check(ns.ClassicMapBorder() ~= nil and math.abs(canvas:GetWidth() - 400) < 0.5, "the combined layout's box is laid")
local laysWere, refitsWere = snippetLays, refits
boxK = 0.99
Passes(4)
Check(snippetLays == laysWere + 1 and math.abs(canvas:GetScale() - 0.99) < 1e-9,
    "a scale a hundredth off the one asked is not held: laid again, at it (" .. canvas:GetScale() .. ")")
Check(refits == refitsWere, "a lay that changed the scale alone arms no refit (" .. refits - refitsWere .. ")")
boxR, boxB, boxK = 416, 357, 1
Passes(4)
Check(math.abs(canvas:GetWidth() - 396) < 0.5 and canvas:GetScale() == 1 and refits == refitsWere + 1,
    "the drag's end, the box at its new size: one refit (" .. refits - refitsWere .. ")")

-- 8. Another map addon first places the window inside its own opening: the box, its scale and its fit all read right,
-- the picture in it has no place on screen (nil left) and the map is blank. Hidden and shown again once, a frame later;
-- once an opening even when that did not place it; never for a placed picture, in a fight or with the gamepad on.
local showing, hiding = Frame.Show, Frame.Hide
local function Opening(cured, pad)
    ns = Load()
    ns.GamepadUI = function() return pad == true end
    layers = { { layerWidth = 1002, layerHeight = 668 } }
    Passes(3)
    canvas.baseScale = math.min(canvas:GetWidth() / 1002, canvas:GetHeight() / 668)
    local left
    canvas.Child = { GetLeft = function() return left end }
    function map:Hide() hiding(self) onVisible(false) end
    function map:Show() showing(self) if cured then left = 8 end onVisible(true) end
    refits = 0
    return function(at) left = at end
end
local Place = Opening(true)
onVisible(true)
pass()
Check(refits == 0, "not inside the opening's own frame (" .. refits .. ")")
Passes(20)
Check(refits == 1 and canvas.Child:GetLeft() == 8, "a picture with no place is hidden and shown once (" .. refits .. ")")
onVisible(true)
Passes(20)
Check(refits == 1, "the next opening, the picture placed: left alone (" .. refits .. ")")
canvas.baseScale = 0.065
onVisible(true)
Passes(20)
Check(refits == 1, "placed, with another addon's zoom levels: left alone (" .. refits .. ")")
Place(nil)
fight = true
onVisible(true)
Passes(5)
Check(refits == 1, "not in a fight (" .. refits .. ")")
fight = false
Passes(5)
Check(refits == 2, "after the fight, the map still up and blank: once (" .. refits .. ")")
Opening(false)
onVisible(true)
Passes(120)
Check(refits == 1, "a picture that stays without a place: once an opening, no flicker (" .. refits .. ")")
Opening(true, true)
onVisible(true)
Passes(20)
Check(refits == 0, "never with the gamepad on (" .. refits .. ")")

-- 9. The game's own size at an opening, the picture's box standing as asked: the lay sizes the window and leaves the box
-- alone, in a fight and out of one.
for _, inFight in ipairs({ false, true }) do
    local where = inFight and "in a fight: " or "out of a fight: "
    local cleared, clear = 0, Frame.ClearAllPoints
    ns = Load()
    Passes(3)
    function canvas:ClearAllPoints() cleared = cleared + 1 clear(self) end
    map:SetSize(1035, 534)
    fight = inFight
    onVisible(true)
    Passes(5)
    Check(cleared == 0 and math.abs(map:GetWidth() - 1046.9) < 0.5, where .. "the window sized, its box not touched (" .. cleared .. ")")
    canvas:SetPoint("TOPLEFT", map, "TOPLEFT", 2, -67)
    Passes(5)
    Check(cleared == 1 and math.abs(canvas:GetWidth() - 696.8) < 0.5, where .. "a box moved is laid again (" .. cleared .. ")")
end

-- 10. Another map addon moves the window inside its size change, which takes the picture's place. A read of it in that
-- same change, after that addon's own hook, keeps it; a later one finds none. So no refit follows, in a fight or out.
for _, inFight in ipairs({ false, true }) do
    local where = inFight and "in a fight: " or "out of a fight: "
    ns = Load()
    layers = { { layerWidth = 1002, layerHeight = 668 } }
    local settling, lost = false, false
    canvas.Child = { GetLeft = function()
        if settling then lost = false end
        return not lost and 8 or nil
    end }
    map:HookScript("OnSizeChanged", function() lost = true end)   -- the other addon's, set at its login
    for _ = 1, 2 do onEvent() end
    Check(#map.hooks.OnSizeChanged == 2, where .. "our size hook is set once, after the other addon's")
    local function Sized(w, h)
        settling = true
        Frame.SetSize(map, w, h)
        for _, fn in ipairs(map.hooks.OnSizeChanged) do fn(map, w, h) end
        settling = false
    end
    function map:SetSize(w, h) Sized(w, h) end
    function map:SetWidth(w) Sized(w, self.h) end
    function map:SetHeight(h) Sized(self.w, h) end
    Passes(3)
    canvas.baseScale = math.min(canvas:GetWidth() / 1002, canvas:GetHeight() / 668)
    refits, fight = 0, inFight
    onVisible(true)
    map:SetSize(1035, 534)
    Passes(5)
    fight = false
    Passes(5)
    Check(canvas.Child:GetLeft() == 8 and math.abs(map:GetWidth() - 1046.9) < 0.5, where .. "the window sized, the picture in place")
    Check(refits == 0, where .. "no refit follows (" .. refits .. ")")
end

if failed > 0 then
    print(string.format("map lay holds: %d failed", failed))
    os.exit(1)
end
print("map lay holds: ok")
