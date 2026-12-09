local _, ns = ...
if ns.OnForever() then return end

-- Retail's crafting window: the old trade skill window (Skills/TradeSkill.lua) as its Recipes page; the game's own page
-- for what 1.x never had (the other tabs, runeforging, an NPC's crafts, a recipe opened there till the window shuts).
-- Watched from our child under the window, and one hook on its width (KeepWidth); nothing of the game's page is called.

local L = ns.L
local R = ns.tradeReagents

local GAME_W, GAME_H = 942, 658
-- Era's first foot tab (its character window's) is centered 60 in from its frame's left; that frame stands 10 left of
-- this window (Skills/ProfessionsBookFrame.lua, trade), so its first tab is centered 50 in from this window's left.
local ERA_FIRST_TAB = 50
local PARK_X = 6000
local state = { ours = false, game = false }
-- The x ours last stood the window at, the game's panel offset (35, for its own page's art) taken off.
local stoodX

-- The game's page width for its tab, as it last set it.
local function GameWidth(frame)
    local width = frame.currentPageWidth
    return type(width) == "number" and width or GAME_W
end

-- Ours stands for the Recipes tab of a profession the player crafts from: whenever no other page of the game's is up,
-- so on the window's first frame too. The game shows it 1 wide and empty and picks its tab a few frames later; ours
-- waited for that pick and the window jumped into place (#233).
local OTHER_PAGES = { "SpecPage", "OrdersPage" }
local function Wanted(frame)
    if not ns.TradeSkillActive() or state.game then return false end
    for _, key in ipairs(OTHER_PAGES) do
        local other = frame[key]
        if other and other:IsShown() then return false end
    end
    return not (C_TradeSkillUI.IsRuneforging() or C_TradeSkillUI.IsNPCCrafting())
end

-- The game's tab pick sets its page's 942 and lays its windows by the window's width in that same call: beside our
-- book's 575 that ran past the screen and the game shut the book (#233). Ours is back at its own width before that
-- lay reads it. No watch runs inside that call, hence a hook; the game's manager itself is never called.
local narrowing = false
local function KeepWidth(frame)
    if narrowing or not Wanted(frame) or (InCombatLockdown() and ns.Safe(frame:IsProtected(), true)) then return end
    local width, now = ns.TradeSkillWindowSize(), ns.Safe(frame:GetWidth())
    if not now or math.abs(now - width) <= 0.5 then return end
    narrowing = true
    pcall(frame.SetWidth, frame, width)
    narrowing = false
end

-- The game's page out of sight and still running, or back in its window at the game's size.
local function Park(frame, page, on)
    if on then
        page:SetSize(GameWidth(frame), GAME_H)
        ns.SetPointOnce(page, "TOPLEFT", frame, "TOPLEFT", PARK_X, 0)
    else
        page:ClearAllPoints()
        page:SetAllPoints(frame)
        frame:SetSize(GameWidth(frame), GAME_H)
    end
    ns.SetAlphaIf(page, on and 0 or 1)
end

-- The window is the page's size: its border's corners hang 3 below (Forever's -8 and the tab row's lift of 5), so the
-- metal's line stands 2 under the page's buttons.
local function Fit(frame)
    local width, height = ns.TradeSkillWindowSize()
    if math.abs(frame:GetWidth() - width) > 0.5 or math.abs(frame:GetHeight() - height) > 0.5 then
        frame:SetSize(width, height)
        return true
    end
end

-- In the game's center slot beside our book, which it spaces as its own 575 wide window; the book is ours in the row
-- and stands past this one (Spells/BookPages.lua), so this one takes the row's start, as when it opened first (#233).
local function BesideBook(frame)
    local getPanel = _G.GetUIPanel
    if not (getPanel and getPanel("center") == frame) then return false end
    local left = getPanel("left")
    return left ~= nil and ns.BookPageWindow(left) ~= nil
end

-- The game lays this window for its own 658 tall page, raised by its fit to stay on screen, and 35 right of the row's
-- start; ours is shorter and stands on the row's line and start as the game's other windows do (profwin read -55
-- against the line's -116). The offset comes off each time the game lays it again. Out of a fight, by snippet.
local function OnLine(frame)
    if ns.MoverHolds(frame) or (ns.WindowMoving and ns.WindowMoving(frame)) then return end
    if ns.Safe(frame:GetNumPoints()) ~= 1 then return end
    local point, rel, relPoint, x, y = frame:GetPoint(1)
    x, y = ns.Safe(x), ns.Safe(y)
    if point ~= "TOPLEFT" or relPoint ~= "TOPLEFT" or not (x and y) then return end
    if rel and rel ~= UIParent and rel ~= ns.windowParts.eraHost then return end
    local ratio = ns.WindowRatio(frame) or 1
    local laidAgain = not ns.Near(x, stoodX, 0.5)
    local start, top = ns.GameRow()
    local wantY = top / ratio
    if not laidAgain and ns.Near(y, wantY, 0.5) then return end
    if ns.FramePlaced(frame) then return end
    local wantX = x
    if laidAgain then wantX = BesideBook(frame) and start / ratio or x - ns.GameXOffset(frame) / ratio end
    if not ns.windowParts.TopLeft(frame, wantX, wantY) then return end
    stoodX = wantX
    return true
end

-- The window stands where ours put it, its panel offset off: the row learns no shift from that offset (UI/GameSpot.lua).
function ns.CraftingOffsetTaken(frame)
    if frame ~= ProfessionsFrame or not stoodX or ns.Safe(frame:GetNumPoints()) ~= 1 then return false end
    local _, _, _, x = frame:GetPoint(1)
    return ns.Near(x, stoodX, 0.5)
end

-- Every frame the window shows. In a fight a protected window keeps the page it has.
local function Tick()
    local frame = ProfessionsFrame
    local page = frame.CraftingPage
    local panel = ns.TradeSkillPage()
    if not page or not panel then return end
    local locked = InCombatLockdown() and (ns.Safe(frame:IsProtected(), true) or ns.Safe(page:IsProtected(), true))
    local ours = Wanted(frame)
    local resized, moved = false, false
    if ours ~= state.ours and not locked then
        state.ours = ours
        Park(frame, page, ours)
        resized = true
    end
    if state.ours and not locked then
        resized = Fit(frame) or resized
        moved = OnLine(frame) or false
    end
    -- The foot tabs fit the window's width now (Windows/Tabs.lua): ours is narrower than the game's row.
    if resized then ns.SystemTabRow(frame.TabSystem) end
    -- Ours in the row (the book's page past this window) stand by this window's box: laid again in this frame, not at
    -- the row's next pass (the page stood 35 aside for two frames, by the game's offset not yet taken off, #233).
    if resized or moved then
        ns.LayWindowsNow()
        ns.KeepBookPageSpot()
    end
    ns.SetShownIf(panel, state.ours)
    -- The game's size button belongs to its own page: on ours it is gone, not faded (faded, it still took the click).
    local own = frame.MaximizeMinimize
    if own and not locked then ns.SetShownIf(own, not state.ours) end
end

ns.EventFrame({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD" }, function(self)
    if not ProfessionsFrame then return end
    self:UnregisterAllEvents()
    ns.Sched.Attach(ProfessionsFrame, { name = "tradeskill.retail", every = 0, fn = Tick })
    ns.SystemTabRow(ProfessionsFrame.TabSystem, ERA_FIRST_TAB)
    ns.HookMethod(ProfessionsFrame, "SetWidth", KeepWidth)
    ns.Sched.OnVisible(ProfessionsFrame, "tradeskill.game", function(shown)
        if not shown then state.game, stoodX = false, nil end
    end)
end)

------------------------------------------------------------------ the page's retail pieces

-- A recipe in the game's own page, till the window shuts: the game opens it there on its own answer to this ask.
local function OpenInGame(recipeID)
    state.game = true
    C_TradeSkillUI.OpenRecipe(recipeID)
end

-- Called once as the page is built: the best quality check and the line that opens the game's page, laid per recipe
-- through panel.LayRetail. The expansion pick is in the Filter menu (Skills/TradeSkillExtras.lua).
function ns.TradeSkillRetailParts(panel, refresh, selectedInfo)
    local detail = panel.detail
    R.Changed = refresh
    panel:SetPoint("BOTTOMRIGHT", ProfessionsFrame, "BOTTOMRIGHT", 0, 0)
    local best = ns.SmallCheck(detail, _G.PROFESSIONS_USE_BEST_QUALITY_REAGENTS or "", 1, 0.82, 0)
    best:SetPoint("TOPRIGHT", detail, "TOPRIGHT", -14 - math.ceil(best.label:GetStringWidth() or 120), -22)
    best:SetScript("OnClick", function(self) ns.CheckSound(self) end)
    panel.best = best

    local more = ns.NewFrame("Button", nil, detail)
    more:SetHeight(14)
    more:SetPoint("TOPRIGHT", detail, "TOPRIGHT", -14, -50)
    local text = more:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    text:SetPoint("RIGHT", more, "RIGHT", 0, 0)
    more:SetHighlightTexture(ns.ART.HILIGHT, "ADD")
    more:SetScript("OnClick", function()
        local info = selectedInfo()
        if info then OpenInGame(info.recipeID) end
    end)

    function panel.LayRetail(info, schematic, gameOnly)
        best:SetShown(R.Tiered(schematic) and not gameOnly)
        -- A gathering profession's journal has nothing to make.
        local extras = (gameOnly and not info.isGatheringRecipe) or R.HasExtras(info, schematic)
        more:SetShown(extras)
        if extras then
            text:SetText(gameOnly and L["SKILL_MADE_IN_THE_GAME_WINDOW"] or L["SKILL_MORE_IN_THE_GAME_WINDOW"])
            more:SetWidth(math.ceil(text:GetStringWidth() or 100))
        end
    end
end
