local _, ns = ...
local L = ns.L
local B = ns.band

-- Micro menu on the band, or off it on our group frame dragged by an edit mode style handle, with its own size dialog.

local ART_W, BAND_H, CORNER_X = B.ART_W, B.BAND_H, B.CORNER_X
local MICRO_SKIP, MICRO_END_GAP, MICRO_LEAD, MICRO_REGION_MAX = B.MICRO_SKIP, B.MICRO_END_GAP, B.MICRO_LEAD, B.MICRO_REGION_MAX
local MICRO_BUTTONS, PIECES = B.MICRO_BUTTONS, B.PIECES
-- Era: 29x37 buttons 3 px overlapped, 2 up.
local MICRO_Y, MICRO_W, MICRO_H, MICRO_STEP = 2, 29, 37, -3
-- The group's rectangle starts a little before its first button.
local MICRO_GROUP_X, MICRO_ROW_IN, MICRO_NUDGE = 548, 7, 4
local Remember, Seat, BandNow, OneBar = B.Remember, B.Seat, B.BandNow, B.OneBar
local MicroUserScale, MicroUserWidth = B.MicroUserScale, B.MicroUserWidth
local CurrentPlan, DropPlace, ButtonLevel = B.CurrentPlan, B.DropPlace, B.ButtonLevel
local Dress = ns.Dress

local POST_SHEET = PIECES[4]
-- End posts for a group off the band (a run cut from the middle has none).
local END_POST_LEFT = { tint = ns.BRONZE_SOFT, coords = B.POST_LEFT, w = B.POST_W, h = BAND_H, point = "BOTTOMLEFT", show = true }
local END_POST_RIGHT = { tint = ns.BRONZE_SOFT, coords = B.POST_RIGHT, w = B.POST_W, h = BAND_H, point = "BOTTOMRIGHT", show = true }
local RUN = {}   -- a floor run's coords, refilled per run
local HANDLE_TIP = { anchor = "ANCHOR_TOP", text = L["BAR_MICRO_MENU"], r = 1, g = 1, b = 1, lines = {
    { L["BAR_DRAG_TO_MOVE_LET_GO"], 1, 0.82, 0 },
    { L["BAR_CLICK_FOR_ITS_SIZE_AND"], 1, 0.82, 0 },
} }

-- This client's micro buttons in its order, read once before any is reparented (retail 13, Forever 14).
local microButtons
-- The row as last laid (the buttons on it), for its fade (Bar/BarFade.lua).
local microRow = {}
function B.MicroRowButtons() return microRow end
function B.MicroHomeFrame() return B.art and B.art.microHome end
-- The size dialog's height with the fade rows (Bar/BarFade.lua) under its art box.
local MICRO_DIALOG_H = 362

-- The key in gold, as the client's micro buttons show theirs.
local function MapButtonTip()
    local name = WORLDMAP_BUTTON or "World Map"
    if MicroButtonTooltipText then return MicroButtonTooltipText(name, "TOGGLEWORLDMAP") end
    local key = GetBindingKey("TOGGLEWORLDMAP")
    return name .. (key and (" |cffffd100(" .. key .. ")|r") or "")
end
local MAP_TIP = { text = MapButtonTip, r = 1, g = 1, b = 1 }

local function ToggleMap()
    if ToggleWorldMap then ToggleWorldMap() end
end

-- 1.x's Help button, last in the row: Forever keeps its own hidden (the store button's update hides it), so ours
-- presses it through a secure pad and support opens as from the game menu.
local function HelpButtonTip()
    local name = _G.HELP_BUTTON or "Customer Support"
    return MicroButtonTooltipText and MicroButtonTooltipText(name, "TOGGLEHELP") or name
end
local HELP_TIP = { text = HelpButtonTip, r = 1, g = 1, b = 1 }

local function HelpMicroButton()
    if ns.HelpMicroButton then return ns.HelpMicroButton end
    local client = _G.HelpMicroButton
    if not client then return nil end
    local button = CreateFrame("Button", "ForeverClassicUIHelpMicroButton", B.art or UIParent)
    button:SetSize(MICRO_W, MICRO_H)
    button:SetNormalTexture((ns.TexPath("microHelpUp")))
    button:SetPushedTexture((ns.TexPath("microHelpDown")))
    button:SetHighlightTexture((ns.TexPath("microHighlight")))
    ns.AttachTip(button, HELP_TIP)
    ns.HelpMicroButton = button
    ns.MapPad(button, nil, nil, client)
    return button
end

-- 1.x had a world map button in the row, after the social one. Its click goes through a secure pad (UI/SecurePad.lua).
local function WorldMapMicroButton()
    if ns.WorldMapMicroButton then return ns.WorldMapMicroButton end
    -- Made before the band art exists; the row layout reparents it later.
    local button = CreateFrame("Button", "ForeverClassicUIWorldMapMicroButton", B.art or UIParent)
    button:SetSize(MICRO_W, MICRO_H)
    button:SetNormalTexture((ns.TexPath("microWorldUp")))
    button:SetPushedTexture((ns.TexPath("microWorldDown")))
    button:SetHighlightTexture((ns.TexPath("microHighlight")))
    button:SetScript("OnClick", ToggleMap)
    ns.AttachTip(button, MAP_TIP)
    if WorldMapFrame then
        WorldMapFrame:HookScript("OnShow", function() button:SetButtonState("PUSHED", true) end)
        WorldMapFrame:HookScript("OnHide", function() button:SetButtonState("NORMAL") end)
    end
    ns.WorldMapMicroButton = button
    ns.MapPad(button)
    return button
end

-- Retail keeps its spellbook inside the spells window and has no button for it: 1.x's, beside Character. Its pad opens
-- our spellbook while that is on, else the game's window on its Spellbook tab (the window's own toggle, then the tab).
local SPELL_TAB_PROXY = "ForeverClassicUISpellbookTab"
local spellTabProxy

local function SpellbookButtonTip()
    local name = _G.SPELLBOOK or "Spellbook"
    return MicroButtonTooltipText and MicroButtonTooltipText(name, "TOGGLESPELLBOOK") or name
end
local SPELLBOOK_TIP = { text = SpellbookButtonTip, r = 1, g = 1, b = 1 }

-- The proxy on the game's Spellbook tab once its window is loaded; out of a fight (a secure button's attribute).
local function AimSpellTab()
    local frame = _G.PlayerSpellsFrame
    local tab = frame and frame.GetTabButton and frame.spellBookTabID and frame:GetTabButton(frame.spellBookTabID)
    if not tab or InCombatLockdown() then return end
    spellTabProxy = spellTabProxy or ns.ClickProxy(SPELL_TAB_PROXY)
    ns.SetAttributeIf(spellTabProxy, "clickbutton", tab)
end

local function SpellbookMacro()
    local ours = ns.BookPadMacro and ns.BookPadMacro()
    if ours then return ns.BookPageShutMacro and ns.BookPageShutMacro() or ours end
    AimSpellTab()
    local frame = _G.PlayerSpellsFrame
    -- Open on another tab: the tab alone, or the toggle would shut the window.
    if frame and frame:IsShown() and frame.GetTab and frame:GetTab() ~= frame.spellBookTabID then
        return "/click " .. SPELL_TAB_PROXY
    end
    return "/click PlayerSpellsMicroButton\n/click " .. SPELL_TAB_PROXY
end

-- The game's Talents button while our spellbook is on: its window keeps the tab it was last on, so a press could
-- open it on its own big spellbook. The pad sends it to Talents (Specialization where there are none), through the
-- game's own tab button; with neither tab it opens our book. No pad while our book is off.
local TALENT_TAB_PROXY = "ForeverClassicUITalentTab"
local talentTabProxy

local function TalentsMacro()
    local ours = ns.BookPadMacro and ns.BookPadMacro()
    if not ours then return nil end
    local frame = _G.PlayerSpellsFrame
    -- Not loaded yet: the first press loads it on its default tab, Talents where the character has them.
    if not (frame and frame.GetTabButton and frame.talentTabID) then return "/click PlayerSpellsMicroButton" end
    local id = frame.talentTabID
    local tab = frame:GetTabButton(id)
    if not (tab and tab:IsShown()) then
        id = frame.specTabID
        tab = id and frame:GetTabButton(id)
    end
    if not (tab and tab:IsShown()) then return ours end
    if not InCombatLockdown() then
        talentTabProxy = talentTabProxy or ns.ClickProxy(TALENT_TAB_PROXY)
        ns.SetAttributeIf(talentTabProxy, "clickbutton", tab)
    end
    if not frame:IsShown() then return "/click PlayerSpellsMicroButton\n/click " .. TALENT_TAB_PROXY end
    -- Open on that tab: the toggle shuts it. Open on another: the tab alone, or the toggle would shut the window.
    if frame.GetTab and frame:GetTab() == id then return "/click PlayerSpellsMicroButton" end
    return "/click " .. TALENT_TAB_PROXY
end

-- The game's own spellbook button, by the game's rule for it and never by the frame: retail has the frame too since
-- 12.1.7, kept off, and our button went with it. Without the rule (older clients), the frame alone tells.
local function GameBookButton()
    local util = _G.GameRulesUtil
    local off = util and util.SpellBookMicroButtonDisabled
    if type(off) == "function" then return not off() end
    return _G.SpellbookMicroButton ~= nil
end

local function SpellbookMicroButton()
    if ns.SpellbookMicroButton then return ns.SpellbookMicroButton end
    if GameBookButton() or not _G.PlayerSpellsMicroButton then return nil end
    local button = CreateFrame("Button", "ForeverClassicUISpellbookMicroButton", B.art or UIParent)
    button:SetSize(MICRO_W, MICRO_H)
    button:SetNormalTexture((ns.TexPath("microSpellbookUp")))
    button:SetPushedTexture((ns.TexPath("microSpellbookDown")))
    button:SetHighlightTexture((ns.TexPath("microHighlight")))
    ns.AttachTip(button, SPELLBOOK_TIP)
    ns.SpellbookMicroButton = button
    -- The window loads inside the first press: aimed then, so that press already lands on the tab.
    ns.EventFrame({ "ADDON_LOADED" }, function(_, _, name)
        if name == "Blizzard_PlayerSpells" then AimSpellTab() end
    end)
    ns.MapPad(button, nil, nil, SpellbookMacro)
    ns.MapPad(_G.PlayerSpellsMicroButton, nil, nil, TalentsMacro)
    return button
end

local function AddMicroChild(child, found)
    if child.layoutIndex and child.PostAddButtonCallback then found[#found + 1] = child end
end

local function MicroButtonList()
    if microButtons then return microButtons end
    local found = {}
    if MicroMenu then
        ns.EachChild(MicroMenu, AddMicroChild, found)
        table.sort(found, function(a, b) return a.layoutIndex < b.layoutIndex end)
    end
    if #found == 0 then
        for _, name in ipairs(MICRO_BUTTONS) do
            if _G[name] then found[#found + 1] = _G[name] end
        end
    end
    local map = WorldMapMicroButton()
    if map then
        -- Era's row (its Vanilla MicroMenuContainerOverrides): quest log, socials (the guild button here), then the map.
        local at = #found + 1
        for i, button in ipairs(found) do
            if button == _G.GuildMicroButton or button == _G.SocialsMicroButton then
                at = i + 1
                break
            elseif button == QuestLogMicroButton then
                at = i + 1
            end
        end
        table.insert(found, at, map)
    end
    local help = HelpMicroButton()
    if help then found[#found + 1] = help end
    local book = SpellbookMicroButton()
    if book then
        local at = 1
        for i, button in ipairs(found) do
            if button == _G.CharacterMicroButton then at = i + 1 break end
        end
        table.insert(found, at, book)
    end
    microButtons = found
    return found
end
B.MicroButtonList = MicroButtonList
ns.MicroButtonList = MicroButtonList

-- The band was drawn for ten micro buttons, later clients have 13-14. All stay: the row starts at Era's x 552 (measured)
-- with the 1.x overlap, scaled as a whole to end before the latency and key ring section.
local function MicroNeed(count)
    return count * (MICRO_W + MICRO_STEP) - MICRO_STEP
end

-- Row scale and region for this many buttons: fitted to the old art's room, times the player's size (past the room
-- the floor tiles on); sizeCount (Keep button size) counts hidden ones too. width (Menu Width) widens or narrows the
-- row round buttons of that size, never under what the seen buttons need; the width worn comes back third.
local function MicroPlan(count, userScale, sizeCount, width, seen)
    local need = MicroNeed(count)
    if need <= 0 then return 1, MICRO_LEAD + MICRO_END_GAP, 1 end
    local room = MICRO_REGION_MAX - MICRO_LEAD - MICRO_END_GAP
    local scale = math.min(1, room / MicroNeed(math.max(count, sizeCount or count))) * (userScale or 1)
    local worn = math.max(width or 1, seen and MicroNeed(seen) / need or 0)
    return scale, math.ceil(MICRO_LEAD + need * scale * worn + MICRO_END_GAP), worn
end
B.MicroPlan = MicroPlan

-- Buttons the player takes off one by one (Hide micro buttons); the row and its art close up.
local MICRO_HIDE = {
    CharacterMicroButton = "hideMicroCharacter", SpellbookMicroButton = "hideMicroSpellbook",
    TalentMicroButton = "hideMicroTalents", ProfessionMicroButton = "hideProfessionsButton",
    QuestLogMicroButton = "hideMicroQuestLog", ForeverClassicUIWorldMapMicroButton = "hideMicroWorldMap",
    ForeverClassicUIHelpMicroButton = "hideMicroHelp", ForeverClassicUISpellbookMicroButton = "hideMicroSpellbook",
    GuildMicroButton = "hideMicroGuild", LFDMicroButton = "hideMicroGroupFinder",
    CollectionsMicroButton = "hideMicroCollections", MainMenuMicroButton = "hideMicroGameMenu",
    PlayerSpellsMicroButton = "hideMicroTalents", AchievementMicroButton = "hideMicroAchievements",
    LegacyMicroButton = "hideMicroLegacy", HousingMicroButton = "hideMicroHousing", EJMicroButton = "hideMicroJournal",
    HelpMicroButton = "hideMicroHelp", StoreMicroButton = "hideMicroShop",
}

-- The collections button hidden by our option, on either bar: the spellbook's foot gives it a tab instead.
function ns.CollectionsMicroHidden()
    local db = ns.db
    return db ~= nil and db.hideMicroButtons == true and db.hideMicroCollections == true
end

-- That tab, unless the player turned it off (Spellbook, Collections tab).
function ns.BookCollectionsTab()
    return ns.CollectionsMicroHidden() and ns.ModuleSetting("spellBookCollectionsTab") ~= false
end

-- Off the row: the game's Help (ours stands in); the ones picked under Hide micro buttons. Second value: left off by the
-- option. Help and the shop hide by their own rows even with Hide micro buttons off: rows stood without them before.
local OWN_ROW = { hideMicroHelp = true, hideMicroShop = true }
local function HiddenByOption(db, key)
    return db[key] == true and (db.hideMicroButtons == true or OWN_ROW[key] == true)
end

local function MicroSkipped(button)
    local name = button:GetName() or ""
    if MICRO_SKIP[name] then return true, false end
    local key = MICRO_HIDE[name]
    local db = ns.db
    if key and db and HiddenByOption(db, key) and not db.hideMicroKeepWidth then return true, true end
    return false, false
end

-- Keep the menu's width: a hidden button keeps its seat, faded and unclickable, so the row and its art stay as wide.
local seatHidden = setmetatable({}, { __mode = "k" })
local function IsSeatHidden(button)
    local key = MICRO_HIDE[button:GetName() or ""]
    local db = ns.db
    return key and db and db.hideMicroKeepWidth == true and HiddenByOption(db, key) or false
end
local function SeatHidden(button)
    local hidden, was = IsSeatHidden(button), seatHidden[button] == true
    if hidden then
        ns.SetFrameAlphaIf(button, 0)
        if button:IsMouseEnabled() then button:EnableMouse(false) end
        seatHidden[button] = true
    elseif was then
        ns.SetFrameAlphaIf(button, 1)
        button:EnableMouse(true)
        seatHidden[button] = nil
    end
    return hidden ~= was
end
function ns.MicroSeatHidden(button) return seatHidden[button] == true end

-- 1.x's gold line under each button's name, from the client's own strings.
local MICRO_TIPS = {
    CharacterMicroButton = "NEWBIE_TOOLTIP_CHARACTER", SpellbookMicroButton = "NEWBIE_TOOLTIP_SPELLBOOK",
    TalentMicroButton = "NEWBIE_TOOLTIP_TALENTS", QuestLogMicroButton = "NEWBIE_TOOLTIP_QUESTLOG",
    ForeverClassicUIWorldMapMicroButton = "NEWBIE_TOOLTIP_WORLDMAP", GuildMicroButton = "NEWBIE_TOOLTIP_GUILDTAB",
    ForeverClassicUIHelpMicroButton = "NEWBIE_TOOLTIP_HELP", ForeverClassicUISpellbookMicroButton = "NEWBIE_TOOLTIP_SPELLBOOK",
    LFDMicroButton = "NEWBIE_TOOLTIP_LFGPARENT", CollectionsMicroButton = "NEWBIE_TOOLTIP_MOUNTS_AND_PETS",
    AchievementMicroButton = "NEWBIE_TOOLTIP_ACHIEVEMENT",
    EJMicroButton = "NEWBIE_TOOLTIP_ENCOUNTER_JOURNAL", HousingMicroButton = "NEWBIE_TOOLTIP_HOUSING",
}

-- Also from the pads over the buttons that open our windows (their enter runs the button's own, not its hooks).
local function MicroTip(button)
    if GameTooltip:GetOwner() ~= button then return end
    -- The guild button while it opens Social: its own title and line (Social/GuildOpeners.lua).
    if ns.SocialTip and ns.SocialTip(button) then return end
    if not (ns.db and ns.db.microTips) then return end
    local name = MICRO_TIPS[button:GetName() or ""]
    if name == "NEWBIE_TOOLTIP_GUILDTAB" and not (IsInGuild and IsInGuild()) then name = "NEWBIE_TOOLTIP_LOOKINGFORGUILDTAB" end
    local text = name and ns.EraText(name)
    if not text then return end
    -- Once per tooltip: a pad over a button of ours runs its enter, this hook included, then calls this again.
    local last = _G["GameTooltipTextLeft" .. GameTooltip:NumLines()]
    local shown = last and last:GetText()
    if not ns.IsSecret(shown) and shown == text then return end
    GameTooltip:AddLine(text, 1, 0.82, 0, true)
    GameTooltip:Show()
end
ns.MicroTip = MicroTip

-- The game menu button's tooltip as Era draws it with beginner tips: a gold line under the title and under each reading
-- (#70). The game builds it a frame after the enter and again every second, so ours follows each build.
local PERF_TIPS = {
    { "MAINMENUBAR_LATENCY_LABEL", "NEWBIE_TOOLTIP_LATENCY" }, { "MAINMENUBAR_FPS_LABEL", "NEWBIE_TOOLTIP_FRAMERATE" },
    { "MAINMENUBAR_BANDWIDTH_LABEL", "NEWBIE_TOOLTIP_BANDWIDTH" },
    { "MAINMENUBAR_DOWNLOAD_PERCENT_LABEL", "NEWBIE_TOOLTIP_DOWNLOAD_PERCENT" },
    { "TOTAL_MEM_MB_ABBR", "NEWBIE_TOOLTIP_MEMORY" }, { "TOTAL_MEM_KB_ABBR", "NEWBIE_TOOLTIP_MEMORY" },
}
local perfLines = {}   -- scratch: text, r, g, b of each line

-- A reading's description by the words its label starts with (the client's format, up to its first value).
local function PerfDesc(text)
    for _, pair in ipairs(PERF_TIPS) do
        local label = _G[pair[1]]
        local start = type(label) == "string" and label:match("^([^%%]+)")
        if start and text:sub(1, #start) == start then return ns.EraText(pair[2]) end
    end
end

local function PerfTip(button)
    if not (B.active and ns.db.microTips) or GameTooltip:GetOwner() ~= button then return end
    local count = GameTooltip:NumLines()
    for i = 1, count do
        local line = _G["GameTooltipTextLeft" .. i]
        local text = line and line:GetText()
        if text == nil or ns.IsSecret(text) then return end
        local r, g, b = line:GetTextColor()
        local at = (i - 1) * 4
        perfLines[at + 1], perfLines[at + 2], perfLines[at + 3], perfLines[at + 4] = text, r, g, b
    end
    if count == 0 then return end
    GameTooltip:SetText(perfLines[1], perfLines[2], perfLines[3], perfLines[4])
    local main = ns.EraText("NEWBIE_TOOLTIP_MAINMENU")
    if main then GameTooltip:AddLine(main, 1, 0.82, 0, true) end
    for i = 2, count do
        local at = (i - 1) * 4
        local text = perfLines[at + 1]
        GameTooltip:AddLine(text, perfLines[at + 2], perfLines[at + 3], perfLines[at + 4])
        local desc = PerfDesc(text)
        if desc then GameTooltip:AddLine(desc, 1, 0.82, 0, true) end
    end
    GameTooltip:Show()
end

local function SeatShown(button)
    ns.HookScriptOnce(button, "OnEnter", MicroTip)
    if button == MainMenuMicroButton then ns.HookGlobal("MainMenuBarPerformanceBarFrame_OnEnter", PerfTip) end
    return SeatHidden(button)
end

-- Buttons on the row, with Keep button size the count their size is fitted to, and the count seen (Menu Width).
-- A hidden Help or shop button takes no seat: the rows before them were fitted without them.
local NO_SEAT = { ForeverClassicUIHelpMicroButton = true, StoreMicroButton = true }
function B.MicroCounts()
    local shown, sized, seen = 0, 0, 0
    for _, button in ipairs(MicroButtonList()) do
        if button:IsShown() then
            local skipped, byOption = MicroSkipped(button)
            if not skipped then
                shown = shown + 1
                if not IsSeatHidden(button) then seen = seen + 1 end
            end
            if not skipped or (byOption and not NO_SEAT[button:GetName() or ""]) then sized = sized + 1 end
        end
    end
    return shown, (ns.db and ns.db.hideMicroKeepSize == true) and sized or nil, seen
end

local function Percent(value) return string.format("%d%%", value) end

local function RefreshMicroDialog()
    local dialog = B.art and B.art.microDialog
    if dialog and dialog:IsShown() then dialog:Refresh() end
end
B.RefreshMicroDialog = RefreshMicroDialog
-- The reset buttons alone: a slider under the player's hand is never refilled.
local function RefreshMicroButtons()
    local dialog = B.art.microDialog
    if dialog and dialog:IsShown() then dialog:Buttons() end
end

local function SaveMicro()
    RefreshMicroDialog()
    ns.QueueChanged()
end

local function MicroSizeValues() return math.floor(MicroUserScale() * 100 + 0.5), 50, 200, 30 end
local function MicroWidthValues() return math.floor(MicroUserWidth() * 100 + 0.5), 50, 200, 30 end

local function OnMicroSize(value)
    ns.MicroTouched()
    ns.db.microScale = math.max(0.5, math.min(2, value / 100))
    RefreshMicroButtons()
    ns.QueueChanged()
end
local function OnMicroWidth(value)
    ns.MicroTouched()
    ns.db.microWidth = math.max(0.5, math.min(2, value / 100))
    RefreshMicroButtons()
    ns.QueueChanged()
end

-- A labelled stepper slider row of the dialog; init and onChange as B.GuardedSlider takes them.
local function DialogSlider(dialog, anchor, y, text, init, onChange)
    local label = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
    label:SetSize(100, 32)
    label:SetJustifyH("LEFT")
    label:SetPoint("TOPLEFT", anchor, "TOPLEFT", anchor == dialog and 20 or 0, y)
    label:SetText(text)
    local slider, formatters = B.StepperSlider(dialog, 200, label, 5, Percent)
    if not slider then return label, nil end
    return label, B.GuardedSlider(slider, init, onChange, { formatters = formatters, owner = dialog })
end

-- Micro group settings shaped like the client's edit mode dialog (same templates); the client has none for a piece not its own.
local function MicroDialog()
    local art = B.art
    local dialog = art.microDialog
    if dialog then return dialog end
    dialog = B.EditDialog("ForeverClassicUIMicroDialog", 383, MICRO_DIALOG_H, L["BAR_MICRO_MENU"])
    art.microDialog = dialog

    -- Size scales the group, buttons and art; Width widens or narrows the row round buttons of that size.
    local label, initSize = DialogSlider(dialog, dialog, -48, HUD_EDIT_MODE_SETTING_MICRO_MENU_SIZE or "Size", MicroSizeValues, OnMicroSize)
    local widthLabel, initWidth = DialogSlider(dialog, label, -36, L["BAR_MICRO_WIDTH"], MicroWidthValues, OnMicroWidth)
    dialog.InitSlider, dialog.InitWidth = initSize, initWidth

    local hideArt = CreateFrame("CheckButton", nil, dialog, "UICheckButtonTemplate")
    hideArt:SetSize(30, 30)
    hideArt:SetPoint("TOPLEFT", widthLabel, "BOTTOMLEFT", 0, -4)
    ns.EditModeCheck(hideArt)
    local hideLabel = hideArt:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
    hideLabel:SetPoint("LEFT", hideArt, "RIGHT", 4, 0)
    hideLabel:SetText(HUD_EDIT_MODE_SETTING_ACTION_BAR_HIDE_BAR_ART or "Hide Bar Art")
    hideArt:SetScript("OnClick", function(self)
        ns.MicroTouched()
        ns.db.hideMicroArt = self:GetChecked() and true or false
        ns.ToggleChanged("hideMicroArt")
    end)
    dialog.hideArt = hideArt
    if B.MicroFadeRows then
        local _, initFade = B.MicroFadeRows(dialog, hideArt, DialogSlider)
        dialog.InitFade = initFade
    end

    -- Back in its place means default size and width too, so the pieces fit.
    local reset = B.EditDialogReset(dialog, function()
        ns.MicroTouched()
        ns.db.microPos, ns.db.microScale, ns.db.microWidth = nil, nil, nil
        SaveMicro()
    end)
    dialog.reset = reset

    local resize = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
    resize:SetSize(330, 28)
    resize:SetPoint("BOTTOM", reset, "TOP", 0, 6)
    resize:SetText(L["BAR_RESET_TO_DEFAULT_SIZE"])
    resize:SetScript("OnClick", function()
        ns.MicroTouched()
        ns.db.microScale, ns.db.microWidth = nil, nil
        SaveMicro()
    end)
    dialog.resize = resize
    ns.EditModeRed(resize)

    function dialog:Buttons()
        self.reset:SetEnabled(ns.db.microPos ~= nil)
        self.resize:SetEnabled(math.abs(MicroUserScale() - 1) > 0.001 or math.abs(MicroUserWidth() - 1) > 0.001)
    end
    function dialog:Refresh()
        if self.InitSlider then self.InitSlider() end
        if self.InitWidth then self.InitWidth() end
        self.hideArt:SetChecked(ns.db.hideMicroArt == true)
        if self.InitFade then self.InitFade() end
        self:Buttons()
    end
    dialog:SetScript("OnShow", function(self) self:Refresh() end)
    dialog:SetScript("OnHide", function()
        local handle = art.microHome and art.microHome.handle
        if handle and handle.Dress then handle.Dress("editmode-actionbar-highlight") end
    end)
    return dialog
end

-- The micro group's frame: the row hangs from it on and off the band so a drag carries it; off the band
-- it wears its run of band art as a floor.
local function MicroHome()
    local art = B.art
    local home = art.microHome
    if home then return home end
    home = CreateFrame("Frame", "ForeverClassicUIMicroGroup", art)
    home:SetClampedToScreen(true)
    home:SetMovable(true)
    art.microHome = home
    home.floor = { home:CreateTexture(nil, "BACKGROUND"), home:CreateTexture(nil, "BACKGROUND") }
    home.posts = { home:CreateTexture(nil, "BORDER"), home:CreateTexture(nil, "BORDER") }

    local handle = B.SelectionHandle(home, L["BAR_MICRO_MENU"])
    handle:EnableMouseWheel(true)
    local DressBox = handle.Dress
    -- While dragged the band redraws as the group crosses the snap-back line, so the drop's result shows first.
    local follow = ns.Sched.OnFrame(CreateFrame("Frame", nil, handle), { name = "band.microDrag", every = 0, awake = false,
        fn = function()
            if OneBar() then return end
            -- The full pass waits out a fight; the rows need not.
            if B.PreviewDrop("micro", home) then ns.MicroDroppedInFight() end
        end })
    local function Undrag() home.dragged = false end
    handle:SetScript("OnDragStart", function()
        -- Movable in a fight too while the group is free: it is ours and nothing protected hangs from it (rows are put back after).
        if InCombatLockdown() and home:IsProtected() then return end
        DressBox("editmode-actionbar-selected")
        home.moving, home.dragged = true, true
        home:StartMoving()
        follow:Wake()
    end)
    handle:SetScript("OnDragStop", function()
        follow:Sleep()
        -- Read before the stop: StopMovingOrSizing leaves the group (its rows hang on it) with no anchor.
        local dragPreview = B.dragPreview
        local place = DropPlace("micro", home, dragPreview.bagsFirst)
        local left, bottom = home:GetLeft(), home:GetBottom()
        home:StopMovingOrSizing()
        home.moving = false
        ns.Sched.NextFrame("band.undrag", Undrag)
        dragPreview.micro, dragPreview.bagsFirst = nil, nil
        DressBox("editmode-actionbar-highlight")
        -- Dropped near its place on the bar: back onto the bar.
        if place ~= nil then
            ns.MicroTouched()
            ns.db.microPos, ns.db.microScale, ns.db.microWidth = nil, nil, nil
            ns.db.bagsFirst = place
        elseif left and bottom then
            ns.MicroTouched()
            -- Read in its in-hand scale; stored in the one it takes off the band.
            local k = home:GetEffectiveScale() / (UIParent:GetEffectiveScale() * MicroUserScale())
            ns.db.microPos = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = left * k, y = bottom * k }
        end
        SaveMicro()
        ns.MicroDroppedInFight()
    end)
    handle:SetScript("OnMouseWheel", function(_, delta)
        ns.MicroTouched()
        ns.db.microScale = math.max(0.5, math.min(2, MicroUserScale() + 0.05 * delta))
        SaveMicro()
    end)
    handle:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            ns.MicroTouched()
            ns.db.microPos, ns.db.microScale, ns.db.microWidth = nil, nil, nil
            SaveMicro()
            return
        end
        -- A click selects it and opens its settings, as edit mode does; the release ending a drag is not a click.
        if home.moving or home.dragged then return end
        ns.EditMode.TakePick()
        local dialog = MicroDialog()
        DressBox("editmode-actionbar-selected")
        ns.SetPointOnce(dialog, "BOTTOM", home, "TOP", 0, 40)
        dialog:Show()
    end)
    ns.AttachTip(handle, HANDLE_TIP)
    home.handle = handle
    return home
end

-- The region ends MICRO_END_GAP past the row as drawn: a row drawn short of its planned end (seen in game) trims it from
-- the next pass (B.shape.microTrim, read in ReadShape).
local TRIM_MAX = 80
local function FitRegion(last, art, trail)
    local plan, shape = CurrentPlan(), B.shape
    -- Era's whole third sheet ends at the sheet, not the row.
    if not plan.microFirst or not plan.microEnd or plan.wholeSheet then return end
    local right, left = last:GetRight(), art:GetLeft()
    if ns.AnySecret(right, left) or not right or not left then return end
    local rowEnd = right * last:GetEffectiveScale() / art:GetEffectiveScale() - left + trail
    -- Room added under bars 2 and 3 (ReadShape) is wanted, not slack.
    -- From the trim the plan was built with (ReadShape): the row laid twice on one plan counted its slack twice.
    local trim = (shape.planTrim or shape.microTrim or 0) + plan.microEnd - (shape.microGrow or 0) - MICRO_END_GAP - rowEnd
    trim = math.floor(math.max(0, math.min(TRIM_MAX, trim)) + 0.5)
    if trim ~= (shape.microTrim or 0) then
        shape.microTrim = trim
        -- A full pass lays the band again at once (ClassicBar Apply); any other caller waits for the next pass.
        shape.refit = true
        if not B.fullPass then ns.QueueApply() end
    end
end

-- Spread the rest evenly: the shown buttons span the width all of them would, in button units; a lone one leads to the
-- last seat (#213). A width worn (Menu Width off 100%, from MicroPlan): the seen buttons span the row it gives, hidden
-- seats parked; the width never goes under their need, so they never overlap past the 1.x step.
local function SpreadStep(wanted, seen, worn)
    if math.abs(worn - 1) > 0.001 then
        local span = MicroNeed(#wanted) * worn
        if seen < 2 then return true, MICRO_STEP, seen == 1 and span - MICRO_W or 0 end
        return true, (span - seen * MICRO_W) / (seen - 1), 0
    end
    local db = ns.db
    if not (db.hideMicroButtons and db.hideMicroKeepWidth and db.hideMicroSpread) then return false, MICRO_STEP, 0 end
    local visible = 0
    for _, button in ipairs(wanted) do
        if not IsSeatHidden(button) then visible = visible + 1 end
    end
    local span = #wanted * MICRO_W + (#wanted - 1) * MICRO_STEP
    if visible == 1 and #wanted > 1 then return true, MICRO_STEP, span - MICRO_W end
    if visible < 2 or visible >= #wanted then return false, MICRO_STEP, 0 end
    return true, (span - visible * MICRO_W) / (visible - 1), 0
end

-- Off the band only, its floor: the third sheet's run it stood on, ending on Era's fade and rim (B.MicroRuns).
local function LayFloor(home, region, floored)
    local lead = MICRO_GROUP_X - 512
    local runs = B.MicroRuns(0, region - lead, lead)
    local sheet = PIECES[3]
    for i = 1, math.max(#runs, #home.floor) do
        local tex = home.floor[i] or home:CreateTexture(nil, "BACKGROUND")
        home.floor[i] = tex
        local run = runs[i]
        if floored and run and run[2] > 0 then
            RUN[1], RUN[2], RUN[3], RUN[4] = run[3], run[4], sheet.band[1], sheet.band[2]
            Dress(tex, sheet.key, B.BAND_RUN, home, run[1], 0, run[2], BAND_H, RUN)
        else
            tex:Hide()
        end
    end
end

local microBusy = false
local offRow = setmetatable({}, { __mode = "k" })   -- buttons we took off the row, to give back

-- Band down: the buttons faded off our row seen and clickable again, in the game's menu or a bar addon's (its bar
-- showed gaps where they stood unseen).
function B.MicroRowBack()
    for button in pairs(offRow) do
        button:SetAlpha(1)
        button:EnableMouse(true)
        offRow[button] = nil
    end
end
function B.LayoutMicroButtons()
    if microBusy or ns.BarsTaken() then return end
    microBusy = true
    -- On the band's art, or on the game's override bar while that stands in for bar 1 (BandMicroGame.lua).
    local art, host = B.art, B.MicroHost and B.MicroHost() or B.art
    -- Every button leaves the client's menu, shown or not, so its layout never finds a lone child without a position.
    -- One another addon moved onto its own bar stays there (B.TakenAway).
    local wanted, rowChanged = {}, false
    for _, button in ipairs(MicroButtonList()) do
        if B.TakenAway(button) then
            if offRow[button] then
                button:SetAlpha(1)
                button:EnableMouse(true)
                offRow[button] = nil
            end
        else
            Remember(button)
            if button:GetParent() ~= host then button:SetParent(host) end
            if MicroSkipped(button) then
                button:ClearAllPoints()
                button:SetAlpha(0)
                if button:IsMouseEnabled() then button:EnableMouse(false) end
                if not offRow[button] then rowChanged = true end
                offRow[button] = true
            elseif button:IsShown() then
                -- Back from the option: seen and clickable again.
                if offRow[button] then
                    rowChanged = true
                    offRow[button] = nil
                    button:SetAlpha(1)
                    button:EnableMouse(true)
                end
                wanted[#wanted + 1] = button
            end
        end
    end
    microRow = wanted
    if #wanted == 0 then microBusy = false return end
    if host ~= art then B.LayMicroOnGameBar(host, wanted) microBusy = false return end
    -- Off the band (moved, or one-bar corner) the chosen size rides on the group frame with the band scale
    -- divided out; on it the row itself is drawn bigger or smaller.
    local out = (not B.shape.micro) or OneBar()
    local group = out and MicroUserScale() or 1
    local _, sized, seen = B.MicroCounts()
    local scale, region, worn = MicroPlan(#wanted, out and 1 or MicroUserScale(), sized, MicroUserWidth(), seen)
    local home = MicroHome()
    -- In hand it keeps its scale: a change mid-drag (the preview taking it off the band) threw it off the cursor, up.
    local homeScale = home.moving and home:GetScale() or (out and (group / BandNow()) or 1)
    local buttonScale = scale * homeScale
    local level = ButtonLevel()

    local plan = CurrentPlan()
    local groupX, rowIn = MICRO_GROUP_X, MICRO_ROW_IN
    if not out and plan.microRow then
        -- Seen in game: the row reads 4 px right of its room, the left gap wider than the right.
        local row = plan.microRow - MICRO_NUDGE
        -- The box never reaches into the bag part before it (a row standing last sits close to it).
        groupX = math.max(plan.microStart, row - MICRO_ROW_IN)
        rowIn = row - groupX
    end
    local groupW = (not out and plan.microEnd) and (plan.microEnd - groupX) or ((ART_W / 2 + region) - MICRO_GROUP_X)
    -- Off the band with no art the box is the row itself (its lead kept on the left), and in the one-bar corner it
    -- meets the screen's edge.
    local bare = out and ns.db.hideMicroArt == true
    local groupH = BAND_H
    if bare then groupW, groupH = rowIn + region - MICRO_LEAD - MICRO_END_GAP, MICRO_Y + MICRO_H * scale end
    home:SetFrameLevel(math.max(0, level - 1))
    if not home.moving then
        home:SetSize(groupW, groupH)
        home:SetScale(homeScale)
        home:ClearAllPoints()
        local pos = ns.db.microPos
        if ns.ValidPlace(pos) then
            home:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
        elseif OneBar() then
            home:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", bare and 0 or CORNER_X, 0)
        else
            home:SetPoint("BOTTOMLEFT", art, "BOTTOMLEFT", groupX, 0)
        end
    end
    home:Show()
    local floored = out and not ns.db.hideMicroArt
    LayFloor(home, region, floored)
    for i, post in ipairs(home.posts) do
        if floored then
            Dress(post, POST_SHEET.key, i == 1 and END_POST_LEFT or END_POST_RIGHT, home)
        else
            post:Hide()
        end
    end

    local spread, step, lead = SpreadStep(wanted, seen, worn)
    -- On the band the row stays centered on the 1.x row (a fitted or resized row grows out of it); off it the group scales.
    local rowY = MICRO_Y
    if not out then rowY = MICRO_Y + MICRO_H * (1 - scale) / 2 end
    -- From the group corner by band numbers, read in the button's scale. A hidden seat gets no point, so it is never
    -- drawn: the game's own enable and disable put its alpha back (Escape showed the hidden housing button).
    local x, last, lastEnd, seatsChanged = rowIn / scale + lead, nil, 0, rowChanged
    for _, button in ipairs(wanted) do
        Seat(button, buttonScale, MICRO_W, MICRO_H, level)
        local hidden = IsSeatHidden(button)
        if not hidden then
            button:SetPoint("BOTTOMLEFT", home, "BOTTOMLEFT", x, rowY / scale)
            last, lastEnd = button, x + MICRO_W
        end
        if not (spread and hidden) then x = x + MICRO_W + step end
        ns.SkinMicroButton(button)
        if SeatShown(button) then seatsChanged = true end
    end
    -- The pads follow (UI/SecurePad.lua); a button off the row has no place, so its pad goes.
    if seatsChanged then ns.PlacePads() end
    -- Hidden seats after the last shown button keep their room: the row ends at the last seat.
    if not out and last then FitRegion(last, art, (x - step - lastEnd) * scale) end
    if MicroMenu then
        if MicroMenu.BorderArt then MicroMenu.BorderArt:SetAlpha(0) end
        if MicroMenu.BackgroundArt then MicroMenu.BackgroundArt:SetAlpha(0) end
    end
    microBusy = false
end
