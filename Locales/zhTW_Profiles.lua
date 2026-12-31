local _, ns = ...
if ns.LOCALE ~= "zhTW" then return end
local L = ns.L

-- Traditional Chinese. Keys and placeholders match Locales/enUS_Profiles.lua.

L["OPTWIN_EXPORT"] = "匯出"
L["OPTWIN_EXPORT_TIP"] = "將目前使用的設定檔轉為可複製的文字，方便分享給其他帳號或好友。"
L["OPTWIN_IMPORT"] = "匯入"
L["OPTWIN_IMPORT_TIP"] = "從匯出的文字建立設定檔，並將目前角色切換到新設定檔。"
L["OPTWIN_EXPORT_TITLE"] = "匯出設定檔"
L["OPTWIN_EXPORT_HOW"] = "全選後按 Ctrl+C 複製，再貼到要儲存的位置。任何帳號都能匯入這段文字。"
L["OPTWIN_IMPORT_TITLE"] = "匯入設定檔"
L["OPTWIN_IMPORT_HOW"] = "按 Ctrl+V 貼上設定檔文字，再按「匯入」。系統會建立新的設定檔，目前的角色將改用這份設定檔。"
L["CORE_NOT_A_PROFILE"] = "這不是 ClassicUI Forever 的設定檔。"
L["CORE_IMPORTED"] = "已匯入"
