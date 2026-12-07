-- Offline test under Lua 5.4 for the backpack's picture on the band (Modules/ClassicUIForever_ActionBars/BarSkins.lua).
-- Forever's client shows the backpack button's icon itself; retail draws the backpack as the button's own art and leaves
-- the icon hidden, so Era's picture set on it was never seen. Ours shows it, and hides it again as the bar is given back.
-- Run from the addon root: lua tools/tests/retail_backpack_icon_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 212

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end

------------------------------------------------------------------ the stub client and addon

local function Nothing() end
local VERBS = { "^Set", "^Get", "^Is", "^Clear", "^Hide", "^Show", "^Hook", "^Register", "^Enable", "^Unregister" }
-- Any widget call not written out answers nothing; a plain field stays nil.
local function Widget(fields)
    return setmetatable(fields, { __index = function(_, key)
        for _, verb in ipairs(VERBS) do
            if key:find(verb) then return Nothing end
        end
    end })
end

-- A texture that knows whether it is shown and what was last set on it.
local function Texture(shown)
    local tex = Widget({ shown = shown })
    function tex:IsShown() return self.shown end
    function tex:Show() self.shown = true end
    function tex:Hide() self.shown = false end
    return tex
end

function hooksecurefunc(host, name, hook)
    if type(host) == "string" then return end
    local old = host[name]
    host[name] = function(...)
        old(...)
        hook(...)
    end
end
function CreateFrame() return Widget({}) end
GameMenuFrame, SettingsPanel = Widget({}), Widget({})

local set = {}
local ns = setmetatable({
    KEYS = { STATES = { "Normal", "Pushed", "Disabled", "Highlight" } },
    StateTexture = function(button, which) return rawget(button, which) end,
    SetTex = function(tex, key) set[tex] = key end,
    ThemeLook = function() return "classic" end,
    OnForever = function() return false end,
    Sched = {
        OnFrame = function() return { Sleep = Nothing, Wake = Nothing } end,
        Attach = function() return {}, false end,
        NextFrame = Nothing, OnVisible = Nothing, AfterShow = Nothing,
    },
}, { __index = function() return Nothing end })
assert(loadfile(ROOT .. "/Modules/ClassicUIForever_ActionBars/BarSkins.lua"))("ClassicUIForever", ns)

-- The game's backpack button: its own update leaves the icon as it finds it.
local function Backpack(iconShown)
    local button = Widget({ icon = Texture(iconShown), Normal = Texture(true), Pushed = Texture(true), Highlight = Texture(true),
        updates = 0 })
    function button:UpdateTextures() self.updates = self.updates + 1 end
    return button
end

------------------------------------------------------------------ retail: the icon is hidden

local retail = Backpack(false)
ns.SkinBagButton(retail, 37, true)
Check(set[retail.icon] == "backpackIcon", "Era's backpack picture is set on the icon")
Check(retail.icon.shown == true, "retail: the hidden icon is shown, so the picture is seen")
retail:UpdateTextures()
Check(retail.icon.shown == true, "it stays shown through the game's own update")
ns.UnskinBagButton(retail)
Check(retail.icon.shown == false, "given back: the icon we showed is hidden again")
ns.SkinBagButton(retail, 37, true)
Check(retail.icon.shown == true, "dressed again: shown again")

------------------------------------------------------------------ Forever: the game shows it

local forever = Backpack(true)
ns.SkinBagButton(forever, 37, true)
Check(forever.icon.shown == true and set[forever.icon] == "backpackIcon", "Forever: the picture on the icon the game shows")
ns.UnskinBagButton(forever)
Check(forever.icon.shown == true, "given back: an icon the game showed is left shown")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("retail_backpack_icon_test: all checks passed")
