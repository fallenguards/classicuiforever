-- Offline test under Lua 5.4 for AllTheThings' list on the professions window (Modules/ClassicUIForever_Windows/
-- ProfessionsAtt.lua; #159 and the author's ask 2026-12-09: "within a professions window the ATT needs to be converted to
-- a tab just like what can i train is. with the same options for in-window vs side-by-side window display", and "it
-- opens a window to the side but doesn't respect side tabs and so it overlaps them. also ... the close window button is
-- greyed out and doesn't work"). On Forever with our book on: a side tab of ours stands for its own; the list is a page
-- over the window (the default) or, with the option, its own window past the side tabs with its close working.
-- Run from the addon root: lua tools/tests/att_prof_tab_test.lua (CI runs every tools/tests/*_test.lua).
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

------------------------------------------------------------------ the stub client

local fight = false
local function Region(fields)
    local r = fields or {}
    r.shown = r.shown == nil and true or r.shown
    r.alpha = r.alpha or 1
    function r:IsShown() return self.shown end
    function r:Show() self.shown = true; if self.onShow then self.onShow(self) end end
    function r:Hide()
        local was = self.shown
        self.shown = false
        if was and self.onHide then self.onHide(self) end
    end
    function r:SetShown(on) if on then self:Show() else self:Hide() end end
    function r:SetAlpha(a) self.alpha = a end
    function r:GetAlpha() return self.alpha end
    return r
end

-- AllTheThings' list window: its dock at the window's right edge, 350 wide, its close disabled by its own code.
local function ListWindow()
    local win = Region({ shown = false, strata = "MEDIUM", width = 350, scale = 1 })
    win.points = { { "TOPLEFT", "ProfessionsFrame", "TOPRIGHT", 0, 0 }, { "BOTTOMLEFT", "ProfessionsFrame", "BOTTOMRIGHT", 0, 0 } }
    for _, key in ipairs({ "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge",
        "LeftEdge", "RightEdge", "Center" }) do win[key] = Region() end
    win.Grip = Region()
    local close = Region({ enabled = false, mouse = true })
    function close:IsEnabled() return self.enabled end
    function close:Enable() self.enabled = true end
    function close:IsMouseEnabled() return self.mouse end
    function close:EnableMouse(on) self.mouse = on end
    -- Its click: the parent hides (its OnCloseButtonPressed).
    function close:Click() if self.enabled and self.mouse then win:Hide() end end
    win.CloseButton = close
    function win:SetVisible(on) if on then self:Show() else self:Hide() end end
    function win:SetFrameStrata(s) self.strata = s end
    function win:GetFrameStrata() return self.strata end
    function win:GetWidth() return self.width end
    function win:SetWidth(w) self.width = w end
    function win:GetEffectiveScale() return self.scale end
    return win
end

local win = ListWindow()
local ownTab = Region({ Icon = { GetTexture = function() return "logo_32x32" end } })
_G.ATTWindowTradeskills = win
_G.ProfessionsFrameTabSideBar = { Tabs = { ownTab } }
_G.ProfessionsFrame = { right = 400, scale = 1 }
-- Its portrait and round mask (PortraitFrameTemplate).
local maskMade
ProfessionsFrame.PortraitContainer = { portrait = { name = "portrait" }, CircleMask = { name = "circle" } }
function ProfessionsFrame.PortraitContainer:CreateMaskTexture()
    maskMade = { SetTexture = function(self, file) self.file = file end, SetAllPoints = function(self, rel) self.over = rel end }
    return maskMade
end
function ProfessionsFrame:GetRight() return self.right end
function ProfessionsFrame:GetEffectiveScale() return self.scale end
InCombatLockdown = function() return fight end
PlaySound = function() end
SOUNDKIT = { IG_ABILITY_PAGE_TURN = 1 }
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end

------------------------------------------------------------------ the stub addon

local forever, bookOn, spellBookOn = true, true, true
local db = { attOwnWindow = false }
local faded, covered, floorShown, trainingUp, trainingClosed, checks = nil, nil, false, false, 0, 0
local floor = { name = "marble" }
local job, toggles = nil, {}
local function Tab(name)
    local tab = Region({ name = name, shown = false, checked = false, right = 433, scale = 1 })
    function tab:SetChecked(on) self.checked = on end
    function tab:SetNormalTexture(icon) self.icon = icon end
    function tab:SetScript(script, fn) self[script] = fn end
    function tab:Click() self.OnClick(self) end
    function tab:GetRight() return self.right end
    function tab:GetEffectiveScale() return self.scale end
    return tab
end
local face, train = Tab("face"), Tab("train")
local gameTabs = { Tab("profession") }
gameTabs[1].shown = true

local T = {}
local ns = {
    prof = T, db = db, EMPTY = {},
    L = setmetatable({}, { __index = function(_, k) return k end }),
    OnForever = function() return forever end,
    ModuleInForce = function(key) return key == "professionsBook" and bookOn end,
    SpellBookActive = function() return spellBookOn end,
    Safe = function(v) return v end,
    SetAlphaIf = function(f, a) f:SetAlpha(a) end,
    SetShownIf = function(f, on) f:SetShown(on) end,
    SetLevelIf = function(f, level) f.level = level end,
    SetPointOnce = function(f, point, rel, relPoint, x, y) f.points = { { point, rel, relPoint, x, y } } end,
    SetTwoPointsIf = function(f, p1, r1, rp1, x1, y1, p2, r2, rp2, x2, y2)
        f.points = { { p1, r1, rp1, x1, y1 }, { p2, r2, rp2, x2, y2 } }
    end,
    PointsOf = function(f)
        local copy = {}
        for i, p in ipairs(f.points) do copy[i] = { table.unpack(p) } end
        return copy
    end,
    PutPoints = function(f, points) f.points = points end,
    HookScriptOnce = function(f, script, fn, tag)
        if script == "OnHide" then f.onHide = fn end
        -- Its list's OnShow is ours too; its own tab's stand-down keeps that tab's.
        if script == "OnShow" then f.onShow = fn end
    end,
    NewSideTab = function() return Tab("att") end,
    TradeSkillCover = function(on) covered = on end,
    WearMask = function(tex, mask, on) if on then tex:AddMaskTexture(mask) end end,
    OwnTexture = function(frame, key)
        frame.own = frame.own or {}
        if not frame.own[key] then
            frame.own[key] = { shown = false,
                SetAllPoints = function(self, rel) self.over = rel end,
                AddMaskTexture = function(self, mask) self.mask = mask end,
                SetTexture = function(self, file) self.file = file end,
                GetTexture = function(self) return self.file end,
                SetShown = function(self, on) self.shown = on end }
        end
        return frame.own[key]
    end,
    OnToggle = function(fn) toggles[#toggles + 1] = fn end,
    Sched = { Attach = function(host, spec) job = { host = host, fn = spec.fn } end },
}
T.FadePage = function(on) faded = on end
T.ListFloor = function() return floor end
T.HideListFloors = function() floorShown = false end
floor.Show = function() floorShown = true end
T.ShownSideTabs = function() return gameTabs end
T.TrainingListUp = function() return trainingUp end
T.CloseTraining = function() trainingUp = false; trainingClosed = trainingClosed + 1 end
T.CheckSideTabs = function() checks = checks + 1 end
T.TrainingSideTabs = function() return face, train, T.AttTab() end

assert(loadfile(ROOT .. "/Modules/ClassicUIForever_Windows/ProfessionsAtt.lua"))("ClassicUIForever", ns)

-- The side tabs' pass (ProfessionsFootTabs.lua): our tab under What's Training's, the list for the open profession.
local function Pass(up, training)
    T.AttSideTab(ProfessionsFrame, train, up ~= false, training ~= false, 30)
end
-- A frame of the list's own watch (it runs while the list shows).
local function Frame() if job and win:IsShown() then job.fn() end end
local function Toggle(key) for _, fn in ipairs(toggles) do fn(key) end end

------------------------------------------------------------------ the checks

-- Retail, or our book off: none of ours; its own tab left as it is.
forever = false
Pass()
Check(T.AttOurs(ProfessionsFrame) == false and T.AttTab() == nil and ownTab.shown, "on retail nothing of ours, its own tab untouched")
forever = true
bookOn = false
Pass()
Check(T.AttTab() == nil and ownTab.shown, "our book off: nothing of ours")
bookOn = true

-- Forever with our book: our tab for its own, under What's Training's, wearing its own tab's icon.
Pass()
local att = T.AttTab()
Check(att ~= nil and att.shown, "our tab is made and shown on a profession's page")
Check(att.points[1][1] == "TOPLEFT" and att.points[1][2] == train and att.points[1][3] == "BOTTOMLEFT" and att.points[1][5] == -17,
    "under What's Training's tab, the column's 17 down")
Check(att.icon == "logo_32x32" and att.tooltip == "PROF_ATT_TAB" and att.level == 30, "its icon, name and level")
Check(not ownTab.shown, "its own tab stands down")
ownTab:Show()
Check(not ownTab.shown, "and stays down when its code shows it again")
Pass(true, false)
Check(att.points[1][2] == train and att.points[1][3] == "TOPLEFT" and att.points[1][5] == 0,
    "without What's Training our tab takes its spot")
Pass(false)
Check(not att.shown, "on the book's page (no profession open) our tab goes")
Pass()

-- The page (the default): over the window on the marble, its look put away, our page under it.
trainingUp = true
att:Click()
Check(win.shown, "a click shows its list")
Check(trainingClosed == 1 and not trainingUp, "What's Training's list goes first: one list over the window")
Check(T.AttPageUp() and att.checked, "the page is up and our tab checked")
-- The author's snip 2026-12-08: laid on the whole marble it ran over the portrait ring and the header. What's Training's
-- list box instead: its page 3 in and 24 down, its rows 14 in and 51 down from that, the foot 14 over the page's 3.
Check(win.points[1][2] == ProfessionsFrame and win.points[1][1] == "TOPLEFT" and win.points[1][3] == "TOPLEFT"
    and win.points[1][4] == 17 and win.points[1][5] == -75
    and win.points[2][2] == ProfessionsFrame and win.points[2][1] == "BOTTOMRIGHT" and win.points[2][3] == "BOTTOMRIGHT"
    and win.points[2][4] == -17 and win.points[2][5] == 17,
    "in What's Training's list box, clear of the portrait ring and the header: " .. tostring(win.points[1][4]) .. ", "
    .. tostring(win.points[1][5]))
local logo = ProfessionsFrame.PortraitContainer.own and ProfessionsFrame.PortraitContainer.own.attPortrait
Check(logo ~= nil and logo.shown and logo.file == "logo_32x32" and logo.over == ProfessionsFrame.PortraitContainer.portrait
    and logo.mask == maskMade and maskMade.over == ProfessionsFrame.PortraitContainer.CircleMask,
    "the portrait wears its logo, round on the portrait's own spot (as What's Training's page wears its icon)")
Check(win.strata == "HIGH", "over the window, which raises itself on a click")
Check(faded == true and covered == true and floorShown, "our page faded and covered, the marble shown under it")
Check(win.Center.alpha == 0 and win.TopEdge.alpha == 0 and win.Grip.alpha == 0, "its backdrop and grip put away for the marble")
Check(win.CloseButton.alpha == 0 and win.CloseButton.mouse == false, "its close put away on the page")
Frame()
Check(win.points[1][2] == ProfessionsFrame and win.points[1][5] == -75 and win.strata == "HIGH", "held there frame by frame")

-- The face tab turns back: the list goes and everything of its own comes back.
T.CloseAttPage()
Check(not win.shown and not T.AttPageUp() and not att.checked, "the face tab puts the page away")
Check(win.strata == "MEDIUM" and win.points[1][2] == "ProfessionsFrame" and win.points[1][3] == "TOPRIGHT" and win.width == 350,
    "its own dock, width and strata back")
Check(win.Center.alpha == 1 and win.Grip.alpha == 1 and win.CloseButton.alpha == 1 and win.CloseButton.mouse,
    "its own look back")
Check(faded == false and covered == false and not floorShown, "our page back")
Check(not logo.shown, "the portrait back to the profession's own")

-- Its own window (the option): past the side tabs, its close working.
db.attOwnWindow = true
att:Click()
Check(win.shown and att.checked and not T.AttPageUp(), "a click shows its own window, our tab checked, no page")
Check(win.points[1][1] == "TOPLEFT" and win.points[1][2] == ProfessionsFrame and win.points[1][3] == "TOPRIGHT"
    and win.points[1][4] == 33 + 4 and win.points[2][1] == "BOTTOMLEFT" and win.points[2][4] == 37,
    "beside the window, past the side tabs' right edge (33 past it) by 4: " .. tostring(win.points[1][4]))
Check(win.strata == "MEDIUM" and win.Center.alpha == 1 and faded == false, "its own look and level, our page as it is")
Check(win.CloseButton.enabled and win.CloseButton.mouse and win.CloseButton.alpha == 1, "its close works (its code had disabled it)")
-- Hover mode faded our tabs: they still count for the column.
gameTabs[1].right, att.right = 440, 450
Frame()
Check(win.points[1][4] == 50 + 4, "the column's widest tab sets the spot (" .. tostring(win.points[1][4]) .. ")")
gameTabs[1].right, att.right = 433, 433
Frame()
-- Its close: the list goes, our tab unchecks.
win.CloseButton:Click()
Frame()
Check(not win.shown and not att.checked, "its close hides it and our tab unchecks at once (its hide is heard)")
Check(win.points[1][2] == "ProfessionsFrame" and win.points[1][4] == 0, "its own dock back once it is shut")

-- The option switched while the list is up: from the page to its own window and back, at once.
db.attOwnWindow = false
att:Click()
Check(T.AttPageUp() and win.strata == "HIGH", "(the page is up)")
db.attOwnWindow = true
Toggle("attOwnWindow")
Check(not T.AttPageUp() and win.strata == "MEDIUM" and win.points[1][2] == ProfessionsFrame and faded == false and covered == false,
    "switched on: its own window past the side tabs, our page back")
db.attOwnWindow = false
Toggle("attOwnWindow")
Check(T.AttPageUp() and win.points[1][5] == -75 and faded == true and logo.shown, "switched off: the page again")

-- Our book turned off with the list up: all of its own given back, its own tab too.
bookOn = false
Pass()
Frame()
Check(not att.shown and ownTab.shown, "our book off: our tab goes, its own tab back")
Check(win.strata == "MEDIUM" and win.points[1][2] == "ProfessionsFrame" and win.Center.alpha == 1 and faded == false,
    "and its list stands as its own again")
bookOn = true

if failed > 0 then
    print(string.format("att prof tab: %d failed", failed))
    os.exit(1)
end
print("att prof tab: ok")
