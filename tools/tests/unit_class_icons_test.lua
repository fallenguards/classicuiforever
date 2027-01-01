-- lua tools/tests/unit_class_icons_test.lua
-- luacheck: std lua54
local root = arg[0]:match("^(.*[/\\])tools[/\\]tests[/\\]") or "./"
local combat, secret, active, handlers = false, {}, {}, {}
local class = { player = "MAGE", party1 = "DRUID", target = "WARRIOR", targettarget = "PALADIN", focus = "PRIEST" }
local guid = { player = "me", party1 = "one", target = "two", targettarget = "three", focus = "four" }
local actions, allowed, distance = {}, {}, { true, true }
local function record(what, unit) actions[#actions + 1] = what .. ":" .. unit end

local function noop() end
local widget = {}
local function make(parent, width)
    return setmetatable({ parent = parent, width = width, layers = {} }, { __index = widget })
end
function widget:GetParent() return self.parent end
function widget:GetWidth() return self.width end
function widget:GetFrameLevel() return self.level or 1 end
function widget:SetFrameLevel(n) self.level = n end
function widget:EnableMouse(on) self.mouse = on end
function widget:RegisterForClicks(...) self.clicks = table.concat({ ... }, ",") end
function widget:SetSize(w, h) self.width, self.height = w, h end
function widget:GetScale() return self.scale or 1 end
function widget:SetScale(s) assert(not combat) self.scale = s end
function widget:SetPoint(_, rel, _, x, y) assert(not combat) self.rel, self.x, self.y = rel, x, y end
function widget:CreateTexture(_, layer)
    self.layers[layer] = make(self)
    return self.layers[layer]
end
function widget:CreateMaskTexture() return make(self) end
function widget:AddMaskTexture(mask) self.mask = mask end
function widget:SetTexture(file) self.file = file end
function widget:SetTexCoord(...) self.coords = { ... } end
function widget:SetShown(value) self.shown = value end
function widget:IsShown() return self.shown end
function widget:Show() self.shown = true end
function widget:IsDesaturated() return self.gray or false end
function widget:SetDesaturated(gray) self.gray = gray end
function widget:GetVertexColor() return self.red or 1, 1, 1, 1 end
function widget:SetVertexColor(red) self.red = red end
function widget:SetScript(event, fn)
    if event == "OnEvent" then self.fire = fn else self[event] = fn end
end
function widget:RegisterUnitEvent(event, a, b)
    handlers[event .. a] = self.fire
    if b then handlers[event .. b] = self.fire end
end
widget.SetColorTexture, widget.ClearAllPoints, widget.SetAllPoints = noop, noop, noop

local player, target, focus, small, member = make(), make(), make(), make(), make()
local art = make()
art.red, art.gray = 0.45, true
player.PlayerFrameContainer = { PlayerPortrait = make(player, 64), FrameTexture = art }
target.TargetFrameContainer = { Portrait = make(target, 64) }
focus.TargetFrameContainer = { Portrait = make(focus, 64) }
target.totFrame, small.Portrait = small, make(small, 35)
member.Portrait, member.unit, active[member] = make(member, 37), "party1", true
local npc = {}
local env = setmetatable({
    PlayerFrame = player, TargetFrame = target, FocusFrame = focus,
    PartyFrame = { PartyMemberFramePool = { EnumerateActive = function() return pairs(active) end } },
    issecretvalue = function(v) return v == secret end,
    InCombatLockdown = function() return combat end,
    CreateFrame = function() return make() end,
    UnitExists = function(unit) return class[unit] ~= nil end,
    UnitIsPlayer = function(unit) return class[unit] ~= npc end,
    UnitClass = function(unit) return "localized", class[unit] end,
    UnitGUID = function(unit) return guid[unit] end,
    UnitIsUnit = function(a, b) return guid[a] == guid[b] end,
    UnitIsConnected = function() return not allowed.offline end,
    UnitIsFriend = function() return not allowed.hostile end,
    UnitCanAttack = function() return allowed.hostile end,
    UnitIsDeadOrGhost = function(unit) return unit == allowed.dead end,
    HasFullControl = function() return not allowed.stunned end,
    CheckInteractDistance = function(_, n) return distance[n] end,
    CanInspect = function() return not allowed.blocked end,
    ToggleCharacter = function(tab) record("character", tab) end,
    InspectUnit = function(unit) record("inspect", unit) end,
    InitiateTrade = function(unit) record("trade", unit) end,
    CLASS_ICON_TCOORDS = { MAGE = { 0.26, 0.49, 0, 0.25 } },
}, { __index = _G })
local db, off = {}, {}
local ns = { EMPTY = {}, db = db, UF = { active = true, PORTRAIT = 64, On = function(kind) return not off[kind] end },
    TexPath = function(key) return key end, Sched = { NextFrame = function(_, fn) fn() end },
    EditMode = {}, NewFrame = function(kind, _, host)
        assert(not combat and not host.emblem)
        host.emblem = make(host)
        host.emblem.kindName, host.emblem.mouse = kind, kind == "Button"
        return host.emblem
    end }
for _, file in ipairs({ "Core/Util", "Core/Setters", "UI/Dress", "UI/Portraits", "Modules/ClassicUIForever_UnitFrames/ClassIcons" }) do
    assert(loadfile(root .. file .. ".lua", "t", env))("ClassicUIForever", ns)
end

local sync = ns.UF.SyncClassIcons
sync()
assert(not player.emblem and not next(handlers), "nothing to create with the option off")
db.unitClassIcons = true
sync()
local function check(host, diameter, x, y)
    local icon = host.emblem
    assert(icon.shown and icon.mouse and icon.kindName == "Button" and icon.layers.ARTWORK.mask, "only the emblem is a button")
    assert(icon.clicks == "LeftButtonUp,RightButtonUp" and not host.OnClick)
    assert(math.abs(icon.width * icon:GetScale() - diameter) < 0.01)
    assert(math.abs(icon.x - x) < 0.01 and math.abs(icon.y - y) < 0.01)
end
check(player, 26, 26.01, 23.42)
check(member, 18, 15.23, 13.72)
check(target, 26, -26.01, 23.42)
check(focus, 26, -26.01, 23.42)
check(small, 14.22, -26.01, -23.42)
assert(player.emblem.layers.OVERLAY.red == 0.45 and player.emblem.layers.OVERLAY.gray)
assert(player.emblem.layers.ARTWORK.coords[1] == 0.26, "client coordinates take precedence")
assert(member.emblem.layers.ARTWORK.coords[1] == 0.75, "original class sheet fallback")
local function click(host, button, want, between)
    local icon = host.emblem
    local before = #actions
    icon:OnMouseDown(button)
    assert(before == #actions, "no action before release")
    if between then between(icon) end
    icon:OnClick(button)
    assert(#actions == before + (want and 1 or 0), want or "unexpected action: " .. tostring(actions[before + 1]))
    if want then assert(actions[#actions] == want, actions[#actions]) end
end
local left, right = "LeftButton", "RightButton"
click(player, left, "character:PaperDollFrame")
click(player, right)
for host, token in pairs({ [target] = "target", [focus] = "focus", [small] = "targettarget", [member] = "party1" }) do
    click(host, left, "inspect:" .. token)
    click(host, right, "trade:" .. token)
end
guid.focus = guid.player
click(focus, left, "character:PaperDollFrame")
click(focus, right)
guid.focus = "four"
click(target, right, nil, function() guid.target = "another" end)
click(member, right, nil, function() member.unit = "party2" end)
member.unit = "party1"
click(target, left, nil, function(icon) icon:OnHide() end)
click(target, "MiddleButton")
distance[1], distance[2] = false, true
click(target, left)
click(target, right, "trade:target")
distance[1], distance[2] = true, false
click(target, left, "inspect:target")
click(target, right)
distance[2] = true
allowed.blocked = true
click(target, left)
allowed.blocked = false
for _, field in ipairs({ "hostile", "offline" }) do
    allowed[field] = true
    click(target, left)
    click(target, right)
    allowed[field] = false
end
allowed.dead = "target"
click(target, right)
allowed.dead = nil
allowed.stunned = true
click(target, right)
allowed.stunned = nil
guid.target = secret
click(target, left)
click(target, right)
guid.target = "two"
ns.EditMode.state = true
click(target, right)
ns.EditMode.state = false
combat = true
click(target, right)
click(focus, left)
class.target, class.focus, class.targettarget = npc, secret, nil
handlers.UNIT_TARGETtarget()
assert(not target.emblem.shown and not focus.emblem.shown and not small.emblem.shown, "no stale icon")
class.target, class.targettarget, member.unit = "DRUID", "MAGE", "partypet1"
handlers.UNIT_PORTRAIT_UPDATEtarget()
assert(target.emblem.shown and target.emblem.layers.ARTWORK.coords[1] == 0.75 and small.emblem.shown)
assert(not member.emblem.shown, "the vehicle gets no player icon")
combat, member.unit = false, "party1"
off.target = true
sync()
assert(not target.emblem.shown and not small.emblem.shown and member.emblem.shown)
active[member] = nil
sync()
assert(not member.emblem.shown and player.emblem.shown, "the released party slot is cleared")
click(member, right)
db.unitClassIcons = false
sync()
assert(not player.emblem.shown)
click(player, left)
db.unitClassIcons = true
sync()
assert(player.emblem.shown)
ns.UF.active = false
sync()
assert(not player.emblem.shown, "the module hands the portrait back")
print("player class icons: ok")
