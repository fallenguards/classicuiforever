-- Offline test under Lua 5.4: every Era drop down's arrow and label stand on one spot, set by UI/Controls.lua alone
-- (skill era-dropdown). Callers passed their own numbers (-1, -2, -4 from the edge, the top or the middle), so each new
-- drop down came out different and the author fixed them by hand one at a time (2026-12-06).
-- Run from the addon root: lua tools/tests/era_dropdown_one_spot_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 213

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end
local function Noop() end

------------------------------------------------------------------ the helper itself, on any size, whatever it is given

local Region
local methods = {
    SetPoint = function(self, point, rel, relPoint, x, y) self.points[point] = { rel, relPoint, x or 0, y or 0 } end,
    SetSize = function(self, w, h) self.w, self.h = w, h end,
    GetHeight = function(self) return self.h end,
    Hide = function(self) self.hidden = true end,
    SetJustifyH = function(self, j) self.justify = j end,
}
Region = function(w, h)
    return setmetatable({ points = {}, w = w, h = h }, { __index = function(_, k)
        if methods[k] then return methods[k] end
        -- Widget calls are no-ops; keys that are not calls (a client button's Background) are absent.
        for _, verb in ipairs({ "Set", "Get", "Clear", "Show", "Create" }) do
            if k:sub(1, #verb) == verb then return Noop end
        end
    end })
end

local own = {}
local ns = setmetatable({
    ART = setmetatable({}, { __index = function() return "" end }), KEYS = {},
    OwnTexture = function(frame, key)
        own[frame] = own[frame] or {}
        own[frame][key] = own[frame][key] or Region()
        return own[frame][key]
    end,
    SetPointIf = function(region, ...) region:SetPoint(...) end,
    SetTwoPointsIf = function(region, p1, r1, rp1, x1, y1, p2, r2, rp2, x2, y2)
        region:SetPoint(p1, r1, rp1, x1, y1)
        region:SetPoint(p2, r2, rp2, x2, y2)
    end,
    SpanSlices = Noop,
}, { __index = function() return Noop end })
unpack = table.unpack
assert(loadfile(ROOT .. "/UI/Controls.lua"))("ClassicUIForever", ns)

for _, size in ipairs({ { 118, 24 }, { 167, 24 }, { 104, 30 }, { 60, 18 } }) do
    local dd = Region(size[1], size[2])
    dd.Text = Region()
    -- Old callers' numbers must change nothing.
    ns.EraDropdownArt(dd, -4, 2, -24)
    local what = size[1] .. " x " .. size[2]
    local arrow = own[dd].eraArrow
    local p = arrow.points.RIGHT
    Check(p and p[1] == dd and p[2] == "RIGHT" and p[3] == -2 and p[4] == 0,
        what .. ": the arrow 2 from the right edge, centered on the height")
    Check(arrow.w == 23 and arrow.h == 22, what .. ": the arrow at its own size")
    local t = dd.Text.points.RIGHT
    Check(t and t[3] == -27 and dd.Text.justify == "RIGHT", what .. ": the label right-aligned, 2 clear of the arrow")
    Check(own[dd].eraHolder1.w == 14 and own[dd].eraHolder9.h == 14, what .. ": the holder's corners at their own size")
end

------------------------------------------------------------------ no caller brings numbers back

local list = assert(io.popen('git -C "' .. ROOT .. '" ls-files "*.lua"'))
local scanned = 0
for path in list:lines() do
    if not path:find("^tools/tests/") then
        local handle = io.open(ROOT .. "/" .. path, "r")
        if handle then
            scanned = scanned + 1
            local n = 0
            for line in handle:lines() do
                n = n + 1
                local args = line:match("EraDropdownArt%s*%(([^)]*)%)")
                if args and not line:find("function", 1, true) and args:find(",", 1, true) then
                    Check(false, path .. ":" .. n .. " passes its own arrow numbers; the helper owns the spot")
                end
                if path ~= "UI/Controls.lua" and line:find("eraArrow", 1, true) and line:find("SetPoint", 1, true) then
                    Check(false, path .. ":" .. n .. " places the Era arrow by hand")
                end
            end
            handle:close()
        end
    end
end
list:close()
Check(scanned > 100, "the addon's files were read (git ls-files found " .. scanned .. ")")

if failed > 0 then
    print("era_dropdown_one_spot_test: " .. failed .. " failed")
    os.exit(1)
end
print("era_dropdown_one_spot_test: ok")
