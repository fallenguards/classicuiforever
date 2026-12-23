-- Offline test under Lua 5.4 for the key ring's Show in its edit mode box (Modules/ClassicUIForever_ActionBars/BandSection.lua):
-- one drop down of three picks, shown, with the bags, hidden, as the gryphons' Show in our windows edit mode. The box had
-- only a Hide check, and Key ring with the bags was a box on the Bags page (the author, 2026-12-12: "why doesnt the edit
-- mode for key ring have option, like gryphons, for dropdown with like shown, hidden, or with bags"). The picks are kept
-- with the layout as Hide was; the dbVersion 39 upgrade (Core/Upgrades.lua KeyRingShowPicks) gives every layout's picks
-- the profile's old box, and a hidden key ring stays hidden.
-- The real option table, choice rows, radio rule, dialog and upgrade are loaded; the client is stubbed.
-- Run from the addon root: lua tools/tests/key_ring_show_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local function Source(path)
    local handle = assert(io.open(ROOT .. path, "r"))
    local source = handle:read("a")
    handle:close()
    return source
end

-- A piece of a file between two markers (the first kept, the second not).
local function Cut(source, from, to)
    local first = source:find(from, 1, true)
    local last = first and source:find(to, first, true)
    assert(first and last, "markers not found: " .. from)
    return source:sub(first, last - 1)
end

---------------------------------------------------------------- the English strings, as the player reads them

local english = {}
for _, path in ipairs({ "/Locales/enUS.lua", "/Locales/enUS_Windows.lua" }) do
    for line in Source(path):gmatch("[^\r\n]+") do
        local key, value = line:match('^L%["([^"]+)"%]%s*=%s*"(.*)"$')
        if key then english[key] = value end
    end
end
local L = setmetatable({}, { __index = function(_, key) return english[key] or key end })

---------------------------------------------------------------- the real option table and choice rows

local Stub
local function Method() return function() return Stub() end end
function Stub(fields) return setmetatable(fields or {}, { __index = Method }) end
local ns = Stub({ L = L, options = {}, PACKAGE = false, OnForever = function() return true end, KeepPerLayout = false,
    band = {}, db = {}, GetMainBar = function() return {} end, ClassicLayoutActive = function() return false end,
    ActiveLayoutInfo = function() return nil end })
assert(loadfile(ROOT .. "/Options/Toggles.lua"))("ClassicUIForever", ns)
assert(loadfile(ROOT .. "/UI/WindowList.lua", "t", setmetatable({ Enum = {} }, { __index = _G })))("ClassicUIForever", ns)

local entries = {}
for _, entry in ipairs(ns.TOGGLES) do
    if entry.radio == "keyRingShow" then entries[#entries + 1] = entry end
end
Check(#entries == 3 and entries[1][1] == "keyRingShown" and entries[2][1] == "keyRingWithBags"
    and entries[3][1] == "hideKeyRing", "the key ring's Show is one pick of three: shown, with the bags, hidden")
local allLayout = true
for _, entry in ipairs(entries) do allLayout = allLayout and entry.layout == true end
Check(allLayout, "all three are kept with the layout, as Hide key ring was")

local rows = ns.WindowChoiceRows("keyRingShow")
local texts = {}
for i, row in ipairs(rows) do texts[i] = row.text end
Check(table.concat(texts, "|") == "Shown|With the bags|Hidden", "the drop down reads Shown, With the bags, Hidden ("
    .. table.concat(texts, "|") .. ")")

---------------------------------------------------------------- the radio rule (Core/Core.lua), and the dialog

local toggled = {}
local radioChunk = Cut(Source("/Core/Core.lua"), "local function PickRadio(key)", "local function KeyEffects(key)")
local PickRadio = assert(load(radioChunk .. "\nreturn PickRadio", "radio", "t", setmetatable({ ns = ns }, { __index = _G })))()
ns.ToggleChanged = function(key)
    PickRadio(key)
    toggled[#toggled + 1] = key
end

-- Stub frames: points, shown state, checks, text; a drop down builds its menu from its setup.
local function Frame(kind)
    local f = { kind = kind, shown = kind ~= "dialog", points = {}, height = 0 }
    function f:SetSize(_, h) self.height = h end
    function f:SetWidth() end
    function f:SetHeight(h) self.height = h end
    function f:GetHeight() return self.height end
    function f:GetWidth() return 300 end
    function f:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function f:ClearAllPoints() self.points = {} end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:SetShown(on) self.shown = on and true or false end
    function f:IsShown() return self.shown end
    function f:SetChecked(on) self.checked = on end
    function f:GetChecked() return self.checked end
    function f:SetScript(name, fn) self[name] = fn end
    function f:SetEnabled(on) self.enabled = on end
    function f:SetText(text) self.text = text end
    function f:GetText() return self.text end
    function f:SetJustifyH() end
    function f:SetFontObject() end
    function f:CreateFontString() return Frame("text") end
    function f:SetupMenu(fn) self.setup = fn end
    function f:GenerateMenu()
        local menu = {}
        local root = {}
        function root:CreateRadio(text, isOn, onPick, data)
            local item = { text = text, on = isOn(data), pick = function() onPick(data) end }
            menu[#menu + 1] = item
            return { SetTooltip = function(_, fn) item.tip = fn end }
        end
        self.setup(self, root)
        self.menu = menu
    end
    return f
end
function CreateFrame(kind) return Frame(kind) end

local B = ns.band
local withBags, farEnd = false, nil
function B.PieceOff() return false end   -- the key ring not hidden
function B.KeyRingWithBags() return withBags end
function B.BagsFarEnd() return farEnd end
B.shape = {}
function B.EditDialog(_, _, h)
    local d = Frame("dialog")
    d.height = h
    d.title = Frame("text")
    return d
end
function B.EditDialogReset() return Frame("Button") end
ns.SetupMenu = function(drop, fn) drop:SetupMenu(fn) end
ns.EditModeCheck, ns.SkinDropdown, ns.QueueChanged = function() end, function() end, function() end
ns.ValidPlace = function() return false end
function ns.SetPointOnce(region, ...)
    region:ClearAllPoints()
    region:SetPoint(...)
end

local section = Source("/Modules/ClassicUIForever_ActionBars/BandSection.lua")
local chunk = Cut(section, "local ELEMENTS = {", "-- Hidden, or with no place of ours this layout")
    .. Cut(section, "local dialog\n", "------------------------------------------------------------------ homes")
    .. "\nreturn Dialog, RefreshDialog, KEYRING, LATENCY, NOTE_H"
local Dialog, RefreshDialog, KEYRING, LATENCY, NOTE_H = assert(load(chunk, "dialog", "t",
    setmetatable({ ns = ns, B = B, L = L }, { __index = _G })))()

ns.db = { keyRingShown = true, keyRingWithBags = false, hideKeyRing = false, hideLatencyBar = false,
    keyRingFlat = false, keyRingSnap = false, keyRingArtHidden = false }
-- Tooltips seen: the Hide check's spec, and a menu entry's lines.
local tips = {}
ns.AttachTip = function(widget, spec) tips[widget] = spec end
local tipLines = {}
_G.GameTooltip_SetTitle = function(_, text) tipLines[#tipLines + 1] = text end
_G.GameTooltip_AddNormalLine = function(_, text) tipLines[#tipLines + 1] = text end
local d = Dialog()
local function Open(el)
    d.el = el
    d:Show()
    RefreshDialog()
end
local function Picked()
    for _, item in ipairs(d.show.dropdown.menu) do
        if item.on then return item.text end
    end
end
local function PickNamed(text)
    for _, item in ipairs(d.show.dropdown.menu) do
        if item.text == text then item.pick() return true end
    end
    return false
end
local function FlatGap()
    local point = d.flat.points[1]
    return point and point[2] == d.show and point[5] or nil
end

Open(LATENCY)
Check(d.check.shown and not d.show.shown, "the latency bar's box keeps its Hide check")
local spec = tips[d.check]
Check(spec and spec.lines and spec.lines[1][1] == L["BAR_HIDDEN_EDIT_TIP"] and spec.lines[1][5] == true,
    "its Hide says why a hidden piece's box still shows in edit mode (the author, 2026-12-15: so players do not ask)")

Open(KEYRING)
local plain = d.height
Check(d.show.shown and not d.check.shown, "the key ring's box has its Show in the Hide check's place")
Check(#d.show.dropdown.menu == 3, "its drop down holds the three picks")
Check(Picked() == "Shown", "a key ring on the band reads Shown")
Check(d.flat.shown and FlatGap() == -2, "Horizontal stays under it")

local hiddenTip
for _, item in ipairs(d.show.dropdown.menu) do
    if item.text == "Hidden" then hiddenTip = item.tip end
end
if hiddenTip then hiddenTip({}) end
Check(tipLines[1] == "Hidden" and tipLines[2] == L["BAR_HIDDEN_EDIT_TIP"], "the Hidden pick says the same")
Check(PickNamed("Hidden"), "Hidden can be picked")
Check(ns.db.hideKeyRing == true and ns.db.keyRingShown == false and ns.db.keyRingWithBags == false,
    "Hidden: hidden, the other two off")
Check(toggled[#toggled] == "hideKeyRing", "and the change runs its pass, as the Hide check did")
Check(Picked() == "Hidden", "the box reads Hidden")

-- With the bags while the bags stand on the band: the key ring stays there, said in red under the pick.
withBags = false
Check(PickNamed("With the bags"), "With the bags can be picked")
Check(ns.db.keyRingWithBags == true and ns.db.hideKeyRing == false and ns.db.keyRingShown == false,
    "With the bags: with the bags, the other two off")
Check(Picked() == "With the bags", "the box reads With the bags")
Check(d.show.note.text == L["BAR_KEY_RING_STAYS"] and d.show.note.text ~= "BAR_KEY_RING_STAYS",
    "with the bags on the band, the box says the key ring stays there")
Check(d.height == plain + NOTE_H and FlatGap() == -2 - NOTE_H, "the box grows by the note, Horizontal below it")

-- The bags off the band: it rides them, no note, and its art row shows as when it rides a column.
withBags, farEnd = true, {}
RefreshDialog()
Check(d.show.note.text == "", "with the bags off the band, no note")
Check(d.art.shown and d.height == plain + 32, "riding the bags, its Hide Bar Art shows")

withBags, farEnd = false, nil
Check(PickNamed("Shown"), "Shown can be picked")
Check(ns.db.keyRingShown == true and ns.db.keyRingWithBags == false and ns.db.hideKeyRing == false,
    "Shown: on the band, the other two off")
Check(d.show.note.text == "" and d.height == plain, "no note, the box back to its size")

---------------------------------------------------------------- the upgrade: each layout's picks from its profile's box

local up = { db = nil, char = nil }
assert(loadfile(ROOT .. "/Core/Upgrades.lua"))("ClassicUIForever", up)
up.db = {
    dbVersion = 38, hideKeyRing = false, keyRingWithBags = true,
    profiles = { Default = {}, Bags = { keyRingWithBags = true } },
    layoutPicks = {
        Default = { ["account:One"] = { hideKeyRing = true }, ["account:Two"] = { hideKeyRing = false } },
        Bags = { ["account:One"] = { hideKeyRing = false }, ["account:Two"] = { hideKeyRing = true },
            ["account:New"] = { hideKeyRing = false, keyRingShown = true, keyRingWithBags = false } },
    },
    profileLayoutOld = { Default = { hideKeyRing = true }, Bags = {} },
}
up.KeyRingShowPicks()
local picks = up.db.layoutPicks
local function Is(record, shown, bags, hidden)
    return record.keyRingShown == shown and record.keyRingWithBags == bags and (record.hideKeyRing == true) == hidden
end
Check(up.db.dbVersion == 39, "the upgrade marks the save")
Check(Is(picks.Default["account:One"], false, false, true), "a layout that hid the key ring: Hidden")
Check(Is(picks.Default["account:Two"], true, false, false), "a profile without the box: Shown")
Check(Is(picks.Bags["account:One"], false, true, false), "a profile with the box: With the bags in its layouts")
Check(Is(picks.Bags["account:Two"], false, false, true), "a hidden key ring stays hidden under that profile too")
Check(Is(picks.Bags["account:New"], true, false, false), "a layout that already has the pick keeps it")
Check(Is(up.db.profileLayoutOld.Bags, false, true, false) and Is(up.db.profileLayoutOld.Default, false, false, true),
    "the old picks a layout never worn starts from: the same")
Check(Is(up.db, false, true, false), "the settings in use: With the bags")

-- A character's own layouts, read at its login.
up.char = { layoutPicks = { Bags = { One = { hideKeyRing = false } }, Default = { One = { hideKeyRing = false } } } }
up.KeyRingShowOwn()
Check(Is(up.char.layoutPicks.Bags.One, false, true, false) and Is(up.char.layoutPicks.Default.One, true, false, false),
    "a character's own layouts take their profile's box at its login")
up.char.layoutPicks.Bags.One.keyRingShown, up.char.layoutPicks.Bags.One.keyRingWithBags = true, false
up.KeyRingShowOwn()
Check(Is(up.char.layoutPicks.Bags.One, true, false, false), "and a pick made since is left at the next login")

-- A fresh install never had the box: its character's layouts start Shown.
up.db = { dbVersion = 39 }
up.char = { layoutPicks = { Default = { One = { hideKeyRing = false } } } }
up.KeyRingShowOwn()
Check(Is(up.char.layoutPicks.Default.One, true, false, false), "with no old box, Shown")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("key_ring_show_test: ok")
