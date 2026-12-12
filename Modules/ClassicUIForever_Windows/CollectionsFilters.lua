local _, ns = ...

-- The game's own filters in a Collections page's Filter menu (Collections/CollectionsWindow.lua), as its journals lay
-- them; a row the game has no name for is left out.

local CW = ns.collections

function CW.GameName(global)
    local text = _G[global]
    if type(text) == "string" and text ~= "" then return text end
end
-- The rows given, the missing ones dropped.
function CW.Rows(...)
    local out = {}
    for i = 1, select("#", ...) do
        local row = select(i, ...)
        if row then out[#out + 1] = row end
    end
    return out
end
function CW.FilterCheck(label, get, set, after)
    if not label then return nil end
    return { label, check = function() return get() == true end, toggle = function()
        set(not get())
        after()
    end }
end
-- A submenu: Check All, Uncheck All, then a box per index the game names (nameOf).
function CW.FilterSub(label, setAll, count, nameOf, get, set, after)
    if not label then return nil end
    local function Entries()
        local out = {
            { CW.Text("CHECK_ALL", "COLL_CHECK_ALL"), click = function()
                setAll(true)
                after()
            end },
            { CW.Text("UNCHECK_ALL", "COLL_UNCHECK_ALL"), click = function()
                setAll(false)
                after()
            end },
        }
        for i = 1, count or 0 do
            local name = nameOf(i)
            if name then
                out[#out + 1] = { name, check = function() return get(i) == true end, toggle = function()
                    set(i, not get(i))
                    after()
                end }
            end
        end
        return out
    end
    return { label, sub = Entries }
end
-- A page listed through the game's filters: the list is already what they show.
function CW.AllShown() return true, true end
