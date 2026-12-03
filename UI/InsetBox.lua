local _, ns = ...

-- The skill windows' sunken marble pane and floor, worn by the damage meter too: in the core, there with the Windows
-- and Menus module off.

-- Marble brightened: nothing lies or shines under it here, and plain it read near black.
local MARBLE = 1.35
ns.MARBLE_BRIGHT = MARBLE
local MARBLE_TILE = { coords = { 0, 1, 0, 1 } }

-- Sunken pane: dark marble in the game menu's metal border. edge sets border
-- weight; bare omits the floor (the foot stands on stone); fillAlpha adds a black fill.
function ns.SkillInsetBox(parent, edge, bare, fillAlpha)
    edge = edge or 16
    local inset = edge / 4
    local box = ns.NewFrame("Frame", nil, parent, ns.BACKDROP_TEMPLATE)
    if not bare then
        local floor = ns.TileTex(box:CreateTexture(nil, "BACKGROUND"), "marbleBg", MARBLE_TILE, MARBLE)
        floor:SetPoint("TOPLEFT", box, "TOPLEFT", inset, -inset)
        floor:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -inset, inset)
        box.floor = floor
    end
    ns.Backdrop(box, ns.DialogEdge(edge))
    if fillAlpha then
        local fill = box:CreateTexture(nil, "BACKGROUND")
        fill:SetColorTexture(0, 0, 0, fillAlpha)
        fill:SetPoint("TOPLEFT", box, "TOPLEFT", 4, -4)
        fill:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -4, 4)
    end
    return box
end

-- The skill windows' black marble as a floor elsewhere (What's Training's pages); sublevel: over the host's own art.
function ns.MarbleFloor(parent, sublevel)
    return ns.TileTex(parent:CreateTexture(nil, "BACKGROUND", nil, sublevel or 0), "marbleBg", MARBLE_TILE, MARBLE)
end
