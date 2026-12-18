local _, ns = ...

-- Other addons' quest log extras on our log. Addons made for Era's quest log find it by two of its names: its selection
-- call, which they hook as they load, and its detail page, where their marks hang. Ours answers to both, never over a
-- name something else holds, so a leveling guide's mark for the picked quest shows on our page.

local QL = ns.QL
local L = ns.L

local ERA_SELECT, ERA_PAGE = "QuestLog_SetSelection", "QuestLogDetailScrollChildFrame"

local telling          -- our own call of the name: the pick is made already
local toldID, toldAt   -- the quest and log line last told while the log stays up

-- Era's call picks that log line's quest; a header or an empty line does nothing here.
local function EraSelect(index)
    if telling or type(index) ~= "number" then return end
    local info = C_QuestLog.GetInfo(index)
    if info and not info.isHeader and info.questID then QL.Select(info.questID) end
end
-- Named as the file loads: those addons load after ours and hook the name then.
local named = _G[ERA_SELECT] == nil
if named then _G[ERA_SELECT] = EraSelect end

-- The page's name as it is made: Era's while nothing else holds it (a mark made on the page is named after it).
function QL.PageName()
    if _G[ERA_PAGE] == nil then return ERA_PAGE end
end

-- Told through the name once per pick and log line; no quest tells line 0, as Era's empty log does.
local function Tell(questID)
    if not named then return end
    local index = questID and C_QuestLog.GetLogIndexForQuestID(questID) or 0
    if questID == toldID and index == toldAt then return end
    toldID, toldAt = questID, index
    telling = true
    ns.SafeCall(_G[ERA_SELECT], index)
    telling = false
end

------------------------------------------------------------------ the Wowhead link

-- Leatrix Plus draws its quest link on the world map alone: while that option of its is on, the picked quest's link
-- stands in our log's title bar, to copy with Ctrl+C.
local SITE_LANG = { deDE = "de", esMX = "mx", esES = "es", frFR = "fr", itIT = "it", ptBR = "pt", ruRU = "ru",
    koKR = "ko", zhCN = "cn", zhTW = "tw" }
-- On the title's line, from past the book in the corner to a gap before the title: a longer link ends in the client's
-- three dots. A link that fits is given a little over its width, or a drawn width a hair under it would cut it too.
-- A title so long that the room holds no more than the dots leaves no link.
local LINK_X, LINK_H, LINK_GAP, LINK_SLACK, LINK_MIN = 78, 16, 10, 2, 30

local link   -- the row, made the first time it shows

-- On, and whether its links go to the comments: Leatrix Plus's saved picks, as its own link reads them at login.
local function LinksWanted()
    local saved = _G.LeaPlusDB
    if type(saved) ~= "table" or saved.ShowWowheadLinks ~= "On" then return false end
    return true, saved.WowheadLinkComments == "On"
end

-- The site as Leatrix Plus writes it on each client: Forever's own section with the language after it, and on retail
-- the language in front.
local function Site()
    local lang = SITE_LANG[GetLocale()]
    if ns.OnForever() then return "wowhead.com/forever" .. (lang and "/" .. lang or "") end
    return (lang and lang .. "." or "") .. "wowhead.com"
end

function QL.WowheadLink(questID, comments)
    return "https://" .. Site() .. "/quest=" .. questID .. (comments and "#comments" or "")
end

-- The quest's name; under it the whole link while the title bar shows it cut.
local function LinkTip(self)
    if not self.title then return nil end
    return L["WELCOME_COPY_PROMPT"]:format(self.cut and (self.title .. "\n" .. self.url) or self.title)
end

-- Pointed at, the link lights and a box out of sight holds it picked whole with the keys, so Ctrl+C copies all of it,
-- the part past the dots too.
local function LinkEnter(self)
    local box = self.box
    if box:GetText() ~= self.url then box:SetText(self.url) end
    box:SetFocus()
    box:HighlightText()
    self.label:SetFontObject("GameFontHighlight")
    ns.ShowTip(self)
end

-- Left, or hidden while pointed at: the keys let go, its tip down.
local function LinkRest(self)
    self.box:HighlightText(0, 0)
    self.box:ClearFocus()
    self.label:SetFontObject("GameFontNormal")
    if GameTooltip:IsOwned(self) then ns.HideTip() end
end

-- Typed over, the link comes back whole.
local function LinkTyped(self, byPlayer)
    local url = self:GetParent().url
    if not byPlayer or self:GetText() == url then return end
    self:SetText(url)
    self:HighlightText()
end

local function MakeLink(frame)
    local row = ns.NewFrame("Frame", nil, frame)
    row:SetHeight(LINK_H)
    local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("LEFT")
    label:SetPoint("RIGHT")
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    row.label = label
    row.measure = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.measure:Hide()
    local box = ns.NewFrame("EditBox", nil, row)
    box:SetSize(1, 1)
    box:SetPoint("TOPLEFT")
    box:SetAlpha(0)
    box:EnableMouse(false)
    box:SetFontObject("GameFontNormal")
    box:SetAutoFocus(false)
    box:SetScript("OnTextChanged", LinkTyped)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    row.box = box
    -- The tip's own scripts give way to ours, which show it and take the keys.
    ns.AttachTip(row, { text = LinkTip, anchor = "ANCHOR_TOPLEFT" })
    row:SetScript("OnEnter", LinkEnter)
    row:SetScript("OnLeave", LinkRest)
    row:SetScript("OnHide", LinkRest)
    -- Pointing alone, switched after the scripts (setting one takes presses again): a press on the link still
    -- reaches the window under it.
    row:EnableMouse(true)
    row:SetMouseClickEnabled(false)
    return row
end

local function HideLink()
    if link then link:Hide() end
end

local function ShowLink(frame, questID)
    local wanted, comments = LinksWanted()
    if not (wanted and questID) then return HideLink() end
    -- The title stands centered on the window: the room ends a gap before its first letter.
    local title = frame.title
    local titleLeft = (frame:GetWidth() - title:GetStringWidth()) / 2
    local room = titleLeft - LINK_GAP - LINK_X
    if room < LINK_MIN then return HideLink() end
    link = link or MakeLink(frame)
    local url = QL.WowheadLink(questID, comments)
    link.url, link.title = url, C_QuestLog.GetTitleForQuestID(questID)
    link.label:SetText(url)
    link.measure:SetText(url)
    if link.box:GetText() ~= url then
        link.box:SetText(url)
        if link.box:HasFocus() then link.box:HighlightText() end
    end
    local width = link.measure:GetStringWidth() + LINK_SLACK
    link.cut = width > room
    link:SetWidth(math.min(width, room))
    ns.SetPointOnce(link, "LEFT", title, "LEFT", LINK_X - titleLeft, 0)
    link:Show()
end

------------------------------------------------------------------ the window's calls

-- After the page is written for the picked quest (nil: an empty log).
function QL.Guests(frame, questID)
    Tell(questID)
    ShowLink(frame, questID)
end

-- The log shut: its next opening tells the pick again, as Era's does.
function QL.GuestsGone()
    toldID, toldAt = nil, nil
end
