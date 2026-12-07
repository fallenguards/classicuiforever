-- Offline test under Lua 5.4 for a bar shoved by the game's screen clamp in a fight (BandHangers.lua FreeClamps).
-- The game keeps every edit mode frame on the screen and re-sizes a bar we sized (36 px buttons) to its own size (45)
-- whenever it re-lays it in a fight, as when the interface is hidden and shown. A bar whose larger frame then pokes
-- past the screen's edge was shoved back, its buttons with it, till the fight's end: seen on the author's client for a
-- bar dropped on another at the screen's edge (8.1 px left) and a bar dragged low (10.8 px up), and gone with the
-- clamp off (2026-12-06). The whole real file is loaded on a stub client whose frames are clamped as the game's are.
-- Run from the addon root: lua tools/tests/band_clamp_free_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

------------------------------------------------------------------ the stub client

local SECRET = {}
local SCREEN_W, SCREEN_H = 1517, 853
local fight, editing, taken = false, false, false
function InCombatLockdown() return fight end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end

-- A frame hung by its bottom left corner, clamped to the screen as the game makes its edit mode frames: while clamped
-- its box is shoved back onto the screen, as the client does. Every clamp write is counted.
local writes = 0
local function Frame(name, left, bottom, w, h)
    local f = { name = name, left = left, bottom = bottom, w = w, h = h, clamped = true }
    local function Shove(at, size, room)
        if not f.clamped then return at end
        if at + size > room then at = room - size end
        if at < 0 then at = 0 end
        return at
    end
    function f:GetLeft() return self.held and SECRET or Shove(self.left, self.w, SCREEN_W) end
    function f:GetBottom() return Shove(self.bottom, self.h, SCREEN_H) end
    function f:GetRight()
        if self.held then return SECRET end
        return self:GetLeft() + self.w
    end
    function f:GetTop() return self:GetBottom() + self.h end
    function f:GetScale() return 1 end
    function f:GetEffectiveScale() return 0.9 end
    function f:SetSize(width, height) self.w, self.h = width, height end
    function f:IsClampedToScreen() return self.clamped end
    function f:SetClampedToScreen(on)
        if fight then error("blocked in a fight") end
        writes = writes + 1
        self.clamped = on
    end
    return f
end
UIParent = { GetEffectiveScale = function() return 0.9 end, GetRight = function() return SCREEN_W end, GetTop = function() return SCREEN_H end }
EditModeManagerFrame = { registeredSystemFrames = {} }

local rowOf = {}
local ns = {
    band = { OWNED_SYSTEMS = {}, rowOf = rowOf, HangAgain = function() end, SystemMoved = function() return true end },
    EditMode = { Live = function() return editing end },
    BarsTaken = function() return taken end,
    InDefaultPosition = function() return false end,
    Safe = function(v, fallback)
        if v == SECRET then return fallback end
        return v
    end,
    SetPointOnce = function() end,
}
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_ActionBars/BandHangers.lua"))("ClassicUIForever", ns)
local B = ns.band

-- The bars: one dragged low and laid on its own frame at our size (498 tall, its bottom 20 above the screen's edge);
-- one dropped beside another with its right side on the screen's edge; one on the band; one the game holds.
local low = Frame("MultiBarRight", 1381, 20, 36, 498)
local edge = Frame("MultiBarLeft", SCREEN_W - 36, 178, 36, 498)
local onBand = Frame("MultiBarBottomLeft", 372, 56, 498, 36)
local held = Frame("MultiBarBottomRight", 900, 56, 562, 45)
rowOf[low] = { own = "TOPLEFT" }
rowOf[edge] = { own = "TOPLEFT" }
rowOf[onBand] = {}
rowOf[held] = { onBar = true }

-- The client's own size for a bar in a fight, grown from its bottom left corner; where its buttons' corner then stands.
local function ClientSizes(bar, w, h)
    local left, bottom = bar:GetLeft(), bar:GetBottom()
    bar:SetSize(w, h)
    return bar:GetLeft() - left, bar:GetBottom() - bottom
end

------------------------------------------------------------------ before: clamped, the shove

Check(low.clamped and edge.clamped, "the game makes its bars clamped to the screen")
local dx = ClientSizes(edge, 45, 562)
Check(dx == -9, "clamped, the bar on the screen's edge is shoved 9 left as the client sizes it (the author's fight: 8.1 px at 0.9)")
edge:SetSize(36, 498)

------------------------------------------------------------------ a pass lets the bars on their own frame off the clamp

B.UnhookPieces()
Check(low.clamped == false and edge.clamped == false, "a bar laid on its own frame, standing on the screen, is let off the clamp")
Check(onBand.clamped == true and held.clamped == true, "a bar on the band and one the game holds keep theirs")
Check(writes == 2, "two writes, one for each bar let off: " .. writes)
dx = ClientSizes(edge, 45, 562)
Check(dx == 0, "off the clamp, the bar on the edge stays as the client sizes it")
local _, dy = ClientSizes(low, 45, 562)
Check(dy == 0, "and so does the bar dragged low")
edge:SetSize(36, 498)
low:SetSize(36, 498)

writes = 0
B.UnhookPieces()
Check(writes == 0, "a second pass with nothing changed writes nothing: " .. writes)

------------------------------------------------------------------ where the clamp does real work, it stays

-- A layout made for a larger screen: the bar's own spot is past the edge at our size, and only the clamp shows it whole.
local far = Frame("MultiBar5", SCREEN_W - 10, 300, 36, 498)
rowOf[far] = { own = "TOPLEFT" }
B.UnhookPieces()
Check(far.clamped == true, "a bar that would stand off the screen without it keeps its clamp")
Check(far:GetRight() <= SCREEN_W, "and still stands whole on the screen")
rowOf[far] = nil

-- A reading the game holds back: nothing is taken for granted.
local hidden = Frame("MultiBar6", 600, 300, 36, 498)
hidden.held = true
rowOf[hidden] = { own = "TOPLEFT" }
B.UnhookPieces()
Check(hidden.clamped == true, "a bar whose place is held back keeps its clamp, no error")
rowOf[hidden] = nil

-- A frame without the calls (another client): passed by.
local bare = { GetLeft = function() return 1 end }
rowOf[bare] = { own = "TOPLEFT" }
Check(pcall(B.UnhookPieces), "a frame without the clamp calls is passed by")
rowOf[bare] = nil

------------------------------------------------------------------ back on the clamp

-- The bar goes back to the band (the player resets its spot): its row no longer hangs on it.
rowOf[low] = {}
B.UnhookPieces()
Check(low.clamped == true and edge.clamped == false, "a bar no longer laid on its own frame is back on its clamp, the other left off")
rowOf[low] = { own = "TOPLEFT" }
B.UnhookPieces()
Check(low.clamped == false, "and off again once it is laid on its own frame")

-- Edit mode opens (and the band standing down calls the same): every bar on its clamp, so drags stay on the screen.
B.RehookPieces()
Check(low.clamped == true and edge.clamped == true, "edit mode open or the band off: both back on their clamp")
editing = true
writes = 0
B.UnhookPieces()
Check(writes == 0 and low.clamped == true, "while edit mode is open a pass lets nothing off")
editing = false

-- Another addon has the bars: the pass moves nothing.
taken = true
B.UnhookPieces()
Check(low.clamped == true, "with the bars taken by another addon nothing is let off")
taken = false

-- In a fight nothing is written (the frames are protected then); after it the pass lets them off.
fight = true
Check(pcall(B.UnhookPieces) and low.clamped == true, "in a fight a pass writes nothing")
B.UnhookPieces()
fight = false
B.UnhookPieces()
Check(low.clamped == false and edge.clamped == false, "after the fight the pass lets them off")
fight = true
Check(pcall(B.RehookPieces) and low.clamped == false, "in a fight the hand-back writes nothing either")
fight = false

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("band_clamp_free_test: all checks passed")
