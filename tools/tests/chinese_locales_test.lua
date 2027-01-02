-- Load the localization files in the order a client does. Check the translated pages, not just the keys on disk.
-- Run from the addon root: lua tools/tests/chinese_locales_test.lua
-- luacheck: std lua54
-- luacheck: ignore 121 122

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local files = {}
for _, path in ipairs(dofile(ROOT .. "/tools/tests/toc_list.lua")(ROOT).files) do
    if path == "Core/Localization.lua" or path:match("^Locales/") then
        files[#files + 1] = assert(loadfile(ROOT .. "/" .. path))
    end
end

local function Load(locale, saved)
    GetLocale = function() return locale end
    ForeverClassicUIDB = saved
    local ns = {}
    for _, chunk in ipairs(files) do chunk("ClassicUIForever", ns) end
    return ns.L
end

-- One visible label from each part. A missing file, wrong locale guard or English file loaded last would leak English.
local samples = { "GROUP_LOOK", "UI_HEALTH_GREEN", "FAQ_CAPTION", "LEGACY_TITLE", "UI_SHOW", "COLL_SEARCH",
    "GROUP_MINIMAP", "OPTWIN_EXPORT", "GROUP_MAP", "OPT_cooldownManager", "WN14_2_TITLE", "WN107_4_TITLE" }
local en = Load("enUS")
for locale, search in pairs({ zhCN = "搜索", zhTW = "搜尋" }) do
    local L = Load(locale)
    assert(L.COLL_SEARCH == search, locale .. " must load only its own translations")
    for _, key in ipairs(samples) do
        assert(en[key] ~= key and L[key] ~= en[key] and utf8.len(L[key]), locale .. ": " .. key)
    end
    assert(L.CHAT_2:find("/fcui settings", 1, true), "keep the slash command")
    assert(L.OPT_showMinimapClock:match("^.+: .+$"), "the dropdown needs an ASCII colon")
    assert(L.COLL_PAGE:format(2, 10):match("2.-10"), "the collection page and total both appear")
    local mixed = Load(locale, { englishSettings = true })
    assert(mixed.GROUP_LOOK == en.GROUP_LOOK and mixed.FAQ_CAPTION == en.FAQ_CAPTION)
    assert(mixed.COLL_SEARCH == search and mixed.WN14_2_TITLE == L.WN14_2_TITLE)
    assert(Load("enUS", { devLocale = locale }).COLL_SEARCH == search)
end
assert(Load("ruRU").COLL_SEARCH == en.COLL_SEARCH, "an untranslated client still falls back to English")
print("chinese_locales_test: ok")
