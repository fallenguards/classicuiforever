-- Offline test under Lua 5.4: Forever's login line (Options/Welcome.lua's AnnounceLaunch through ns.FirstRun) in every
-- language, from the real locale files. His words (2026-12-02): "Thank you for using ClassicUI Forever. If you enjoy
-- this, you may also like my global search/command palette addon [EasyFind]." No new-client or bug report sentence,
-- no GitHub link in it; its row or Addon messages off, or retail, prints nothing.
-- Run from the addon root: lua tools/tests/launch_line_test.lua (CI runs every tools/tests/*_test.lua).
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

-- Any global or field the file touches at load and in its links: a callable stub.
local Stub
local function Method() return function() return Stub() end end
function Stub() return setmetatable({}, { __index = Method, __call = function() return Stub() end }) end
local env = setmetatable({}, { __index = function(_, key) return _G[key] or Stub() end })

local function Strings(lang)
    local ns = { L = {}, LOCALE = lang }
    for _, code in ipairs(lang == "enUS" and { "enUS" } or { "enUS", lang }) do
        local chunk = assert(loadfile(ROOT .. "/Locales/" .. code .. "_Help.lua", "t", env))
        chunk("ClassicUIForever", ns)
    end
    return ns.L
end

-- The real file, its login run; the chat lines it printed.
local function Login(lang, forever, db)
    local printed = {}
    local L = setmetatable(Strings(lang), { __index = function(_, key) return key end })
    local ns = setmetatable({
        L = L, options = { TITLE = "ClassicUI Forever", EASYFIND_URL = "https://example.invalid/easyfind" },
        OnForever = function() return forever end,
        PACKAGE = false,
        WHATSNEW = { { id = 1, version = "1.0.0" } },
        db = db,
        Print = function(text) printed[#printed + 1] = text end,
        SafeCall = function(fn, ...) return fn(...) end,
    }, { __index = function() return function() return Stub() end end })
    local chunk = assert(loadfile(ROOT .. "/Options/Welcome.lua", "t", env))
    chunk("ClassicUIForever", ns)
    ns.FirstRun()
    for _, text in ipairs(printed) do
        if text:find("fcui:easyfind", 1, true) then return text, printed end
    end
    return nil, printed
end

local LINK = "|cff70d6ff|Hfcui:easyfind|h[EasyFind]|h|r"
-- Each saved table answers what the login run reads; whatsNewSeen past the list keeps the update line out.
local function Saved(extra)
    local db = { welcomed = true, whatsNewSeen = 1 }
    for key, value in pairs(extra or {}) do db[key] = value end
    return db
end

local line = Login("enUS", true, Saved())
Check(line == "Thank you for using ClassicUI Forever. If you enjoy this, you may also like my global search/command "
    .. "palette addon " .. LINK .. ".", "enUS: the line is his words exactly, got: " .. tostring(line))

for _, lang in ipairs({ "enUS", "deDE", "esES", "frFR", "itIT" }) do
    local text = Login(lang, true, Saved())
    Check(text ~= nil, lang .. ": the line prints at login on Forever")
    text = text or ""
    Check(text:find("ClassicUI Forever", 1, true) ~= nil, lang .. ": names the addon")
    Check(not text:find("fcui:github", 1, true), lang .. ": no bug report link")
    Check(select(2, text:gsub("fcui:", "")) == 1, lang .. ": EasyFind is its one link")
    local lower = text:lower()
    for _, word in ipairs({ "client", "bug", "fehler", "errores", "report", "melde", "signal", "segnal" }) do
        Check(not lower:find(word, 1, true), lang .. ": no new-client or bug report wording (" .. word .. ")")
    end
end

Check(Login("enUS", true, Saved({ foreverWelcome = false })) == nil, "its row off: no line")
Check(Login("enUS", true, Saved({ addonMessages = false })) == nil, "Addon messages off: no line")
Check(Login("enUS", false, Saved()) == nil, "retail: no line")

if failed > 0 then
    print(string.format("launch line: %d failed", failed))
    os.exit(1)
end
print("launch line: ok")
