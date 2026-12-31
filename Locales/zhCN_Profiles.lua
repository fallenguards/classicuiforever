local _, ns = ...
if ns.LOCALE ~= "zhCN" then return end
local L = ns.L

-- Simplified Chinese. Keys and placeholders match Locales/enUS_Profiles.lua.

L["OPTWIN_EXPORT"] = "导出"
L["OPTWIN_EXPORT_TIP"] = "将当前配置方案显示为可复制的文本，方便分享给好友或其他账号。"
L["OPTWIN_IMPORT"] = "导入"
L["OPTWIN_IMPORT_TIP"] = "从导出的文本创建配置方案，并将当前角色切换到新方案。"
L["OPTWIN_EXPORT_TITLE"] = "导出配置方案"
L["OPTWIN_EXPORT_HOW"] = "全选后按 Ctrl+C 复制，再粘贴到要保存的位置。任何账号都可以导入这段文本。"
L["OPTWIN_IMPORT_TITLE"] = "导入配置方案"
L["OPTWIN_IMPORT_HOW"] = "按 Ctrl+V 粘贴配置方案文本，再点击「导入」。系统将创建新方案，当前角色会自动使用该方案。"
L["CORE_NOT_A_PROFILE"] = "这不是 ClassicUI Forever 的配置方案。"
L["CORE_IMPORTED"] = "已导入"
