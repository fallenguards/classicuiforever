local _, ns = ...

-- Tried on at the auction house, the dressing room opens without its Appearance List (#360): with the list there was no
-- room beside the auction house and the game closed it. The list's setting reads off while the auction house is up;
-- the player's comes back as it closes or at logout (never at login), and a list turned on there stays theirs.

local LIST_CVAR = "showCustomSetDetails"

local function HeldOff()
    return ns.db ~= nil and ns.db.dressUpAuctionNoList ~= false and ns.ModuleInForce("panelDressUp")
end

-- ns.SetCVar keeps the player's value (cvarWas) the first time.
local function HoldOff()
    if HeldOff() and ns.GetCVar(LIST_CVAR) == "1" then ns.SetCVar(LIST_CVAR, "0") end
end

-- Written back only over our off.
local function GiveBack()
    local was = ns.db and ns.db.cvarWas and ns.db.cvarWas[LIST_CVAR]
    if was == nil then return end
    if ns.GetCVar(LIST_CVAR) == "0" and not ns.WriteCVar(LIST_CVAR, was) then return end
    ns.db.cvarWas[LIST_CVAR] = nil
end

ns.EventFrame({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "PLAYER_LOGOUT" }, function(_, event)
    if event == "AUCTION_HOUSE_SHOW" then HoldOff() else GiveBack() end
end)

ns.OnToggle(function(key)
    if key ~= "dressUpAuctionNoList" and key ~= "panelDressUp" then return end
    local auction = _G.AuctionHouseFrame
    if auction and auction:IsShown() and HeldOff() then HoldOff() else GiveBack() end
end)
