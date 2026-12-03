local _, ns = ...

-- The old talent window: one tree per foot tab on its old background, rank plates and arrows, points spent atop and left at the foot.
-- A click stages, Apply commits (old preview). Our own window like the spellbook, so it opens in combat; the client's window is untouched.
-- The window itself is shared with the Legacy window (UI/TalentWindow.lua).

-- The talent window's private table; TalentsTree.lua reads the tree into it.
local TL = {}
ns.talents = TL

local active = false
local frame
-- The window is its own under the gamepad too (UI/PadNav.lua); the game's spell window hosts nothing.
local function Hosted() return false end
-- Up only while someone's talents are shown.
local inspectWatch
-- nil for the player, or the inspected unit (its own read-only config).
local inspectUnit
local inspectAlone   -- from the unit menu: no inspect window to stand beside or close with
local TakeMenuInspect

-- The old backgrounds, by class and by the tree's place in the row.
local BACKGROUNDS = {
    DRUID = { "DruidBalance", "DruidFeralCombat", "DruidRestoration" },
    HUNTER = { "HunterBeastMastery", "HunterMarksmanship", "HunterSurvival" },
    MAGE = { "MageArcane", "MageFire", "MageFrost" },
    PALADIN = { "PaladinHoly", "PaladinProtection", "PaladinCombat" },
    PRIEST = { "PriestDiscipline", "PriestHoly", "PriestShadow" },
    ROGUE = { "RogueAssassination", "RogueCombat", "RogueSubtlety" },
    SHAMAN = { "ShamanElementalCombat", "ShamanEnhancement", "ShamanRestoration" },
    WARLOCK = { "WarlockCurses", "WarlockSummoning", "WarlockDestruction" },
    WARRIOR = { "WarriorArms", "WarriorFury", "WarriorProtection" },
}
local TREE_EVENTS = { "TRAIT_CONFIG_UPDATED", "TRAIT_TREE_CURRENCY_INFO_UPDATED", "TRAIT_NODE_CHANGED", "PLAYER_TALENT_UPDATE",
    "ACTIVE_COMBAT_CONFIG_CHANGED", "PLAYER_LEVEL_UP", "ACTIVE_TALENT_GROUP_CHANGED" }

----------------------------------------------------------------- the view

local function Background(tab)
    local _, class = UnitClass(inspectUnit or "player")
    return BACKGROUNDS[class] and BACKGROUNDS[class][tab.index]
end

local function Refresh()
    if not frame or not active then return end
    -- The spec tabs (Skills/TalentSpecs.lua): on the player's own talents, out of the game's window.
    local tabsOn = not inspectUnit and not Hosted()
    local tree = TL.ReadTree(inspectUnit, TL.OtherSpec(tabsOn))
    local title = TL.SpecTitle(tabsOn) or TALENTS or "Talents"
    if tree and tree.inspect then title = UnitName(inspectUnit) or title end
    ns.DrawTalentTab(frame, tree, { background = Background, title = title,
        points = tree and not tree.inspect and ((TALENT_POINTS or "Talent Points") .. ": |cffffffff" .. tree.points .. "|r") or "" })
    TL.DrawSpecs(frame, tabsOn)
end

-- Next-frame refresh after a tree change.
local function RefreshIfShown()
    if frame:IsShown() then Refresh() end
end

local function Learn(tree)
    if C_ClassTalents and C_ClassTalents.CommitConfig then
        -- nil like the client's window with no loadout picked: commits the talents in
        -- use. Given the active config, the client refused and then applied anyway.
        local ok, done = pcall(C_ClassTalents.CommitConfig, nil)
        ns.Persist("talents: commit called=" .. tostring(ok) .. " result=" .. tostring(done))
        if ok and done == false and UIErrorsFrame and TALENT_FRAME_CONFIG_OPERATION_TOO_FAST then
            UIErrorsFrame:AddMessage(TALENT_FRAME_CONFIG_OPERATION_TOO_FAST, 1, 0.1, 0.1)
        end
    elseif C_Traits.CommitConfig then
        pcall(C_Traits.CommitConfig, tree.configID)
    end
end

local function Build()
    if frame then return frame end
    frame = ns.TalentWindow("ClassicUIForeverTalents", { hosted = Hosted(), refresh = Refresh, learn = Learn })
    frame.title:SetText(TALENTS or "Talents")
    ns.TalentTrees(frame)
    TL.BuildSpecs(frame, Refresh)

    frame:SetScript("OnShow", function()
        -- Hidden and shown in one go (inspect to own) with a talent tooltip up: keep listening.
        ns.TalentWindowShown(frame, true)
        TL.ShowActiveSpec()
        if SetPortraitTexture then SetPortraitTexture(frame.portrait, inspectUnit or "player") end
        -- Hosted, the game's window sounds its own.
        if not Hosted() then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN) end
        Refresh()
    end)
    frame:SetScript("OnHide", function()
        inspectUnit, inspectAlone = nil, nil
        frame:SetAttribute("inspecting", 0)
        if inspectWatch then inspectWatch:Hide() end
        ns.TalentWindowShown(frame, false)
        if not Hosted() then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE) end
    end)
    -- Inspect talents sit beside the inspect window and close with it: the client
    -- drops the data then.
    frame.fcuiKeep = function()
        return inspectUnit and not inspectAlone and _G["InspectFrame"] or nil
    end
    inspectWatch = ns.NewFrame("Frame", nil, frame)
    inspectWatch:Hide()
    ns.Sched.OnFrame(inspectWatch, { name = "talents.inspect", every = 0.2, fn = function()
        if not inspectUnit or inspectAlone then return end
        local inspect = _G["InspectFrame"]
        if not (inspect and inspect:IsShown()) then frame:Hide() end
    end })
    if not Hosted() then
        -- After the window's own SetScripts, which wipe earlier hooks (it then opened
        -- over vendors, mail and the spellbook, and lost Escape).
        -- Era's talent window's pushable (6): it stands beside the spellbook, quest log and social window.
        ns.RegisterClassicWindow(frame, 6)
        -- Escape shuts the window before the client drops the target.
        ns.CloseOnEscape(frame)
        -- The game's button locks itself down on a press and only its own click lifts it.
        for _, name in ipairs({ "TalentMicroButton", "PlayerSpellsMicroButton" }) do
            if ns.MicroButtonFollows then ns.MicroButtonFollows(_G[name], function() return frame:IsShown() end, frame) end
        end
    end

    -- A change to the tree is a burst of events: one refresh, next frame.
    ns.EventFrame(TREE_EVENTS, function(_, event)
        if event == "ACTIVE_TALENT_GROUP_CHANGED" then TL.ShowActiveSpec() end
        if not frame:IsShown() then return end
        ns.Sched.NextFrame("talents.refresh", RefreshIfShown)
    end)
    -- The inspect watcher's handle on the window, now that it exists.
    TakeMenuInspect()
    -- The legend under the drawn window (the art ends 45 above the frame's foot: UI/WindowList.lua cut).
    ns.PadNav(frame, { foot = 45 })
    return frame
end

------------------------------------------------------------- the way in

local function Toggle()
    Build()
    if frame:IsShown() and inspectUnit then
        -- Up on someone else's talents: the key turns it to the player's.
        inspectUnit = nil
        inspectWatch:Hide()
        frame:Hide()
        frame:Show()
    elseif frame:IsShown() then
        frame:Hide()
    else
        frame:Show()
    end
end

-- Public API (Core/API.lua): the player's talents shown, on tree tab if given.
function ns.ShowTalents(tab)
    if not active or Hosted() then return false end
    Build()
    if inspectUnit then
        inspectUnit = nil
        if inspectWatch then inspectWatch:Hide() end
        frame:Hide()
    end
    if not frame:IsShown() then frame:Show() end
    local button = type(tab) == "number" and frame.tabs[tab]
    if button and button:IsShown() then button:Click() end
    return frame:IsShown()
end

-- Public API: the player's talents shown on the tree tab holding a talent's spell; false when no tab holds it.
function ns.ShowTalentSpell(spellID)
    local tree = TL.ReadTree and TL.ReadTree()
    for i, tab in ipairs(tree and tree.tabs or ns.EMPTY) do
        for _, talent in ipairs(tab.nodes) do
            if talent.spellID == spellID then return ns.ShowTalents(i) end
        end
    end
    return false
end

-- The inspect window's Talents button, which opened the client's window.
local function ShowInspect(unit)
    if not unit then return end
    Build()
    if frame:IsShown() then frame:Hide() end
    inspectUnit = unit
    inspectWatch:Show()
    frame.tabIndex = 1
    frame:Show()
end

local inspectClick
local function TakeInspectButton(on)
    local doll = _G["InspectPaperDollFrame"]
    local button = doll and doll.InspectTalents
    if not button then return end
    if on then
        if inspectClick == nil then inspectClick = button:GetScript("OnClick") or false end
        button:SetScript("OnClick", function()
            if C_Traits and C_Traits.HasValidInspectData and not C_Traits.HasValidInspectData() then return end
            local inspect = _G["InspectFrame"]
            ShowInspect(inspect and inspect.unit or "target")
        end)
    elseif inspectClick then
        button:SetScript("OnClick", inspectClick)
        inspectClick = nil
    end
end
-- The inspect window is a piece the client loads when first wanted.
ns.EventFrame("ADDON_LOADED", function(_, _, name)
    if name == "Blizzard_InspectUI" and active then TakeInspectButton(true) end
    if name == "Blizzard_PlayerSpells" then TakeMenuInspect() end
end)

-- The unit menu's Inspect Talents opens the game's spells window on the unit (no inspect window on this client has a
-- Talents button). Its unit is set before it shows: ours shows the unit then, and a secure watcher under the game's
-- window hides it as it shows, in a fight too (our hide would be refused there), while ours says it is inspecting.
local WATCH = [[
    local ours = self:GetFrameRef("ours")
    if ours and ours:IsShown() and ours:GetAttribute("inspecting") == 1 then self:GetParent():Hide() end
]]
local watcher, watcherHasRef, menuHooked
function TakeMenuInspect()
    local spells = _G.PlayerSpellsFrame
    if not (active and spells and spells.SetInspectUnit) or Hosted() then return end
    if not watcher then
        watcher = ns.NewFrame("Frame", nil, spells, "SecureHandlerShowHideTemplate")
        watcher:SetAttribute("_onshow", WATCH)
    end
    -- The window's handle, given out of a fight (the watcher is protected); a fight's first inspect waits for it.
    if frame and not watcherHasRef then
        if InCombatLockdown() then
            ns.WhenCalm("talents.inspectWatch", TakeMenuInspect)
        else
            watcher:SetFrameRef("ours", frame)
            watcherHasRef = true
        end
    end
    if menuHooked then return end
    menuHooked = true
    ns.HookMethod(spells, "SetInspectUnit", function(_, unit)
        if not unit or not active or Hosted() then return end
        ShowInspect(unit)
        frame:SetAttribute("inspecting", 1)
        inspectAlone = true
    end)
end

-- The unit menu's Inspect Talents opens ours alone: the game's window it opened showed beside ours in a fight, its show
-- run tainted from the game's event registry (an action failed, our watcher's handle refused). Asked here, shown when
-- the inspect is ready.
local asked = {}
local readyFrame
local function OnInspectReady(_, _, guid)
    if not (asked.unit and (ns.IsSecret(guid) or guid == asked.guid)) then return end
    readyFrame:UnregisterEvent("INSPECT_READY")
    local unit = asked.unit
    asked.unit, asked.guid = nil, nil
    if not active then return end
    ShowInspect(unit)
    frame:SetAttribute("inspecting", 1)
    inspectAlone = true
end
local function AskInspect(unit)
    asked.unit, asked.guid = unit, UnitGUID(unit)
    readyFrame = readyFrame or ns.EventFrame({}, OnInspectReady)
    readyFrame:RegisterEvent("INSPECT_READY")
    NotifyInspect(unit)
end
-- The entry by its words, in a submenu too (Interact).
local function InspectEntry(description)
    for _, entry in description:EnumerateElementDescriptions() do
        if MenuUtil.GetElementText(entry) == INSPECT_TALENTS then return entry end
        local inner = InspectEntry(entry)
        if inner then return inner end
    end
end
local function TakeTalentsEntry(_, root, context)
    local unit = context and context.unit
    if not (active and unit) or Hosted() then return end
    local entry = InspectEntry(root)
    if entry then entry:SetResponder(function() AskInspect(unit) end) end
end
if Menu and Menu.ModifyMenu and MenuUtil and MenuUtil.GetElementText then
    for _, which in ipairs({ "PARTY", "PLAYER", "RAID_PLAYER", "RAID", "TARGET", "FOCUS", "FRIEND", "GUILD", "CHAT_ROSTER",
        "COMMUNITIES_WOW_MEMBER", "COMMUNITIES_GUILD_MEMBER" }) do
        Menu.ModifyMenu("MENU_UNIT_" .. which, TakeTalentsEntry)
    end
end

-- Talents micro button and key open this window while on. Both client buttons:
-- this client shows TalentMicroButton; taking only PlayerSpellsMicroButton
-- (never shown) left the visible one opening the client's window.
local TakeButton = ns.WindowMicro({ "TalentMicroButton", "PlayerSpellsMicroButton" }, function()
    if InCombatLockdown() then ns.Sched.NextFrame("talents.open", Toggle) else Toggle() end
end)
local key = ns.WindowKey("ClassicUIForeverTalentsBind", "TOGGLETALENTS", Toggle, "talents")

-- While the game's spell window leaves ours no room, the key and the micro button close it first in the player's name
-- (UI/WindowCloser.lua): the key's own secure click, and a pad over the button that presses the key.
local function CloserMacro()
    if active and not Hosted() and ns.GameSpellsCloser(frame) then return "/click " .. key.name end
end
ns.OnGameSpellsRoom(function() key:PressFirst(active and not Hosted() and ns.GameSpellsCloser(frame) or nil) end)

local function Apply()
    active = true
    TakeButton(true)
    TakeInspectButton(true)
    TakeMenuInspect()
    key:Set(true)
    if ns.MapPad and _G.TalentMicroButton then ns.MapPad(_G.TalentMicroButton, nil, nil, CloserMacro, function() return active end) end
end

local function Restore()
    active = false
    TakeButton(false)
    TakeInspectButton(false)
    key:Set(false)
    if frame then frame:Hide() end
end

-- Our window reads Forever's tree; retail keeps the game's spells window, dressed by the panels pass under this row.
if ns.OnForever() then
    ns.RegisterModule("talents", { apply = Apply, restore = Restore })
else
    local apply, restore = ns.panels.RowPass(function() return _G.PlayerSpellsFrame end)
    ns.RegisterModule("talents", { apply = apply, restore = restore })
end

function ns.TalentsActive() return active end
