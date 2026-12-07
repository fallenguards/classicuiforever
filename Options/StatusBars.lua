local _, ns = ...

-- The action bars' part of the status report (Options/Status.lua), for a report of a bar that moved: which bars the game
-- has on, each bar's record in the active edit mode layout against where it stands now, and the layout's own share text.
-- Read fresh on each open, in a fight too; a value the game holds back reads "held".

-- Bar 1 is whichever frame the client has (ns.GetMainBar).
local BARS = {
    { nil, "Action Bar 1" }, { "MultiBarBottomLeft", "Action Bar 2" }, { "MultiBarBottomRight", "Action Bar 3" },
    { "MultiBarRight", "Action Bar 4" }, { "MultiBarLeft", "Action Bar 5" }, { "MultiBar5", "Action Bar 6" },
    { "MultiBar6", "Action Bar 7" }, { "MultiBar7", "Action Bar 8" }, { "StanceBar", "Stance Bar" },
    { "PetActionBar", "Pet Bar" }, { "PossessActionBar", "Possess Bar" },
}

-- A frame's answer, nil when it has no such method or the call fails (a forbidden frame's does).
local function Ask(frame, method, ...)
    if type(frame) ~= "table" or type(frame[method]) ~= "function" then return nil end
    local ok, a, b, c, d, e = pcall(frame[method], frame, ...)
    if not ok then return nil end
    return a, b, c, d, e
end

local function Num(value, places)
    if ns.IsSecret(value) then return "held" end
    if type(value) ~= "number" then return "?" end
    return string.format(places == 2 and "%.2f" or "%.1f", value)
end

local function YesNo(value)
    if ns.IsSecret(value) then return "held" end
    if value == nil then return "?" end
    return value and "yes" or "no"
end

-- A frame by its name; a record's relativeTo is a name already.
local function Name(frame)
    if type(frame) == "string" then return frame end
    if type(frame) ~= "table" then return "none" end
    local name = Ask(frame, "GetName")
    if ns.IsSecret(name) then return "held" end
    if type(name) == "string" then return name end
    return frame == (ns.band and ns.band.art) and "our bar" or "unnamed"
end

local function Anchor(point, rel, relPoint, x, y)
    if ns.IsSecret(point) or ns.IsSecret(relPoint) then return "held" end
    if point == nil then return "no anchor" end
    return string.format("%s>%s.%s %s,%s", tostring(point), Name(rel), tostring(relPoint), Num(x), Num(y))
end

-- The bars the game's own options have on (2 and up; bar 1 is always on).
local function GameToggles()
    -- English like the rest of the report: it is read by whoever takes the bug report.
    local head = "Action bars on in the game's options: "
    local toggles = _G.GetActionBarToggles
    if type(toggles) ~= "function" then return head .. "unreadable" end
    local function Pack(...) return select("#", ...), { ... } end
    local ok, count, list = pcall(function() return Pack(toggles()) end)
    if not ok or count == 0 then return head .. "unreadable" end
    local on = {}
    for i = 1, count do
        if ns.IsSecret(list[i]) then return head .. "held" end
        if list[i] == true then on[#on + 1] = tostring(i + 1) end
    end
    return string.format("%s%s (of 2 to %d)", head, #on > 0 and table.concat(on, " ") or "none", count + 1)
end

-- The bar's record in the layout: edit mode keeps one per system and index.
local function Record(info, bar)
    if not (info and type(info.systems) == "table") or bar.system == nil then return nil end
    for _, system in ipairs(info.systems) do
        if system.system == bar.system and system.systemIndex == bar.systemIndex then return system end
    end
    return nil
end

local settingNames
local function SettingText(record)
    if not settingNames then
        settingNames = {}
        for name, id in pairs(Enum and Enum.EditModeActionBarSetting or ns.EMPTY) do settingNames[id] = name end
    end
    local parts = {}
    for _, entry in ipairs(type(record.settings) == "table" and record.settings or ns.EMPTY) do
        parts[#parts + 1] = (settingNames[entry.setting] or tostring(entry.setting)) .. " " .. tostring(entry.value)
    end
    return #parts > 0 and table.concat(parts, ", ") or "no settings"
end

local function RecordLine(info, bar)
    if not info then return "    layout: unreadable" end
    local record = Record(info, bar)
    if not record then return "    layout: no record of this bar" end
    local a = type(record.anchorInfo) == "table" and record.anchorInfo or ns.EMPTY
    return string.format("    layout: default spot %s, %s; %s", YesNo(record.isInDefaultPosition),
        Anchor(a.point, a.relativeTo, a.relativePoint, a.offsetX, a.offsetY), SettingText(record))
end

-- The first button: where it hangs and stands, and our holder for the bar while the classic bar holds it.
local function ButtonLine(bar)
    local button = type(bar.actionButtons) == "table" and bar.actionButtons[1]
    if not button then return "    first button: none" end
    local band = ns.band
    local holder = band and band.HolderOf and band.HolderOf(bar)
    local parent = Ask(button, "GetParent")
    local where = "on " .. Name(parent)
    if holder and parent and Ask(parent, "GetParent") == holder then where = "in our slot" end
    local line = string.format("    first button %s %s, seen %s, at %s,%s scale %s", Name(button), where, YesNo(Ask(button, "IsVisible")),
        Num(Ask(button, "GetLeft")), Num(Ask(button, "GetBottom")), Num(Ask(button, "GetEffectiveScale"), 2))
    if holder then
        line = line .. string.format("; our holder shown %s alpha %s", YesNo(Ask(holder, "IsShown")), Num(Ask(holder, "GetAlpha"), 2))
    end
    return line
end

-- Every line of the bars' part, the game's toggles first.
function ns.StatusBarLines()
    local lines = { GameToggles() }
    local info = ns.ActiveLayoutInfo()
    for _, row in ipairs(BARS) do
        local bar = row[1] and _G[row[1]] or (not row[1] and ns.GetMainBar()) or nil
        if type(bar) == "table" then
            lines[#lines + 1] = string.format("%s (%s): shown %s, default spot %s, %s, %sx%s scale %s", row[2], Name(bar),
                YesNo(Ask(bar, "IsShown")), YesNo(ns.InDefaultPosition(bar)), Anchor(Ask(bar, "GetPoint", 1)),
                Num(Ask(bar, "GetWidth")), Num(Ask(bar, "GetHeight")), Num(Ask(bar, "GetScale"), 2))
            lines[#lines + 1] = RecordLine(info, bar)
            lines[#lines + 1] = ButtonLine(bar)
        end
    end
    return lines
end

-- The active layout's share text with its length, so a cut paste shows; the report's last lines, being its longest.
function ns.StatusLayoutText()
    local text = ns.LayoutShareText(ns.ActiveLayoutInfo())
    if not text then return { "Edit mode layout text: not readable now" } end
    return { string.format("Edit mode layout text (%d characters, on the next line):", #text), text }
end
