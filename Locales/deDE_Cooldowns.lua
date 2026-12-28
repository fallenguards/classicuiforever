local _, ns = ...
if ns.LOCALE ~= "deDE" then return end
local L = ns.L

-- The cooldown manager's 1.x look (Modules/ClassicUIForever_UnitFrames/CooldownManager.lua): its option and its
-- reload note; beside Locales/deDE.lua.
L["OPT_cooldownManager"] = "Abklingzeitmanager"
L["OPT_cooldownManager_TIP"] = "Der Abklingzeitmanager des Spiels im alten Stil: quadratische Symbole im Rahmen der Aktionsschaltflächen, verfolgte Leisten im Zauberleistenstil."
L["CORE_THE_COOLDOWN_MANAGER_KEEPS"] = "Der Abklingzeitmanager behält Teile des alten Stils, bis die Oberfläche neu lädt."
