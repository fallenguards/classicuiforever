-- Offline test under Lua 5.4 for the character sheet's side panel stat boxes (Modules/ClassicUIForever_Windows/StatList.lua,
-- #367): a box dragged by its head takes the place it is dropped at, a click folds it, and both are kept in the
-- profile's settings; a drop is no fold; a page put away mid drag drops the box; a page scrolls under a box held at its
-- edge; dragging works while the game hides the page's place from addons; damaged settings fall back to the usual order.
-- Run from the addon root: lua tools/tests/stat_list_order_test.lua (CI runs every tools/tests/*_test.lua).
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

local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
local hidden = false
local now, mouse = 100, 0
function GetTime() return now end
function GetCursorPosition() return 0, mouse end
function PlaySound() end
SOUNDKIT = {}

local function Loose(t)
    return setmetatable(t or {}, { __index = function(_, k)
        if type(k) == "string" and k:match("^%u") then return function() end end
    end })
end
local VIEW = 200
local function Frame(parent)
    local f = Loose({ parent = parent, scripts = {}, shown = true, level = 1, at = 0 })
    function f.GetParent(self) return self.parent end
    function f.IsVisible(self) return self.shown end
    function f.GetWidth() return 168 end
    function f.GetHeight() return VIEW end
    function f.GetTop() return hidden and SECRET or 1000 end
    function f.GetEffectiveScale() return 1 end
    function f.GetFrameLevel(self) return self.level end
    function f.SetFrameLevel(self, v) self.level = v end
    function f.GetVerticalScroll(self) return hidden and SECRET or self.at end
    function f.SetVerticalScroll(self, v) self.at = v end
    function f.SetScript(self, k, fn) self.scripts[k] = fn end
    function f.CreateFontString() return Loose({}) end
    function f.CreateTexture() return Loose({}) end
    return f
end

local SECTIONS = {}
for i, name in ipairs({ "General", "Attributes", "Melee", "Ranged", "Spell", "Defense" }) do
    SECTIONS[i] = { key = "section" .. i, label = name, stats = { {}, {}, {} } }
end
SECTIONS[7] = { key = "section7", label = "Resistances", stats = { {} }, resistances = true }

local function Load(db)
    local job
    local ns = Loose({ db = db, BACKDROP = {}, ART = {},
        IsSecret = function(v) return v == SECRET end,
        NewFrame = function(_, _, parent) return Frame(parent) end,
        Sched = { OnFrame = function(_, spec)
            job = { fn = spec.fn, awake = spec.awake }
            function job.Wake(self) self.awake = true end
            function job.Sleep(self) self.awake = false end
            return job
        end },
        StatLines = { Sections = function() return SECTIONS end, Line = function(parent) return Frame(parent) end,
            Fill = function() return true end, Withheld = function() return hidden end },
    })
    assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/StatList.lua"))("ClassicUIForever", ns)
    local page = ns.StatList(Frame())
    ns.UpdateStatList(true)
    return { page = page, list = page.list, job = job, db = db, ns = ns }
end

local function Order(page)
    local out = {}
    for i, box in ipairs(page.list.boxes) do out[i] = box.section.label:sub(1, 3) end
    return table.concat(out, " ")
end
local function Box(page, label)
    for _, box in ipairs(page.list.boxes) do if box.section.label == label then return box end end
end
local function Step(page, y)
    mouse = y
    page.job.fn(page.job, 0.02)
end
local function Drop(head)
    head.scripts.OnDragStop(head)
    -- The release also reaches the head under the mouse as a click.
    head.scripts.OnClick(head)
    now = now + 1
end
local function Drag(page, label, by)
    local head = Box(page, label).head
    mouse = 900
    head.scripts.OnDragStart(head)
    Step(page, 900 + by)
    Drop(head)
end

local USUAL = "Gen Att Mel Ran Spe Def"
local page = Load({ statListOrder = "", statListFolded = "" })
Check(Order(page) == USUAL, "the usual order with nothing saved: " .. Order(page))

-- Defense to the top, Spell under it.
Drag(page, "Defense", 600)
Check(Order(page) == "Def Gen Att Mel Ran Spe", "Defense dragged up past them all: " .. Order(page))
Drag(page, "Spell", 290)
Check(Order(page) == "Def Spe Gen Att Mel Ran", "Spell dragged to second: " .. Order(page))
Check(page.db.statListFolded == "", "a drop folds nothing")
Check(not page.job.awake, "nothing runs once dropped")
Check(Box(page, "Defense").y == 0 and Box(page, "Spell").y > 0, "laid in that order")

-- A click folds, twice opens; both survive a load.
local head = Box(page, "Melee").head
head.scripts.OnClick(head)
Check(page.db.statListFolded == "section3", "a click folds Melee: " .. tostring(page.db.statListFolded))
local again = Load(page.db)
Check(Order(again) == "Def Spe Gen Att Mel Ran", "the order survives a load: " .. Order(again))
Check(Box(again, "Melee").tall < Box(again, "Ranged").tall, "the fold survives a load")
head = Box(again, "Melee").head
head.scripts.OnClick(head)
Check(again.db.statListFolded == "", "a second click opens it")

-- A small nudge moves nothing.
Drag(again, "Spell", -5)
Check(Order(again) == "Def Spe Gen Att Mel Ran", "a nudge leaves the order: " .. Order(again))

-- The held box follows the mouse and stands over the others; the page put away drops it where it was.
head = Box(again, "Ranged").head
mouse = 900
head.scripts.OnDragStart(head)
Check(Box(again, "Ranged").level > Box(again, "Melee").level, "the held box over the others")
Step(again, 900 + 70)
again.page.scripts.OnHide(again.page)
Check(again.list.drag == nil and Box(again, "Ranged").level == 1, "the page put away ends the drag")
Check(Order(again) == "Def Spe Gen Att Ran Mel", "and keeps the place it had: " .. Order(again))

-- Back to the usual order: nothing is saved.
local back = Load({ statListOrder = "section2 section1", statListFolded = "" })
Check(Order(back) == "Att Gen Mel Ran Spe Def", "boxes the setting does not name follow in their usual order: " .. Order(back))
Drag(back, "Attributes", -60)
Check(Order(back) == USUAL and back.db.statListOrder == "", "the usual order saves as none")

-- Held at the page's foot the page scrolls on, and the box goes with it.
local far = Load({ statListOrder = "", statListFolded = "" })
head = Box(far, "General").head
mouse = 990
head.scripts.OnDragStart(head)
for _ = 1, 400 do Step(far, 805) end
Check(far.list.scroll.at > 0, "the page scrolls under a box held at its foot")
Drop(head)
Check(Order(far) == "Att Mel Ran Spe Def Gen", "so the first box reaches the end: " .. Order(far))

-- The game hides the page's place (a fight): the drag still works, by the mouse alone.
local fight = Load({ statListOrder = "", statListFolded = "" })
hidden = true
local ok, err = pcall(Drag, fight, "Attributes", 70)
hidden = false
Check(ok, "a drag in a fight runs (" .. tostring(err) .. ")")
Check(Order(fight) == "Att Gen Mel Ran Spe Def", "and moves the box: " .. Order(fight))

-- Damaged or missing settings.
Check(Order(Load({ statListOrder = 5, statListFolded = {} })) == USUAL, "a damaged setting is the usual order")
Check(Order(Load({ statListOrder = "x section6 section6" })) == "Def Gen Att Mel Ran Spe", "unknown and repeated names are skipped")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("stat_list_order_test: ok")
