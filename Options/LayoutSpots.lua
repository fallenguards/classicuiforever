local _, ns = ...
local L = ns.L

-- The Classic layout's frame spots, written as the session ends (Options/Layout.lua's numbers, ns.LAYOUT_SPOTS).

-- Unit frames at Era's spots, meter and chat ours, written as a drag; reset job only, so a frame moved on purpose stays.
-- Each only while its module runs: with it off the game's frame stays where the player has it.
local function FrameSpots()
    local S, spots = ns.LAYOUT_SPOTS, {}
    local function Add(key, ...) if not ns.ModuleKeyOff(key) then spots[#spots + 1] = { ... } end end
    for _, name in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame" }) do Add("unitFrames", name, "TOPLEFT", unpack(S.era[name])) end
    Add("damageMeter", "DamageMeter", "TOPLEFT", S.meterX, S.meterY)
    Add("classicChat", "ChatFrame1", "BOTTOMLEFT", S.chatX, S.ChatY())
    return spots
end
function ns.ApplyClassicFrameSpots()
    if not ns.sessionEnding then return false end
    if InCombatLockdown() or not ns.ClassicLayoutActive() then return false end
    local mgr = EditModeManagerFrame
    if not mgr or not mgr.UpdateSystemAnchorInfo or not mgr.SaveLayouts then return false end
    local changed = false
    for _, spot in ipairs(FrameSpots()) do
        local frame, corner = _G[spot[1]], spot[2]
        if frame and frame.system then
            -- Spots are screen units; offsets are in frame scale (the focus frame is smaller).
            local scale = frame:GetScale()
            if not scale or scale <= 0 then scale = 1 end
            local wantX, wantY = spot[3] / scale, spot[4] / scale
            local point, rel, relPoint, x, y = frame:GetPoint(1)
            local there = point == corner and rel == UIParent and relPoint == corner
                and math.abs((x or 0) - wantX) < 0.5 and math.abs((y or 0) - wantY) < 0.5
            if not there then
                ns.SetPointOnce(frame, corner, UIParent, corner, wantX, wantY)
                if mgr:UpdateSystemAnchorInfo(frame) then changed = true end
            end
        end
    end
    if changed then
        mgr:SaveLayouts()
        ns.Print(L["CHAT_16"])
    end
    return true
end
