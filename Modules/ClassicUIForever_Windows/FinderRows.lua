local _, ns = ...

-- The group finder's Browse rows at Era's sizes (Social/GroupFinder.lua lays the window; this file dresses what the
-- list draws in it): fonts, role icons, a raid's role counts, and a name or activity that gives way to the roles.
-- Widget calls only; the rows stay the client's.

local S = ns.social
local Plain = ns.Safe

-- A player row's "Roles:" label and a group row's member icons, from the row's right (its role icons follow the label).
local GROUP_ROW_ROLES_LABEL_RIGHT = -52
local GROUP_ROW_PARTY_ICONS_RIGHT = -16
-- A raid row's role counts, Era's (its RoleCountNoScriptsTemplate): 17 icons, small numbers in 17 by 14 boxes, a number
-- 1 off its icon and 4 off the next role. The damage icon's right stands 1 past the party icons', as Era's.
local GROUP_ROW_COUNT_ROLES = { "Damager", "Healer", "Tank" }
local GROUP_ROW_COUNT_ICON, GROUP_ROW_COUNT_BOX_W, GROUP_ROW_COUNT_BOX_H = 17, 17, 14
local GROUP_ROW_COUNT_NUMBER_GAP, GROUP_ROW_COUNT_ROLE_GAP = -1, -4
local GROUP_ROW_COUNT_RIGHT = -15
-- Your own listing's unlist button (not Era's: 24 wide, 8 in): the counts stand left of it while it shows.
local GROUP_ROW_COUNT_UNLIST_RIGHT = -35
-- What hangs off a row's name, the gap it keeps from the roles, and the least a name is cut to.
local NAME_TAIL = { "Name", "Level", "ClassIcon", "NewPlayerFriendlyIcon" }
local NAME_ROLES_GAP = 6
local NAME_MIN_WIDTH = 40

local function EraFont(text, font)
    if text and text.SetFontObject then text:SetFontObject(font) end
end

-- A raid's role counts at Era's size: this client's are a size up (large numbers, 27 icons) and ran over the activity.
-- Each number hangs off its icon, each icon off the role before it; the damage icon is placed by PlaceCount.
local function DressCount(count)
    if not count then return end
    local before
    for _, role in ipairs(GROUP_ROW_COUNT_ROLES) do
        local icon, number = count[role .. "Icon"], count[role .. "Count"]
        if icon and number then
            icon:SetSize(GROUP_ROW_COUNT_ICON, GROUP_ROW_COUNT_ICON)
            EraFont(number, "GameFontHighlightSmall")
            number:SetSize(GROUP_ROW_COUNT_BOX_W, GROUP_ROW_COUNT_BOX_H)
            if before then ns.SetPointOnce(icon, "RIGHT", before, "LEFT", GROUP_ROW_COUNT_ROLE_GAP, 0) end
            ns.SetPointOnce(number, "RIGHT", icon, "LEFT", GROUP_ROW_COUNT_NUMBER_GAP, 0)
            before = number
        end
    end
end

-- Wide-window rows put "Roles:" and the role icons over the name: moved to
-- the edge. Rows are made as the list scrolls, so each is dressed once.
local function DressRow(row)
    local display = row.DataDisplay
    if not display or not ns.Once(row, "finderRow") then return end
    -- Era's row plate: flat white at 4%, the list's dark showing between rows.
    if row.ResultBG then row.ResultBG:SetColorTexture(1, 1, 1, 0.04) end
    -- Era's type and class icon: this client's are a size up, and a long name ran into the roles.
    EraFont(row.Name, "GameFontNormal")
    EraFont(row.Level, "GameFontDisableSmallLeft")
    EraFont(row.ActivityName, "GameFontDisableSmallLeft")
    EraFont(display.PlayerCount and display.PlayerCount.Count, "GameFontHighlightSmall")
    -- The play style line (not Era's) at the activity's small size; the size alone, so the game's color stays.
    if row.PlaystyleLabel then row.PlaystyleLabel:SetFont(_G.GameFontDisableSmallLeft:GetFont()) end
    -- Era's role icons: a player's 16, a group's members 18, the count's dot 14 by 13.
    for _, icon in ipairs(display.Solo and display.Solo.Roles or {}) do icon:SetSize(16, 16) end
    for _, icon in ipairs(display.Enumerate and display.Enumerate.Icons or {}) do icon:SetSize(18, 18) end
    if display.PlayerCount and display.PlayerCount.Icon then display.PlayerCount.Icon:SetSize(14, 13) end
    if row.ClassIcon and row.Level then
        row.ClassIcon:SetSize(18, 18)
        ns.SetPointOnce(row.ClassIcon, "BOTTOMLEFT", row.Level, "BOTTOMRIGHT", 3, -1)
    end
    local solo = display.Solo
    if solo and solo.RolesText then
        EraFont(solo.RolesText, "GameFontHighlightSmall")
        ns.SetPointOnce(solo.RolesText, "RIGHT", solo, "RIGHT", GROUP_ROW_ROLES_LABEL_RIGHT, 0)
    end
    local all = display.Enumerate
    if all and all.Icon1 then
        ns.SetPointOnce(all.Icon1, "RIGHT", all, "RIGHT", GROUP_ROW_PARTY_ICONS_RIGHT, 0)
    end
    DressCount(display.RoleCount)
    -- One line, cut with dots where the roles stand (FitActivity).
    if row.ActivityName and row.ActivityName.SetMaxLines then row.ActivityName:SetMaxLines(1) end
end

-- The counts' right edge: Era's, or left of the unlist button on your own listing.
local function PlaceCount(display)
    local icon = display.RoleCount and display.RoleCount.DamagerIcon
    if not icon then return end
    local unlist = display.DelistButton
    local right = unlist and unlist:IsShown() and GROUP_ROW_COUNT_UNLIST_RIGHT or GROUP_ROW_COUNT_RIGHT
    ns.SetPointIf(icon, "RIGHT", display, "RIGHT", right, 0)
end

-- The roles block's left: a player's "Roles:", a raid's first count, a head count, else a group's first member icon.
local function RolesLeft(display)
    local solo, all, count, heads = display.Solo, display.Enumerate, display.RoleCount, display.PlayerCount
    if solo and solo:IsShown() and solo.RolesText then return Plain(solo.RolesText:GetLeft()) end
    if count and count:IsShown() and count.TankCount then return Plain(count.TankCount:GetLeft()) end
    if heads and heads:IsShown() and heads.Count then return Plain(heads.Count:GetLeft()) end
    if not (all and all:IsShown() and all.Icons) then return nil end
    local left
    for _, icon in ipairs(all.Icons) do
        local x = icon:IsShown() and Plain(icon:GetLeft())
        if x and (not left or x < left) then left = x end
    end
    return left
end

-- A long name gives way, so what hangs off it stays clear of the roles (Era's names were short: it cut them at 176).
local function FitName(row, limit)
    local name = row.Name
    if not (limit and name and name:IsShown()) then return end
    local right
    for _, key in ipairs(NAME_TAIL) do
        local piece = row[key]
        local x = piece and piece:IsShown() and Plain(piece:GetRight())
        if x and (not right or x > right) then right = x end
    end
    local over, width = right and right + NAME_ROLES_GAP - limit, Plain(name:GetWidth())
    if over and over > 0.5 and width then name:SetWidth(math.max(width - over, NAME_MIN_WIDTH)) end
end

-- The activity under the name gives way as well; its own width back once it fits (the client never sets it).
local activityCut = setmetatable({}, { __mode = "k" })
local function FitActivity(row, limit)
    local text = row.ActivityName
    if not (text and text:IsShown()) then return end
    local full = text.GetUnboundedStringWidth and text:GetUnboundedStringWidth() or text:GetStringWidth()
    local left, need = Plain(text:GetLeft()), Plain(full)
    local room = limit and left and math.max(limit - NAME_ROLES_GAP - left, NAME_MIN_WIDTH)
    if room and need and need > room + 0.5 then
        local have = Plain(text:GetWidth())
        if not have or math.abs(have - room) > 0.5 then text:SetWidth(room) end
        activityCut[text] = true
    elseif activityCut[text] then
        text:SetWidth(0)
        activityCut[text] = nil
    end
end

local function DressAndFit(row)
    DressRow(row)
    local display = row.DataDisplay
    if not display then return end
    PlaceCount(display)
    local limit = RolesLeft(display)
    FitName(row, limit)
    FitActivity(row, limit)
end

-- Every 0.1 s with the finder's fit: the client sets each name's width afresh as a row fills.
function S.DressFinderRows(page)
    local box = page and page.ScrollBox
    if not (box and box.ForEachFrame and page:IsShown()) then return end
    pcall(box.ForEachFrame, box, DressAndFit)
end
