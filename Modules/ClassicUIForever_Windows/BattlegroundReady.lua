local _, ns = ...

-- The game's battleground ready box (PVPReadyDialog) as Era's popup: one line naming the battleground, Enter Battle and
-- Hide side by side in the old dialog box, on the game menu toggle, laid again after each of the game's showings.
-- Era's has no title, role or Leave Queue (the queue's eye leaves it); the buttons stay the game's Enter and minus.

-- Era's StaticPopup: 320 wide (72 high at least), its text 290 wide 16 under the top, two 128 x 21 buttons 8 under
-- the text, the first's right edge 6 left of the middle, the second 13 beside it, 16 to spare under them.
local WIDTH, MIN_H, TEXT_W, TOP, GAP, FOOT = 320, 72, 290, 16, 8, 16
local BUTTON_W, BUTTON_H, FIRST_X, BETWEEN = 128, 21, -6, 13
-- The game's own layout (PVPHelper.xml, PVPReadyDialog_Display), for the hand-back.
local GAME_W, GAME_H, GAME_ROLE_H, GAME_NAME_H = 306, 150, 20, 40
local GAME_BUTTON_W, GAME_BUTTON_H, GAME_BUTTON_X, GAME_BUTTON_Y, GAME_HIDE = 115, 22, 7, 25, 20
local GAME_HIDE_ART = { { "SetNormalAtlas", "GetNormalTexture", "RedButton-MiniCondense" },
    { "SetPushedAtlas", "GetPushedTexture", "RedButton-MiniCondense-pressed" },
    { "SetDisabledAtlas", "GetDisabledTexture", "RedButton-MiniCondense-disabled" },
    { "SetHighlightAtlas", "GetHighlightTexture", "RedButton-Highlight" } }
-- Faded while on: the faction picture and the divider, the title, the role line and icon, the name with its underline.
local FADED = { "background", "bottomArt", "label", "roleDescription", "roleLabel", "roleIcon", "instanceInfo" }

local chrome = ns.DialogChrome()
local active, hooked, dressed, laid = false, false, false, false
local era                 -- our frame over the box, holding the one line
local shownName           -- the battleground the game last showed
local leaveShown = true   -- the game's Leave Queue as its last showing left it

local function Box() return _G.PVPReadyDialog end

-- Era's sentence: the game keeps its name (CONFIRM_BATTLEFIELD_ENTRY) with newer words, which stand in only for a
-- language we have none for.
local OURS = { enUS = true, enGB = true, deDE = true, esES = true, frFR = true, itIT = true,
    zhCN = true, zhTW = true }
local function Line()
    local text = OURS[ns.LOCALE] and ns.L["WIN_BATTLEGROUND_READY"] or CONFIRM_BATTLEFIELD_ENTRY
    if type(text) == "string" and text:find("%s", 1, true) then return text:format(shownName or "") end
    return (BATTLEGROUND_IS_READY or "") .. "\n" .. (shownName or "")
end

local function Dress(box)
    if dressed then return end
    dressed = true
    chrome:Border(box.Border)
    for i = 1, #FADED do chrome:Fade(box[FADED[i]]) end
    ns.SkinRedButton(box.enterButton)
end

-- The hide button: the 1.x red button with Era's word, its own art back on the hand-back.
local function HideButton(button, on)
    if on then
        ns.RedButtonArt(button, ns.RED_STATES)
        button:SetNormalFontObject("GameFontNormal")
        button:SetHighlightFontObject("GameFontHighlight")
        button:SetText(HIDE or "Hide")
        return
    end
    for _, art in ipairs(GAME_HIDE_ART) do
        local tex = button[art[2]](button)
        if tex then ns.UnswapBronze(tex) end
        button[art[1]](button, art[3])
    end
    button:SetText("")
end

local function Lay(box)
    if not era then
        era = ns.NewFrame("Frame", nil, box)
        era:SetAllPoints(box)
        era.text = era:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        era.text:SetWidth(TEXT_W)
        era.text:SetPoint("TOP", era, "TOP", 0, -TOP)
    end
    laid = true
    era:Show()
    era.text:SetText(Line())
    local enter, hide, leave = box.enterButton, box.closeButton, box.leaveButton
    if leave then leave:Hide() end
    enter:SetSize(BUTTON_W, BUTTON_H)
    enter:SetText(ENTER_BATTLE or enter:GetText())
    ns.SetPointOnce(enter, "TOPRIGHT", era.text, "BOTTOM", FIRST_X, -GAP)
    hide:SetSize(BUTTON_W, BUTTON_H)
    ns.SetPointOnce(hide, "LEFT", enter, "RIGHT", BETWEEN, 0)
    HideButton(hide, true)
    box:SetSize(WIDTH, math.max(MIN_H, TOP + era.text:GetStringHeight() + GAP + BUTTON_H + FOOT))
end

-- Back to the game's layout as its showing made it.
local function GameLay(box)
    laid = false
    if era then era:Hide() end
    local enter, hide, leave = box.enterButton, box.closeButton, box.leaveButton
    if leave then leave:SetShown(leaveShown) end
    enter:SetSize(GAME_BUTTON_W, GAME_BUTTON_H)
    enter:SetText(ENTER_LFG or enter:GetText())
    if leaveShown then
        ns.SetPointOnce(enter, "BOTTOMRIGHT", box, "BOTTOM", -GAME_BUTTON_X, GAME_BUTTON_Y)
    else
        ns.SetPointOnce(enter, "BOTTOM", box, "BOTTOM", 0, GAME_BUTTON_Y)
    end
    hide:SetSize(GAME_HIDE, GAME_HIDE)
    ns.SetPointOnce(hide, "TOPRIGHT", box, "TOPRIGHT", -1, -1)
    HideButton(hide, false)
    local height = GAME_H
    if box.roleLabel and box.roleLabel:IsShown() then height = height + GAME_ROLE_H end
    if box.instanceInfo and box.instanceInfo:IsShown() then height = height + GAME_NAME_H end
    box:SetSize(GAME_W, height)
end

-- After each of the game's showings: it lays the box its way and sets Leave Queue for that queue.
local function OnDisplay(box, _, displayName)
    shownName = displayName
    local leave = box and box.leaveButton
    leaveShown = leave == nil or leave:IsShown()
    if active then Lay(box) end
end

-- Every pass calls these: work only on a change.
local function Apply()
    if active then return end
    local box = Box()
    if not box then return end
    active = true
    if not hooked then hooked = ns.HookGlobal("PVPReadyDialog_Display", OnDisplay) end
    Dress(box)
    chrome:On()
    if box:IsShown() then
        local info = box.instanceInfo
        shownName = shownName or (info and info.name and info.name:GetText())
        Lay(box)
    end
end

local function Restore()
    if not active then return end
    active = false
    chrome:Off()
    local box = Box()
    if box and laid then GameLay(box) end
end

ns.RegisterModule("gameMenu", { apply = Apply, restore = Restore })
