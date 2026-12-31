local _, ns = ...
if ns.LOCALE ~= "zhCN" then return end
local L = ns.L

-- Simplified Chinese. Keys and placeholders match Locales/enUS_Legacy.lua.

L["CHAT_LEGACY"] = "  /fcui legacy - 打开经典传承窗口"
L["CHAT_LEGACY_NOT_HERE"] = "经典传承窗口需要游戏的传承系统，此客户端不支持该系统。"
L["CHAT_LEGACY_NO_GAMEPAD"] = "启用手柄界面时无法使用经典传承窗口。"
L["LEGACY_TITLE"] = "传承"
L["LEGACY_PROFESSIONS"] = "专业技能"
L["LEGACY_ADVENTURE"] = "冒险"
L["LEGACY_RESOURCEFULNESS"] = "足智多谋"
L["LEGACY_POINTS"] = "传承点数：%s"
L["LEGACY_LOCKED"] = "完成一项传承挑战，获得首个传承点数并解锁传承树。"
L["LEGACY_TREE_TAB"] = "传承树"
L["LEGACY_CHALLENGES"] = "挑战"
L["LEGACY_SHOW_COMPLETED"] = "已完成"
L["LEGACY_SHOW_INCOMPLETE"] = "未完成"
L["LEGACY_EARNED"] = "已获得传承点数：%s / %s"
L["LEGACY_COMPLETED_ON"] = "完成于 %s"
L["LEGACY_NO_CHALLENGES"] = "没有符合筛选条件的挑战。"
L["LEGACY_REWARD_TRACK"] = "奖励路线"
L["LEGACY_MILESTONE"] = "%s 点传承点数"
L["LEGACY_NEXT_REWARD"] = "达到 %s 点传承点数后可获得下一份奖励"
L["LEGACY_ALL_EARNED"] = "已获得全部奖励"
L["LEGACY_TRACK_LOCKED"] = "账号获得首个传承点数后即可查看传承奖励。"
L["OPT_legacyWindow"] = "传承窗口"
L["OPT_legacyWindow_TIP"] = "传承树、挑战和奖励路线使用旧版天赋窗口样式。可通过传承按钮、小地图图标或快捷键打开。"
L["OPT_legacyThreePane"] = "并排显示三棵传承树"
L["OPT_legacyThreePane_TIP"] = "在传承窗口的传承树页面上同时显示三棵树，每棵都采用 1.x 天赋窗口的单树布局。关闭后每个标签页只显示一棵。"
L["UI_LEGACY"] = "传承"
L["CORE_LEGACY_BUTTON_OPENS_THE"] = "重载界面后，传承按钮将重新打开游戏原生的传承窗口。"
L["CHAT_LEGACY_OFF"] = "经典传承窗口已关闭。输入 /fcui，在「角色和法术」下启用。"
