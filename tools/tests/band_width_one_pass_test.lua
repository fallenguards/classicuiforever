-- Offline test under Lua 5.4 for the band's width settling inside one pass (Modules/ClassicUIForever_ActionBars/
-- ClassicBar.lua Apply and ReadShape, BandMicro.lua FitRegion). The author, 2026-12-10: "bars move again right after
-- combat", on record only where the UI loaded in a fight. The band is centered on its width, and the micro row's measure
-- trims that width a pass later: a UI loaded in a fight stood on the first width (781) till the fight's end, then went
-- 773, 781, 777 in half a second, the bars 2 px with each. The trim was also counted twice when the row was laid twice
-- on one plan (the 773).
-- Run from the addon root: lua tools/tests/band_width_one_pass_test.lua (CI runs every tools/tests/*_test.lua).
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
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end
local function Cut(text, from, upto)
    local a = assert(text:find(from, 1, true), from)
    local b = assert(text:find(upto, a, true), upto)
    return text:sub(a, b + #upto - 1)
end

local bar = Read("Modules/ClassicUIForever_ActionBars/ClassicBar.lua")
local micro = Read("Modules/ClassicUIForever_ActionBars/BandMicro.lua")

------------------------------------------------------------------ a stub band: the row drawn 4 short of its plan

local MICRO_END_GAP, RAW, ROW_END = 6, 300, 290   -- the row as drawn ends at 290 whatever the plan: 4 short of 300 - 6
local queued, barsQueued, lays, widths = 0, 0, 0, {}
local B = { shape = {}, art = {}, applying = false }
local ns = { db = {}, EditMode = { Live = function() return false end }, QueueApply = function() queued = queued + 1 end,
    QueueBars = function() barsQueued = barsQueued + 1 end, AnySecret = function() return false end }
local plan
local last = { GetRight = function() return 100 + ROW_END end, GetEffectiveScale = function() return 1 end }
local art = { GetLeft = function() return 100 end, GetEffectiveScale = function() return 1 end }

local env = setmetatable({ B = B, ns = ns, MICRO_END_GAP = MICRO_END_GAP, CurrentPlan = function() return plan end },
    { __index = _G })
local FitRegion = assert(load(Cut(micro, "local TRIM_MAX = 80", "\nend\n") .. "return FitRegion", "@BandMicro.lua", "t", env))()

-- ReadShape's lines for the trim, as the file has them, then the plan and the row laid on it.
local readTrim = Cut(bar, "    if shape.regionRaw ~= raw then", "    shape.bagsReal")
readTrim = readTrim:sub(1, #readTrim - #"    shape.bagsReal")
local ReadTrim = assert(load("local shape, raw, MICRO_LEAD, MICRO_END_GAP = ...\n" .. readTrim, "@ClassicBar.lua", "t", env))
local function Layout()
    lays = lays + 1
    ReadTrim(B.shape, RAW, 2, MICRO_END_GAP)
    plan = { microFirst = true, microEnd = B.shape.region, width = 400 + B.shape.region }
    widths[#widths + 1] = plan.width
    FitRegion(last, art, 0)
end
local applyEnv = setmetatable({ B = B, ns = ns, InCombatLockdown = function() return false end, BuildArt = function() end,
    SetLane = function() end, Layout = Layout, Snapshot = function() end,
    geterrorhandler = function() return function(err) error(err, 0) end end }, { __index = _G })
B.UnhookPieces, B.HoldBandBoxes = function() end, function() end
local Apply = assert(load(Cut(bar, "local function Apply()", "\nend\n") .. "return Apply", "@ClassicBar.lua", "t", applyEnv))()

------------------------------------------------------------------ one pass ends on the settled width

Apply()
Check(B.shape.microTrim == 4, "the row's measure trims the band by its slack (" .. tostring(B.shape.microTrim) .. ")")
Check(lays == 2 and widths[#widths] == 400 + RAW - 4, "the pass that measured it lays the band again at once: it ends "
    .. tostring(widths[#widths]) .. " wide after " .. lays .. " lays")
Check(queued == 0 and B.shape.refit == nil and B.fullPass == false, "no full pass of every module is asked for")
Check(barsQueued == 1, "what the band's shape places follows it: the bar's own modules, once (" .. barsQueued .. ")")

lays, widths, barsQueued = 0, {}, 0
Apply()
Check(lays == 1 and widths[1] == 400 + RAW - 4 and B.shape.microTrim == 4, "the next pass lays once, on the same width")
Check(barsQueued == 0 and queued == 0, "a settled pass asks for nothing more")

------------------------------------------------------------------ the row laid twice on one plan counts once

B.shape.microTrim, B.shape.regionRaw = nil, nil
ReadTrim(B.shape, RAW, 2, MICRO_END_GAP)
plan = { microFirst = true, microEnd = B.shape.region, width = 400 + B.shape.region }
FitRegion(last, art, 0)
FitRegion(last, art, 0)
Check(B.shape.microTrim == 4, "laid twice on one plan, its slack counts once (" .. tostring(B.shape.microTrim) .. ")")
Check(queued == 1, "outside a full pass the next pass is asked for, once (" .. queued .. ")")

------------------------------------------------------------------ a row that will not settle hands on, no loop

queued, lays = 0, 0
B.shape.microTrim, B.shape.regionRaw = nil, nil
local real = FitRegion
FitRegion = function() B.shape.refit = true end
Apply()
Check(lays == 3 and queued == 1 and B.shape.refit == nil, "never settling: three lays, then the next pass (" .. lays .. ", " .. queued .. ")")
FitRegion = real

if failed > 0 then
    print(string.format("band width one pass: %d failed", failed))
    os.exit(1)
end
print("band width one pass: ok")
