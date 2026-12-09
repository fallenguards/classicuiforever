-- Offline test under Lua 5.4 for the professions window's portrait under a list's page (Modules/ClassicUIForever_Windows/
-- ProfessionsWindow.lua ProfessionPortrait, UI/Portraits.lua). The author's snips 2026-12-08: What's Training's page and
-- AllTheThings' page each put an uncropped icon over the portrait, its own square frame showing inside the ring ("do we
-- need a skill to teach you how to make window top left icons? ... you literally have a border showing ... within the
-- circle border"). Now the window's one portrait wears the list's icon, and the portrait watch crops it as every icon;
-- another addon's logo, kept outside an Icons folder, is named an icon so it is cropped too.
-- Run from the addon root: lua tools/tests/list_portrait_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL " .. what)
    end
end

local function Read(path)
    local handle = assert(io.open(ROOT .. "/" .. path, "r"))
    local text = handle:read("a"):gsub("\r\n", "\n")
    handle:close()
    return text
end

------------------------------------------------------------------ the portrait: the list's icon while its page is up

local source = Read("Modules/ClassicUIForever_Windows/ProfessionsWindow.lua")
local first = assert(source:find("local BOOK_ICON", 1, true), "ProfessionPortrait's icon is in ProfessionsWindow.lua")
local last = assert(source:find("\nend\n", source:find("function ns.ProfessionPortrait(book)", first, true), true))
local chunk = source:sub(first, last + 4)

local portrait = { file = nil, fileID = nil }
function portrait:SetTexture(file) self.file, self.fileID = file, file end
function portrait:GetTextureFileID() return self.fileID end
local listIcon
local T = { ListPortrait = function() return listIcon end }
local ns = {}
local env = setmetatable({
    ns = ns, T = T, active = true,
    Page = function() return { IsVisible = function() return false end } end,
    ProfessionsFrame = { PortraitContainer = { portrait = portrait } },
    C_TradeSkillUI = {
        GetBaseProfessionInfo = function() return { professionID = 197 } end,
        GetTradeSkillTexture = function() return "Interface\\Icons\\Trade_Tailoring" end,
    },
}, { __index = _G })
assert(load(chunk, "@ProfessionsWindow.lua", "t", env))()

ns.ProfessionPortrait(false)
Check(portrait.file == "Interface\\Icons\\Trade_Tailoring", "a profession's page: its own icon (" .. tostring(portrait.file) .. ")")
listIcon = "Interface\\Icons\\INV_Misc_QuestionMark"
ns.ProfessionPortrait(false)
Check(portrait.file == listIcon, "What's Training's page up: the window's own portrait wears its question mark")
ns.ProfessionPortrait(true)
Check(portrait.file == listIcon, "on the book's face too")
listIcon = "logo_32x32"
ns.ProfessionPortrait()
Check(portrait.file == "logo_32x32", "AllTheThings' page up: its logo")
listIcon = nil
ns.ProfessionPortrait(false)
Check(portrait.file == "Interface\\Icons\\Trade_Tailoring", "the page put away: the profession's icon again")

------------------------------------------------------------------ the crop: icons, and a logo named one

local P = setmetatable({
    IsSecret = function() return false end,
    AnySecret = function() return false end,
    TexPath = function(key) return key end,
    Sched = setmetatable({ NextFrame = function() end, Job = function() return { Wake = function() end } end },
        { __index = function() return function() end end }),
}, { __index = function() return function() end end })
assert(loadfile(ROOT .. "/UI/Portraits.lua"))("ClassicUIForever", P)

local function Tex(file, path)
    local tex = { file = file, path = path, coords = { 0, 0, 0, 1, 1, 0, 1, 1 } }
    function tex:GetTexture() return self.file end
    function tex:GetTextureFilePath() return self.path end
    function tex:GetTexCoord() return table.unpack(self.coords) end
    function tex:SetTexCoord(l, r, t, b) self.coords = { l, t, l, b, r, t, r, b } end
    function tex:GetParent() return nil end
    return tex
end
local function Cropped(tex) return math.abs(tex.coords[1] - 0.1) < 0.001 and math.abs(tex.coords[7] - 0.9) < 0.001 end

local icon = Tex("Interface\\Icons\\INV_Misc_QuestionMark", "Interface/ICONS/INV_Misc_QuestionMark")
P.WatchPortrait(icon)
Check(Cropped(icon), "an icon in the portrait is cropped (its own frame off the ring)")

local logo = Tex(-13079, "Interface/AddOns/AllTheThings/assets/logo_32x32")
P.WatchPortrait(logo)
Check(not Cropped(logo), "another addon's art outside an Icons folder is left whole by default")
P.PortraitAsIcon(-13079, "Interface\\AddOns\\AllTheThings\\assets\\logo_32x32")
local named = Tex(-13079, "Interface/AddOns/AllTheThings/assets/logo_32x32")
P.WatchPortrait(named)
Check(Cropped(named), "named an icon (AllTheThings' logo), it is cropped as one")
local byPath = Tex("Interface\\AddOns\\AllTheThings\\assets\\logo_32x32", "interface/addons/allthethings/assets/logo_32x32")
P.WatchPortrait(byPath)
Check(Cropped(byPath), "by its path too, whatever its case and slashes")

------------------------------------------------------------------ the wiring

local foot = Read("Modules/ClassicUIForever_Windows/ProfessionsFootTabs.lua")
Check(foot:find("function T.ListPortrait()", 1, true) ~= nil and foot:find("ns.TrainingTabIcon(true)", 1, true) ~= nil,
    "the list's icon: What's Training's tab icon, or AllTheThings' logo")
Check(Read("Modules/ClassicUIForever_Windows/ProfessionsTraining.lua"):find("Hide(_G.WhatsTrainingCraftingPortrait)", 1, true) ~= nil,
    "What's Training's own portrait frame goes while our look is on")
Check(Read("Modules/ClassicUIForever_Windows/ProfessionsAtt.lua"):find("ns.PortraitAsIcon(file", 1, true) ~= nil,
    "AllTheThings' logo is named an icon for the crop")

if failed > 0 then
    print(string.format("list portrait: %d failed", failed))
    os.exit(1)
end
print("list portrait: ok")
