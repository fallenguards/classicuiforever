local _, ns = ...

-- Options search: how well a row matches the query words (OptionsWindow.lua shows the best level only).

-- Chinese has no spaces between words, and Lua's alphanumeric frontier misses UTF-8 lead bytes.
-- The search boxes have already escaped punctuation. Keep word starts for ASCII ("ring" never finds hovering).
local function WordIn(text, word)
    if word:byte() >= 128 then return text:find(word) end
    return text:find("%f[%w]" .. word)
end

local function WordsIn(text, words)
    for i = 1, #words do
        if not WordIn(text, words[i]) then return false end
    end
    return true
end

-- Looser forms of a query word: its plural dropped, and the words people use for the same thing.
local SYNONYMS = {
    big = { "thick", "large", "tall", "fat" }, large = { "big", "thick", "tall" }, thick = { "big", "large", "fat" },
    fat = { "thick", "big" }, tall = { "big", "large" }, small = { "thin", "compact", "narrow" },
    thin = { "small", "narrow" }, color = { "colour" }, colour = { "color" }, hide = { "remove", "off" },
    remove = { "hide" }, size = { "scale" }, scale = { "size" }, font = { "text" },
}
local function Loose(word)
    local out = { word }
    local stem = #word > 3 and word:gsub("e?s$", "")
    if stem and stem ~= word then out[#out + 1] = stem end
    for _, alt in ipairs(SYNONYMS[word] or SYNONYMS[stem] or {}) do out[#out + 1] = alt end
    return out
end

-- Every word loosely: a looser form starting a word, or a long word inside the text with its spaces taken out.
local function LooseIn(text, words)
    local joined = text:gsub("%s+", "")
    for i = 1, #words do
        local found = false
        for _, form in ipairs(Loose(words[i])) do
            if WordIn(text, form) or (#form >= 5 and joined:find(form, 1, true)) then found = true break end
        end
        if not found then return false end
    end
    return true
end

-- 3: the name side has every word; 2: loosely; 1: only with the tooltip; 0: no. The best level found wins alone.
function ns.OptionMatchLevel(box, words)
    if WordsIn(box.keyLow, words) then return 3 end
    if LooseIn(box.keyLow, words) then return 2 end
    if WordsIn(box.keyLow .. " " .. box.tipLow, words) then return 1 end
    return 0
end

-- Keys a search shows: each match and the boxes above it (its parents, and a box it needs with that one's parents), so
-- a match that is off can be switched on where it stands; a match by its own name brings its options under it too, one
-- by keywords never its section's other rows. No search: all.
function ns.OptionSearchHits(boxes, matched, parentOf, searching, words)
    local hit, named = {}, {}
    local function Up(key)
        while key and not hit[key] do
            hit[key] = true
            key = parentOf[key]
        end
    end
    for _, box in ipairs(boxes) do
        if not searching or matched[box] then
            hit[box.key] = true
            Up(parentOf[box.key])
            Up(box.needs)
            if searching and box.nameLow and LooseIn(box.nameLow, words) then named[box.key] = true end
        end
    end
    if next(named) then
        for _, box in ipairs(boxes) do
            local up = parentOf[box.key]
            while up and not named[up] do up = parentOf[up] end
            if up then hit[box.key] = true end
        end
    end
    return hit
end
