-- Offline test under Lua 5.4 for the guild roster's rows as Era's (Modules/ClassicUIForever_Windows/SocialWindow.lua
-- S.PickRow, GuildRoster.lua Row_OnClick, GuildMemberCard.lua, GuildNoteBridge.lua). The author, 2026-12-10: a picked
-- row under the mouse lit twice (its picked bar and its hover bar, both added), where Era locks the row's one highlight;
-- and a second click on the picked member left their window open, where Era's click shuts it
-- (FriendsFrameGuildStatusButton_OnClick). Forever's own roster opens that window on every click.
-- The author, 2026-12-10: "double-clicking roster rows quickly is still starting a whisper with them": the rows kept a
-- double click of their own (a whisper), which took the quick second click from the row's click; Era's rows have none.
-- No issue or comment had asked for it (it came with the lists' first build, 2026-09-18), so the Who list's and Recent
-- Allies' went too: the lists' shared row takes a click only.
-- Run from the addon root: lua tools/tests/guild_row_era_test.lua (CI runs every tools/tests/*_test.lua).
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

local function Read(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end
local function Cut(text, from, upto)
    local a = assert(text:find(from, 1, true), from)
    local b = assert(text:find(upto, a, true), upto)
    return text:sub(a, b + #upto - 1)
end

------------------------------------------------------------------ one glow on a picked row

local social = Read("Modules/ClassicUIForever_Windows/SocialWindow.lua")
Check(social:find("row.Hover = ns.DressNew(row, bar or ns.ART.GOLD_BAR, bar and OWN_HL or GOLD_HL)", 1, true) ~= nil,
    "the row keeps its hover bar")
Check(social:find("    S.PickRow(row, selected)\n    row:Show()", 1, true) ~= nil, "every shown row is picked or not by S.PickRow")
Check(Read("Modules/ClassicUIForever_Windows/ContactPages.lua"):find("row.Selected:SetShown", 1, true) == nil,
    "the friends pages pick their rows the same way")

local S = {}
local hasPick = social:find("function S.PickRow(row, picked)", 1, true) ~= nil
Check(hasPick, "S.PickRow exists")
if hasPick then
    assert(load(Cut(social, "function S.PickRow(row, picked)", "\nend\n"), "@SocialWindow.lua", "t", { S = S }))()
    local function Row()
        local row = { Selected = {}, Hover = { alpha = 1 } }
        function row.Selected:SetShown(on) self.shown = on end
        function row.Hover:SetAlpha(a) self.alpha = a end
        return row
    end
    local row = Row()
    S.PickRow(row, true)
    Check(row.Selected.shown == true and row.Hover.alpha == 0, "picked: its bar shows and the hover adds nothing over it")
    S.PickRow(row, false)
    Check(row.Selected.shown == false and row.Hover.alpha == 1, "unpicked: the hover lights it again")
end

------------------------------------------------------------------ a second click shuts the member's window

local open, closed, cardShown, selection = false, 0, 0, nil
local G = {
    MemberWindowShown = function() return open end,
    CloseMemberWindow = function() closed = closed + 1 open = false end,
    ShowMemberCard = function() cardShown = cardShown + 1 end,
}
local env = setmetatable({
    G = G,
    EntryKey = function(e) return e.key end,
    UpdateRows = function() end,
    ShowRowMenu = function() end,
    SetGuildRosterSelection = function(i) selection = i end,
}, { __index = _G })
local roster = Read("Modules/ClassicUIForever_Windows/GuildRoster.lua")
local Click = assert(load(Cut(roster, "local function Row_OnClick(", "\nend\n") .. "return Row_OnClick",
    "@GuildRoster.lua", "t", env))()

local amy = { entry = { key = "amy", index = 3 } }
local bob = { entry = { key = "bob", index = 5 } }

Click(amy, "LeftButton")
open = true
Check(G.selected == "amy" and selection == 3 and cardShown == 1 and closed == 0, "a first click picks the member")
Click(amy, "LeftButton")
Check(closed == 1 and G.selected == nil and selection == 0, "a second click on the picked member shuts their window")
Click(amy, "LeftButton")
open = true
Check(G.selected == "amy" and closed == 1, "a third opens it again")
Click(bob, "LeftButton")
Check(G.selected == "bob" and closed == 1, "another member's click moves the window to them")
open = false
Click(bob, "LeftButton")
Check(G.selected == "bob" and closed == 1 and selection == 5, "the window shut by its X: a click on the picked one opens it")
-- Through the pad the client's row opened the window first; what counts is how it stood before the click.
open = true
Click(amy, "LeftButton", true, false)
Check(G.selected == "amy" and closed == 1, "pad: the window the click itself opened stays")
Click(amy, "LeftButton", true, true)
Check(closed == 2 and G.selected == nil, "pad: open before the click, it shuts")
G.selected, open = "bob", true
Click(bob, "RightButton")
Check(closed == 2 and G.selected == "bob", "a right-click never shuts it")

------------------------------------------------------------------ the window, the client's or ours

local card = Read("Modules/ClassicUIForever_Windows/GuildMemberCard.lua")
local detail = { visible = false, alpha = 1 }
function detail:IsVisible() return self.visible end
function detail:GetEffectiveAlpha() return self.alpha end
local frame = { GuildMemberDetailFrame = detail, shut = 0 }
function frame:CloseGuildMemberDetailFrame() self.shut = self.shut + 1 detail.visible = false end
local G2 = {}
local hasClose = card:find("function G.CloseMemberWindow()", 1, true) ~= nil
Check(hasClose, "G.CloseMemberWindow exists")
if hasClose then
    local a = assert(card:find("local function ClientCardShown()", 1, true))
    local b = assert(card:find("\nend\n", card:find("function G.CloseMemberWindow()", a, true), true))
    local chunk = "local card\n" .. card:sub(a, b + 4)
    assert(load(chunk, "@GuildMemberCard.lua", "t", setmetatable({ G = G2, CommunitiesFrame = frame,
        ns = {}, Safe = function(v, d) return v or d end }, { __index = _G })))()
    Check(G2.MemberWindowShown() == false, "nothing open: not shown")
    detail.visible = true
    Check(G2.MemberWindowShown() == true, "the client's window in sight: shown")
    detail.alpha = 0
    Check(G2.MemberWindowShown() == false, "the client's window on its unseen guild window: not shown")
    detail.alpha = 1
    G2.CloseMemberWindow()
    Check(frame.shut == 1 and not detail.visible, "the client's window shut by its own close")
end

------------------------------------------------------------------ a quick second click is a second click

-- The lists' shared row, the code run: a click and nothing else, so a quick second click reaches the row's click.
do
    local rowSrc = Cut(social, "local function ListRow(", "\nend\n")
    local scripts = {}
    local text = { SetPoint = function() end, SetWidth = function() end, SetJustifyH = function() end, SetWordWrap = function() end }
    local stubRow = { SetHeight = function() end, SetPoint = function() end, RegisterForClicks = function() end,
        CreateFontString = function() return text end, SetScript = function(_, kind, fn) scripts[kind] = fn end }
    local rowEnv = setmetatable({ ROW_H = 16, COLUMN_TEXT_GAP = 6, OWN_SEL = {}, GOLD_SEL = {}, OWN_HL = {}, GOLD_HL = {},
        ns = { NewFrame = function() return stubRow end, DressNew = function() return {} end, ART = { GOLD_BAR = "bar" } } },
        { __index = _G })
    local ListRow = assert(load(rowSrc .. "return ListRow", "@SocialWindow.lua", "t", rowEnv))()
    local function aClick() end
    -- Handed as the old lists handed theirs: a click, then a double click.
    ListRow({}, 1, { { key = "name", x = 0, w = 80, justify = "LEFT" } }, aClick, function() error("a double click") end)
    Check(scripts.OnClick == aClick and scripts.OnDoubleClick == nil, "a list row takes its click and has no double click")
    -- Each list makes its rows with its click and no second handler; none whispers from a click.
    local who = Read("Modules/ClassicUIForever_Windows/WhoList.lua")
    local pages = Read("Modules/ClassicUIForever_Windows/ContactPages.lua")
    Check(roster:find("S.ScrollRows(panel, panel.totals, 4, UpdateRows, COLUMNS, Row_OnClick, PlaceList)", 1, true) ~= nil,
        "the roster's rows: its click, then where the bar goes")
    Check(who:find("S.ScrollRows(panel, panel.found, 2, UpdateRows, COLUMNS, Row_OnClick, S.PlaceListBar)", 1, true) ~= nil,
        "the Who list's rows: its click, then where the bar goes")
    Check(select(2, pages:gsub("columns, RowClick, RowDoubleClick", "")) == 0 and select(2, pages:gsub("columns, RowClick[,)]", "")) == 2,
        "the friends pages' rows: their click alone")
    for name, src in pairs({ roster = roster, ["Who list"] = who, ["friends pages"] = pages }) do
        Check(src:find("ns.Whisper(self.entry.name)", 1, true) == nil, "no whisper from a click on a row of the " .. name)
    end
    -- Two quick clicks on one member, as the game sends them to a row with no double click: open, then shut.
    G.selected, open = nil, false
    local before = closed
    Click(amy, "LeftButton")
    open = true
    Click(amy, "LeftButton")
    Check(closed == before + 1 and G.selected == nil, "two quick clicks: the member's window opens, then shuts")
end

------------------------------------------------------------------ the pad reads the window before its click

local bridge = Read("Modules/ClassicUIForever_Windows/GuildNoteBridge.lua")
Check(bridge:find('if not down then padWasOpen = G.MemberWindowShown() end', 1, true) ~= nil,
    "the pad reads the window on its release, before the client's row opens it")
Check(bridge:find("Row_OnClick(row, button, true, padWasOpen)", 1, true) ~= nil, "and hands that to the row's click")
-- The pad's release, the code run: two releases 0.1 s apart on one member are two clicks of the row, no whisper.
do
    local a = assert(bridge:find('    pad:SetScript("PostClick", function(_, button, down)', 1, true))
    local b = assert(bridge:find("\n    end)\n", a, true))
    local clicks, whispers, clock = {}, 0, 50
    local padRow = { entry = { key = "amy", index = 3 }, IsVisible = function() return true end }
    local pad = { SetScript = function(self, _, fn) self.post = fn end }
    local padEnv = setmetatable({ pad = pad, index = 1, padWasOpen = false, lastPadClick = {}, GetTime = function() return clock end,
        G = { panel = { rows = { padRow } } },
        Row_OnClick = function(row, button, client, wasOpen) clicks[#clicks + 1] = { row, button, client, wasOpen } end,
        Row_OnDoubleClick = function() whispers = whispers + 1 end }, { __index = _G })
    assert(load(bridge:sub(a, b + 8), "@GuildNoteBridge.lua", "t", padEnv))()
    pad.post(pad, "LeftButton", false)
    clock = clock + 0.1
    padEnv.padWasOpen = true
    pad.post(pad, "LeftButton", false)
    Check(#clicks == 2 and whispers == 0, "pad: two quick releases are two clicks of the row (" .. #clicks .. " clicks, " .. whispers .. " whispers)")
    Check(clicks[2] ~= nil and clicks[2][4] == true, "pad: the second carries the window as it stood before it")
end

if failed > 0 then
    print(string.format("guild row era: %d failed", failed))
    os.exit(1)
end
print("guild row era: ok")
