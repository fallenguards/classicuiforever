local _, ns = ...

-- Old skins on the client's modern controls; client art fades, behaviour is untouched.

local ART, KEYS = ns.ART, ns.KEYS
local DressStates, FadeKeys = ns.DressStates, ns.FadeKeys
local Once = ns.Once

local PANEL_BUTTON = ART.PANEL_BUTTON
local CHECK = ART.CHECK
local HILIGHT = ART.HILIGHT
local DROPDOWN = "Interface\\Glues\\CharacterCreate\\CharacterCreate-LabelFrame"
local DROPDOWN_ARROW = "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-"

local FULL = { 0, 1, 0, 1 }
local TEXTURES_ONLY = { texture = true }
-- The 1.x red button's texture coords and state dress; read only.
ns.RED_COORDS = { 0, 0.625, 0, 0.6875 }
ns.RED_STATES = { set = "file", highlightSet = "raw", coords = ns.RED_COORDS, fill = true, add = true }
local RED = ns.RED_STATES
local BOX = { set = "file", highlightSet = "raw", checked = CHECK .. "Check", disabledChecked = CHECK .. "Check-Disabled",
    coords = FULL, fill = true, add = true, states = { "Normal", "Pushed", "Highlight", "Checked", "DisabledChecked" } }

-- The 1.x red button sheet; false when this client lacks the file.
function ns.RedButtonArt(button, how)
    if button:SetNormalTexture(PANEL_BUTTON .. "Up") == false then return false end
    DressStates(button, PANEL_BUTTON .. "Up", PANEL_BUTTON .. "Down", PANEL_BUTTON .. "Disabled",
        PANEL_BUTTON .. "Highlight", how)
    return true
end

-- Our own red button (options, welcome, status); raw paths: no bronze swap.
local PANEL_RAW = { set = "raw", coords = ns.RED_COORDS, add = true }
function ns.PanelButton(parent, text, width)
    local button = ns.NewFrame("Button", nil, parent)
    button:SetSize(width or 96, 22)
    local ok = button:SetNormalTexture(PANEL_BUTTON .. "Up")
    if ok == false then
        -- Old sheet missing on this client: fall back to the modern button.
        button:Hide()
        button = ns.NewFrame("Button", nil, parent, "UIPanelButtonTemplate")
        button:SetSize(width or 96, 22)
        button:SetText(text)
        return button
    end
    -- Disabled is gray like the old buttons, not a red face.
    DressStates(button, nil, PANEL_BUTTON .. "Down", PANEL_BUTTON .. "Disabled", PANEL_BUTTON .. "Highlight", PANEL_RAW)
    local label = button:CreateFontString(nil, "OVERLAY")
    label:SetFontObject(ns.FONT_GOLD or "GameFontNormal")
    label:SetPoint("CENTER", 0, -1)
    label:SetText(text)
    button:SetFontString(label)
    -- Normal font set too or the highlight font sticks after leave; old gold, not bronze.
    button:SetNormalFontObject(ns.FONT_GOLD or "GameFontNormal")
    button:SetDisabledFontObject("GameFontDisable")
    button:SetHighlightFontObject("GameFontHighlight")
    return button
end

-- Takes a modern three-slice or panel button.
function ns.SkinRedButton(button)
    if not button or not Once(button, "red") then return end
    FadeKeys(button, KEYS.PANEL, 0, TEXTURES_ONLY)
    if not ns.RedButtonArt(button, RED) then return end
    button:SetNormalFontObject("GameFontNormal")
    button:SetHighlightFontObject("GameFontHighlight")
    button:SetDisabledFontObject("GameFontDisable")
end

function ns.SkinCheckbox(check)
    if not check or not Once(check, "check") then return end
    if check.HoverBackground then check.HoverBackground:SetAlpha(0) end
    local ok = check:SetNormalTexture(CHECK .. "Up")
    if ok == false then return end
    DressStates(check, CHECK .. "Up", CHECK .. "Down", nil, CHECK .. "Highlight", BOX)
end

-- Our own small old checkbox with a coloured label at its right; the label is clickable too.
function ns.SmallCheck(parent, label, r, g, b)
    local check = ns.NewFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(24, 24)
    ns.SkinCheckbox(check)
    local text = check.Text or check.text
    if not text then
        text = check:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        text:SetPoint("LEFT", check, "RIGHT", 0, 1)
    end
    text:SetFontObject("GameFontNormalSmall")
    text:SetText(label)
    text:SetTextColor(r, g, b)
    check.label = text
    check:SetHitRectInsets(0, -math.min(120, (text:GetStringWidth() or 60)), 0, 0)
    return check
end

function ns.CheckSound(check)
    PlaySound(check:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
end

-- A page-arrow toggle on a window; the global name is kept.
function ns.PanelToggle(parent, name, size, point, rel, relPoint, x, y, level, onClick, tip)
    local button = ns.NewFrame("Button", name, parent)
    button:SetSize(size, size)
    button:SetPoint(point, rel, relPoint, x, y)
    button:SetFrameLevel(level)
    button:SetHighlightTexture(HILIGHT, "ADD")
    button:SetScript("OnClick", onClick)
    ns.AttachTip(button, tip)
    return button
end

local PREV_UP, PREV_DOWN = ART.PAGE_PREV .. "Up", ART.PAGE_PREV .. "Down"
local NEXT_UP, NEXT_DOWN = ART.PAGE_NEXT .. "Up", ART.PAGE_NEXT .. "Down"
-- The arrows are file paths, never texture keys: set as files unless told raw.
local FILE_FACE = { set = "file" }

-- Open shows the back arrow, shut the forward one; dressed only on a change (.open on our own button).
function ns.PanelToggleFace(button, open, how)
    if not button or button.open == open then return end
    button.open = open
    how = how or FILE_FACE
    if open then
        DressStates(button, PREV_UP, PREV_DOWN, nil, nil, how)
    else
        DressStates(button, NEXT_UP, NEXT_DOWN, nil, nil, how)
    end
end

-- A list's first row from its scroll bar.
function ns.ListOffset(bar)
    return math.floor((bar:GetValue() or 0) + 0.5)
end

local CLEAR_ICON = "Interface\\FriendsFrame\\ClearBroadcastIcon"

local function ClearBox(self)
    local box = self:GetParent()
    box:SetText("")
    box:ClearFocus()
end

-- The client's X at a search box's right end, hidden; callers show it while there is text.
function ns.SearchClear(box)
    local clear = ns.NewFrame("Button", nil, box)
    clear:SetSize(17, 17)
    clear:SetPoint("RIGHT", box, "RIGHT", -3, 0)
    clear:SetNormalTexture(CLEAR_ICON)
    clear:SetHighlightTexture(CLEAR_ICON, "ADD")
    clear:GetNormalTexture():SetAlpha(0.6)
    clear:SetScript("OnClick", ClearBox)
    clear:Hide()
    return clear
end

-- The old input box's trim (Era's InputBoxTemplate, the quest log's count box) on another addon's box built from the
-- client's newer search box: its own three pieces given that art at Era's spots, drained to silver as every box. The
-- pieces as they were come back, for a caller's undo.
local INPUT_BORDER = "Interface\\Common\\Common-Input-Border"
local INPUT_H, INPUT_END, INPUT_LEFT_X, INPUT_V = 20, 8, -5, 0.625
local INPUT_COORDS = { Left = { 0, 0.0625 }, Middle = { 0.0625, 0.9375 }, Right = { 0.9375, 1 } }
function ns.ClassicInputArt(box)
    -- Its template's pieces are its own fields (parentKey).
    local left, middle, right = rawget(box, "Left"), rawget(box, "Middle"), rawget(box, "Right")
    if type(left) ~= "table" or type(middle) ~= "table" or type(right) ~= "table" then return nil end
    local was = {}
    for key, coords in pairs(INPUT_COORDS) do
        local tex = rawget(box, key)
        was[key] = { atlas = tex.GetAtlas and tex:GetAtlas(), file = tex:GetTexture(), points = ns.PointsOf(tex),
            w = tex:GetWidth(), h = tex:GetHeight(), coords = { tex:GetTexCoord() } }
        tex:SetTexture(INPUT_BORDER)
        tex:SetTexCoord(coords[1], coords[2], 0, INPUT_V)
        tex:SetHeight(INPUT_H)
    end
    left:SetWidth(INPUT_END)
    right:SetWidth(INPUT_END)
    ns.SetPointOnce(left, "LEFT", box, "LEFT", INPUT_LEFT_X, 0)
    ns.SetPointOnce(right, "RIGHT", box, "RIGHT", 0, 0)
    ns.SetTwoPointsIf(middle, "LEFT", left, "RIGHT", 0, 0, "RIGHT", right, "LEFT", 0, 0)
    ns.DrainInput(box)
    return was
end

-- A game search box our look keeps: that trim once, whatever passes over the box again.
function ns.OldInput(box)
    if box and Once(box, "oldInput") then ns.ClassicInputArt(box) end
end

-- Those pieces back as they were (ns.ClassicInputArt's return).
function ns.UndoInputArt(box, was)
    if not was then return end
    for key, piece in pairs(was) do
        local tex = rawget(box, key)
        if piece.atlas then tex:SetAtlas(piece.atlas) else tex:SetTexture(piece.file) end
        local c = piece.coords
        if #c == 8 then tex:SetTexCoord(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8]) end
        tex:SetSize(piece.w, piece.h)
        ns.PutPoints(tex, piece.points)
    end
    ns.DrainInput(box, ns.UndrainBronze)
end

-- A search box in the old input look: hint text while empty, the X to clear; callers show those two by the text.
function ns.SearchBox(parent, width, hintText)
    local box = ns.NewFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(width, 20)
    box:SetAutoFocus(false)
    box:SetFontObject("ChatFontNormal")
    box:SetMaxLetters(40)
    -- The quest count's border, as every search box.
    ns.OldInput(box)
    local hint = box:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    hint:SetPoint("LEFT", box, "LEFT", 2, 0)
    hint:SetText(hintText)
    box.hint = hint
    box.clear = ns.SearchClear(box)
    box:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return box
end

-- Shared by settings drop downs and our own list openers.
local DD_SLICE = { own = "dd", layer = "BACKGROUND", sublevel = 0, set = "file", key = DROPDOWN,
    coords = { { 0, 0.1953125, 0, 1 }, { 0.1953125, 0.8046875, 0, 1 }, { 0.8046875, 1, 0, 1 } }, cap = 25, show = true }
function ns.DressDropdown(dropdown, inset)
    inset = inset or 17
    ns.ThreeSlice(dropdown, nil, DD_SLICE, dropdown, inset, inset)
    local arrow = ns.OwnTexture(dropdown, "ddArrow", "ARTWORK", 0)
    ns.SetFile(arrow, DROPDOWN_ARROW .. "Up")
    arrow:SetSize(24, 24)
    ns.SetPointOnce(arrow, "RIGHT", dropdown, "RIGHT", 1, 2)
    arrow:Show()
    local glow = ns.OwnTexture(dropdown, "ddArrowGlow", "HIGHLIGHT", 0)
    glow:SetTexture(HILIGHT)
    glow:SetBlendMode("ADD")
    glow:SetSize(24, 24)
    ns.SetPointOnce(glow, "RIGHT", dropdown, "RIGHT", 1, 2)
    glow:Show()
    return arrow
end

-- A drop down shrunk to its arrow button alone (a filter beside a list): the old arrow and its glow fill the frame.
function ns.DressDropArrow(dropdown)
    local arrow = ns.OwnTexture(dropdown, "ddArrow", "ARTWORK", 0)
    ns.SetFile(arrow, DROPDOWN_ARROW .. "Up")
    arrow:ClearAllPoints()
    arrow:SetAllPoints(dropdown)
    arrow:Show()
    local glow = ns.OwnTexture(dropdown, "ddArrowGlow", "HIGHLIGHT", 0)
    glow:SetTexture(HILIGHT)
    glow:SetBlendMode("ADD")
    glow:ClearAllPoints()
    glow:SetAllPoints(dropdown)
    glow:Show()
    return arrow, glow
end

-- Era's classic dropdown on its sheet: the text holder round the button, the gold arrow at its right, the label
-- right-aligned against the arrow. The client's own pieces hidden.
local ERA_HOLDER_PX, ERA_HOLDER_EDGE, ERA_SHEET = { 99, 1, 209, 42 }, 14, 256
-- Its shadow round the button: left, top, right, bottom.
local ERA_HOLDER_OUT = { -9, 8, 8, -9 }
local ERA_ARROW = { 0.80078, 0.89063, 0.17188, 0.25781 }
-- One spot on every drop down (skill era-dropdown): the arrow 2 from the button's right edge, centered on its height;
-- the label right-aligned, 2 clear of the arrow. Callers give no numbers.
local ERA_ARROW_W, ERA_ARROW_H, ERA_ARROW_RIGHT, ERA_LABEL_RIGHT = 23, 22, -2, -27
local eraDressed = setmetatable({}, { __mode = "k" })

-- In nine pieces, corners at their own size: one stretched piece drew each box's border at a different inset.
local function EraHolder(dropdown)
    local b, m = ERA_HOLDER_PX, ERA_HOLDER_EDGE
    local xs = { b[1], b[1] + m, b[3] - m, b[3] }
    local ys = { b[2], b[2] + m, b[4] - m, b[4] }
    local p = {}
    for row = 1, 3 do
        for col = 1, 3 do
            local piece = ns.OwnTexture(dropdown, "eraHolder" .. (#p + 1), "BACKGROUND", 1)
            ns.SetTex(piece, "dropdownClassic")
            piece:SetTexCoord(xs[col] / ERA_SHEET, xs[col + 1] / ERA_SHEET, ys[row] / ERA_SHEET, ys[row + 1] / ERA_SHEET)
            p[#p + 1] = piece
        end
    end
    local o = ERA_HOLDER_OUT
    for _, i in ipairs({ 1, 3, 7, 9 }) do p[i]:SetSize(m, m) end
    p[1]:SetPoint("TOPLEFT", dropdown, "TOPLEFT", o[1], o[2])
    p[3]:SetPoint("TOPRIGHT", dropdown, "TOPRIGHT", o[3], o[2])
    p[7]:SetPoint("BOTTOMLEFT", dropdown, "BOTTOMLEFT", o[1], o[4])
    p[9]:SetPoint("BOTTOMRIGHT", dropdown, "BOTTOMRIGHT", o[3], o[4])
    ns.SpanSlices(p)
end

function ns.EraDropdownArt(dropdown)
    local arrow = ns.OwnTexture(dropdown, "eraArrow", "OVERLAY", 1)
    if not eraDressed[dropdown] then
        eraDressed[dropdown] = true
        if dropdown.Background then dropdown.Background:Hide() end
        if dropdown.Arrow then dropdown.Arrow:Hide() end
        EraHolder(dropdown)
        ns.SetTex(arrow, "dropdownClassic")
        arrow:SetTexCoord(unpack(ERA_ARROW))
        arrow:SetSize(ERA_ARROW_W, ERA_ARROW_H)
    end
    ns.SetPointIf(arrow, "RIGHT", dropdown, "RIGHT", ERA_ARROW_RIGHT, 0)
    local text = dropdown.Text
    if text then
        text:SetJustifyH("RIGHT")
        ns.SetTwoPointsIf(text, "LEFT", dropdown, "LEFT", 9, 0, "RIGHT", dropdown, "RIGHT", ERA_LABEL_RIGHT, 0)
    end
    return arrow
end

function ns.SkinDropdown(dropdown)
    if not dropdown or not Once(dropdown, "dropdown") then return end
    if dropdown.Background then dropdown.Background:SetAlpha(0) end
    if dropdown.Arrow then dropdown.Arrow:SetAlpha(0) end
    local hl = dropdown.GetHighlightTexture and dropdown:GetHighlightTexture()
    if hl then hl:SetAlpha(0) end
    local arrow = ns.DressDropdown(dropdown)
    if dropdown.Text then
        dropdown.Text:SetFontObject("GameFontHighlightSmall")
        dropdown.Text:ClearAllPoints()
        dropdown.Text:SetPoint("LEFT", dropdown, "LEFT", 8, 0)
        dropdown.Text:SetPoint("RIGHT", arrow, "LEFT", -2, 0)
        dropdown.Text:SetJustifyH("LEFT")
    end
end

