-- lua tools/tests/unit_class_icons_test.lua
-- luacheck: std lua54
local root = arg[0]:match("^(.*[/\\])tools[/\\]tests[/\\]") or "./"
local combat, secret, active, handlers = false, {}, {}, {}
local class = { player = "MAGE", party1 = "DRUID", target = "WARRIOR", targettarget = "PALADIN", focus = "PRIEST" }
local guid = { player = "me", party1 = "one", target = "two", targettarget = "three", focus = "four" }
local actions, allowed = {}, {}
local tradeRange, rangeErrors = true, 0
local now, driver, reported = 10
local function advance(seconds)
    now = now + seconds
    if driver:IsShown() then driver:OnUpdate(seconds) end
    assert(not reported, reported)
end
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
function widget:SetScale(s)
    assert(not combat or (self.kindName == "Frame" and self.parent.kindName == "Button"))
    self.scale = s
end
function widget:SetPoint(_, rel, _, x, y) assert(not combat) self.rel, self.x, self.y = rel, x, y end
function widget:CreateTexture(_, layer)
    self.layers[layer] = make(self)
    return self.layers[layer]
end
function widget:CreateMaskTexture() return make(self) end
function widget:AddMaskTexture(mask) self.mask = mask end
function widget:SetTexture(file) self.file = file end
function widget:SetTexCoord(...) self.coords = { ... } end
function widget:SetShown(value)
    local was = self.shown
    self.shown = value
    if was and not value and self.OnHide then self:OnHide() end
end
function widget:IsShown() return self.shown end
function widget:Show() self.shown = true end
function widget:Hide() self:SetShown(false) end
function widget:IsDesaturated() return self.gray or false end
function widget:SetDesaturated(gray) self.gray = gray end
function widget:GetVertexColor() return self.red or 1, 1, 1, 1 end
function widget:SetVertexColor(red) self.red = red end
function widget:SetScript(event, fn)
    if event == "OnUpdate" then driver = self end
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
    GetTime = function() return now end,
    C_Timer = { After = function(delay, run) assert(delay == 0) run() end },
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
    CheckInteractDistance = function(_, n)
        assert(n == 2, "the Inspect menu uses CanInspect, not an interaction radius")
        return tradeRange
    end,
    ERR_TOO_FAR_TO_INTERACT = "too far",
    UIErrorsFrame = { AddMessage = function(_, message)
        assert(message == "too far")
        rangeErrors = rangeErrors + 1
    end },
    CanInspect = function(unit, showError)
        assert(unit and showError == nil, "match the client's Inspect menu")
        return allowed.hidden and secret or not allowed.blocked
    end,
    ToggleCharacter = function(tab) record("character", tab) end,
    InspectUnit = function(unit) record("inspect", unit) end,
    InitiateTrade = function(unit) record("trade", unit) end,
    CLASS_ICON_TCOORDS = { MAGE = { 0.26, 0.49, 0, 0.25 } },
}, { __index = _G })
local db, off = {}, {}
env._G = env
local ns = { EMPTY = {}, db = db, UF = { active = true, PORTRAIT = 64, On = function(kind) return not off[kind] end },
    OnForever = function() return true end, GamepadUI = function() return false end,
    TexPath = function(key) return key end, PassReads = function(fn) return fn end, Report = function(err) reported = err end,
    EditMode = {}, NewFrame = function(kind, _, host)
        local key = kind == "Button" and "emblem" or "visual"
        assert(not combat and not host[key])
        host[key] = make(host)
        host[key].kindName, host[key].mouse = kind, kind == "Button"
        return host[key]
    end }
for _, file in ipairs({ "Core/Util", "Core/Setters", "Core/Scheduler", "UI/WindowPanels", "UI/Dress", "UI/Portraits", "Modules/ClassicUIForever_UnitFrames/ClassIcons" }) do
    assert(loadfile(root .. file .. ".lua", "t", env))("ClassicUIForever", ns)
end

local sync = ns.UF.SyncClassIcons
sync()
assert(not player.emblem and not next(handlers), "nothing to create with the option off")
db.unitClassIcons = true
sync()
local function check(host, diameter, x, y)
    local icon = host.emblem
    assert(icon.shown and icon.mouse and icon.kindName == "Button", "only the emblem is a button")
    local visual = icon.visual
    assert(visual and not visual.mouse and visual.rel == icon, "the artwork must scale independently of the mouse target")
    assert(visual.x == 0 and visual.y == 0 and visual.width == icon.width and visual.height == icon.height)
    assert(visual.layers.BACKGROUND.mask and visual.layers.ARTWORK.mask and visual.layers.OVERLAY)
    assert(icon.clicks == "LeftButtonUp,RightButtonUp" and not host.OnClick)
    assert(math.abs(icon.width * icon:GetScale() - diameter) < 0.01)
    assert(math.abs(icon.x - x) < 0.01 and math.abs(icon.y - y) < 0.01)
end
check(player, 26, 26.01, 23.42)
check(member, 18, 15.23, 13.72)
check(target, 26, -26.01, 23.42)
check(focus, 26, -26.01, 23.42)
check(small, 14.22, -26.01, -23.42)
assert(player.emblem.visual.layers.OVERLAY.red == 0.45 and player.emblem.visual.layers.OVERLAY.gray)
assert(player.emblem.visual.layers.ARTWORK.coords[1] == 0.26, "client coordinates take precedence")
assert(member.emblem.visual.layers.ARTWORK.coords[1] == 0.75, "original class sheet fallback")
local function click(host, button, want, between)
    local icon = host.emblem
    local before = #actions
    icon:OnMouseDown(button)
    assert(before == #actions, "no action before release")
    if between then between(icon) end
    icon:OnMouseUp(button)
    icon:OnClick(button)
    assert(#actions == before + (want and 1 or 0), want or "unexpected action: " .. tostring(actions[before + 1]))
    if want then assert(actions[#actions] == want, actions[#actions]) end
end
local left, right = "LeftButton", "RightButton"
local function exercise(host, key, expected)
    local icon, before = host.emblem, #actions
    local visual = icon.visual
    local width, scale, x, y = icon.width, icon:GetScale(), icon.x, icon.y
    icon:OnMouseDown(key)
    assert(visual:GetScale() < 1 and visual:GetScale() > 0.95, "immediate feedback even on quick taps")
    local first = visual:GetScale()
    advance(0.020)
    assert(visual:GetScale() < first and visual:GetScale() > 0.95)
    advance(0.050)
    sync()
    advance(0.30)
    assert(visual:GetScale() == 0.95 and #actions == before, "hold at 95% across a portrait update")
    assert(icon.width == width and icon:GetScale() == scale and icon.x == x and icon.y == y, "stationary hit area")
    icon:OnMouseUp(key)
    assert(#actions == before)
    icon:OnClick(key)
    assert(#actions == before + 1 and actions[#actions] == expected)
    advance(0.040)
    assert(visual:GetScale() > 0.95 and visual:GetScale() < 1, "smooth recovery")
    advance(0.090)
    assert(visual:GetScale() == 1)
    assert(not driver:IsShown(), "scheduler sleeps after the release")
end
exercise(player, left, "character:PaperDollFrame")
exercise(member, right, "trade:party1")
exercise(small, left, "inspect:targettarget")
exercise(target, right, "trade:target")
exercise(focus, left, "inspect:focus")
local held, before = target.emblem, #actions
held:OnMouseDown(right)
held:OnLeave()
advance(0.13)
held:OnClick(right)
assert(held.visual:GetScale() == 1 and #actions == before, "dragging away cancels the trade")
held:OnMouseDown(left)
advance(0.08)
held:OnMouseUp(left)
advance(0.02)
held:OnMouseDown(right)
advance(0.08)
assert(held.visual:GetScale() == 0.95, "successive presses never compound")
held:SetShown(false)
assert(held.visual:GetScale() == 1 and not held.guid, "hidden artwork resets synchronously")
sync()
held:OnMouseDown(right)
guid.target = "a different warrior"
sync()
assert(held.visual:GetScale() == 1 and not held.guid, "a new occupant never inherits a pressed emblem")
guid.target = "two"
held:OnClick(right)
assert(#actions == before)
held:OnMouseDown("MiddleButton")
assert(held.visual:GetScale() == 1)
held:OnMouseDown(right)
combat = true
held:OnMouseUp(right)
held:OnClick(right)
advance(0.13)
assert(held.visual:GetScale() == 1 and #actions == before, "combat entered while held")
combat = false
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
-- A self-target has an inspectable equipment page even when the server cannot inspect it.
do
    local inspect, loads, queries = make(), 0, 0
    local canInspect = env.CanInspect
    env.CanInspect = function(unit, showError)
        queries = queries + 1
        return canInspect(unit, showError)
    end
    function inspect:SetupModeTabsForUnit(unit) self.tabs = unit end
    function inspect:UpdateInspectHeaderForUnit(unit) self.header = unit end
    function inspect:UpdateTabs() assert(self:IsShown()) self.updated = self.unit end
    function inspect:OnHide() self.unit = nil end
    env.InspectFrame_LoadUI = function()
        loads = loads + 1
        if allowed.loadFailed then return false end
        env.InspectFrame = inspect
        env.InspectSwitchTabs = function(tab)
            assert(inspect.unit == "player" and tab == 1)
            inspect.tab = tab
        end
        return true
    end
    env.HideUIPanel = function(panel) if not allowed.keepOpen then panel:Hide() end end
    env.ShowUIPanel = function(panel)
        assert(panel == inspect and panel.tab == 1 and panel.header == "player" and panel.tabs == "player")
        if allowed.showFailed then return end
        panel:Show()
        record("preview", panel.unit)
    end
    env.NotifyInspect = function(unit)
        assert(unit == "player" and not allowed.blocked)
        record("notify", unit)
    end
    guid.target, class.target = guid.player, class.player
    sync()
    click(target, right)
    click(target, left, nil, function() guid.target = "other" end)
    guid.target = guid.player
    combat = true
    click(target, left)
    combat = false
    assert(loads == 0 and queries == 0 and rangeErrors == 0)
    allowed.loadFailed = true
    click(target, left, "character:PaperDollFrame")
    allowed.loadFailed = nil
    allowed.blocked = true
    exercise(target, left, "preview:player")
    assert(loads == 2 and inspect.updated == "player" and inspect:IsShown() and rangeErrors == 0)
    click(target, right)
    assert(inspect:IsShown())
    guid.target, class.target = "two", "WARRIOR"
    allowed.keepOpen = true
    sync()
    assert(inspect:IsShown() and inspect.unit == "player", "the client can defer closing our preview")
    allowed.keepOpen = nil
    sync()
    assert(not inspect:IsShown() and not inspect.unit, "changing target closes only our own preview")
    allowed.blocked = false
    click(target, left, "inspect:target")
    inspect.unit, inspect.tab = "target", 2
    inspect:Show()
    guid.target = guid.player
    allowed.blocked = true
    allowed.keepOpen = true
    click(target, left, "character:PaperDollFrame")
    assert(inspect:IsShown() and inspect.unit == "target" and inspect.tab == 2, "leave an open inspection intact")
    allowed.keepOpen = nil
    click(target, left, "preview:player")
    assert(inspect.unit == "player" and inspect.tab == 1 and loads == 2)
    inspect:Hide()
    inspect.unit = "focus"
    inspect:Show()
    guid.target = "two"
    sync()
    assert(inspect:IsShown() and inspect.unit == "focus", "a normal inspection owns its own lifetime")
    inspect:Hide()
    guid.target = guid.player
    allowed.showFailed = true
    click(target, left, "character:PaperDollFrame")
    assert(not inspect.unit and not inspect:IsShown())
    allowed.showFailed = nil
    ns.OnForever = function() return false end
    click(target, left, "character:PaperDollFrame")
    ns.OnForever = function() return true end
    click(target, left, "preview:player")
    db.unitClassIcons = false
    sync()
    assert(not inspect:IsShown() and not inspect.unit)
    db.unitClassIcons, guid.target, env.CanInspect, allowed.blocked = true, "two", canInspect, nil
    sync()
end
click(target, right, nil, function() guid.target = "another" end)
click(member, right, nil, function() member.unit = "party2" end)
member.unit = "party1"
click(target, left, nil, function(icon) icon:OnHide() end)
click(target, "MiddleButton")
-- Forever can enable Inspect while Trade is greyed out for the very same player.
tradeRange = false
for host, token in pairs({ [target] = "target", [focus] = "focus", [small] = "targettarget", [member] = "party1" }) do
    click(host, left, "inspect:" .. token)
end
assert(rangeErrors == 0, "no distance error when inspection is permitted")
click(target, right)
assert(rangeErrors == 1, "trading still has its own range check")
tradeRange = true
allowed.blocked = true
click(target, left)
click(target, right, "trade:target")
allowed.blocked = false
allowed.hidden = true
click(target, left)
allowed.hidden = false
allowed.dead = "player"
click(target, left)
allowed.dead = nil
assert(rangeErrors == 1, "an unavailable inspection is not necessarily a distance error")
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
assert(target.emblem.shown and target.emblem.visual.layers.ARTWORK.coords[1] == 0.75 and small.emblem.shown)
assert(not member.emblem.shown, "the vehicle gets no player icon")
combat, member.unit = false, "party1"
off.target = true
sync()
assert(not target.emblem.shown and not small.emblem.shown and member.emblem.shown)
member.emblem:OnMouseDown(right)
active[member] = nil
sync()
assert(not member.emblem.shown and player.emblem.shown, "the released party slot is cleared")
assert(member.emblem.visual:GetScale() == 1 and not member.emblem.guid)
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
advance(0.2)
assert(not driver:IsShown() and #ns.Sched.jobs == 1, "one sleeping job shared across all emblems")
print("player class icons: inspect, trade, 95% press, release and cancellation ok")
