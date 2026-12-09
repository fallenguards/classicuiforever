local _, ns = ...
local L = ns.L

-- AllTheThings' list for the open profession under a side tab of ours (Forever, our book on), as What's Training's: a
-- page over the window, or its own window beside it past the side tabs (the option). Its own tab stands down; its list
-- is shown and hidden by its own window call, never its tab's (that one moves the side tabs onto its list's edge).

local T = ns.prof
local GAP = -17          -- the column's gap between tabs
local BESIDE = 4         -- its own window: this far past the side tabs
-- The page: What's Training's list box on this window (its page 3 in and 24 down, the rows 14 in and 51 down from
-- that, the foot 14 over the page's 3), with its scroll bar inside where that list's stands in its gutter.
local PAGE_LEFT, PAGE_TOP, PAGE_RIGHT, PAGE_FOOT = 17, -75, -17, 17
-- Its window's backdrop pieces (BackdropTemplate), faded on the page for our marble.
local BACKDROP = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge",
    "LeftEdge", "RightEdge", "Center" }

local attTab
local masks = setmetatable({}, { __mode = "k" })   -- the portrait holder -> our icon's round mask
local mode               -- "page" or "window" while its list stands as ours, else nil
local own                -- its dock as it set it: points, width and strata, put back when ours ends
local watched = false
local worn                -- the icon our tab wears

local function List() return _G.ATTWindowTradeskills end
local function OwnTab()
    local bar = _G.ProfessionsFrameTabSideBar
    local tabs = bar and bar.Tabs
    return type(tabs) == "table" and tabs[1] or nil
end
local function OwnWindow() return ns.db ~= nil and ns.db.attOwnWindow == true end

-- Its list can stand as ours on this window: Forever, our professions book and spellbook on, its list and tab made.
function T.AttOurs(frame)
    return frame ~= nil and ns.OnForever() and ns.ModuleInForce("professionsBook") and ns.SpellBookActive ~= nil
        and ns.SpellBookActive() and List() ~= nil and OwnTab() ~= nil
end

local function Shown(win) return win ~= nil and win:IsShown() end
function T.AttPageUp() return mode == "page" and Shown(List()) end
function T.AttTab() return attTab end

-- Its window's own look: the backdrop and grip faded and the close put away on the page; on its own, its close works
-- (its code disables it on this window, where its tab was the only way out; a click hides the list).
local function Dress(win, page)
    for _, key in ipairs(BACKDROP) do
        local piece = win[key]
        if piece and piece.SetAlpha then ns.SetAlphaIf(piece, page and 0 or 1) end
    end
    if win.Grip then ns.SetAlphaIf(win.Grip, page and 0 or 1) end
    local close = win.CloseButton
    if not close then return end
    ns.SetAlphaIf(close, page and 0 or 1)
    if close:IsMouseEnabled() == page then close:EnableMouse(not page) end
    if not page and not close:IsEnabled() then close:Enable() end
end

-- The window's portrait wears its logo while the page is up (masked round, as the portrait itself).
local function Portrait(frame, on)
    local holder = frame and frame.PortraitContainer
    local portrait = holder and holder.portrait
    if not portrait then return end
    local icon = ns.OwnTexture(holder, "attPortrait", "OVERLAY", 7)
    -- Hung on the portrait and its round mask once: they follow wherever the Era frame stands the portrait.
    if not masks[holder] then
        local mask = holder:CreateMaskTexture(nil, "OVERLAY")
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(holder.CircleMask or portrait)
        masks[holder] = mask
        icon:SetAllPoints(portrait)
        ns.WearMask(icon, mask, true)
    end
    local own = OwnTab()
    local logo = own and own.Icon and own.Icon:GetTexture()
    if on and logo and icon:GetTexture() ~= logo then icon:SetTexture(logo) end
    ns.SetShownIf(icon, on and logo ~= nil)
end

local function Cover(on)
    -- Our page under the list: the book faded, our trade skill page hidden, the marble shown.
    T.FadePage(on)
    ns.TradeSkillCover(on)
    if T.HideListFloors then T.HideListFloors() end
    local floor = on and T.ListFloor and T.ListFloor()
    if floor then floor:Show() end
    return floor
end

local function Enter(win)
    if not own then
        own = { points = ns.PointsOf(win), width = win:GetWidth(), strata = win:GetFrameStrata() }
    end
    if mode == "page" then
        if T.CloseTraining and T.TrainingListUp and T.TrainingListUp() then T.CloseTraining() end
        win:SetFrameStrata("HIGH")
        Dress(win, true)
    else
        Dress(win, false)
    end
end

local function Leave(win, was)
    if was == "page" then
        Dress(win, false)
        Portrait(ProfessionsFrame, false)
        if not (T.TrainingListUp and T.TrainingListUp()) then Cover(false) end
    end
    if own then
        win:SetFrameStrata(own.strata)
        ns.PutPoints(win, own.points)
        if own.width then win:SetWidth(own.width) end
        own = nil
    end
end

-- The page: in What's Training's list box over the face's marble, clear of the portrait ring and the header.
local function PlacePage(win, frame)
    Cover(true)
    Portrait(frame, true)
    ns.SetTwoPointsIf(win, "TOPLEFT", frame, "TOPLEFT", PAGE_LEFT, PAGE_TOP, "BOTTOMRIGHT", frame, "BOTTOMRIGHT", PAGE_RIGHT, PAGE_FOOT)
end

-- The side tabs' right edge past the window's, in screen units: our tabs and the game's shown ones.
local column = {}
local function AddRight(tab)
    if not (tab and tab:IsShown()) then return end
    local right, k = ns.Safe(tab:GetRight()), ns.Safe(tab:GetEffectiveScale())
    if right and k then column[#column + 1] = right * k end
end
local function ColumnPast(frame)
    local right, k = ns.Safe(frame:GetRight()), ns.Safe(frame:GetEffectiveScale())
    if not (right and k) then return nil end
    wipe(column)
    for _, tab in ipairs(T.ShownSideTabs and T.ShownSideTabs() or ns.EMPTY) do AddRight(tab) end
    if T.TrainingSideTabs then
        local face, train, att = T.TrainingSideTabs()
        AddRight(face)
        AddRight(train)
        AddRight(att)
    end
    local past = 0
    for _, edge in ipairs(column) do past = math.max(past, edge - right * k) end
    return past
end

-- Its own window: the window's height, past the side tabs; its width its own.
local function PlaceBeside(win, frame)
    local past, k = ColumnPast(frame), ns.Safe(win:GetEffectiveScale())
    if not (past and k and k > 0) then return end
    local x = past / k + BESIDE
    ns.SetTwoPointsIf(win, "TOPLEFT", frame, "TOPRIGHT", x, 0, "BOTTOMLEFT", frame, "BOTTOMRIGHT", x, 0)
end

local function Sync()
    local frame, win = ProfessionsFrame, List()
    if not (frame and win) then return end
    local want = T.AttOurs(frame) and attTab ~= nil and attTab:IsShown() and win:IsShown()
        and (OwnWindow() and "window" or "page") or nil
    if want ~= mode then
        local was = mode
        mode = want
        if was then Leave(win, was) end
        if want then Enter(win) end
    end
    if mode == "page" then
        PlacePage(win, frame)
    elseif mode == "window" then
        Dress(win, false)
        PlaceBeside(win, frame)
    end
    if attTab then attTab:SetChecked(Shown(win)) end
    if T.CheckSideTabs then T.CheckSideTabs() end
end

local function SetList(win, on)
    if win.SetVisible then win:SetVisible(on) else win:SetShown(on) end
end

local function Toggle()
    local win = List()
    if not win then return end
    if win:IsShown() then
        SetList(win, false)
    else
        SetList(win, true)
        PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
    end
    Sync()
end

-- The face tab and a side tab's press put the page away; its own window stays.
function T.CloseAttPage()
    local win = List()
    if mode ~= "page" or not Shown(win) then return end
    SetList(win, false)
    Sync()
end

local function OwnTabDown(tab)
    local frame = ProfessionsFrame
    if T.AttOurs(frame) then tab:Hide() end
end

-- From the side tabs' pass (Skills/ProfessionsFootTabs.lua): our tab under What's Training's (or in its spot), shown
-- while the list can show; its own tab stood down while ours stands, given back otherwise.
function T.AttSideTab(frame, trainTab, up, training, level)
    local ownTab = OwnTab()
    local ours = T.AttOurs(frame)
    if ownTab then
        ns.HookScriptOnce(ownTab, "OnShow", OwnTabDown, "profAttOwn")
        if ours then
            if ownTab:IsShown() then ownTab:Hide() end
        elseif not ownTab:IsShown() then
            ownTab:Show()
        end
    end
    if not ours then
        if attTab then attTab:Hide() end
        Sync()
        return
    end
    if not attTab then
        attTab = ns.NewSideTab(frame, 3, nil)
        attTab.tooltip = L["PROF_ATT_TAB"]
        attTab:SetScript("OnClick", Toggle)
    end
    -- Its own tab's icon (its logo, set by its code).
    local icon = ownTab.Icon and ownTab.Icon:GetTexture()
    if icon and icon ~= worn then
        worn = icon
        attTab:SetNormalTexture(icon)
    end
    if trainTab then
        if training then
            ns.SetPointOnce(attTab, "TOPLEFT", trainTab, "BOTTOMLEFT", 0, GAP)
        else
            ns.SetPointOnce(attTab, "TOPLEFT", trainTab, "TOPLEFT", 0, 0)
        end
    end
    if level then ns.SetLevelIf(attTab, level) end
    ns.SetShownIf(attTab, up == true)
    local win = List()
    if win and not watched then
        watched = true
        ns.Sched.Attach(win, { name = "prof.attList", every = 0, fn = Sync })
        -- Shut by its own close or its code: our tab and its dock follow at once (the watch above runs while it shows).
        ns.HookScriptOnce(win, "OnHide", Sync, "profAttList")
        ns.HookScriptOnce(win, "OnShow", Sync, "profAttList")
    end
    Sync()
end

ns.OnToggle(function(key)
    if key == "attOwnWindow" then Sync() end
end)
