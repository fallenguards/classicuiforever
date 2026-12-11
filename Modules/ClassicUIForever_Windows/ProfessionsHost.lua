local _, ns = ...
local L = ns.L

-- SkillUp Forever (another author's addon) builds on the game's own Professions window: with our Professions book or
-- Profession windows in its place its frame showed behind ours and broke (#322). Without our skin for it both of ours
-- are held off (settings kept); with it, its window wears our look in place of our Profession windows, the book ours.
local HOST, SKIN = "SkillUpForever", "ClassicUIForever_SkillUpForever"
-- Our skin by the name a player finds it under: the reason and the login line name it.
local PROJECT = "ClassicUI Forever: SkillUp Forever Classic Skin"
local KEYS = { "professionsBook", "tradeSkill" }
local SAY_AFTER = 10   -- after the login chat, as the finder skins' line
local RED = "|cffff4040"   -- the login lines about another author's addon

-- Loaded, or on for this character and there to load (the AddOns list's own word).
local function Runs(addon)
    local A = C_AddOns
    if not A then return false end
    if A.IsAddOnLoaded and A.IsAddOnLoaded(addon) == true then return true end
    local me = UnitGUID and UnitGUID("player")
    if not (me and A.GetAddOnInfo and A.GetAddOnEnableState) then return false end
    local known, _, _, _, _, reason = pcall(A.GetAddOnInfo, addon)
    if not known or reason == "MISSING" then return false end
    local ok, state = pcall(A.GetAddOnEnableState, addon, me)
    return ok and type(state) == "number" and state > 0
end

-- Settled once the character is known: the AddOns list can be ticked mid-session, what loads cannot change.
local settled, hostOn, skinOn = false, false, false
local function State()
    if not settled then
        hostOn, skinOn = Runs(HOST), Runs(SKIN)
        settled = UnitGUID ~= nil and UnitGUID("player") ~= nil
    end
    return hostOn, skinOn
end
-- Held with nothing of ours in its place.
function ns.SkillUpHolds()
    local host, skin = State()
    return host and not skin
end

local function Reason(key)
    return function()
        local host, skin = State()
        if not host then return nil end
        if not skin then return L["HOST_SKILLUP_HELD"]:format(PROJECT) end
        if key == "tradeSkill" then return PROJECT, true end
    end
end
for _, key in ipairs(KEYS) do ns.HoldOffWhile(key, Reason(key)) end

ns.EventFrame("PLAYER_LOGIN", function(self)
    self:UnregisterAllEvents()
    C_Timer.After(SAY_AFTER, function()
        if ns.db and ns.db.addonMessages ~= false and ns.SkillUpHolds() then
            ns.Print(RED .. L["HOST_SKILLUP_SAID"]:format(PROJECT) .. "|r")
        end
    end)
end)
