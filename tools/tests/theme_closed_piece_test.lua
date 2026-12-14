-- Offline test under Lua 5.4 for the theme's repaints (Art/Bronze.lua) over a piece the game closed to addon code after
-- we painted it. A player on retail (CurseForge, 2026-12-14): "Bronze.lua:124: calling 'SetDesaturated' on bad self
-- (Attempt to access forbidden object from code tainted by an AddOn)" from the theme module's restore. The lists kept
-- the piece and every repaint called it. Now a closed piece leaves its list as last painted, B.closed names the list,
-- and the open pieces are painted as before, theme on and off.
-- Run from the addon root: lua tools/tests/theme_closed_piece_test.lua (CI runs every tools/tests/*_test.lua).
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
    local handle = assert(io.open(ROOT .. "/" .. path, "rb"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end

local REFUSED = "Attempt to access forbidden object from code tainted by an AddOn"

-- A texture the game can close: "forbidden" (its IsForbidden says so) or "refuses" (it says not, yet refuses every
-- call, as the target's aura buttons on 12.x). Every call but IsForbidden then raises, as in the game.
local function Piece(name)
    local p = { name = name, painted = 0, state = "open" }
    local function Open(self)
        if self.state ~= "open" then error(REFUSED) end
    end
    function p:IsForbidden() return self.state == "forbidden" end
    function p:GetName() Open(self) return nil end
    function p:IsObjectType(kind) Open(self) return kind == "Texture" end
    function p:GetObjectType() Open(self) return "Texture" end
    function p:SetDesaturated() Open(self) self.painted = self.painted + 1 end
    function p:SetVertexColor() Open(self) self.painted = self.painted + 1 end
    function p:GetVertexColor() Open(self) return 1, 1, 1, 1 end
    function p:IsDesaturated() Open(self) return false end
    function p:SetAlpha() Open(self) self.painted = self.painted + 1 end
    function p:SetTexture() Open(self) self.painted = self.painted + 1 end
    return p
end

local theme = { tint = { 0.9, 0.62, 0.32 } }
local themeOn = true
local module
local noop = function() end
local ns = {
    bronze = { THEMES = { bronze = theme } },
    ThemeName = function() return themeOn and "bronze" or nil end,
    ThemeFor = function() return themeOn and theme or nil end,
    FlatOn = function() return false end,
    OnForever = function() return false end,
    ThemePartOn = function() return true end,
    IsThemePart = function() return false end,
    AnySecret = function() return false end,
    IsSecret = function() return false end,
    HoldThemeName = noop,
    PaintCopy = noop,
    OnToggle = noop,
    BronzeCopy = function() return nil end,
    TexPath = function() return "a\\b", "a\\c" end,
    TexPaths = function() return "a\\b", "a\\c", nil end,
    RegisterModule = function(key, mod) if key == "bronzeTheme" then module = mod end end,
}
ns.bronze.SetWithFallback = function(texture, path) texture:SetTexture(path) return true end
GetTime = function() return 1 end

-- ns.IsForbidden from Core/Util.lua itself.
local isForbidden = Read("Core/Util.lua"):match("\nfunction ns%.IsForbidden%(object%)\n.-\nend\n")
Check(isForbidden ~= nil, "ns.IsForbidden is found in Core/Util.lua")
assert(load(isForbidden, "IsForbidden", "t", setmetatable({ ns = ns }, { __index = _G })))()
assert(loadfile(ROOT .. "/Art/Bronze.lua"))("ClassicUIForever", ns)
local B = ns.bronze
Check(module ~= nil, "the theme module is registered")

local function Run(what, fn)
    local ok, err = pcall(fn)
    Check(ok, what .. " runs without an error (" .. tostring(err) .. ")")
end

for _, on in ipairs({ false, true }) do
    themeOn = on
    local tag = on and " (theme on)" or " (theme off)"
    local tinted, game, drained, kept, swapped, open = Piece("tinted"), Piece("game"), Piece("drained"), Piece("kept"),
        Piece("swapped"), Piece("open")
    ns.BronzeTint(tinted, { shade = 0.55 })
    ns.TintGameArt(game)
    ns.DrainBronze(drained, 0.85)
    ns.BronzeKeep(kept)
    B.swapped[swapped] = "Interface\\Common\\x"
    ns.BronzeTint(open)
    Check(tinted.painted > 0 and open.painted > 0, "pieces are painted while open" .. tag)

    -- The game closes them after our paint.
    tinted.state, game.state, drained.state = "forbidden", "refuses", "forbidden"
    kept.state, swapped.state = "refuses", "forbidden"
    local before = open.painted
    Run("the theme module's restore (the reported path)" .. tag, module.restore)
    Run("the theme module's apply" .. tag, module.apply)
    Run("a colour drag's repaint" .. tag, ns.RepaintColours)
    Check(open.painted > before, "an open piece is still repainted" .. tag)
    Check(B.tinted[tinted] == nil and B.closed[tinted] == "tinted", "a closed tinted piece leaves its list" .. tag)
    Check(B.closed[game] == "gameArt" and not ns.GameArtTinted(game), "a refusing game piece leaves its list" .. tag)
    Check(B.closed[drained] == "drained", "a closed drained piece leaves its list" .. tag)
    Check(B.closed[kept] == "kept", "a refusing kept piece leaves its list" .. tag)
    Check(B.swapped[swapped] == nil and B.closed[swapped] == "swapped", "a closed swapped piece leaves its list" .. tag)
    Check(B.tinted[open] ~= nil and B.closed[open] == nil, "an open piece stays on its list" .. tag)

    -- Asked again by a module: a closed piece is not taken back, and nothing raises.
    Run("tinting a closed piece" .. tag, function() ns.BronzeTint(tinted) end)
    Run("draining a closed piece" .. tag, function() ns.DrainBronze(drained) end)
    Run("untinting a closed piece" .. tag, function() ns.UntintBronze(tinted) end)
    Run("undraining a closed piece" .. tag, function() ns.UndrainBronze(drained) end)
    Run("retinting a closed piece" .. tag, function() ns.RetintBronze(tinted) end)
    Check(B.tinted[tinted] == nil, "a closed piece is not taken back on its list" .. tag)
end

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("theme_closed_piece_test: ok")
