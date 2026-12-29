local _, ns = ...
local L = ns.L
local B = ns.band

-- Hide This Bar for either status bar: its bars unseen with no mouse, and a box of ours under edit mode's dialog. The
-- client's segment posts kept unseen under our strips.

local SetAlphaIf = ns.SetAlphaIf

-- The client's segment posts on a holder (from its pool); the strip draws the 1.x ones. One faded post per holder is
-- kept as its sample (weak).
local samplePost = setmetatable({}, { __mode = "k" })
function B.SetDividers(container, alpha)
    local pool = container and container.HorizontalDividersPool
    if not (pool and pool.EnumerateActive) then return end
    local sample
    for divider in pool:EnumerateActive() do
        divider:SetAlpha(alpha)
        sample = sample or divider
    end
    samplePost[container] = alpha == 0 and sample or nil
end

-- Faded posts back at full alpha with no rebuild, as the holder's fade-in ends (a login in a fight kept them all fight).
function B.PostsBack(container)
    local post = samplePost[container]
    return post ~= nil and post:IsShown() and post:GetAlpha() > 0.01
end

-- Posts faded per holder (weak): a released post keeps alpha 0 (the pool's reset only hides), so only a grown pool is walked.
local fadedCount = setmetatable({}, { __mode = "k" })
function B.FadeNewDividers(container)
    local pool = container and container.HorizontalDividersPool
    if not (pool and pool.GetNumActive and pool.EnumerateActive) then return end
    local count = pool:GetNumActive()
    if count <= (fadedCount[container] or 0) then return end
    for divider in pool:EnumerateActive() do SetAlphaIf(divider, 0) end
    fadedCount[container] = count
end
function B.ForgetFadedPosts() wipe(fadedCount) end

-- Hide This Bar (the client has no such setting): per holder, kept in our settings.
local function HideKey(holder)
    if holder == nil then return nil end
    if holder == MainStatusTrackingBarContainer then return "hideStatusMain" end
    if holder == SecondaryStatusTrackingBarContainer then return "hideStatusSecond" end
    return nil
end

-- Forever's battleground honor bar: Era has none, and here the game reports honor 0 at honor level 1. While it
-- does, a holder showing that bar counts as hidden: the band neither makes room for it nor draws it.
local function HonorIdle()
    local honor, level = UnitHonor("player"), UnitHonorLevel("player")
    if ns.AnySecret(honor, level) then return false end
    return (honor or 0) == 0 and (level or 0) <= 1
end

local function HonorIndex()
    local info = _G.StatusTrackingBarInfo
    return info and info.BarsEnum and info.BarsEnum.Honor
end

-- The holder's honor bar while that holds and the client shows it, else nil.
local function IdleHonorBar(holder)
    if not ns.OnForever() or not HonorIdle() then return nil end
    local index = HonorIndex()
    local bar = index and holder.bars and holder.bars[index]
    return bar ~= nil and bar:IsShown() == true and bar or nil
end

local function PlayerHid(holder)
    local key = HideKey(holder)
    return key ~= nil and ns.db ~= nil and ns.db[key] == true
end

local function StatusHidden(holder)
    if HideKey(holder) == nil then return false end
    return PlayerHid(holder) or IdleHonorBar(holder) ~= nil
end
B.StatusHidden = StatusHidden

-- A hidden holder's bars go unseen and take no mouse; the client fades only the holder, never its bars. So do those of
-- a holder on the band while the band is unseen under the game's override bar (BandBottom.lua): ours runs past its ends.
local barsHidden = setmetatable({}, { __mode = "k" })
function B.ShowHolderBars(container)
    local hide = PlayerHid(container) or (B.veiled == true and B.OnBand(container))
    -- The idle honor bar alone goes unseen: the client swaps another bar into its holder with no event, and that one shows.
    local honor = HideKey(container) ~= nil and IdleHonorBar(container) or nil
    if not hide and not honor and not barsHidden[container] then return end
    for _, bar in pairs(container.bars or {}) do
        local off = hide or bar == honor
        SetAlphaIf(bar, off and 0 or 1)
        if bar.EnableMouse and bar:IsMouseEnabled() == off then bar:EnableMouse(not off) end
    end
    barsHidden[container] = (hide or honor ~= nil) or nil
end

-- The honor bar coming or going, or its number moving off 0, changes which holders count: the status bars are laid afresh.
local function Relay()
    if not B.active then return end
    B.statusStale = true
    B.StatusBack()
    B.statusStale = nil
end
local function HonorMoved() ns.Sched.NextFrame("band.honorBar", Relay) end

-- Shown by the client: unseen inside that same call while idle, so it is never drawn; the fresh lay follows.
local function HonorShown(bar, holder)
    if B.active and IdleHonorBar(holder) == bar then
        SetAlphaIf(bar, 0)
        if bar:IsMouseEnabled() then bar:EnableMouse(false) end
        barsHidden[holder] = true
    end
    HonorMoved()
end

ns.EventFrame({ "PLAYER_LOGIN", "HONOR_XP_UPDATE" }, function(_, event)
    if not ns.OnForever() then return end
    if event == "HONOR_XP_UPDATE" then return HonorMoved() end
    local index = HonorIndex()
    for _, holder in ipairs(B.StatusPair()) do
        local bar = index and holder and holder.bars and holder.bars[index]
        if bar then
            ns.HookScriptOnce(bar, "OnShow", function(self) HonorShown(self, holder) end, "honorBar")
            ns.HookScriptOnce(bar, "OnHide", HonorMoved, "honorBar")
        end
    end
end)

-- Hide This Bar under the client's dialog: a frame of ours on UIParent, never a child of the dialog's layout.
local hideBox
local function HideClick(self)
    local key = HideKey(hideBox.holder)
    if not (key and ns.db) then return end
    ns.db[key] = self:GetChecked() and true or false
    ns.ToggleChanged(key)
    B.WakeBars()
end

local function HideBox()
    hideBox = hideBox or ns.CheckPanel(190, L["BAR_HIDE_THIS_BAR"], HideClick)
    return hideBox
end

function B.FollowHideBox(dialog, holder)
    local key = HideKey(holder)
    if not key then
        if hideBox and hideBox:IsShown() then hideBox:Hide() end
        return
    end
    local box = HideBox()
    box.holder = holder
    ns.SetLevelIf(box, math.min(dialog:GetFrameLevel() + 20, 9000))
    if not ns.IsAt(box, "TOP", dialog, "BOTTOM", 0, 4) then ns.SetPointOnce(box, "TOP", dialog, "BOTTOM", 0, 4) end
    local want = ns.db and ns.db[key] == true or false
    if box.check:GetChecked() ~= want then box.check:SetChecked(want) end
    if not box:IsShown() then box:Show() end
end

