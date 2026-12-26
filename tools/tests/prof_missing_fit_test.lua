-- Offline test under Lua 5.4 for an unlearned secondary profession's description on the professions page
-- (Modules/ClassicUIForever_Windows/ProfessionsBook.lua): at the page's own size a long language's lines stood taller
-- than their row, over the line above and the next row's words. The real file is loaded, the page built and filled.
-- Run from the addon root: lua tools/tests/prof_missing_fit_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

-- A region or frame of the client: every call answers nothing, but the ones a font string's size hangs on.
local QUIET = { "SetPoint", "ClearAllPoints", "SetAllPoints", "SetTexture", "SetTexCoord", "SetBlendMode",
    "SetJustifyH", "SetTextColor", "SetShadowColor", "SetFormattedText", "SetMinMaxValues", "SetValue", "SetDesaturated",
    "SetClipsChildren", "SetFrameLevel", "GetFrameLevel", "SetStatusBarTexture", "SetAlpha", "EnableMouse", "SetScale",
    "GetPoint", "SetParent" }
local Widget = {}
Widget.__index = Widget
for _, name in ipairs(QUIET) do Widget[name] = function() end end
local function New(kind)
    return setmetatable({ kind = kind, shown = true, w = 0, h = 0 }, Widget)
end
function Widget:Show() self.shown = true end
function Widget:Hide() self.shown = false end
function Widget:SetShown(on) self.shown = on and true or false end
function Widget:IsShown() return self.shown end
function Widget:SetSize(w, h) self.w, self.h = w, h end
function Widget:SetWidth(w) self.w = w end
function Widget:GetWidth() return self.w end
function Widget:SetHeight(h) self.h = h end
function Widget:GetHeight() return self.h end
function Widget:SetText(text) self.text = text end
function Widget:GetText() return self.text end
function Widget:SetFontObject(object) self.font, self.size, self.flags = object.file, object.size, "" end
function Widget:SetFont(file, size, flags) self.font, self.size, self.flags = file, size, flags end
function Widget:GetFont() return self.font, self.size, self.flags end
function Widget:CreateFontString() return New("FontString") end
function Widget:CreateTexture() return New("Texture") end
-- The client's wrap, near enough: a letter half its size wide, words kept whole, a line 1.03 its size (seven lines at
-- 9 stand a row's pitch, 64, in the game).
function Widget:GetStringHeight()
    if not self.text or self.text == "" or not self.size then return 0 end
    local room, lines, used = self.w / (self.size * 0.5), 1, 0
    for word in self.text:gmatch("%S+") do
        local n = utf8.len(word) or #word
        if used > 0 and used + 1 + n > room then
            lines, used = lines + 1, n
        else
            used = used + (used > 0 and 1 or 0) + n
        end
    end
    return lines * self.size * 1.03
end

local FONT = { file = "Fonts\\FRIZQT__.TTF", size = 10 }
SubSpellFont, GameFontHighlightSmall, GameFontNormalLarge, GameFontNormal = FONT, FONT, FONT, FONT
QuestTitleFontBlackShadow, QuestFont_Shadow_Small, QuestFont_Large, TextStatusBarText = FONT, FONT, FONT, FONT

local content = New("Frame")
ProfessionsFrame = New("Frame")
ProfessionsFrame.BookPage = New("Frame")
ProfessionsFrame.BookPage.ProfessionsContentFrame = content
function InCombatLockdown() return false end
unpack = table.unpack

local made = {}
local ns = { db = {} }
function ns.OnForever() return true end
function ns.NewFrame(kind, name, parent, template)
    if template then error("no such template offline") end
    local frame = New(kind)
    frame.parent = parent
    made[#made + 1] = frame
    return frame
end
function ns.SetShownIf(region, on) region:SetShown(on) end
function ns.SetPointOnce(region, ...) region:SetPoint(...) end
function ns.SetTex() return true end
function ns.PageInk(r, g, b) return r, g, b end
function ns.IsSecret() return false end
function ns.ThemeKey() return false end
for _, name in ipairs({ "OnToggle", "BronzeTint", "RoundIcon", "InkChrome", "Near", "PlaceSavedWindows", "Once", "FadeKeys",
    "TintGameArt", "HookMethod", "EachRegion", "EachChild" }) do
    ns[name] = function() end
end
ns.Sched = setmetatable({}, { __index = function() return function() end end })

local known = {}   -- slot (cook, fish, first aid) -> a learned profession's name
function GetProfessions()
    return nil, nil, known.faid and 5 or nil, known.fish and 4 or nil, known.cook and 3 or nil
end
function GetProfessionInfo(index)
    return "Skill " .. index, "icon", 150, 300, 0, 0, 100 + index, 0
end

local FRENCH = {
    PROFESSIONS_COOKING_MISSING = "Rendez visite à un maître de métier pour apprendre à cuisiner. La cuisine vous permet d'apprendre "
        .. "des recettes pour concocter des plats qui vous soigneront hors combat et vous donneront des améliorations temporaires.",
    PROFESSIONS_FISHING_MISSING = "Rendez visite à un maître de métier pour apprendre à pêcher. Vous pourrez attraper des poissons et "
        .. "autres choses étranges dans l'eau, et aussi cuisiner des plats de poisson délicieux grâce à la compétence Cuisine.",
    PROFESSIONS_FIRST_AID_MISSING = "Rendez visite à un maître de métier pour apprendre les bases du secourisme. Le secourisme vous "
        .. "permet de transformer le tissu en bandages pour vous soigner vous et vos alliés.",
}
local SHORT = {
    PROFESSIONS_COOKING_MISSING = "Visit a trainer to learn Cooking.",
    PROFESSIONS_FISHING_MISSING = "Visit a trainer to learn Fishing.",
    PROFESSIONS_FIRST_AID_MISSING = "Visit a trainer to learn First Aid.",
}
local function Speak(words)
    for key, text in pairs(words) do _G[key] = text end
end
PROFESSIONS_COOKING, PROFESSIONS_FISHING, PROFESSIONS_FIRST_AID = "Cuisine", "Pêche", "Secourisme"
PROFESSIONS_FIRST_PROFESSION, PROFESSIONS_SECOND_PROFESSION, PROFESSIONS_MISSING_PROFESSION = "First", "Second", "Visit a trainer."

assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/ProfessionsBook.lua"))("ClassicUIForever", ns)
local T = ns.prof
Check(T ~= nil and T.Build ~= nil, "the page's code loads")
Speak(FRENCH)
Check(T.Build() == true, "the page builds on the client's content frame")

-- The three secondary rows, in page order: plain frames on the content frame with no ring.
local rows = {}
for _, frame in ipairs(made) do
    if frame.parent == content and frame.missingText and frame.primary == false then rows[#rows + 1] = frame end
end
table.sort(rows, function(a, b) return a.index < b.index end)
Check(#rows == 3, "three secondary rows are built: " .. #rows)

local function Tallest()
    local most = 0
    for _, row in ipairs(rows) do
        local text = row.missingText
        if text:IsShown() then
            local h = text:GetHeight() > 0 and math.min(text:GetHeight(), text:GetStringHeight()) or text:GetStringHeight()
            most = math.max(most, h)
        end
    end
    return most
end
local function Sizes()
    local list = {}
    for i, row in ipairs(rows) do list[i] = select(2, row.missingText:GetFont()) end
    return list
end
local function OneSize(want)
    local s = Sizes()
    return s[1] == s[2] and s[2] == s[3] and (want == nil or s[1] == want), table.concat(s, ", ")
end

if #rows == 3 then
    local rowH = rows[1]:GetHeight()
    Check(rowH == 52, "a secondary row is 52 tall: " .. tostring(rowH))

    -- None learned, in French: seven lines at the page's size.
    T.FillRows()
    Check(rows[1].missingText:IsShown() and rows[1].missingText:GetText() == FRENCH.PROFESSIONS_COOKING_MISSING,
        "Cooking unlearned shows its description")
    Check(Tallest() <= rowH, string.format("French: no description stands taller than its row (%.1f in %d)", Tallest(), rowH))
    local same, list = OneSize()
    Check(same, "French: the three descriptions share one size: " .. list)
    Check(Sizes()[1] >= 8 and Sizes()[1] < 9, "French: a size under the page's 9 and not under 8: " .. list)
    for i = 1, 3 do
        Check(rows[i].missingText:GetHeight() == 0, "French: row " .. i .. " fits whole, none of it cut")
    end

    -- The page laid again (its size or option changed): the page's size comes back on every row, then the fit.
    T.Lay()
    Check(Tallest() <= rowH, string.format("French, laid again: still inside the row (%.1f)", Tallest()))

    -- Short words keep the page's size.
    Speak(SHORT)
    T.FillRows()
    same, list = OneSize(9)
    Check(same, "short words: the page's own size, 9, on all three: " .. list)
    Check(Tallest() <= rowH, "short words: inside the row")

    -- A learned profession's hidden words never drive the size.
    Speak(FRENCH)
    T.FillRows()
    known.cook, known.fish = true, true
    SHORT.PROFESSIONS_COOKING_MISSING, SHORT.PROFESSIONS_FISHING_MISSING = nil, nil
    Speak(SHORT)
    T.FillRows()
    Check(not rows[1].missingText:IsShown() and rows[3].missingText:IsShown(), "Cooking learned: its description away, First Aid's up")
    same, list = OneSize(9)
    Check(same, "only a short one showing: back at the page's 9: " .. list)

    -- Words no size holds: at the floor, cut at the row's height instead of standing over the next row.
    known.cook, known.fish = nil, nil
    Speak({ PROFESSIONS_FISHING_MISSING = string.rep("Rendez visite a un maitre de metier pour apprendre. ", 12) })
    T.FillRows()
    same, list = OneSize(8)
    Check(same, "far too long: the floor, 8, on all three: " .. list)
    Check(rows[2].missingText:GetHeight() == rowH, "far too long: held to the row's height: " .. tostring(rows[2].missingText:GetHeight()))
    Check(rows[1].missingText:GetHeight() == 0, "a description that fits keeps its own height")
    Check(Tallest() <= rowH, "far too long: nothing stands taller than its row")

    -- And free again once the words are short.
    Speak(SHORT)
    _G.PROFESSIONS_COOKING_MISSING, _G.PROFESSIONS_FISHING_MISSING = "Short.", "Short."
    T.FillRows()
    Check(rows[2].missingText:GetHeight() == 0, "short again: the held height is let go")

    -- The bare page: every row as with nothing learned, whatever the character knows; the next fill brings them back.
    known.cook, known.fish, known.faid = true, true, true
    T.FillRows()
    Check(rows[1].name:IsShown() and not rows[1].missingText:IsShown(), "all learned: names up, no description")
    T.FillBare()
    for i = 1, 3 do
        Check(rows[i].missingText:IsShown() and rows[i].missingHeader:IsShown() and not rows[i].name:IsShown()
            and not rows[i].bar:IsShown(), "bare page: row " .. i .. " shows its description, no name or bar")
    end
    T.FillRows()
    Check(rows[3].name:IsShown() and not rows[3].missingText:IsShown(), "filled again: the learned rows are back")
end

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("prof_missing_fit_test: ok")
