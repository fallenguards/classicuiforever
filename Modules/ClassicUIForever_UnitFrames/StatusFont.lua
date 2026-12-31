local _, ns = ...

-- Health and power numbers in Classic Era's font: its TextStatusBarText is NumberFontNormal (Arial Narrow 14, outlined),
-- Forever's a small Friz outline. Every bar text inherits the style, so setting it once reaches them all.

local saved   -- the game's own font for the style, put back when the option goes off

-- A zero pick keeps the two original sizes: the small bars cap at 10, the Era pet uses the full style.
local SMALL_MAX = 10
local small = CreateFont("ForeverClassicUISmallBarText")
local pet = CreateFont("ForeverClassicUIPetBarText")
local base = SMALL_MAX
ns.PARTY_VALUE_MIN, ns.PARTY_VALUE_MAX = 7, 18

local function Pick(value)
    local size = tonumber(value) or 0
    if size == 0 then return nil end
    return math.max(ns.PARTY_VALUE_MIN, math.min(ns.PARTY_VALUE_MAX, math.floor(size)))
end

function ns.PartyValueSize()
    return Pick(ns.db and ns.db.partyValueSize) or base
end

local function SyncSmall()
    local style = _G.TextStatusBarText
    local file, size, flags
    if style then file, size, flags = style:GetFont() end
    if not file then return end
    base = math.min(size or SMALL_MAX, SMALL_MAX)
    local picked = Pick(ns.db and ns.db.partyValueSize)
    small:SetFont(file, picked or base, flags)
    pet:SetFont(file, picked or size or base, flags)
end
SyncSmall()

function ns.SetPartyValueSize(value)
    ns.db.partyValueSize = Pick(value) or 0
    SyncSmall()
    local uf = ns.UF
    if not uf or not uf.active or uf.Busy() then return end
    if uf.On("party") then uf.SkinParty() end
    if uf.On("pet") then uf.SkinPet() end
end

local function Apply()
    local style, classic = _G.TextStatusBarText, _G.NumberFontNormal
    if not (style and classic) then return end
    if not saved then saved = { style:GetFont() } end
    local file, size, flags = classic:GetFont()
    if file then style:SetFont(file, size, flags) end
    SyncSmall()
end

local function Restore()
    local style = _G.TextStatusBarText
    if style and saved and saved[1] then style:SetFont(saved[1], saved[2], saved[3]) end
    SyncSmall()
end

ns.RegisterModule("classicStatusFont", { apply = Apply, restore = Restore })

-- plainNumbers mirrors the game's breakUpLargeNumbers CVar (ns.ToggleChanged writes it).
local function ReadPlainNumbers()
    if not ns.db then return end
    local value = ns.GetCVar("breakUpLargeNumbers")
    if value ~= nil then ns.db.plainNumbers = tostring(value) == "0" end
end
ns.RegisterModule("plainNumbers", { apply = ReadPlainNumbers, restore = ReadPlainNumbers })
