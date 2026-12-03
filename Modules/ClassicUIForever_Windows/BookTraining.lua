local _, ns = ...

-- What's Training's list on a page of the classic book, under its own side tab, as that addon's spellbook tab shows it:
-- its floating window (built by its slash command) is carried into the book, its dialog chrome put away, its pieces on
-- Era's spots. The book shows and hides it with the page; its own openers open the book on the page.

-- Era's page, the rows 8 lower and one fewer (his pick): 16 apart, over the arrows' spots (hidden with the page);
-- the bar in the page's margin.
local ROWS = 21
local SEARCH_X, SEARCH_Y, SEARCH_W = 81, -34, 124
local ROW_X, ROW_Y = 26, -86
local BAR_TOP, BAR_RIGHT, BAR_FOOT = -83, -65, 81
-- The window's own rect: the page body, off the title row and foot tabs (its rows and bar hang on the book itself).
local BODY_TOP, BODY_RIGHT, BODY_FOOT = -30, -34, 79
-- The skill windows' black marble over the parchment (his pick: the words read better there), a region of the book
-- over its art and under its title and every child (the X, the tabs): its edges from the book's (x + right, y + up),
-- inside the art's bright inset lines (measured: rows 34 and 431, columns 15 and 349).
local TRAINING_MARBLE_LEFT = 19
local TRAINING_MARBLE_TOP = -35
local TRAINING_MARBLE_RIGHT = -41
local TRAINING_MARBLE_BOTTOM = 82
-- Over the page art's Textured color layers (one and two over its sublevel 0), whose parchment drew over the marble.
local TRAINING_MARBLE_SUBLEVEL = 4
-- The ring's corner lies on the marble: the ring alone and the icon in its hole drawn again over it.
local RING_PIECES = {
    { key = "sbIcon", layer = "BACKGROUND", sublevel = 5, w = 58, h = 58, point = "TOPLEFT", x = 10, y = -8 },
    { key = "sbRing", layer = "BACKGROUND", sublevel = 6, w = 96, h = 96, point = "TOPLEFT" },
}

local list, pieces

local function HideRegion(region) region:Hide() end

-- The marble on a frame wearing the spellbook's art (the book; the professions book's frame, Skills/ProfessionsTraining.lua).
function ns.TrainingMarble(frame, right, bottom)
    local marble = ns.MarbleFloor(frame, TRAINING_MARBLE_SUBLEVEL)
    ns.SetTwoPointsIf(marble, "TOPLEFT", frame, "TOPLEFT", TRAINING_MARBLE_LEFT, TRAINING_MARBLE_TOP,
        "BOTTOMRIGHT", frame, "BOTTOMRIGHT", right or TRAINING_MARBLE_RIGHT, bottom or TRAINING_MARBLE_BOTTOM)
    return marble
end

local function Pieces(book)
    if pieces then return pieces end
    pieces = ns.DressPieces(book, RING_PIECES, nil, true)
    pieces[#pieces + 1] = ns.TrainingMarble(book)
    for _, piece in ipairs(pieces) do piece:Hide() end
    return pieces
end

-- The icon What's Training's own tabs wear (its setting, a question mark unless the player picked another): its
-- spellbook launcher's for the book, its crafting tab's for the professions window; our book icon until that tab exists.
local OWN_ICON = "Interface\\Icons\\INV_Misc_Book_09"
function ns.TrainingTabIcon(crafting)
    local tab = crafting and _G.WhatsTrainingCraftingTab or _G.WhatsTrainingLauncher
    local icon = tab and (tab.Icon or tab.icon)
    local texture = icon and icon.GetTexture and icon:GetTexture()
    return texture or OWN_ICON
end

-- That icon on a training tab of ours, set again only as it changes.
local worn = setmetatable({}, { __mode = "k" })
function ns.WearTrainingIcon(tab, crafting)
    local icon = ns.TrainingTabIcon(crafting)
    if worn[tab] == icon then return end
    worn[tab] = icon
    tab:SetNormalTexture(icon)
end

local function BookShowsList(book)
    return book:IsShown() and ns.SpellBookTrainingUp()
end

-- Since 11.3 the window keeps its list on a child page, beside a professions page and its toggle; before, the window
-- itself was the list.
local function ListPage(frame)
    local page = frame.spellsPage or frame
    if page.rows and page.scrollBar and page.searchBox then return page end
    return nil
end

-- The window's pieces that are not the list, by name suffix.
local SPARE_CHILDREN = { "Close", "ProfessionToggle" }

local function Attach(frame, page, book)
    frame:SetParent(book)
    frame:SetFrameStrata(book:GetFrameStrata())
    frame:SetFrameLevel(book:GetFrameLevel() + 5)
    frame:SetMovable(false)
    frame:RegisterForDrag()
    frame:SetClampedToScreen(false)
    -- Its rows take the mouse; the window itself leaves the book's to the book.
    frame:EnableMouse(false)
    ns.EachRegion(frame, HideRegion)
    for _, suffix in ipairs(SPARE_CHILDREN) do
        local child = _G[frame:GetName() .. suffix]
        if child then child:Hide() end
    end
    if frame.professionsPage then frame.professionsPage:Hide() end
    ns.SetTwoPointsIf(frame, "TOPLEFT", book, "TOPLEFT", 0, BODY_TOP, "BOTTOMRIGHT", book, "BOTTOMRIGHT", BODY_RIGHT, BODY_FOOT)
    ns.SetPointOnce(page.searchBox, "TOPLEFT", book, "TOPLEFT", SEARCH_X, SEARCH_Y)
    page.searchBox:SetWidth(SEARCH_W)
    ns.SetTwoPointsIf(page.scrollBar, "TOPLEFT", book, "TOPLEFT", 0, BAR_TOP, "BOTTOMRIGHT", book, "BOTTOMRIGHT", BAR_RIGHT, BAR_FOOT)
    local rows = page.rows
    ns.SetTwoPointsIf(rows[1], "TOPLEFT", book, "TOPLEFT", ROW_X, ROW_Y, "RIGHT", page.scrollBar, "RIGHT", 0, 0)
    -- Built for more rows than the page holds: the rest stay out of sight and its bar scrolls by the page's count.
    page.maxRows = ROWS
    for i = ROWS + 1, #rows do
        rows[i]:SetAlpha(0)
        rows[i]:EnableMouse(false)
    end
    -- 11.3's window plays the spellbook's sounds as it shows and hides, which in the book is every page turn: its
    -- scripts give way (its page refreshes itself as it shows); the older window's stay, hooked.
    local paged = page ~= frame
    local Script = paged and frame.SetScript or frame.HookScript
    -- Shown from outside (its slash command, its minimap button): the book opens on the page.
    Script(frame, "OnShow", function(self)
        if BookShowsList(book) then return end
        if not ns.ShowSpellBookTraining() then self:Hide() end
    end)
    -- Hidden from outside while the page is up (the client's Escape, its minimap button): the book goes with it.
    Script(frame, "OnHide", function(self)
        if paged then page.searchBox:ClearFocus() end
        if BookShowsList(book) and not self:IsShown() then ns.HideSpellBook() end
    end)
    book:HookScript("OnHide", function() frame:Hide() end)
end

-- What's Training in its own window (the option): the tab shows and hides its window, which goes with the book.
function ns.TrainingOwnWindow() return ns.db and ns.db.trainingOwnWindow == true end
-- Its window already carried into the book: the page stays until the interface reloads (Core RELOAD_KEYS).
function ns.TrainingAttached() return list ~= nil end

local closers = setmetatable({}, { __mode = "k" })
-- Its window up, on its professions page when asked (11.3; false where it has none); shown already and not asked
-- for a page, it goes, so the tab works as a switch. book: hidden, it takes the window with it.
function ns.ToggleTrainingWindow(book, professions)
    local open = SlashCmdList and SlashCmdList.WHATSTRAINING
    if type(open) ~= "function" then return false end
    local frame = _G.WhatsTrainingFloatingFrame
    if frame and frame:IsShown() and not professions then
        frame:Hide()
        return true
    end
    local built = false
    if not frame then
        pcall(open, "")
        frame = _G.WhatsTrainingFloatingFrame
        built = true
    end
    if not frame then return false end
    if professions and not frame.SetProfessionView then
        if built then frame:Hide() end
        return false
    end
    if frame.SetProfessionView then frame:SetProfessionView(professions == true) end
    if not frame:IsShown() then frame:Show() end
    if book and not closers[book] then
        closers[book] = true
        book:HookScript("OnHide", function()
            local window = _G.WhatsTrainingFloatingFrame
            if window and window:IsShown() then window:Hide() end
        end)
    end
    return true
end

-- The list, carried into the book on first use; nil without the addon, or with its own window picked.
function ns.TrainingList(book)
    if list then return list end
    if ns.TrainingOwnWindow() then return nil end
    local open = SlashCmdList and SlashCmdList.WHATSTRAINING
    if type(open) ~= "function" then return nil end
    local frame = _G.WhatsTrainingFloatingFrame
    if not frame then
        -- Its command builds the window and shows it; another addon's code, kept from ending our click.
        pcall(open, "")
        frame = _G.WhatsTrainingFloatingFrame
    end
    local page = frame and ListPage(frame)
    if not page then return nil end
    Attach(frame, page, book)
    list = frame
    return frame
end

-- Once a session, out of a fight: the list carried into the book before its tab is ever pressed, since a fight builds
-- none; put away unless its page is up. A window that came up and gave no list is not left standing.
local carryTried = false
function ns.CarryTrainingList(book, pageUp)
    if carryTried or list or InCombatLockdown() or ns.TrainingOwnWindow() then return end
    carryTried = true
    local was = _G.WhatsTrainingFloatingFrame
    local carried = ns.TrainingList(book)
    if carried then
        if not pageUp then carried:Hide() end
    elseif not was and _G.WhatsTrainingFloatingFrame then
        _G.WhatsTrainingFloatingFrame:Hide()
    end
end

-- The page's pieces: the list up and the spells' slots, arrows, page number, search and options down, or back.
function ns.ShowTrainingPage(book, on)
    on = on == true and list ~= nil
    if list then
        list:SetShown(on)
        for _, piece in ipairs(Pieces(book)) do piece:SetShown(on) end
    end
    -- The drawn slots; the casting buttons over them are secure and stay as they are (their layer is down).
    for _, btn in ipairs(book.Buttons) do btn.slotFrame:SetShown(not on) end
    book.PageText:SetShown(not on)
    book.PrevPage:SetShown(not on)
    book.NextPage:SetShown(not on)
    book.Search:SetShown(not on and ns.db.spellBookSearch ~= false)
    if on then book.Options:Hide() end
end
