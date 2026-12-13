-- Offline test under Lua 5.4: Bind to Action Bar from our spellbook under the gamepad hands the bind to Fallen's Flyouts
-- when it is there (Modules/ClassicUIForever_Gamepad/PadBind.lua). His recording (2026-12-13): X Bind onto a button
-- holding an ability replaced it with no Add to Flyout offer, as our dialog placed it itself. Now FallensFlyoutsAPI.PadBind
-- places it and may answer with its offer frame; the book's pad layer yields to that frame (once per frame), and our
-- placement runs only when Fallen's Flyouts did not place it (absent, an older one, an empty slot).
-- Run from the addon root: lua tools/tests/pad_bind_flyout_test.lua (CI runs every tools/tests/*_test.lua).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212 431 432

local ROOT = (arg and arg[0] or ""):gsub("[\\/]tools[\\/]tests[\\/][^\\/]*$", "")
if ROOT == (arg and arg[0]) or ROOT == "" then ROOT = "." end

local failed = 0
local function Check(ok, what)
    print((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = failed + 1 end
end

-- Anything this test does not care about: any field is one more, any call returns one.
local AnyMT = {}
local function Any() return setmetatable({}, AnyMT) end
AnyMT.__index = function(t, k)
    if type(k) ~= "string" then return nil end
    local v = Any()
    rawset(t, k, v)
    return v
end
AnyMT.__call = function() return Any() end
AnyMT.__concat = function() return "" end

-- A frame, texture or font string: shown and scripts kept as the client keeps them; Show and Hide run OnShow, OnHide.
local M = {}
local RegionMT = { __index = function(_, k)
    local method = M[k]
    if method ~= nil then return method end
    if type(k) == "string" and k:match("^%u") then return function() end end
end }
local env
local function Region(name)
    local region = setmetatable({ _name = name, _shown = true, _scripts = {} }, RegionMT)
    if name then rawset(env, name, region) end
    return region
end
local function Fire(self, kind)
    for _, fn in ipairs(self._scripts[kind] or {}) do fn(self) end
end
function M.SetScript(self, kind, fn) self._scripts[kind] = { fn } end
function M.HookScript(self, kind, fn)
    local list = self._scripts[kind] or {}
    list[#list + 1] = fn
    self._scripts[kind] = list
end
function M.Show(self)
    local was = self._shown
    self._shown = true
    if not was then Fire(self, "OnShow") end
end
function M.Hide(self)
    local was = self._shown
    self._shown = false
    if was then Fire(self, "OnHide") end
end
function M.IsShown(self) return self._shown end
function M.IsVisible(self) return self._shown end
function M.GetName(self) return self._name end
function M.CreateTexture() return Region() end
function M.CreateFontString() return Region() end

-- The lit group's eight buttons: button i holds storage slot 40 + i.
local SLOT0 = 40
local bar = { GetActionButtonByIndex = function(_, i) return { GetID = function() return SLOT0 + i end } end }

local placedByUs = {}
local util = { AssignActionToGamepadStandardSlot = function(...) placedByUs[#placedByUs + 1] = { ... } end }
local function PickupSpellBookItem() end
local function PickupOutfit() end

local yields = {}
local dialogUpAtYield = {}
local ns = setmetatable({
    db = {},
    BACKDROP = {},
    L = setmetatable({}, { __index = function(_, key) return key end }),
    OnForever = function() return true end,
    NewFrame = function() return Region() end,
    KeyProxy = function(name) return name end,
    SayNotInCombat = function() end,
    OutfitSlot = function(slot) return slot == 99 end,
    OutfitInfo = function() return { outfit = 7, name = "Raid Look", iconID = 2 } end,
    Sched = { Attach = function() end },
    EventFrame = function() end,
    OnToggle = function() end,
}, { __index = function(_, k)
    if type(k) == "string" and k:match("^%u") then return function() return Any() end end
end })
function ns.PadNavYield(frame)
    yields[#yields + 1] = frame
    dialogUpAtYield[#dialogUpAtYield + 1] = env.ClassicUIForeverPadBind ~= nil and env.ClassicUIForeverPadBind:IsShown()
end

env = setmetatable({}, { __index = function(_, k)
    local real = _G[k]
    if real ~= nil then return real end
    return Any()
end })
rawset(env, "_G", env)
rawset(env, "CreateFrame", function(_, name) return Region(name) end)
rawset(env, "UIParent", Region())
rawset(env, "InCombatLockdown", function() return false end)
rawset(env, "IsKeyDown", function() return false end)
local PAD_KEYS = { "PADDLEFT", "PADDUP", "PADDRIGHT", "PADDDOWN", "PAD3", "PAD4", "PAD2", "PAD1" }
rawset(env, "GetBindingKey", function(binding)
    local i = tonumber(tostring(binding):match("^GAMEPADACTIONBUTTON(%d)$"))
    return i and PAD_KEYS[i] or nil
end)
rawset(env, "SetOverrideBindingClick", function() end)
rawset(env, "ClearOverrideBindings", function() end)
rawset(env, "GamepadMainActionBarFrame", { PageUnit = { GetActiveBar = function() return bar end } })
rawset(env, "GamepadActionBarBindingUtil", util)
rawset(env, "C_SpellBook", {
    GetSpellBookItemInfo = function() return { name = "Fireball", iconID = 1 } end,
    PickupSpellBookItem = PickupSpellBookItem,
})
rawset(env, "C_TransmogOutfitInfo", { PickupOutfit = PickupOutfit })

local path = "Modules/ClassicUIForever_Gamepad/PadBind.lua"
local handle = assert(io.open(ROOT .. "/" .. path, "r"))
local source = handle:read("a")
handle:close()
assert(load(source, "@" .. path, "t", env))("ClassicUIForever", ns)

-- Opens our dialog on a book entry and presses action button i (the d-pad's right, not B).
local function Bind(slot, i)
    ns.PadBindSpell({ slot = slot, bank = "spell" })
    local button = env["ClassicUIForeverPadBindSlot" .. i]
    local click = button and button._scripts.OnClick and button._scripts.OnClick[1]
    if click then click(button) end
    return click ~= nil
end
local function Dialog() return env.ClassicUIForeverPadBind end
local function Reset() placedByUs, yields, dialogUpAtYield = {}, {}, {} end

-- No Fallen's Flyouts: our placement, as before.
Reset()
Check(Bind(5, 3), "the dialog opens and its action button takes the press")
local p = placedByUs[1]
Check(#placedByUs == 1 and p[1] == SLOT0 + 3 and p[2] == PickupSpellBookItem and p[3] == 5 and p[4] == "spell",
    "no Fallen's Flyouts: we place the spell on the pressed button's slot")
Check(not Dialog():IsShown(), "no Fallen's Flyouts: the dialog shuts")

-- Fallen's Flyouts there: what it was handed, and what it answered.
local handed, answer = {}, { false }
env.FallensFlyoutsAPI = { PadBind = function(...)
    handed[#handed + 1] = { ... }
    return answer[1], answer[2]
end }

Reset()
handed, answer = {}, { false }
Bind(5, 3)
local h = handed[1]
Check(#handed == 1 and h[1] == SLOT0 + 3 and h[2] == PickupSpellBookItem and h[3] == 5 and h[4] == "spell",
    "Fallen's Flyouts is handed the slot, the spell's pickup and its book slot")
Check(#placedByUs == 1, "it did not place it (an older one, an empty slot): we place it")

Reset()
handed, answer = {}, { true }
Bind(5, 3)
Check(#placedByUs == 0, "it placed it with no offer: we place nothing")
Check(#yields == 0 and not Dialog():IsShown(), "no offer: the pad layer is not asked to yield; the dialog shuts")

-- The button held another ability: its offer frame comes back, shown.
local offer = Region("FallensFlyoutsPadAsk")
Reset()
handed, answer = {}, { true, offer }
Bind(5, 2)
Check(#placedByUs == 0, "its offer up: we place nothing over its answer")
Check(#yields == 1 and yields[1] == offer, "the pad layer yields to its offer frame")
Check(dialogUpAtYield[1] == true, "the yield is set before our dialog shuts (its hiding runs the pad layer's pass)")
Check(not Dialog():IsShown(), "our dialog shuts under the offer")

Reset()
Bind(5, 4)
Check(#yields == 0, "the same offer frame again: registered once only")

-- A transmog outfit goes to it by the outfit's own pickup.
Reset()
handed, answer = {}, { true }
Bind(99, 1)
h = handed[1]
Check(h ~= nil and h[1] == SLOT0 + 1 and h[2] == PickupOutfit and h[3] == 7, "an outfit is handed over by its own pickup")
Check(#placedByUs == 0, "and placed by Fallen's Flyouts alone")

if failed > 0 then
    print(failed .. " check(s) failed")
    os.exit(1)
end
print("pad_bind_flyout_test: ok")
