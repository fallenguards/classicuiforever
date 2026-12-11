local _, ns = ...
local L = ns.L

-- SkillUp Forever (another author's addon) builds on the game's own Professions window. With our Professions book or
-- our Profession windows in that window's place its wide frame showed behind ours and broke after some use (#322).
-- While it runs without our classic skin for it, both of ours are held off: the saved settings stay the player's.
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
local settled, held = false, false
function ns.SkillUpHolds()
    if settled then return held end
    local now = Runs(HOST) and not Runs(SKIN)
    if UnitGUID and UnitGUID("player") then settled, held = true, now end
    return now
end

local function Reason()
    if ns.SkillUpHolds() then return L["HOST_SKILLUP_HELD"]:format(PROJECT) end
end
for _, key in ipairs(KEYS) do ns.HoldOffWhile(key, Reason) end

ns.EventFrame("PLAYER_LOGIN", function(self)
    self:UnregisterAllEvents()
    C_Timer.After(SAY_AFTER, function()
        if ns.db and ns.db.addonMessages ~= false and ns.SkillUpHolds() then
            ns.Print(RED .. L["HOST_SKILLUP_SAID"]:format(PROJECT) .. "|r")
        end
    end)
end)
