local _, ns = ...

-- The group finder dressed as the social window: cut to its size, in its
-- place, with classic controls and the Who tab's side tabs. Widget calls only
-- (size, points, alpha, art); the pages stay the client's.

local S = ns.social

local ADDON_NAME = "Blizzard_GroupFinder_VanillaStyle"
-- The client's who side tab put away; its page tabs lie unseen over ours (FinderTabs.lua).
local CLIENT_TABS = { "WhoListingTab" }
local PAGES = { "LFGBrowseFrame", "LFGListingFrame" }
local QUIET = { changed = true, mouseOff = true }
local BAR_TEXTURES = { "SelectedTexture", "HighlightTexture" }
local active = false
local dressed = false
-- The window as the game made it (its size, its close button's point), read before our first change: given back on its
-- own Who page.
local game = {}

-- Era's window, laid from its dump (frame units, top left): drawn size, sheets, and every piece's spot.
local ERA_W, ERA_H = 354, 440
-- Era's frame spot against the client's: Era stands this old-art window at 0, -104, the client at 16, -116.
local ERA_ORIGIN_X, ERA_ORIGIN_Y = -16, 12
local origin

-- Every Era number in this file counts from here.
local function Origin()
    if not origin then
        local parent = _G["LFGParentFrame"]
        origin = ns.NewFrame("Frame", nil, parent)
        origin:SetSize(ERA_W, ERA_H)
        origin:SetPoint("TOPLEFT", parent, "TOPLEFT", ERA_ORIGIN_X, ERA_ORIGIN_Y)
        -- The art's own strip left of the client's frame takes clicks too, not the world under it.
        origin:EnableMouse(true)
    end
    return origin
end
local LIST_X, LIST_Y, LIST_W, LIST_H = 22, 128, 324, 282
-- Era's comment box under a category's activities. The client sizes its typing room once, at load,
-- from the frame's width then (394 here): 18 narrower (the scroll bar's room), its hint as wide.
local ACTIVITY_COMMENT_WIDTH, COMMENT_BAR_ROOM = 285, 18
-- Group Browser list and dropdowns (frame units from the page's top left; the old column hangs 12.5 past the bar's right).
local GROUP_LIST_SCROLL_BAR_RIGHT = 333.5
local GROUP_LIST_SCROLL_BAR_TOP = 135
local GROUP_LIST_SCROLL_BAR_BOTTOM = 403
local GROUP_LIST_ROWS_RIGHT = 311
-- The empty list's "No groups found" text: down from the list's top, and its width (Era: 40, 240).
local GROUP_LIST_EMPTY_TEXT_Y = 40
local GROUP_LIST_EMPTY_TEXT_WIDTH = 240
local FOOT_Y, FOOT_H, FOOT_LEFT, FOOT_RIGHT = 411, 22, { 19, 111 }, { 235, 109 }
-- Create Listing is one sheet; the browser swaps the top for its own, rows 0 to 121.
local LISTING_SHEETS = { { key = "eraLfgFrame", tc = { 0, 1, 0, 1 }, x = 0, y = 0, w = 512, h = 512 } }
local BROWSE_SHEETS = {
    { key = "eraLfgBrowseTop", tc = { 0, 1, 0, 0.236 }, x = -1, y = 0, w = 512, h = 121 },
    { key = "eraLfgFrame", tc = { 0, 1, 0.236, 0.5 }, x = 0, y = -121, w = 512, h = 135 },
    { key = "eraLfgFrame", tc = { 0, 1, 0.5, 1 }, x = 0, y = -256, w = 512, h = 256 },
}
-- Role buttons: Era's 48 at a 73 step, 60 down; this client's are 64 (the new player box 84).
local ROLE_SCALE, ROLE_STEP, ROLE_X, ROLE_Y = 48 / 64, 73, 67, 60
-- The new player flag drawn as big as a role (its 84 art to the roles' 85 drawn), centred one role step on.
local FRIENDLY_SCALE = ROLE_SCALE * 85 / 84
-- Era's portrait files, the same in this client's data: the eye sheet (8 x 4 frames) and its black backing.
local ERA_EYE, ERA_EYE_BACK = 136317, 337500
-- Where Era draws them in the window (its dump): eye 9, 5 and backing 12, 5, both 64 square.
local ERA_EYE_X, ERA_EYE_Y, ERA_EYE_BACK_X, ERA_EYE_BACK_Y = 9, 5, 12, 5
local eyeHost
local C_LFGList = _G.C_LFGList
local ERA_EYE_FIRST = { 0, 0.125, 0, 0.25 }
local eyeTurn = 0
local FRIENDLY_CX, ROLE_CY = ROLE_X + 24 + 3 * ROLE_STEP, ROLE_Y + 24

-- While the window shows: Era's eye turns while you are listed (its LFGEyeTemplate), on its first frame otherwise.
local function TurnEye(job)
    local listed = C_LFGList and C_LFGList.HasActiveEntryInfo()
    eyeTurn = listed and (eyeTurn + 1) % ns.ERA_EYE_FRAMES or 0
    ns.EraEyeFrame(job.eye, eyeTurn, ERA_EYE_FIRST)
end

-- A companion that lays the Browse page out in a wider window (kit.HoldFinderBrowse): fn() -> its art's width and
-- height while it holds the page, nil while the page is ours.
local browseHolder
function S.HoldFinderBrowse(fn) browseHolder = fn end

-- The window's art box now; held: a companion's, on its Browse page.
local function Size()
    local browse = _G["LFGBrowseFrame"]
    if browseHolder and browse and browse:IsShown() then
        local w, h = browseHolder()
        if type(w) == "number" and type(h) == "number" then return w, h, true end
    end
    return ERA_W, ERA_H, false
end

local function Hide(region)
    if region and region.SetAlpha then region:SetAlpha(0) end
end

local function HideAll(frame)
    if frame then ns.EachRegion(frame, Hide) end
end

-- Only writes what moved: the layout is laid again on every pass (the client re-lays its lists).
local function PointIf(region, point, rel, relPoint, x, y)
    if region and not ns.IsAt(region, point, rel, relPoint, x, y) then ns.SetPointOnce(region, point, rel, relPoint, x, y) end
end

local function At(region, x, y, w, h)
    if not region then return end
    PointIf(region, "TOPLEFT", Origin(), "TOPLEFT", x, -y)
    if w then ns.SetSizeIf(region, w, h or region:GetHeight()) end
end

-- This client's chrome off, Era's sheets and list art on (once).
local function ClientChromeOff(page)
    HideAll(page.NineSlice)
    HideAll(page.Inset)
    HideAll(page.RolesSection)
    Hide(page.DividerFrame)
    Hide(page.BackgroundArt)
    Hide(page.TopTileStreaks)
    Hide(page.Bg or (page:GetName() and _G[page:GetName() .. "Bg"]))
end

local function EraArtOnce(page, sheets)
    ClientChromeOff(page)
    for i, s in ipairs(sheets) do
        local tex = ns.OwnTexture(page, "eraSheet" .. i, "BACKGROUND", -1)
        ns.SetTex(tex, s.key)
        tex:SetTexCoord(unpack(s.tc))
        tex:SetSize(s.w, s.h)
        ns.SetPointOnce(tex, "TOPLEFT", Origin(), "TOPLEFT", s.x, s.y)
    end
    ns.OwnTexture(page, "eraArt", "BACKGROUND", 0):SetAtlas("groupfinder-background-classic")
end

-- This client's page art the sheets replace; the client redraws its border on every re-lay, so faded each pass.
local CLIENT_ART = { ["groupfinder-ScrollLine"] = true, ["groupfinder-Stat-StoneBG"] = true, ["_UI-Frame-TopTileStreaks"] = true }
local CLIENT_ROCK = 374155

local function ClientArtOff(region)
    if not (region.IsObjectType and region:IsObjectType("Texture")) then return end
    local atlas = region:GetAtlas()
    if (not ns.IsSecret(atlas) and atlas and CLIENT_ART[atlas]) or ns.Safe(region:GetTextureFileID()) == CLIENT_ROCK then
        ns.SetAlphaIf(region, 0)
    end
end

local function EraChrome(page, sheets, first)
    if first then EraArtOnce(page, sheets) end
    ns.SetAlphaIf(page.NineSlice, 0)
    ns.EachRegion(page, ClientArtOff)
    At(ns.OwnTexture(page, "eraArt", "BACKGROUND", 0), LIST_X, LIST_Y + 1, LIST_W, LIST_H)
    local title = page.TitleContainer
    if title then
        ns.SetTwoPointsIf(title, "TOPLEFT", Origin(), "TOPLEFT", 74, -14, "TOPRIGHT", Origin(), "TOPLEFT", 310, -14)
    end
    At(page.OptionsButton, 328, 44)
end

local function Red(button, width)
    if not button then return end
    ns.SkinRedButton(button)
    if width then button:SetSize(width, FOOT_H) end
end

-- Two red buttons in the sheet's left and right foot slots.
local function FootPair(left, right, first)
    if first then
        Red(left)
        Red(right)
    end
    At(left, FOOT_LEFT[1], FOOT_Y, FOOT_LEFT[2], FOOT_H)
    At(right, FOOT_RIGHT[1], FOOT_Y, FOOT_RIGHT[2], FOOT_H)
end

local function EraDropdown(dropdown, x, y, width)
    if not dropdown then return end
    if dropdown.Text and ns.Once(dropdown, "eraSmallText") then dropdown.Text:SetFontObject("GameFontHighlightSmall") end
    At(dropdown, x, y, width, 24)
    ns.EraDropdownArt(dropdown)
end

local function PlaceList(page)
    local box, bar = page.ScrollBox, page.ScrollBar
    if box then
        ns.SetTwoPointsIf(box, "TOPLEFT", Origin(), "TOPLEFT", LIST_X, -LIST_Y,
            "BOTTOMRIGHT", Origin(), "TOPLEFT", GROUP_LIST_ROWS_RIGHT, -(LIST_Y + LIST_H))
    end
    -- The old column (31 wide: 10.5 left of the 8 wide bar, 12.5 right, 7 over it) flush with the list box, as Era's Who.
    if bar then
        ns.SetTwoPointsIf(bar, "TOPRIGHT", Origin(), "TOPLEFT", GROUP_LIST_SCROLL_BAR_RIGHT, -GROUP_LIST_SCROLL_BAR_TOP,
            "BOTTOMRIGHT", Origin(), "TOPLEFT", GROUP_LIST_SCROLL_BAR_RIGHT, -GROUP_LIST_SCROLL_BAR_BOTTOM)
    end
end

-- Our sheets on the Browse page, off while a companion holds it.
local function BrowseSheetsShown(page, shown)
    for i = 1, #BROWSE_SHEETS do ns.SetShownIf(ns.OwnTexture(page, "eraSheet" .. i, "BACKGROUND", -1), shown) end
    ns.SetShownIf(ns.OwnTexture(page, "eraArt", "BACKGROUND", 0), shown)
end

local function DressBrowse(page, first)
    EraChrome(page, BROWSE_SHEETS, first)
    BrowseSheetsShown(page, true)
    EraDropdown(page.CategoryDropdown, 26, 94, 118)
    EraDropdown(page.ActivityDropdown, 149, 94, 167)
    At(page.RefreshButton, 315, 90, 32, 32)
    PlaceList(page)
    local empty = page.NoResultsFound
    if empty then
        PointIf(empty, "TOP", Origin(), "TOPLEFT", LIST_X + LIST_W / 2, -(LIST_Y + GROUP_LIST_EMPTY_TEXT_Y))
        if math.abs(empty:GetWidth() - GROUP_LIST_EMPTY_TEXT_WIDTH) > 0.5 then empty:SetWidth(GROUP_LIST_EMPTY_TEXT_WIDTH) end
    end
    FootPair(page.SendMessageButton, page.GroupInviteButton, first)
    if first then ns.SkinScrollBarsUnder(page, 2) end
end

-- A companion's: the client's chrome off, our sheets off; its pieces are its to place.
local function BrowseHeld(page)
    if ns.Once(page, "finderHeldChrome") then ClientChromeOff(page) end
    ns.SetAlphaIf(page.NineSlice, 0)
    ns.EachRegion(page, ClientArtOff)
    BrowseSheetsShown(page, false)
end

-- The listing page's own fonts (headers, activities, their level ranges) at the comment box's small size.
local ACTIVITY_FONTS = { "LFGActivityHeader", "LFGActivityEntry", "LFGActivityEntryTrivial", "LFGActivityEntryDifficult" }
local function SmallActivityFonts()
    local _, size = GameFontHighlightSmall:GetFont()
    for _, name in ipairs(ACTIVITY_FONTS) do
        local font = _G[name]
        if font then
            local file, _, flags = font:GetFont()
            font:SetFont(file, size, flags)
        end
    end
end

local function WidthIf(region, width)
    if region and not ns.Near(region:GetWidth(), width) then region:SetWidth(width) end
end

-- The frame alone cut to Era's width left the typing room at its loaded width: a typed line ran on
-- out of sight past the box's edge before it wrapped. All three are cut, as the loader sizes them.
local function FitComment(comment)
    if not comment then return end
    WidthIf(comment, ACTIVITY_COMMENT_WIDTH)
    local box = comment.EditBox
    if not box then return end
    WidthIf(box, ACTIVITY_COMMENT_WIDTH - COMMENT_BAR_ROOM)
    WidthIf(box.Instructions, ACTIVITY_COMMENT_WIDTH)
end

-- The playstyle choice at the list's left; Show All Level Ranges at its right (the box hangs 28 past the frame); the
-- choice takes the room between, its holder art 8 past each side.
local STYLE_X, STYLE_Y, STYLE_GAP, RANGES_RIGHT = 10, -10, 14, -30
local function PlaceStyleRow(activity, first)
    local style, ranges = activity.PlayStyleDropdown, activity.LevelRangesCheckbox
    if ranges then PointIf(ranges, "TOPRIGHT", activity, "TOPRIGHT", RANGES_RIGHT, STYLE_Y) end
    local voice = activity.VoiceChatDropdown
    if voice then ns.EraDropdownArt(voice) end
    if not style then return end
    ns.EraDropdownArt(style)
    if first and style.Text then style.Text:SetFontObject("GameFontHighlightSmall") end
    PointIf(style, "TOPLEFT", activity, "TOPLEFT", STYLE_X, STYLE_Y)
    local text = ranges and ranges.Text
    local room = LIST_W + RANGES_RIGHT - (text and text:GetStringWidth() or 0) - STYLE_GAP - STYLE_X
    if not ns.Near(style:GetWidth(), room) then style:SetWidth(room) end
end

-- Era's role art on this client's buttons (its LFGListingRoleTemplate): the old icon sheet by role, drawn 48, on
-- its faint 80 backing, the check at Era's 24 hanging 5 off the icon's corner. Sizes count in the button's own units.
local ROLE_SHEET, ROLE_BACKS = "Interface\\LFGFrame\\UI-LFG-ICON-ROLES", "Interface\\LFGFrame\\UI-LFG-ICONS-ROLEBACKGROUNDS"
local ERA_ROLE, ERA_BACK, ERA_BACK_ALPHA, ERA_CHECK_OFF = 48, 80, 0.3, -5
local function EraRole(button, role, scale)
    local icon, coords, backs = button and button:GetNormalTexture(), _G.GetTexCoordsForRole, _G.GetBackgroundTexCoordsForRole
    if not (icon and coords) then return end
    icon:SetTexture(ROLE_SHEET)
    icon:SetTexCoord(coords(role))
    icon:SetSize(ERA_ROLE / scale, ERA_ROLE / scale)
    ns.SetPointOnce(icon, "CENTER", button, "CENTER", 0, 0)
    local back = button.Background
    if back and backs then
        back:SetTexture(ROLE_BACKS)
        back:SetTexCoord(backs(role))
        back:SetSize(ERA_BACK / scale, ERA_BACK / scale)
        back:SetAlpha(ERA_BACK_ALPHA)
    end
    local check = button.CheckButton
    if check then
        ns.SetScaleIf(check, 1 / scale)
        local inset = (button:GetWidth() * scale - ERA_ROLE) / 2 + ERA_CHECK_OFF
        ns.SetPointOnce(check, "BOTTOMLEFT", button, "BOTTOMLEFT", inset, inset)
    end
end

local function DressListing(page, first)
    EraChrome(page, LISTING_SHEETS, first)
    FootPair(page.BackButton, page.PostButton, first)
    local group = page.GroupRoleButtons
    if group and first then
        Red(group.RolePollButton)
        if group.RoleDropdown then ns.DressDropdown(group.RoleDropdown, 14) end
    end
    -- Offsets count in the scaled frame's own units.
    local solo = page.SoloRoleButtons
    if solo then
        ns.SetScaleIf(solo, ROLE_SCALE)
        PointIf(solo, "TOPLEFT", Origin(), "TOPLEFT", ROLE_X / ROLE_SCALE, -ROLE_Y / ROLE_SCALE)
        if solo.Tank and solo.Healer and solo.DPS then
            if first then
                EraRole(solo.Tank, "TANK", ROLE_SCALE)
                EraRole(solo.Healer, "HEALER", ROLE_SCALE)
                EraRole(solo.DPS, "DAMAGER", ROLE_SCALE)
            end
            local gap = ROLE_STEP / ROLE_SCALE - solo.Tank:GetWidth()
            PointIf(solo.Healer, "LEFT", solo.Tank, "RIGHT", gap, 0)
            PointIf(solo.DPS, "LEFT", solo.Healer, "RIGHT", gap, 0)
        end
    end
    PointIf(group, "TOPLEFT", Origin(), "TOPLEFT", 64, -41)
    local friendly = page.NewPlayerFriendlyButton
    if friendly then
        ns.SetScaleIf(friendly, FRIENDLY_SCALE)
        PointIf(friendly, "CENTER", Origin(), "TOPLEFT", FRIENDLY_CX / FRIENDLY_SCALE, -ROLE_CY / FRIENDLY_SCALE)
        if first then EraRole(friendly, "GUIDE", FRIENDLY_SCALE) end
    end
    local view = page.CategoryView
    if view then
        ns.SetTwoPointsIf(view, "TOPLEFT", Origin(), "TOPLEFT", LIST_X, -LIST_Y,
            "BOTTOMRIGHT", Origin(), "TOPLEFT", LIST_X + LIST_W, -(LIST_Y + LIST_H))
    end
    -- A category's activities (and the comment box) in Era's list box, as its category bars.
    local activity = page.ActivityView
    if activity then
        ns.SetTwoPointsIf(activity, "TOPLEFT", Origin(), "TOPLEFT", LIST_X, -LIST_Y,
            "BOTTOMRIGHT", Origin(), "TOPLEFT", LIST_X + LIST_W, -(LIST_Y + LIST_H))
        ns.SafeCall(FitComment, activity.Comment)
        PlaceStyleRow(activity, first)
        if first then
            ns.SkinScrollBarsUnder(activity, 2)
            SmallActivityFonts()
        end
    end
    -- The not-the-leader note's view in the list box too: on the game's own corner it stood 16 right and 12 down of
    -- the box, its text past the edge.
    local locked = page.LockedView
    if locked then
        ns.SetTwoPointsIf(locked, "TOPLEFT", Origin(), "TOPLEFT", LIST_X, -LIST_Y,
            "BOTTOMRIGHT", Origin(), "TOPLEFT", LIST_X + LIST_W, -(LIST_Y + LIST_H))
    end
end

-- The shared parent's close button and portrait, in the sheet's socket and ring.
-- held: a companion's Browse page, which draws its own frame and eye; the close button in its frame's corner.
local function DressParent(parent, first, width, held)
    local close = _G["LFGParentFrameCloseButton"]
    if close then
        if first then ns.SkinCloseButton(close, true) end
        At(close, width - (ERA_W - 326), 8, 32, 32)
        ns.SetLevelIf(close, parent:GetFrameLevel() + 20)
    end
    -- Era's eye on its black backing, UNDER the pages: their ring overlaps it, as in Era. Turning while listed, as Era's.
    -- This client's own eye button is faded whole (its animation draws on more than its texture), not moved.
    local portrait = _G["LFGParentFramePortrait"]
    if portrait then ns.SetAlphaIf(portrait, 0) end
    local eyeFrame = eyeHost or ns.NewFrame("Frame", nil, parent)
    if not eyeHost then
        eyeHost = eyeFrame
        eyeFrame:SetSize(ERA_W, ERA_H)
        local back = eyeFrame:CreateTexture(nil, "BACKGROUND")
        ns.SetFile(back, ERA_EYE_BACK)
        back:SetSize(64, 64)
        back:SetPoint("TOPLEFT", eyeFrame, "TOPLEFT", ERA_EYE_BACK_X, -ERA_EYE_BACK_Y)
        local eye = eyeFrame:CreateTexture(nil, "ARTWORK")
        ns.SetFile(eye, ERA_EYE)
        eye:SetTexCoord(0, 0.125, 0, 0.25)
        eye:SetSize(64, 64)
        eye:SetPoint("TOPLEFT", eyeFrame, "TOPLEFT", ERA_EYE_X, -ERA_EYE_Y)
        local turn = ns.Sched.Attach(eyeFrame, { name = "groupFinder.eye", every = ns.ERA_EYE_TIME, fn = TurnEye })
        if turn then turn.eye = eye end
    end
    PointIf(eyeFrame, "TOPLEFT", Origin(), "TOPLEFT", 0, 0)
    ns.SetLevelIf(eyeFrame, parent:GetFrameLevel())
    ns.SetShownIf(eyeFrame, not held)
end

-- The category bars are made as the page first shows, for the wider window: cut to this one each time. Forever builds
-- them from the retail template (sized to its cover art, a pressed cover, a hover cover); Classic Era's has the cover
-- drawn to the bar and the PvP queue sheet's glow lines, 44 tall.
local BAR_W, BAR_H, GLOW_H = 287, 44, 34
local GLOW_FILE = "Interface\\PVPFrame\\PvPMegaQueue"
local GLOW_COORDS = { 0.00195313, 0.63867188, 0.70703125, 0.76757813 }

local function ClassicBar(bar)
    if bar.Cover then ns.SetTwoPointsIf(bar.Cover, "TOPLEFT", bar, "TOPLEFT", 0, 0, "BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0) end
    if bar.Icon then ns.SetTwoPointsIf(bar.Icon, "TOPLEFT", bar, "TOPLEFT", 5, -5, "BOTTOMRIGHT", bar, "BOTTOMRIGHT", -5, 5) end
    local pushed = bar.GetPushedTexture and bar:GetPushedTexture()
    if pushed then pushed:SetAlpha(0) end
    local glow = bar.HighlightTexture or bar:GetHighlightTexture()
    if glow then
        glow:SetTexture(GLOW_FILE)
        glow:SetTexCoord(unpack(GLOW_COORDS))
        glow:SetBlendMode("ADD")
    end
    if bar.Label and bar.Label.SetFontObject then bar.Label:SetFontObject("GameFontNormal") end
end

local function CategoryBars()
    local page = _G["LFGListingFrame"]
    local view = page and page.CategoryView
    local bars = view and view.CategoryButtons
    return type(bars) == "table" and bars or nil, view
end

local function FitCategories()
    local bars, view = CategoryBars()
    if not bars then return end
    local wide = BAR_W
    -- The first bar stands 15 into Era's list, as its dump has it; the rest follow it.
    local first = bars[1]
    if first and ns.Once(first, "finderRaised") then
        ns.SetPointOnce(first, "TOP", view, "TOP", 0, -15)
    end
    for _, bar in ipairs(bars) do
        if ns.Once(bar, "finderClassic") then ClassicBar(bar) end
        ns.SetSizeIf(bar, wide, BAR_H)
        for _, key in ipairs(BAR_TEXTURES) do
            if bar[key] then ns.SetSizeIf(bar[key], wide - 10, GLOW_H) end
        end
    end
end

-- Checked every frame while the finder shows: a bar made or re-laid out at the client's size is cut on the frame it
-- appears, not up to 0.1 s later.
local function CategoriesOff()
    local bars, view = CategoryBars()
    if not (bars and view:IsVisible()) then return false end
    local wide = BAR_W
    for i = 1, #bars do
        local bar = bars[i]
        if bar:IsShown() and math.abs(bar:GetWidth() - wide) > 0.5 then return true end
    end
    return false
end

-- The client puts the list back on its own wider anchors whenever its scroll bar comes or goes (every open, as the
-- search empties and refills it): ours again before that frame draws, with its new rows dressed.
local function WatchList(page)
    if page and page.ScrollBox then
        ns.Sched.OnMove(page.ScrollBox, function()
            if not active then return end
            ns.SafeCall(PlaceList, page)
            S.DressFinderRows(page)
        end)
    end
end

-- Size only, never a manager pass from here: the client's own next show or hide places the neighbours by this width.
local function FitSize(parent, width, height)
    if InCombatLockdown() then return end
    if math.abs(parent:GetWidth() - width) > 0.5 or math.abs(parent:GetHeight() - height) > 0.5 then
        parent:SetSize(width, height)
    end
    -- The side tabs hang off the art box's right edge.
    if origin then ns.SetSizeIf(origin, width, height) end
end

-- The game's own Who page, our who list off (#210): the window as the game draws it there; the next pass on another
-- page dresses it again.
local function StandDown(parent)
    if game.w then FitSize(parent, game.w, game.h) end
    local close = _G["LFGParentFrameCloseButton"]
    if close and game.close and game.close[1] then PointIf(close, unpack(game.close)) end
    local portrait = _G["LFGParentFramePortrait"]
    if portrait then ns.SetAlphaIf(portrait, 1) end
    if eyeHost then ns.SetShownIf(eyeHost, false) end
    -- Its own Who tab, faded on our pages while Hide Who tab is on.
    local who = parent.WhoListingTab
    if who then
        ns.SetAlphaIf(who, 1)
        if not who:IsMouseEnabled() then who:EnableMouse(true) end
    end
    -- Our art's frame takes the mouse across the window: off, or it took the list's clicks.
    if origin then ns.SetShownIf(origin, false) end
end

-- A mover holding the window drags it by the window's own mouse press, which our art's frame over it took (#338: neither
-- ours nor the mover moved it); while ours, the frame takes clicks so its strip past the window's edge is not the world.
local function YieldToMover(frame, parent)
    local held = ns.MoverHolds(parent) and true or false
    if frame:IsMouseEnabled() == held then frame:EnableMouse(not held) end
end

local watcher
local browseDressed
local function Fit()
    local parent = _G["LFGParentFrame"]
    if not active or not parent then return end
    if not game.w then
        game.w, game.h = parent:GetSize()
        local close = _G["LFGParentFrameCloseButton"]
        game.close = close and { close:GetPoint(1) }
    end
    if S.FinderOnOwnWho() then
        StandDown(parent)
        S.AdoptFinderOthers(parent)
        return
    end
    ns.SetShownIf(Origin(), true)
    YieldToMover(Origin(), parent)
    local width, height, held = Size()
    FitSize(parent, width, height)
    local first = not dressed
    dressed = true
    local browse = _G["LFGBrowseFrame"]
    if browse and held then
        ns.SafeCall(BrowseHeld, browse)
    elseif browse then
        ns.SafeCall(DressBrowse, browse, not browseDressed)
        browseDressed = true
    end
    if _G["LFGListingFrame"] then ns.SafeCall(DressListing, _G["LFGListingFrame"], first) end
    ns.SafeCall(DressParent, parent, first, width, held)
    if first then
        S.BuildFinderSideTabs(parent, Origin())
        WatchList(_G["LFGBrowseFrame"])
    end
    -- Lent over our Who tab while our who list is off (Social/FinderTabs.lua).
    if not S.FinderWhoOwn() then ns.FadeKeys(parent, CLIENT_TABS, 0, QUIET) end
    S.SyncFinderSideTabs(parent)
    S.AdoptFinderOthers(parent)
    FitCategories()
    S.DressFinderRows(_G["LFGBrowseFrame"])
end

local function FitShown()
    if active then ns.SafeCall(Fit) end
end

-- Shut too: the client's open then places it at the social window's size. Only we size it, so this follows the social
-- window's size and the finder's hide, once a fight ends.
local function FitShutNow()
    local parent = _G["LFGParentFrame"]
    if active and parent and not parent:IsVisible() then FitSize(parent, ERA_W, ERA_H) end
end

local function FitShut()
    ns.WhenCalm("finder.shutFit", FitShutNow)
end

local function FinderShown(shown)
    if not shown then ns.Sched.NextFrame("finder.shutFit", FitShut) end
end

-- In a fight we swap the finder and the social window raw, so the client's manager still holds the social window: its
-- own open of the finder (the tab over ours) stood it in the next slot, 386 over, and it stayed there for the fight. While
-- the social window is shut, the finder stands in its place.
local function SocialSpot()
    local social = FriendsFrame
    if not social or ns.Safe(social:GetNumPoints(), 0) ~= 1 then return nil end
    local point, rel, relPoint, x, y = social:GetPoint(1)
    if ns.AnySecret(point, rel, relPoint, x, y) or point ~= "TOPLEFT" or relPoint ~= "TOPLEFT" then return nil end
    if rel ~= nil and rel ~= UIParent then return nil end
    return x, y
end

local function FinderOnSocialSpot()
    local finder = _G["LFGParentFrame"]
    if not (active and InCombatLockdown() and finder and finder:IsShown()) then return end
    if FriendsFrame and FriendsFrame:IsShown() or ns.WindowLocked(finder) then return end
    local x, y = SocialSpot()
    if x then ns.SetPointIf(finder, "TOPLEFT", UIParent, "TOPLEFT", x, y) end
end

local function SocialShown(shown)
    if not shown then ns.Sched.NextFrame("finder.fightSpot", FinderOnSocialSpot) end
end

-- After the fight the manager's record is put right: a window it still holds but that we hid is let go.
local PANEL_SLOTS = { "left", "center", "right", "doublewide" }
local function ForgetHidden()
    local held = _G.GetUIPanel
    if not active or InCombatLockdown() or not held or not HideUIPanel then return end
    for _, frame in ipairs({ FriendsFrame, _G["LFGParentFrame"] }) do
        for _, slot in ipairs(PANEL_SLOTS) do
            -- ns.HidePanel passes a shut window by: the manager is told here.
            if frame and held(slot) == frame and not frame:IsShown() then HideUIPanel(frame) end
        end
    end
end

-- 10 Hz on a child of the finder (and at once for a category bar off size), so only while it shows; the finder exists
-- once its code loads.
local function AttachFit()
    local parent = _G["LFGParentFrame"]
    if not parent then return end
    ns.Sched.Attach(parent, { name = "finder.fit", every = 0.1, pre = CategoriesOff, fn = FitShown })
    -- A page shown by its tab is laid before it draws, not up to 0.1 s later (the flash of the client's layout).
    for _, name in ipairs(PAGES) do
        if _G[name] then ns.Sched.AfterShow(_G[name], "finder.pageFit", FitShown) end
    end
    -- Its own Who page too: the window stands down before it draws.
    if _G["LFGWhoListFrame"] then ns.Sched.AfterShow(_G["LFGWhoListFrame"], "finder.pageFit", FitShown) end
    ns.Sched.OnVisible(parent, "finder.shutFit", FinderShown)
    ns.Sched.AfterShow(parent, "finder.fightSpot", FinderOnSocialSpot)
end

local function Watch()
    if watcher then return end
    watcher = ns.EventFrame("ADDON_LOADED", function(_, _, name)
        if name ~= ADDON_NAME then return end
        AttachFit()
        ns.SafeCall(Fit)
    end)
    AttachFit()
    if FriendsFrame then
        ns.Sched.OnMove(FriendsFrame, FitShut)
        ns.Sched.OnVisible(FriendsFrame, "finder.fightSpot", SocialShown)
    end
    ns.EventFrame("PLAYER_REGEN_ENABLED", ForgetHidden)
end

-- The module's switch, its only writer.
local function SetActive(on)
    active = on
end

-- Preloads the finder's load-on-demand code (the first open was slow); the Who tab calls this as its side tabs come
-- out. always: the social window's Who tab with our list off, which opens the finder's own Who page.
function ns.WarmGroupFinder(always)
    if not (active or always) or InCombatLockdown() then return end
    if C_AddOns and C_AddOns.IsAddOnLoaded and not C_AddOns.IsAddOnLoaded(ADDON_NAME) then
        pcall(C_AddOns.LoadAddOn, ADDON_NAME)
    end
    if active then ns.SafeCall(Fit) end
end

-- At once, for a companion whose host just sized the window: no frame drawn at the host's size.
function ns.FitGroupFinder()
    if active and not InCombatLockdown() then ns.SafeCall(Fit) end
end

-- The frame every number of our finder art counts from (Era's top left); made on first use.
function ns.FinderOrigin()
    return _G["LFGParentFrame"] and Origin() or nil
end

local function Apply()
    SetActive(true)
    Watch()
    ns.SafeCall(Fit)
end

local function Restore()
    SetActive(false)
    ns.needsReload = true
end

-- Whether our finder dresses the window (FinderActivityMenu.lua).
function ns.GroupFinderActive() return active end

---------------------------------------------------------------- other authors' finder addons and our classic skins

-- Each one's classic skin of ours: named in a login line while the addon runs without it (its link copies the page).
local SKINS = {
    { key = "lfgf", host = "LFGForever", hostName = "LFG Forever", skin = "ClassicUIForever_LFGForever",
        project = "ClassicUI Forever: LFG Forever Classic Skin",
        url = "https://www.curseforge.com/wow/addons/classicui-forever-lfg-forever-classic-skin" },
    { key = "lfghsb", host = "LFG - How It Should Be", hostName = "LFG - How It Should Be",
        skin = "ClassicUIForever_LFGHowItShouldBe", project = "ClassicUI Forever: LFG - How It Should Be Classic Skin",
        url = "https://www.curseforge.com/wow/search?search=ClassicUI%20Forever%20LFG" },
}
local HSB = SKINS[2]
local RED = "|cffff4040"
local SAY_AFTER, NUDGE_AFTER = 4, 10   -- after the login chat; the nudge as EasyFind's
local said = {}                        -- skin keys already named this login

local function Loaded(name) return C_AddOns.IsAddOnLoaded(name) == true end
local function SkinLink(entry) return ns.ChatLink("skin:" .. entry.key, entry.project) end
local function Say(line) C_Timer.After(SAY_AFTER, function() ns.Print(RED .. line .. "|r") end) end

-- A skin link's page (Options/Welcome.lua's click): its name and address.
function ns.FinderSkinPage(key)
    for _, entry in ipairs(SKINS) do
        if entry.key == key then return entry.project, entry.url end
    end
end

-- LFG - How It Should Be's skin needs our finder: on while the skin is enabled, its row grayed, a change refused.
function ns.FinderHeldBySkin() return Loaded(HSB.skin) end
if ns.HoldToggle then
    ns.HoldToggle("groupFinder", function(on)
        if on == false and Loaded(HSB.skin) then return ns.L["OPT_groupFinder_HELD"] end
    end)
end

-- At login, before any module starts. LFG - How It Should Be 1.9.7 turns our finder off as it first loads, once (its
-- account flag); one sent before we watched shows by that flag. With its skin enabled the finder is on, whatever
-- turned it off (a direct write to our saved settings too); without, the player is told, with the skin to get.
if ns.OnAddonSwitch then
    ns.OnAddonSwitch(function(switches)
        wipe(said)
        local hostFlag = _G.LFGEnhancedAccountDB
        local fromHost, kept = false, false
        for _, switch in ipairs(switches) do
            if switch.key == "groupFinder" and switch.on == false then
                switch.told = true
                if switch.held then kept = true end
                if switch.by == HSB.host then fromHost = true end
            end
        end
        if not ns.db.finderSwitchSeen and Loaded(HSB.host) and type(hostFlag) == "table"
            and hostFlag.classicWindowDefaultSet == true then
            fromHost = true
        end
        if fromHost then ns.db.finderSwitchSeen = true end
        local off = ns.db.groupFinder == false
        if Loaded(HSB.skin) then
            if off then ns.db.groupFinder = true end
            if kept then
                Say(ns.L["SWITCH_FINDER_KEPT"]:format(HSB.hostName, HSB.project))
                said[HSB.key] = true
            elseif off and fromHost then
                Say(ns.L["SWITCH_FINDER_BACK"]:format(HSB.hostName, HSB.project))
                said[HSB.key] = true
            end
        elseif off and fromHost then
            Say(ns.L["SWITCH_FINDER_OFF"]:format(HSB.hostName, SkinLink(HSB)))
            said[HSB.key] = true
        end
    end)
end

-- Each login: a finder addon of another author's running without our skin for it, while our finder dresses the window.
local function Nudge()
    if ns.db.addonMessages == false or ns.ModuleSetting("groupFinder") == false then return end
    for _, entry in ipairs(SKINS) do
        if not said[entry.key] and Loaded(entry.host) and not Loaded(entry.skin) then
            ns.Print(ns.L["SKIN_DETECTED"]:format(entry.hostName, SkinLink(entry)))
        end
    end
end
ns.EventFrame("PLAYER_LOGIN", function(self)
    self:UnregisterAllEvents()
    C_Timer.After(NUDGE_AFTER, Nudge)
end)

ns.RegisterModule("groupFinder", { apply = Apply, restore = Restore })
