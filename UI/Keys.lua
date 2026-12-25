local _, ns = ...
local L = ns.L

-- Our rows in the game's key menu (Bindings.xml), under our own heading. No row has a key until the player sets one.

BINDING_HEADER_CLASSICUIFOREVER = "ClassicUI Forever"
BINDING_NAME_CLASSICUIFOREVER_TOGGLESKILLS = L["KEY_SKILLS"]

local keys = {}

-- Era's Skills key: the character sheet up on its Skills page, shut by the same key while that page stands. A client
-- with no Skills page has nothing to open. A sheet the game protects is left as it is in a fight, said in red.
function keys.skills()
    local sheet, page = CharacterFrame, SkillsFrame
    if not (sheet and page and sheet.ShowSubFrame) or page.hidden then return end
    local up = sheet:IsShown()
    if up and page:IsShown() then
        if not ns.HidePanel(sheet) then ns.SayNotInCombat() end
        return
    end
    if InCombatLockdown() and sheet.IsProtected and sheet:IsProtected() then return ns.SayNotInCombat() end
    sheet:ShowSubFrame("SkillsFrame")
    if up then
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
    elseif not ns.ShowPanel(sheet) then
        return ns.SayNotInCombat()
    end
    if sheet.RefreshDisplay then sheet:RefreshDisplay() end
end

function ForeverClassicUI_Key(name)
    local press = keys[name]
    if press then press() end
end
