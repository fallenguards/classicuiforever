local _, ns = ...

-- The 1.x chat button faces (UI-ChatIcon-*): the chat column's and any other window's that wears them (the loot
-- window's pager). In the core, so a window outside the Chat module keeps them with that module off.

local CHAT_ICON = "Interface\\ChatFrame\\UI-ChatIcon-"
local HILIGHT = ns.ART.HILIGHT
local STATES = { "Normal", "Pushed", "Disabled" }
local SUFFIX = { Normal = "-Up", Pushed = "-Down", Disabled = "-Disabled" }
local FULL = { 0, 1, 0, 1 }
-- Faces that follow the theme, or fixed once; both take the common highlight.
local FACE_SWAP = { set = "file", highlightSet = "raw", coords = FULL, fill = true, add = true }
local FACE_SET = { set = "raw", coords = FULL, fill = true, add = true }

-- A bare name is one of the client's UI-ChatIcon files; a path is used as given.
local function Prefix(name)
    if name:find("\\", 1, true) then return name end
    return CHAT_ICON .. name
end

local BronzeCopy = ns.BronzeCopy

-- Bronze only when every face of the set has a copy, or a column mixes metals.
local setBronze = {}
local function SetHasBronze(set)
    local known = setBronze[set]
    if known ~= nil then return known end
    known = true
    for _, name in ipairs(set) do
        local prefix = Prefix(name)
        for _, which in ipairs(STATES) do
            if not BronzeCopy(prefix .. SUFFIX[which]) then known = false end
        end
    end
    setBronze[set] = known
    return known
end

-- A state's file, or its bronze copy.
local function FacePath(prefix, which, copy)
    local path = prefix .. SUFFIX[which]
    return copy and BronzeCopy(path) or path
end

-- Old chat button faces (-Up/-Down/-Disabled, common highlight). fixed: theme
-- picked now, never registered for swapping (client buttons handed back later).
function ns.ChatIconButton(button, name, set, fixed)
    local prefix = Prefix(name)
    local bronze = SetHasBronze(set)
    local swap = bronze and not fixed
    local copy = not swap and bronze and ns.ThemeLook(nil, "themePartChat") == "themed"
    ns.DressStates(button, FacePath(prefix, "Normal", copy), FacePath(prefix, "Pushed", copy),
        FacePath(prefix, "Disabled", copy), HILIGHT, swap and FACE_SWAP or FACE_SET)
    if not swap then
        ns.PaintCopy(button:GetNormalTexture(), copy and FacePath(prefix, "Normal", true) or nil)
        ns.PaintCopy(button:GetPushedTexture(), copy and FacePath(prefix, "Pushed", true) or nil)
        ns.PaintCopy(button:GetDisabledTexture(), copy and FacePath(prefix, "Disabled", true) or nil)
    end
end
