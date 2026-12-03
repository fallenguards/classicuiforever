-- Offline test under Lua 5.4 for a raid row's role counts in the group finder's Browse list (the author's snip,
-- 2026-11-30: three Upper Blackrock Spire raids, "2 tank 2 healer 6 damage" drawn large across the activity's name;
-- "overlapping issues. need to fix icon sizes in lfg").
-- Our rows wore Era's sizes for a player's roles, a party's member icons and the head count, but never for the role
-- counts a raid shows: those kept this client's large template (27 icons, large numbers in 22 wide boxes, 174 wide
-- from 39 in), and on our 289 wide rows they started left of where the activity ends.
-- The row below is laid from the client's own XML (Blizzard_LFGVanilla_Browse.xml, RoleCountLargeNoScriptsTemplate) and
-- filled as its code fills it; Modules/ClassicUIForever_Windows/FinderRows.lua and Core/Setters.lua are the real files, loaded whole.
-- Run from the addon root: lua tools/tests/finder_role_count_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 213 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

---------------------------------------------------------------- regions that are laid as the game lays them

-- A letter's width per font, from his snip: the activity's 21 letters in the small font ran 108 units.
local LETTER = { GameFontNormalLarge = 8, GameFontNormal = 6.3, GameFontDisableLeft = 6.3, GameFontHighlight = 6.3,
    GameFontHighlightLarge = 8, GameFontDisableSmallLeft = 108 / 21, GameFontHighlightSmall = 108 / 21 }
local function Noop() end
local function Side(point)
    if point:find("LEFT", 1, true) then return 0 end
    if point:find("RIGHT", 1, true) then return 1 end
    return 0.5
end

local Region = {}
local function New(kind, w, h, more)
    local region = { kind = kind, w = w or 0, h = h or 0, shown = true, points = {} }
    for k, v in pairs(more or {}) do region[k] = v end
    return setmetatable(region, { __index = function(_, k)
        if Region[k] then return Region[k] end
        -- Art and color calls do nothing here; an edit mode system's SetPointBase and its like are absent, as on a row.
        if type(k) == "string" and k:sub(1, 3) == "Set" and k:sub(-4) ~= "Base" then return Noop end
    end })
end
function Region:SetSize(w, h) self.w, self.h = w, h end
function Region:SetWidth(w) self.w = w end
function Region:GetHeight() return self.h end
function Region:GetSize() return self:GetWidth(), self.h end
function Region:ClearAllPoints() self.points = {} end
function Region:SetPoint(point, rel, relPoint, x, y)
    for i, p in ipairs(self.points) do
        if p[1] == point then table.remove(self.points, i) break end
    end
    self.points[#self.points + 1] = { point, rel, relPoint, x or 0, y or 0 }
end
function Region:GetNumPoints() return #self.points end
function Region:GetPoint(i)
    local p = self.points[i]
    if p then return p[1], p[2], p[3], p[4], p[5] end
end
function Region:IsShown() return self.shown end
function Region:Show() self.shown = true end
function Region:Hide() self.shown = false end
function Region:SetShown(on) self.shown = on and true or false end
function Region:SetText(text) self.text = text end
function Region:SetFontObject(font) self.font = type(font) == "table" and font.name or font end
function Region:SetMaxLines(n) self.maxLines = n end
-- Each side as its points give it: a left and a right point span the width, one point hangs the size off it.
function Region:Edges()
    if #self.points == 0 then return self.x, nil, nil end
    local left, right, middle
    for _, p in ipairs(self.points) do
        local at = p[2]:GetLeft() + Side(p[3]) * p[2]:GetWidth() + p[4]
        local side = Side(p[1])
        if side == 0 then left = at elseif side == 1 then right = at else middle = at end
    end
    return left, right, middle
end
function Region:Unbounded() return #(self.text or "") * (LETTER[self.font] or 6) end
function Region:GetWidth()
    local left, right = self:Edges()
    if left and right then return right - left end
    if self.kind == "FontString" and self.w == 0 then return self:Unbounded() end
    return self.w
end
function Region:GetLeft()
    local left, right, middle = self:Edges()
    if left then return left end
    if right then return right - self:GetWidth() end
    return middle - self:GetWidth() / 2
end
function Region:GetRight() return self:GetLeft() + self:GetWidth() end
local function Text(font, w, h)
    local text = New("FontString", w, h, { font = font, text = "" })
    text.GetUnboundedStringWidth = Region.Unbounded
    text.GetStringWidth = function(self) return math.min(self:Unbounded(), self:GetWidth()) end
    return text
end

---------------------------------------------------------------- the client's row (Mainline/Blizzard_LFGVanilla_Browse.xml)

-- Our list box runs from 22 to 311 of the window (Modules/ClassicUIForever_Windows/GroupFinder.lua PlaceList): a row is 289 wide.
local ROW_W = 289
local function Row()
    local row = New("Button", ROW_W, 72, { x = 0 })
    row.PartyIcon = New("Texture", 17, 17)
    row.PartyIcon:SetPoint("TOPLEFT", row, "TOPLEFT", 8, -14)
    row.Name = Text("GameFontNormalLarge", 0, 14)
    row.DiscordIcon = New("Texture", 16, 16, { shown = false })
    row.DiscordIcon:SetPoint("LEFT", row.Name, "RIGHT", 4, 0)
    row.Level = Text("GameFontDisableLeft", 0, 14)
    row.ClassIcon = New("Texture", 24, 24, { shown = false })
    row.ClassIcon:SetPoint("BOTTOMLEFT", row.Level, "BOTTOMRIGHT", 3, -5)
    row.NewPlayerFriendlyIcon = New("Texture", 20, 20, { shown = false })
    row.ActivityName = Text("GameFontDisableLeft", 0, 15)
    row.ActivityName:SetPoint("TOPLEFT", row.Name, "BOTTOMLEFT", 0, -2)
    row.PlaystyleLabel = Text("GameFontDisableLeft", 0, 15)
    row.ResultBG = New("Texture")

    local display = New("Frame", 200, 32)
    display:SetPoint("RIGHT", row, "RIGHT", -2, -1)
    row.DataDisplay = display

    local solo = New("Frame")
    solo:SetPoint("TOPLEFT", display, "TOPLEFT", 0, 0)
    solo:SetPoint("BOTTOMRIGHT", display, "BOTTOMRIGHT", 0, 0)
    solo.RolesText = Text("GameFontHighlight", 0, 20)
    solo.RolesText.text = "Roles:"
    solo.RolesText:SetPoint("RIGHT", solo, "RIGHT", -120, 0)
    solo.Roles = {}
    display.Solo = solo

    -- RoleCountLargeNoScriptsTemplate: the role icons at their atlas' own size (27, as the member icons are sized).
    local count = New("Frame")
    count:SetPoint("TOPLEFT", display, "TOPLEFT", 0, 0)
    count:SetPoint("BOTTOMRIGHT", display, "BOTTOMRIGHT", -24, 0)
    local before
    for _, role in ipairs({ "Damager", "Healer", "Tank" }) do
        local icon, number = New("Texture", 27, 27), Text("GameFontHighlightLarge", 22, 17)
        if before then icon:SetPoint("RIGHT", before, "LEFT", -5, 0) else icon:SetPoint("RIGHT", count, "RIGHT", -15, 0) end
        number:SetPoint("RIGHT", icon, "LEFT", -1, 0)
        count[role .. "Icon"], count[role .. "Count"] = icon, number
        before = number
    end
    display.RoleCount = count

    local all = New("Frame")
    all:SetPoint("TOPLEFT", display, "TOPLEFT", 0, 0)
    all:SetPoint("BOTTOMRIGHT", display, "BOTTOMRIGHT", 0, 0)
    all.Icons = {}
    for i = 1, 5 do
        local icon = New("Texture", 27, 27)
        if i == 1 then icon:SetPoint("RIGHT", all, "RIGHT", -40, 0) else icon:SetPoint("CENTER", all.Icons[i - 1], "CENTER", -27, 0) end
        all.Icons[i] = icon
    end
    all.Icon1 = all.Icons[1]
    display.Enumerate = all

    local heads = New("Frame")
    heads:SetPoint("TOPLEFT", display, "TOPLEFT", 0, 0)
    heads:SetPoint("BOTTOMRIGHT", display, "BOTTOMRIGHT", -28, 0)
    heads.Icon = New("Texture", 18, 17)
    heads.Icon:SetPoint("RIGHT", heads, "RIGHT", -16, 0)
    heads.Count = Text("GameFontHighlight", 22, 18)
    heads.Count:SetPoint("RIGHT", heads.Icon, "LEFT", -1, 0)
    display.PlayerCount = heads

    display.DelistButton = New("Button", 24, 22, { shown = false })
    display.DelistButton:SetPoint("RIGHT", display, "RIGHT", -8, 0)
    return row
end

-- LFGBrowseSearchEntry_Update for a group's row, and LFGBrowseGroupDataDisplay_Update under it.
local NAME_MAX = 200
local function ClientFill(row, info)
    row.Level:Hide()
    row.ClassIcon:Hide()
    row.Name:SetPoint("TOPLEFT", row.PartyIcon, "TOPRIGHT", 0, 0)
    row.Name:SetWidth(0)
    row.Name:SetText(info.leader)
    row.Level:SetPoint("BOTTOMLEFT", row.Name, "BOTTOMRIGHT", 4, 0)
    row.ActivityName:SetText(info.activity)
    if row.Name:GetWidth() > NAME_MAX then row.Name:SetWidth(NAME_MAX) end
    local display = row.DataDisplay
    for _, key in ipairs({ "Solo", "RoleCount", "Enumerate", "PlayerCount", "DelistButton" }) do display[key]:Hide() end
    display[info.kind]:Show()
    if info.kind == "RoleCount" then
        display.RoleCount.TankCount:SetText("2")
        display.RoleCount.HealerCount:SetText("2")
        display.RoleCount.DamagerCount:SetText("6")
    end
    if info.own then display.DelistButton:Show() end
end

---------------------------------------------------------------- our code

local S = {}
local ns = { social = S, IsSecret = function() return false end, AnySecret = function() return false end,
    Safe = function(v, fallback) if v == nil then return fallback end return v end }
local env = setmetatable({ GameFontDisableSmallLeft = { GetFont = function() return "Fonts\\FRIZQT__.TTF", 10, "" end } },
    { __index = _G })
rawset(env, "_G", env)
assert(loadfile(ROOT .. "/Core/Setters.lua", "t", env))("ClassicUIForever", ns)
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/FinderRows.lua", "t", env))("ClassicUIForever", ns)

local rows, errors = {}, {}
local page = New("Frame")
page.ScrollBox = { ForEachFrame = function(_, fn)
    for _, row in ipairs(rows) do
        local ok, err = pcall(fn, row)
        if not ok then errors[#errors + 1] = tostring(err) end
    end
end }
local function Pass() S.DressFinderRows(page) end

-- What he looks at: the activity's letters and the counts' first number never share a column.
local GAP = 6
local function Clear(row)
    local first = row.DataDisplay.RoleCount.TankCount
    return row.ActivityName:GetRight() + GAP <= first:GetLeft() + 0.01
end

---------------------------------------------------------------- his snip: a raid's row as the client lays it

local raid = Row()
rows[1] = raid
ClientFill(raid, { leader = "Satoko Kirigaya", activity = "Upper Blackrock Spire", kind = "RoleCount" })
raid.Name.font, raid.ActivityName.font = "GameFontNormal", "GameFontDisableSmallLeft"
local count = raid.DataDisplay.RoleCount
Check(math.abs(count.TankCount:GetLeft() - 88) < 0.01 and math.abs(raid.ActivityName:GetRight() - 133) < 0.01,
    "the client's layout, as in his snip: the counts begin at 88, the activity's name runs to 133")
Check(not Clear(raid), "so the first number and its icon stand over the name's end (his picture)")

Pass()
Check(#errors == 0, "the pass over the list runs clean" .. (errors[1] and (": " .. errors[1]) or ""))
Check(Clear(raid), "after our pass: Upper Blackrock Spire ends clear of the first count")
local sized = true
for _, role in ipairs({ "Tank", "Healer", "Damager" }) do
    local icon, number = count[role .. "Icon"], count[role .. "Count"]
    if icon.w ~= 17 or icon.h ~= 17 or number.w ~= 17 or number.h ~= 14 or number.font ~= "GameFontHighlightSmall" then sized = false end
end
Check(sized, "the three role icons are Era's 17, the numbers small in Era's 17 by 14 boxes")
Check(math.abs(count.DamagerIcon:GetRight() - (ROW_W - 2 - 15)) < 0.01,
    "the damage icon's right edge stands 15 in from the roles' box, 1 past where the party icons end")
Check(math.abs(count.TankCount:GetLeft() - (ROW_W - 2 - 15 - 3 * 17 - 3 * 17 - 3 * 1 - 2 * 4)) < 0.01,
    "the block is Era's 113 wide: number, 1, icon, 4, and so on")
Check(count.TankCount:GetRight() <= count.TankIcon:GetLeft() and count.TankIcon:GetRight() <= count.HealerCount:GetLeft()
    and count.HealerIcon:GetRight() <= count.DamagerCount:GetLeft(), "no number or icon of the block sits on its neighbour")

-- The list is fitted ten times a second: nothing drifts.
local before = { count.TankCount:GetLeft(), raid.ActivityName:GetWidth(), raid.Name:GetWidth() }
for _ = 1, 5 do Pass() end
Check(before[1] == count.TankCount:GetLeft() and before[2] == raid.ActivityName:GetWidth() and before[3] == raid.Name:GetWidth(),
    "five more passes leave the row as it stood")
Check(raid.ActivityName:GetWidth() == raid.ActivityName:Unbounded(), "a name that fits is not cut")

---------------------------------------------------------------- a longer activity, a longer leader

ClientFill(raid, { leader = "Satoko Kirigaya", activity = "Upper Blackrock Spire (Ten Player, Heroic)", kind = "RoleCount" })
Check(not Clear(raid), "a 42 letter activity would reach the counts")
Pass()
Check(Clear(raid) and raid.ActivityName.maxLines == 1, "it gives way: cut on its one line, clear of the first count")
ClientFill(raid, { leader = "Satoko Kirigaya", activity = "Molten Core", kind = "RoleCount" })
Pass()
Check(raid.ActivityName:GetWidth() == raid.ActivityName:Unbounded(), "the row filled with a short activity next: its whole name again")

ClientFill(raid, { leader = "Averyveryverylongleadername Thesecond", activity = "Molten Core", kind = "RoleCount" })
Check(raid.Name:GetRight() > count.TankCount:GetLeft(), "a leader's name at the client's 200 limit would reach the counts")
Pass()
Check(raid.Name:GetRight() + GAP <= count.TankCount:GetLeft() + 0.01, "the name gives way to the counts too")

---------------------------------------------------------------- your own listing: the unlist button

ClientFill(raid, { leader = "Satoko Kirigaya", activity = "Upper Blackrock Spire", kind = "RoleCount", own = true })
Pass()
local unlist = raid.DataDisplay.DelistButton
Check(count.DamagerIcon:GetRight() <= unlist:GetLeft(), "your own raid's row: the counts stand left of its unlist button")
Check(Clear(raid), "and the activity still ends clear of them")
ClientFill(raid, { leader = "Satoko Kirigaya", activity = "Upper Blackrock Spire", kind = "RoleCount" })
Pass()
Check(math.abs(count.DamagerIcon:GetRight() - (ROW_W - 2 - 15)) < 0.01, "another group's raid on that row next: back at the edge")

---------------------------------------------------------------- the other kinds of row, as before

local party = Row()
rows[2] = party
ClientFill(party, { leader = "Herbn Priest", activity = "Scholomance", kind = "Enumerate" })
Pass()
local icons = party.DataDisplay.Enumerate.Icons
Check(icons[1].w == 18 and icons[5].w == 18 and math.abs(icons[1]:GetRight() - (ROW_W - 2 - 16)) < 0.01,
    "a party's row: its member icons Era's 18, the first 16 in, as before")
Check(party.Name:GetWidth() == party.Name:Unbounded() and party.ActivityName:GetWidth() == party.ActivityName:Unbounded(),
    "its short name and activity are whole, as before")
ClientFill(party, { leader = "Averyveryverylongleadername Thesecond", activity = "Scholomance", kind = "Enumerate" })
Pass()
Check(party.Name:GetRight() + GAP <= icons[5]:GetLeft() + 0.01, "its long name gives way to the member icons, as before")

local heads = Row()
rows[3] = heads
ClientFill(heads, { leader = "Averyveryverylongleadername Thesecond", activity = "Alterac Valley", kind = "PlayerCount" })
Pass()
Check(heads.Name:GetRight() + GAP <= heads.DataDisplay.PlayerCount.Count:GetLeft() + 0.01,
    "a head count row: a long name gives way to the count")

-- A heading row has no roles box: passed by, no error.
rows[4] = New("Button", ROW_W, 24, { x = 0 })
Pass()
Check(#errors == 0, "a heading row among them: the pass still runs clean" .. (errors[1] and (": " .. errors[1]) or ""))

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("finder_role_count_test: ok")
