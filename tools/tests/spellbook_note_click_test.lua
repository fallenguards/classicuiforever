-- Offline test under Lua 5.4 for the click that opens a spell's EasyFind note in our spellbook (the EasyFind chat,
-- 2026-11-30: its note click became a setting, Ctrl, Alt, Ctrl+Shift, Ctrl+Alt or Alt+Shift with the right button, or
-- none, after a player's other addon held Ctrl+Right-click; our book still tested Ctrl+Right-click itself, so a
-- player's picked click did nothing here and the old one still opened the note).
-- The book now asks EasyFind (EasyFind:IsNoteClick, in its newer versions) and keeps Ctrl+Right-click for a version
-- without that answer. The real NoteClick and Button_PostClick of Modules/ClassicUIForever_Windows/SpellBook.lua are run.
-- Run from the addon root: lua tools/tests/spellbook_note_click_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

local handle = assert(io.open(ROOT .. "/Modules/ClassicUIForever_Windows/SpellBook.lua", "r"))
local source = handle:read("a")
handle:close()
local first = assert(source:find("local function NoteClick(easyFind, button)", 1, true), "NoteClick is in the file")
local click = assert(source:find("local function Button_PostClick(self, button, down)", first, true))
local last = assert(source:find("\nend\n", click, true))

---------------------------------------------------------------- the game and EasyFind

local held = {}
local notes, links, hidden = {}, 0, 0
local env = setmetatable({
    IsControlKeyDown = function() return held.ctrl == true end,
    IsShiftKeyDown = function() return held.shift == true end,
    IsAltKeyDown = function() return held.alt == true end,
    IsModifiedClick = function() return false end,
    ChatEdit_InsertLink = function() links = links + 1 end,
    C_SpellBook = {}, C_Spell = {},
}, { __index = _G })
rawset(env, "_G", env)
local PostClick = assert(load("local ItemInfo, IsSecret, state, ns, MacroText = ...\n" .. source:sub(first, last + 4)
    .. "\nreturn Button_PostClick", "@Modules/ClassicUIForever_Windows/SpellBook.lua", "t", env))(
    function(slot) return { spellID = 1000 + slot, name = "Serpent Sting" } end,
    function() return false end, { bank = 0 }, { HideSpellBook = function() hidden = hidden + 1 end, OutfitSlot = function() return false end }, function() return nil end)

-- EasyFind's newer versions: the note click is the player's pick, read from the keys held and the button it is handed;
-- handed none it asks the client, which answers nothing here (never seen inside a PostClick on the client).
local picked = "CTRL"
local handed = {}
local function NewEasyFind()
    return {
        OpenObjectNote = function(_, kind, id, name) notes[#notes + 1] = kind .. ":" .. id .. ":" .. tostring(name) end,
        IsNoteClick = function(_, button)
            handed[#handed + 1] = tostring(button)
            if picked == "off" or button ~= "RightButton" then return false end
            return (held.ctrl == true) == (picked:find("CTRL", 1, true) ~= nil)
                and (held.shift == true) == (picked:find("SHIFT", 1, true) ~= nil)
                and (held.alt == true) == (picked:find("ALT", 1, true) ~= nil)
        end,
    }
end
local button = { slot = 7, GetAttribute = function() return nil end }
local function Click(keys, mouse)
    held, notes = keys, {}
    PostClick(button, mouse or "RightButton", false)
    return #notes
end

---------------------------------------------------------------- the player's pick

env.EasyFind = NewEasyFind()
Check(Click({ ctrl = true }) == 1 and notes[1] == "spell:1007:Serpent Sting", "Ctrl picked (EasyFind's first choice): Ctrl+Right-click opens the spell's note, as before")
picked = "ALT"
Check(Click({ alt = true }) == 1, "Alt picked: Alt+Right-click opens the note")
Check(Click({ ctrl = true }) == 0, "Alt picked: Ctrl+Right-click, the other addon's click, opens none")
picked = "CTRL-SHIFT"
Check(Click({ ctrl = true, shift = true }) == 1 and Click({ ctrl = true }) == 0, "Ctrl+Shift picked: that click alone opens it")
picked = "off"
Check(Click({ ctrl = true }) == 0 and Click({ alt = true }) == 0, "none picked: no click opens a note")
picked = "ALT"
Check(Click({ alt = true }, "LeftButton") == 0, "the left button with the picked keys: no note")
handed = {}
Click({ alt = true })
Check(#handed == 1 and handed[1] == "RightButton", "EasyFind is handed the button our click was given (" .. tostring(handed[1]) .. ")")
held, notes = { alt = true }, {}
PostClick(button, "RightButton", true)
Check(#notes == 0, "the press itself opens nothing: the note opens on release, as before")

---------------------------------------------------------------- an EasyFind without that answer, and none at all

local old = NewEasyFind()
old.IsNoteClick = nil
env.EasyFind = old
Check(Click({ ctrl = true }) == 1, "an older EasyFind: Ctrl+Right-click opens the note, as before")
Check(Click({ alt = true }) == 0 and Click({ ctrl = true, shift = true }) == 0 and Click({}) == 0,
    "an older EasyFind: no other right-click does, as before")
local broken = NewEasyFind()
broken.IsNoteClick = function() error("no") end
env.EasyFind = broken
Check(Click({ ctrl = true }) == 1 and Click({ alt = true }) == 0, "its answer erroring: the old click decides")
env.EasyFind = nil
local ok = pcall(Click, { ctrl = true })
Check(ok and #notes == 0 and links == 0 and hidden == 0, "no EasyFind: Ctrl+Right-click does nothing and no error, as before")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("spellbook_note_click_test: ok")
