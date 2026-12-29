local _, ns = ...
local B = ns.band

-- The XP bar's words as Era's own ("(60%) 99341 / 167100") while the band is ours, and an option that keeps the
-- status bars' text shown without the mouse over them, as Era's XP Bar Text setting does (#342).

local worded = setmetatable({}, { __mode = "k" })   -- XP bars holding Era's words of ours

local function EachBar(fn)
    for _, container in ipairs(B.StatusPair()) do
        for _, bar in pairs(container and container.bars or {}) do fn(bar) end
    end
end

-- After the client wrote its own words: Era's, from the numbers the client just read.
local function EraWords(bar)
    if not B.active then return end
    local cur, most = bar.currXP, bar.maxBar
    if ns.AnySecret(cur, most) or type(cur) ~= "number" or type(most) ~= "number" or most <= 0 then return end
    worded[bar] = true
    bar:SetBarText("(" .. math.ceil(cur / most * 100) .. "%) " .. cur .. " / " .. most)
end

-- After the client showed or hid the text by its own rule.
local function KeepShown(bar)
    if not (B.active and ns.db and ns.db.xpBarText == true) then return end
    local text = bar.OverlayFrame and bar.OverlayFrame.Text
    if text then text:Show() end
end

local function Hook(bar)
    if bar.ExhaustionTick then ns.HookMethod(bar, "UpdateCurrentText", EraWords) end
    ns.HookMethod(bar, "UpdateTextVisibility", KeepShown)
end

-- The band came up, went down, or the option changed: the words and the text's showing once more, by the client's calls.
local stood
function B.StatusWords(force)
    local stand = (B.active and 1 or 0) + (ns.db and ns.db.xpBarText == true and 2 or 0)
    if stood == stand and not force then return end
    stood = stand
    EachBar(function(bar)
        Hook(bar)
        local plain = not ns.AnySecret(bar.currXP, bar.maxBar)
        if plain and bar.ExhaustionTick and bar.UpdateCurrentText and (B.active or worded[bar]) then
            worded[bar] = nil
            bar:UpdateCurrentText()
        end
        if bar.UpdateTextVisibility then bar:UpdateTextVisibility() end
    end)
end

ns.OnToggle(function(key) if key == "xpBarText" then B.StatusWords() end end)
ns.EventFrame("PLAYER_LOGIN", function() B.StatusWords(true) end)
