-- Offline test under Lua 5.4 for the XP bar's words and their showing (Modules/ClassicUIForever_ActionBars/XPText.lua,
-- #342). The client writes "XP: 15174/ 19400" and shows it under the mouse; Era's own bar reads "(79%) 15174 / 19400".
-- With the band up ours reads as Era's, and the option keeps the status bars' text shown. Entered through the client's
-- own calls on bars shaped like its files, with our real hook helper.
-- Run from the addon root: lua tools/tests/xp_bar_text_test.lua (CI runs every tools/tests/*_test.lua).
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

function hooksecurefunc(owner, name, fn)
    local was = owner[name]
    owner[name] = function(...)
        local got = table.pack(was(...))
        fn(...)
        return table.unpack(got, 1, got.n)
    end
end

local secret, cvar = false, false
local toggles, login = {}, nil
local band = { active = true }
local ns = { band = band, db = { xpBarText = false }, IsSecret = function() return false end,
    AnySecret = function() return secret end, MissingPiece = function() end,
    OnToggle = function(fn) toggles[#toggles + 1] = fn end,
    EventFrame = function(_, fn) login = fn end }
assert(loadfile(ROOT .. "/Core/Hooks.lua"))("ClassicUIForever", ns)

-- A bar as the client's files make it: its own words by XP_STATUS_BAR_TEXT, shown by the setting or the mouse's lock.
local function Bar(isXP, cur, most)
    local text = { shown = false }
    function text:SetText(words) self.words = words end
    function text:SetShown(on) self.shown = on and true or false end
    function text:Show() self.shown = true end
    local bar = { currXP = cur, maxBar = most, OverlayFrame = { Text = text }, textLocked = false, text = text }
    function bar:SetBarText(words) self.OverlayFrame.Text:SetText(words) end
    function bar:UpdateTextVisibility() self.OverlayFrame.Text:SetShown(cvar or self.textLocked) end
    if isXP then
        bar.ExhaustionTick = {}
        function bar:UpdateCurrentText() self:SetBarText(("XP: %d/ %d"):format(self.currXP, self.maxBar)) end
    else
        text.words = "Stormwind 1200 / 6000"
    end
    return bar
end

local xp, rep = Bar(true, 15174, 19400), Bar(false)
local holders = { { bars = { xp } }, { bars = { rep } } }
function band.StatusPair() return holders end

local file = loadfile(ROOT .. "/Modules/ClassicUIForever_ActionBars/XPText.lua")
Check(file ~= nil, "the XP text file loads")
if not file then os.exit(1) end
file("ClassicUIForever", ns)
Check(type(band.StatusWords) == "function" and login ~= nil and #toggles == 1, "the file offers its call, a login pass and a toggle watch")

local function Toggle(key, on)
    ns.db[key] = on
    for _, fn in ipairs(toggles) do fn(key) end
end

-- Login with the band up: Era's words, shown by the client's rule alone.
xp:UpdateCurrentText()
login()
Check(xp.text.words == "(79%) 15174 / 19400", "band up: the bar reads as Era's, got " .. tostring(xp.text.words))
Check(xp.text.shown == false, "option off: the text keeps the client's rule (hidden off the mouse)")

-- The client writes again on an XP gain: still Era's words, from the new numbers.
xp.currXP = 15200
xp:UpdateCurrentText()
Check(xp.text.words == "(79%) 15200 / 19400", "an XP gain keeps Era's words, got " .. tostring(xp.text.words))

-- The mouse over the bar, then off it, with the option off: the client's rule.
xp.textLocked = true
xp:UpdateTextVisibility()
Check(xp.text.shown == true, "under the mouse the text shows")
xp.textLocked = false
xp:UpdateTextVisibility()
Check(xp.text.shown == false, "off the mouse it hides, option off")

-- The option on: both bars' text shown and kept shown as the client hides it.
Toggle("xpBarText", true)
Check(xp.text.shown == true and rep.text.shown == true, "option on: the XP and reputation text show")
xp:UpdateTextVisibility()
rep:UpdateTextVisibility()
Check(xp.text.shown == true and rep.text.shown == true, "option on: the client's hide leaves them shown")
Check(rep.text.words == "Stormwind 1200 / 6000", "the reputation bar keeps the client's words")

-- The option off again: hidden by the client's rule.
Toggle("xpBarText", false)
Check(xp.text.shown == false and rep.text.shown == false, "option off again: both hide off the mouse")

-- The band down with the option on: the client's own words and its own rule.
ns.db.xpBarText = true
band.active = false
band.StatusWords()
Check(xp.text.words == "XP: 15200/ 19400", "band down: the client's own words are back, got " .. tostring(xp.text.words))
Check(xp.text.shown == false, "band down: the option keeps nothing shown")
xp:UpdateCurrentText()
Check(xp.text.words == "XP: 15200/ 19400", "band down: a client write stays the client's")

-- The band up again: Era's words and the option's showing return.
band.active = true
band.StatusWords()
Check(xp.text.words == "(79%) 15200 / 19400" and xp.text.shown == true, "band up again: Era's words, shown by the option")

-- Numbers the client keeps secret, or a level with no XP span: the client's words stand.
secret = true
xp:UpdateCurrentText()
Check(xp.text.words == "XP: 15200/ 19400", "secret numbers: the client's words stand, got " .. tostring(xp.text.words))
band.StatusWords(true)
Check(xp.text.words == "XP: 15200/ 19400", "secret numbers: our pass writes nothing")
secret = false
local flat = Bar(true, 0, 0)
holders[1].bars[2] = flat
band.StatusWords(true)
flat:UpdateCurrentText()
Check(flat.text.words == "XP: 0/ 0", "no XP span: the client's words stand, got " .. tostring(flat.text.words))

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("xp_bar_text_test: all checks passed")
