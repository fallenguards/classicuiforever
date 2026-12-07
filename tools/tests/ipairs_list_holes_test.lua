-- Offline test under Lua 5.4: no loop over a list written out of the client's frames themselves.
-- ipairs({ KeyRingButton, CharacterReagentBag0Slot }) ends at the first frame the client lacks: retail has no key ring,
-- so the reagent bag after it was never watched and the bags bounced on every item pickup (BandWatch.lua, 2026-12-06).
-- A list of names, each looked up and tested, has no such end. Every Lua file the TOCs load is read.
-- Run from the addon root: lua tools/tests/ipairs_list_holes_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

-- Lists from before this check, by file and the list as written. Not looked at one by one: each holds only frames
-- thought to exist on every client the addon supports. A new one is written by name instead.
local KNOWN = {
    ["Modules/ClassicUIForever_ActionBars/BandBars.lua"] = { ["StanceBar, PetActionBar, PossessActionBar"] = true },
    ["Modules/ClassicUIForever_ActionBars/BarSkins.lua"] = { ["GameMenuFrame, SettingsPanel"] = true },
    ["Modules/ClassicUIForever_ActionBars/RestedTip.lua"] = { ["MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer"] = true },
    ["Modules/ClassicUIForever_UnitFrames/PartyPetFrames.lua"] = { ["PetFrameTexture, PetName, PetHitIndicator, PetAttackModeTexture"] = true },
    ["Modules/ClassicUIForever_Windows/GroupFinder.lua"] = { ['FriendsFrame, _G["LFGParentFrame"]'] = true },
}

-- The list's entries, split at its top-level commas.
local function Entries(list)
    local out, depth, from = {}, 0, 1
    for i = 1, #list do
        local c = list:sub(i, i)
        if c == "(" or c == "{" or c == "[" then
            depth = depth + 1
        elseif c == ")" or c == "}" or c == "]" then
            depth = depth - 1
        elseif c == "," and depth == 0 then
            out[#out + 1] = list:sub(from, i - 1):match("^%s*(.-)%s*$")
            from = i + 1
        end
    end
    local last = list:sub(from):match("^%s*(.-)%s*$")
    if last ~= "" then out[#out + 1] = last end
    return out
end

-- A name the file itself makes (a local, a parameter, a loop variable) is not a frame the client may lack.
local function MadeHere(text, name)
    for decl in text:gmatch("local%s+([%w_,%s]+)") do
        for word in decl:gmatch("[%a_][%w_]*") do
            if word == name then return true end
        end
    end
    for params in text:gmatch("function[%s%w_.:]*%(([^)]*)%)") do
        for word in params:gmatch("[%a_][%w_]*") do
            if word == name then return true end
        end
    end
    for vars in text:gmatch("for%s+([%w_,%s]+)%s+in") do
        for word in vars:gmatch("[%a_][%w_]*") do
            if word == name then return true end
        end
    end
    return false
end

-- A bare global before the list's end: nil there ends the walk early. (The last entry may be nil with no harm.)
local function Risky(text, list)
    local entries = Entries(list)
    for i = 1, #entries - 1 do
        local entry = entries[i]
        if entry:match("^[%a_][%w_]*$") and entry ~= "nil" and entry ~= "true" and entry ~= "false" and not MadeHere(text, entry) then
            return entry
        end
    end
    return nil
end

local tocs = dofile(ROOT .. "/tools/tests/toc_list.lua")(ROOT)
Check(#tocs.files > 100, "the TOCs' Lua files are found (" .. #tocs.files .. ")")
local lists = 0
for _, file in ipairs(tocs.files) do
    local handle = io.open(ROOT .. "/" .. file, "r")
    if handle then
        local text = handle:read("a")
        handle:close()
        for list in text:gmatch("ipairs%(%s*{([^\n{}]*)}%s*%)") do
            lists = lists + 1
            local entry = Risky(text, list)
            local known = KNOWN[file] and KNOWN[file][list:match("^%s*(.-)%s*$")]
            if entry and not known then
                Check(false, file .. ": ipairs({ " .. list:match("^%s*(.-)%s*$") .. " }) ends at " .. entry
                    .. " on a client without it: list the names and look each up")
            end
        end
    end
end
Check(lists > 20, "written-out lists are found (" .. lists .. ")")

-- The check itself: the list that bit is caught, its fix and a file's own names are not.
Check(Risky("", " KeyRingButton, CharacterReagentBag0Slot ") == "KeyRingButton", "a list of frames is caught")
Check(Risky("", ' "KeyRingButton", "CharacterReagentBag0Slot" ') == nil, "a list of names is fine")
Check(Risky("local sensor, cover = a, b", " sensor, cover ") == nil, "a list of the file's own locals is fine")
Check(Risky("function f(left, right) end", " left, right ") == nil, "and of a function's parameters")
Check(Risky("", " FriendsFrame ") == nil, "a lone entry cannot end the walk early")
Check(Risky("", ' "a", SomeFrame, "b" ') == "SomeFrame", "a frame in the middle is caught")
Check(Risky("", " BAG[1], BAG[#BAG], Other ") == nil, "an indexed entry is not judged, nor the last")

if failed > 0 then
    print("ipairs list holes: " .. failed .. " failed")
    os.exit(1)
end
print("ipairs_list_holes_test: ok (" .. lists .. " lists)")
