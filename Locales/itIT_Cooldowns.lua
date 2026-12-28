local _, ns = ...
if ns.LOCALE ~= "itIT" then return end
local L = ns.L

-- The cooldown manager's 1.x look (Modules/ClassicUIForever_UnitFrames/CooldownManager.lua): its option and its
-- reload note; beside Locales/itIT.lua.
L["OPT_cooldownManager"] = "Gestore dei tempi di recupero"
L["OPT_cooldownManager_TIP"] = "Il gestore dei tempi di recupero del gioco nel vecchio stile: icone quadrate nel bordo dei pulsanti d'azione, barre tracciate nello stile della barra di lancio."
L["CORE_THE_COOLDOWN_MANAGER_KEEPS"] = "Il gestore dei tempi di recupero mantiene parte del vecchio stile fino al ricaricamento dell'interfaccia."
