local _, ns = ...
if ns.LOCALE ~= "frFR" then return end
local L = ns.L

-- The cooldown manager's 1.x look (Modules/ClassicUIForever_UnitFrames/CooldownManager.lua): its option and its
-- reload note; beside Locales/frFR.lua.
L["OPT_cooldownManager"] = "Gestionnaire de temps de recharge"
L["OPT_cooldownManager_TIP"] = "Le gestionnaire de temps de recharge du jeu dans l'ancien style : icônes carrées dans la bordure des boutons d'action, barres suivies dans le style de la barre d'incantation."
L["CORE_THE_COOLDOWN_MANAGER_KEEPS"] = "Le gestionnaire de temps de recharge garde une partie de l'ancien style jusqu'au rechargement de l'interface."
