local _, ns = ...
if ns.LOCALE ~= "zhTW" then return end
local L = ns.L

-- Traditional Chinese. Keys and placeholders match Locales/enUS_Legacy.lua.

L["CHAT_LEGACY"] = "  /fcui legacy - 開啟經典傳承視窗"
L["CHAT_LEGACY_NOT_HERE"] = "經典傳承視窗需要遊戲的傳承系統，此用戶端不支援該系統。"
L["CHAT_LEGACY_NO_GAMEPAD"] = "啟用控制器介面時無法使用經典傳承視窗。"
L["LEGACY_TITLE"] = "傳承"
L["LEGACY_PROFESSIONS"] = "專業技能"
L["LEGACY_ADVENTURE"] = "冒險"
L["LEGACY_RESOURCEFULNESS"] = "足智多謀"
L["LEGACY_POINTS"] = "傳承點數：%s"
L["LEGACY_LOCKED"] = "完成一項傳承挑戰，獲得首個傳承點數並解鎖傳承樹。"
L["LEGACY_TREE_TAB"] = "傳承樹"
L["LEGACY_CHALLENGES"] = "挑戰"
L["LEGACY_SHOW_COMPLETED"] = "已完成"
L["LEGACY_SHOW_INCOMPLETE"] = "未完成"
L["LEGACY_EARNED"] = "已獲得傳承點數：%s / %s"
L["LEGACY_COMPLETED_ON"] = "完成於 %s"
L["LEGACY_NO_CHALLENGES"] = "沒有符合篩選條件的挑戰。"
L["LEGACY_REWARD_TRACK"] = "獎勵路線"
L["LEGACY_MILESTONE"] = "%s 點傳承點數"
L["LEGACY_NEXT_REWARD"] = "達到 %s 點傳承點數後可獲得下一份獎勵"
L["LEGACY_ALL_EARNED"] = "已獲得全部獎勵"
L["LEGACY_TRACK_LOCKED"] = "帳號獲得首個傳承點數後即可查看傳承獎勵。"
L["OPT_legacyWindow"] = "傳承視窗"
L["OPT_legacyWindow_TIP"] = "傳承樹、挑戰和獎勵路線使用舊版天賦視窗樣式。可透過傳承按鈕、小地圖圖示或快速鍵開啟。"
L["OPT_legacyThreePane"] = "並排顯示三棵傳承樹"
L["OPT_legacyThreePane_TIP"] = "在傳承視窗的傳承樹頁面上同時顯示三棵樹，每棵都採用 1.x 天賦視窗的單樹版面配置。關閉後每個分頁只顯示一棵。"
L["UI_LEGACY"] = "傳承"
L["CORE_LEGACY_BUTTON_OPENS_THE"] = "重新載入介面後，傳承按鈕將重新開啟遊戲內建的傳承視窗。"
L["CHAT_LEGACY_OFF"] = "經典傳承視窗已關閉。輸入 /fcui，在「角色和法術」下啟用。"
