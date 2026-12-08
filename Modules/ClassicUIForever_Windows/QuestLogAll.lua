local _, ns = ...

-- The quest log's All button, shutting or opening every zone at once: its tab on the list's top edge beside the book,
-- in the single pane and in the double pane alike. The double pane's count box stands past the tab in the header.

local QL = ns.QL
local ART = ns.ART

-- The holder's top left in each shape: the same spot from the list's top edge and the book (the double pane's art has
-- both 1 lower and the book 2 further right).
local SINGLE_X, SINGLE_Y, DUAL_X, DUAL_Y = 70, -48, 72, -49
-- The tab's art: this far left of the holder, this wide (its three pieces).
local TAB_LEFT, TAB_W = -6, 54
-- The double pane's count box: this far past the tab, on the header's line; the width of the box's end pieces.
local COUNT_GAP, COUNT_Y, COUNT_CAP = 6, -40, 8
-- All three under the ARTWORK minus icon.
local TAB = {
    { key = "questLogTabLeft", layer = "BACKGROUND", w = 8, h = 32, point = "TOPLEFT", x = TAB_LEFT, y = 8 },
    { key = "questLogTabMiddle", layer = "BACKGROUND", w = 38, h = 32, point = "LEFT", relPoint = "RIGHT", chain = true },
    { key = "questLogTabRight", layer = "BACKGROUND", w = 8, h = 32, point = "LEFT", relPoint = "RIGHT", chain = true },
}

-- onClick: the window's (it knows whether every zone is shut). The holder, with its icon, button and tab art.
function QL.BuildAll(parent, onClick)
    local holder = ns.NewFrame("Frame", nil, parent)
    holder:SetSize(54, 32)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", SINGLE_X, SINGLE_Y)
    local button = ns.NewFrame("Button", nil, holder)
    button:SetSize(40, 22)
    button:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -2)
    holder.art = ns.DressPieces(button, TAB, nil, true)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("LEFT", button, "LEFT", 3, 0)
    icon:SetTexture(ART.MINUS)
    local glow = button:CreateTexture(nil, "HIGHLIGHT")
    glow:SetTexture(ART.PLUS_GLOW)
    glow:SetBlendMode("ADD")
    glow:SetAllPoints(icon)
    local text = button:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    text:SetPoint("LEFT", button, "LEFT", 20, 0)
    text:SetText(ALL or "All")
    text:SetTextColor(ns.QuestYellow())
    button:SetScript("OnClick", onClick)
    holder.icon, holder.button = icon, button
    return holder
end

-- The shape's place: the same tab on the list's top edge in both.
function QL.LayAll(holder, parent, dual)
    ns.SetPointOnce(holder, "TOPLEFT", parent, "TOPLEFT", dual and DUAL_X or SINGLE_X, dual and DUAL_Y or SINGLE_Y)
    holder.countAt = nil
end

-- The double pane's count box past the tab. right: the box's right end piece; width: its middle's now; full: the
-- fullest log's, where the box ends so it stays put as the count changes.
function QL.CountAfterAll(holder, right, parent, width, full)
    local x = DUAL_X + TAB_LEFT + TAB_W + COUNT_GAP + COUNT_CAP + math.max(width or 0, full or 0)
    if holder.countAt == x then return end
    holder.countAt = x
    ns.SetPointOnce(right, "TOPLEFT", parent, "TOPLEFT", x, COUNT_Y)
    -- The switch and the search box stand after the count box.
    if QL.RefitSearch then QL.RefitSearch() end
end
