local _, ns = ...

-- 1.x slot art on every action button, watched against the client's repaints, handed back on restore.

-- Bars 1 to 8, the stance, pet and possess rows, then the totem bar: the game art tint leaves all of them to this skin
-- (Art/GameArt.lua).
local BAR_NAMES = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
    "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar", "PossessActionBar",
    "MultiCastActionBarFrame" }
-- The totem bar's buttons with action button chrome: the summon and recall spells and the three pages of totems. Its
-- slot buttons are the colored totem frames themselves and keep their look.
local TOTEM_BUTTONS = { "MultiCastSummonSpellButton", "MultiCastRecallSpellButton" }
for i = 1, 12 do TOTEM_BUTTONS[#TOTEM_BUTTONS + 1] = "MultiCastActionButton" .. i end
local BASE = 36 -- 1.x button size the classic art was drawn around
local PITCH = 42 -- 1.x button step: 36 and a 6 px gap
local CLIENT_PAD = 2 -- the client's least Icon Padding (ActionBar.lua minButtonPadding)
local NORMAL_CROP = { 0.1875, 0.796875, 0.1875, 0.796875 }
local NORMAL_PUSHED = { "Normal", "Pushed" }
local HIGHLIGHT_CHECKED = { "Highlight", "Checked" }
local active = false

local function ButtonsOf(bar)
    if bar.actionButtons then return bar.actionButtons end
    local name = bar:GetName()
    local list = {}
    if name == "MultiCastActionBarFrame" then
        for i, button in ipairs(TOTEM_BUTTONS) do list[i] = _G[button] end
        return list
    end
    local prefix = (name == "MainActionBar" or name == "MainMenuBar") and "ActionButton" or name .. "Button"
    for i = 1, 12 do
        list[i] = _G[prefix .. i]
    end
    return list
end

-- Whether the band lays the buttons out at the 1.x step (all bars while it is on), not the client.
local function BandLaid()
    return ns.ClassicBarActive() == true
end

-- Slot (icon) size in button units: the whole button on the band; off it (button + least padding) * 36/42, the 1.x ring gap.
local function Geometry(button, band)
    local w = button:GetWidth()
    if not w or w == 0 then w = 45 end
    local slot = band and w or (w + CLIENT_PAD) * BASE / PITCH
    return slot / BASE, slot, w
end

-- Icon, its mask and the game's slot art shrunk to the slot, centred; the button keeps its size, place and hit area.
-- Set once per size: the client never moves or sizes these.
local function FitSlot(button, slot, w)
    if button.fcuiFit == slot then return end
    local icon, mask, art = button.icon, button.IconMask, button.SlotArt
    if icon then
        ns.SetPointOnce(icon, "CENTER")
        icon:SetSize(slot, slot)
    end
    if mask then
        -- Sized by its atlas, it can read 0 before the first draw: fall back to the atlas, cache only a real size.
        if not button.fcuiMaskW then
            local mw, mh = mask:GetSize()
            if not (mw and mw > 0 and mh and mh > 0) then
                local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("UI-HUD-ActionBar-IconFrame-Mask")
                if info then mw, mh = info.width, info.height end
            end
            if mw and mw > 0 and mh and mh > 0 then button.fcuiMaskW, button.fcuiMaskH = mw, mh end
        end
        local mw, mh = button.fcuiMaskW, button.fcuiMaskH
        if mw and mw > 0 and mh and mh > 0 then mask:SetSize(mw * slot / w, mh * slot / w) end
    end
    if art then
        ns.SetPointOnce(art, "CENTER")
        art:SetSize(slot, slot)
    end
    button.fcuiFit = slot
end

-- Back to the template: icon and slot art fill the button, the mask at its own size.
local function UnfitSlot(button)
    if not button.fcuiFit then return end
    button.fcuiFit = nil
    local icon, mask, art = button.icon, button.IconMask, button.SlotArt
    if icon then
        icon:ClearAllPoints()
        icon:SetAllPoints()
    end
    local mw, mh = button.fcuiMaskW, button.fcuiMaskH
    if mask and mw and mw > 0 and mh and mh > 0 then mask:SetSize(mw, mh) end
    if art then
        art:ClearAllPoints()
        art:SetAllPoints()
    end
end

-- The 1.x look as Classic Era draws it: open socket behind every button at 40%, bevelled ring over it at 50%;
-- recessed stone on the band rather than black squares.
local function SkinNormal(button, s)
    local tex = ns.SetButtonTex(button, "Normal", "slotNormal")
    if not tex then return end
    ns.SetPointOnce(tex, "CENTER")
    tex:SetTexCoord(NORMAL_CROP[1], NORMAL_CROP[2], NORMAL_CROP[3], NORMAL_CROP[4])
    tex:SetSize(40 * s, 40 * s)
    tex:SetDrawLayer("OVERLAY")
    tex:SetAlpha(0.5)
    local socket = button.SlotBackground
    if socket then
        ns.SetTex(socket, "slotEmpty")
        socket:SetTexCoord(0, 1, 0, 1)
        ns.SetPointOnce(socket, "CENTER")
        socket:SetSize(66 * s, 66 * s)
        socket:SetAlpha(0.4)
        -- Explicitly under the icon: the client keeps socket and icon on one layer and sublevel, where draw order
        -- isn't promised, and the socket randomly came out on top (a dimmed icon).
        socket:SetDrawLayer("BACKGROUND", -1)
        socket:Show()
    end
end

-- The clocks the client hangs off the icon, and their inset in its own art.
local COOLDOWNS = { "cooldown", "lossOfControlCooldown", "chargeCooldown" }
local COOLDOWN_INSET = 3

local function Centered(tex, size)
    ns.SetPointOnce(tex, "CENTER")
    tex:SetSize(size, size)
    tex:SetTexCoord(0, 1, 0, 1)
end

-- Whether a button is Action Bar 1's, by name (cached: a frame's name never changes).
local onBarOne = setmetatable({}, { __mode = "k" })
local function OnBarOne(button)
    local known = onBarOne[button]
    if known == nil then
        local name = button:GetName()
        known = name ~= nil and name:match("^ActionButton%d+$") ~= nil
        onBarOne[button] = known
    end
    return known
end

-- Band, classic bar setting and theme, read once per walk and per Apply; a button skinned for the other band layout is refitted.
local walkBand, walkKeepArt, walkTheme = false, false, nil
local function ReadWalk()
    walkBand = BandLaid()
    walkKeepArt = ns.db ~= nil and ns.db.classicBar == false
    walkTheme = ns.ThemeName()
end

-- A toggle in a fight holds its Apply until combat ends; the walk still follows it now.
local function SettingsMoved()
    return (ns.db ~= nil and ns.db.classicBar == false) ~= walkKeepArt or ns.ThemeName() ~= walkTheme
end

-- Classic bar off: Action Bar 1 keeps the game's slot art (faded it left bare slots; the game hides our socket there).
-- SlotArt is read each time: the client toggles it on every art repaint.
local function KeepsSlotArt(button)
    if not walkKeepArt then return false end
    local art = button.SlotArt
    if not art or not art:IsShown() then return false end
    return OnBarOne(button)
end

-- With a theme, the icon's own light border drawn again over it in the theme's metal, strip by strip: the icon keeps
-- Era's size and picture. Only where the slot holds something.
local ICON_BORDER = 0.07   -- border strip: a share of the icon's width (+ thicker)
local ICON_BORDER_SHARE = { bronze = ns.BRONZE_SOFT, dark = 1.28 }
local borders = setmetatable({}, { __mode = "k" })      -- button -> its strips: top, bottom, left, right
local borderWidth = setmetatable({}, { __mode = "k" })  -- button -> the icon width its strips were laid for
local borderMasked = setmetatable({}, { __mode = "k" }) -- button -> its strips carry the icon's round mask

local function StripCoords(i, b)
    if i == 1 then return 0, 1, 0, b end
    if i == 2 then return 0, 1, 1 - b, 1 end
    if i == 3 then return 0, b, b, 1 - b end
    return 1 - b, 1, b, 1 - b
end

local function LayStrips(strips, icon, w)
    local t = w * ICON_BORDER
    local top, bottom, left, right = strips[1], strips[2], strips[3], strips[4]
    top:ClearAllPoints()
    top:SetPoint("TOPLEFT", icon, "TOPLEFT")
    top:SetPoint("TOPRIGHT", icon, "TOPRIGHT")
    top:SetHeight(t)
    bottom:ClearAllPoints()
    bottom:SetPoint("BOTTOMLEFT", icon, "BOTTOMLEFT")
    bottom:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT")
    bottom:SetHeight(t)
    left:ClearAllPoints()
    left:SetPoint("TOPLEFT", icon, "TOPLEFT", 0, -t)
    left:SetPoint("BOTTOMLEFT", icon, "BOTTOMLEFT", 0, t)
    left:SetWidth(t)
    right:ClearAllPoints()
    right:SetPoint("TOPRIGHT", icon, "TOPRIGHT", 0, -t)
    right:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 0, t)
    right:SetWidth(t)
end

local function IconBorder(button)
    local icon = button and button.icon
    if not icon then return end
    local file = icon:GetTexture()
    local want = active and walkTheme ~= nil and icon:IsShown() and file ~= nil
    local strips = borders[button]
    if not strips then
        if not want then return end
        strips = {}
        for i = 1, 4 do
            strips[i] = button:CreateTexture(nil, "ARTWORK", nil, 7)
            ns.BronzeTint(strips[i], ICON_BORDER_SHARE)
        end
        borders[button] = strips
    end
    if want then
        local w = icon:GetWidth()
        if type(w) == "number" and not ns.IsSecret(w) and borderWidth[button] ~= w then
            borderWidth[button] = w
            LayStrips(strips, icon, w)
        end
        -- Square icons off: the icon's round mask cuts the strips' corners too.
        local mask, round = button.IconMask, ns.db.squareIcons == false
        if mask and (borderMasked[button] or false) ~= round then
            for i = 1, 4 do
                if round then strips[i]:AddMaskTexture(mask) else strips[i]:RemoveMaskTexture(mask) end
            end
            borderMasked[button] = round
        end
        for i = 1, 4 do
            if strips[i]:GetTexture() ~= file then
                strips[i]:SetTexture(file)
                strips[i]:SetTexCoord(StripCoords(i, ICON_BORDER))
            end
        end
    end
    for i = 1, 4 do ns.SetShownIf(strips[i], want) end
end

-- The client's repaint of an emptied slot never hides its new-spell frame (ActionButton.lua Update): a lit one stays lit.
local function NewSpellFrameOff(button)
    local tex, icon = button and button.NewActionTexture, button and button.icon
    if tex and icon and tex:IsShown() and not icon:IsShown() then tex:Hide() end
end

-- A text's font as our last set left it, read back. Another addon's font on it since is the player's pick: left alone.
local fontPut = setmetatable({}, { __mode = "k" })
local SAME_SIZE = 0.01 -- a button's width drifts by a hair as its bar is placed (45.000004, 44.99985): not a new size

local function PutFont(text, file, size, flags)
    text:SetFont(file, size, flags)
    fontPut[text] = { text:GetFont() }
end

local function FontTaken(text)
    local put = fontPut[text]
    if not (put and put[1]) then return false end
    local file, size, flags = text:GetFont()
    return file ~= put[1] or flags ~= put[3] or not ns.Near(size, put[2], SAME_SIZE)
end

-- Key text as Classic Era draws it: its thick mono outline, the font grown with the slot; the size is the option's.
local KEY_FLAGS = "THICKOUTLINE, MONOCHROME"
local KEY_BASE = 12 -- Era's key text size on its 36 px button
local keyFont = setmetatable({}, { __mode = "k" })
local keySize = setmetatable({}, { __mode = "k" })

local function KeyText(button, s)
    local key = button.HotKey
    if not key then return end
    if not keyFont[key] then
        local file, height, flags = key:GetFont()
        if not file then return end
        keyFont[key] = { file, height, flags or "" }
    end
    local base = keyFont[key]
    local size = base[2] * (tonumber(ns.db.keyTextSize) or KEY_BASE) / KEY_BASE * s
    if ns.Near(keySize[key], size, SAME_SIZE) or FontTaken(key) then return end
    PutFont(key, base[1], size, KEY_FLAGS)
    keySize[key] = size
end

local function UnKeyText(button)
    local key = button.HotKey
    local base = key and keyFont[key]
    if not (base and keySize[key]) then return end
    if not FontTaken(key) then PutFont(key, base[1], base[2], base[3]) end
    keySize[key] = nil
end

-- The macro name as Classic Era draws it: 10 high on its 36 px button, in a box as wide as the button. The client's
-- button is 45 with the name still 10 high and 36 wide, so the name is grown with the slot as the key text is.
local nameBase = setmetatable({}, { __mode = "k" })
local nameSize = setmetatable({}, { __mode = "k" })

local function NameText(button, s)
    local name = button.Name
    if not name then return end
    if not nameBase[name] then
        local file, height, flags = name:GetFont()
        if not file then return end
        nameBase[name] = { file, height, flags or "", name:GetWidth(), name:GetHeight() }
    end
    local base = nameBase[name]
    local size = base[2] * s
    if ns.Near(nameSize[name], size, SAME_SIZE) then return end
    if not FontTaken(name) then PutFont(name, base[1], size, base[3]) end
    name:SetSize(base[4] * s, base[5] * s)
    nameSize[name] = size
end

local function UnNameText(button)
    local name = button.Name
    local base = name and nameBase[name]
    if not (base and nameSize[name]) then return end
    if not FontTaken(name) then PutFont(name, base[1], base[2], base[3]) end
    name:SetSize(base[4], base[5])
    nameSize[name] = nil
end

local function Skin(button)
    if not button then return end
    local band = walkBand
    local s, slot, w = Geometry(button, band)
    button.fcuiBand = band
    if not band then
        FitSlot(button, slot, w)
    else
        UnfitSlot(button)
    end
    if button.SlotArt then
        button.SlotArt:SetAlpha(KeepsSlotArt(button) and 1 or 0)
        -- Under the icon, like the socket: the game's own bar (classic bar off) drew slot art over spells on some buttons.
        button.SlotArt:SetDrawLayer("BACKGROUND", -1)
    end
    SkinNormal(button, s)
    -- Hide key text (option): alpha, which the client's own Show and Hide of the text never reset.
    if button.HotKey then ns.SetAlphaIf(button.HotKey, ns.db.hideKeyText and 0 or 1) end
    KeyText(button, s)
    NameText(button, s)
    local pushed = ns.SetButtonTex(button, "Pushed", "slotPushed")
    if pushed then
        Centered(pushed, slot)
        pushed:SetDrawLayer("OVERLAY")
    end
    local hl = ns.SetButtonTex(button, "Highlight", "highlight")
    if hl then
        Centered(hl, slot)
        hl:SetBlendMode("ADD")
    end
    local ck = ns.SetButtonTex(button, "Checked", "checked")
    if ck then
        Centered(ck, slot)
        ck:SetBlendMode("ADD")
    end
    if button.Flash then
        ns.SetTex(button.Flash, "slotFlash")
        Centered(button.Flash, slot)
    end
    if button.Border then
        ns.SetTex(button.Border, "equippedBorder")
        Centered(button.Border, 62 * s)
        button.Border:SetBlendMode("ADD")
    end
    -- Cooldown clock over the whole icon: the client insets it 3 px (right for its rounded icons), and over a square one
    -- the rim stayed lit for the whole GCD.
    if button.icon then
        for _, key in ipairs(COOLDOWNS) do
            local clock = button[key]
            if clock and clock.SetAllPoints then
                clock:ClearAllPoints()
                clock:SetAllPoints(button.icon)
            end
        end
    end
    if button.icon and button.IconMask and button.icon.RemoveMaskTexture then
        if ns.db.squareIcons and not button.fcuiMaskRemoved then
            button.icon:RemoveMaskTexture(button.IconMask)
            button.fcuiMaskRemoved = true
        elseif not ns.db.squareIcons and button.fcuiMaskRemoved then
            button.icon:AddMaskTexture(button.IconMask)
            button.fcuiMaskRemoved = nil
        end
    end
    IconBorder(button)
end

local function ToCorner(tex)
    tex:SetTexCoord(0, 1, 0, 1)
    ns.SetPointOnce(tex, "TOPLEFT")
end

-- The client's frame art sizes (ActionButtonTemplate.xml; SmallActionButtonMixin_OnLoad for pet, stance and possess).
local FRAME_W, FRAME_H, SMALL_W, SMALL_H = 46, 45, 31.6, 30.9

local function ToMouseover(tex, _, w, h)
    tex:SetTexCoord(0, 1, 0, 1)
    tex:SetAtlas("UI-HUD-ActionBar-IconFrame-Mouseover")
    ns.SetPointOnce(tex, "TOPLEFT")
    tex:SetSize(w, h)
end

local function Unskin(button)
    if not button then return end
    for _, strip in ipairs(borders[button] or ns.EMPTY) do strip:Hide() end
    if button.HotKey then button.HotKey:SetAlpha(1) end
    UnKeyText(button)
    UnNameText(button)
    UnfitSlot(button)
    button.fcuiBand = nil
    if button.SlotArt then
        button.SlotArt:SetAlpha(1)
        button.SlotArt:SetDrawLayer("BACKGROUND", 0)
    end
    if button.SlotBackground then
        button.SlotBackground:SetAlpha(1)
        button.SlotBackground:SetDrawLayer("BACKGROUND", 0)
        button.SlotBackground:SetTexCoord(0, 1, 0, 1)
        button.SlotBackground:SetAtlas("UI-HUD-ActionBar-IconFrame-Background")
        button.SlotBackground:ClearAllPoints()
        button.SlotBackground:SetAllPoints(button)
    end
    if button.fcuiMaskRemoved then
        button.icon:AddMaskTexture(button.IconMask)
        button.fcuiMaskRemoved = nil
    end
    -- Pet, stance and possess buttons are the client's small template: its own art sizes and cooldown insets.
    local small = button.SmallActionButtonMixin_OnLoad ~= nil
    local w, h = small and SMALL_W or FRAME_W, small and SMALL_H or FRAME_H
    if button.icon then
        for _, key in ipairs(COOLDOWNS) do
            local clock = button[key]
            if clock and clock.SetPoint then
                clock:ClearAllPoints()
                if small then
                    clock:SetPoint("TOPLEFT", button.icon, "TOPLEFT", 1.7, -1.7)
                    clock:SetPoint("BOTTOMRIGHT", button.icon, "BOTTOMRIGHT", -1, 1)
                else
                    clock:SetPoint("TOPLEFT", button.icon, "TOPLEFT", COOLDOWN_INSET, -COOLDOWN_INSET)
                    clock:SetPoint("BOTTOMRIGHT", button.icon, "BOTTOMRIGHT", -COOLDOWN_INSET, COOLDOWN_INSET)
                end
            end
        end
    end
    ns.EachState(button, NORMAL_PUSHED, ToCorner)
    if button.UpdateButtonArt then button:UpdateButtonArt() end
    ns.EachState(button, HIGHLIGHT_CHECKED, ToMouseover, w, h)
    if button.Flash then
        button.Flash:SetTexCoord(0, 1, 0, 1)
        button.Flash:SetAtlas("UI-HUD-ActionBar-IconFrame-Flash", not small)
        if small then button.Flash:SetSize(w, h) end
        ns.SetPointOnce(button.Flash, "TOPLEFT")
    end
    if button.Border then
        button.Border:SetTexCoord(0, 1, 0, 1)
        button.Border:SetAtlas("UI-HUD-ActionBar-IconFrame-Border", not small)
        if small then button.Border:SetSize(w, h) end
        button.Border:SetBlendMode("BLEND")
        ns.SetPointOnce(button.Border, "TOPLEFT")
    end
end

-- One flat button list from the bars, rebuilt only when a bar name leads to another frame or button list.
-- The client fills actionButtons once at load (ActionBar.lua 7 and 41); a button under two bar names is listed once.
-- A bar without actionButtons is looked up by name each walk.
local BAR_COUNT = #BAR_NAMES
local flat, flatCount = {}, 0
local seenBar, seenList, seenCount = {}, {}, {}
local byName = false
local met = {}

local function Stale()
    if byName then return true end
    for i = 1, BAR_COUNT do
        local bar = _G[BAR_NAMES[i]]
        if (bar or false) ~= seenBar[i] then return true end
        if bar then
            local list = bar.actionButtons
            if list ~= seenList[i] then return true end
            local n = seenCount[i]
            if list[n + 1] ~= nil or (n > 0 and list[n] == nil) then return true end
        end
    end
    return false
end

-- Stale until complete and built from scratch: a rebuild cut short by an error leaves no button marked met, so the next walk redoes it.
local function Rebuild()
    wipe(met)
    byName = true
    local count, anyByName = 0, false
    for i = 1, BAR_COUNT do
        local bar = _G[BAR_NAMES[i]]
        seenBar[i], seenList[i], seenCount[i] = bar or false, nil, 0
        if bar then
            if bar.actionButtons then seenList[i] = bar.actionButtons else anyByName = true end
            local n = 0
            for _, button in ipairs(ButtonsOf(bar)) do
                n = n + 1
                if not met[button] then
                    met[button] = true
                    count = count + 1
                    flat[count] = button
                end
            end
            seenCount[i] = n
        end
    end
    for k = count + 1, flatCount do flat[k] = nil end
    flatCount = count
    byName = anyByName
    wipe(met)
end

local function ForEachButton(fn)
    if Stale() and not pcall(Rebuild) then
        -- A bar name leads to something no list can be built from: walk bar by bar as before, so the error is raised where it always was.
        for i = 1, BAR_COUNT do
            local bar = _G[BAR_NAMES[i]]
            if bar then
                for _, button in ipairs(ButtonsOf(bar)) do
                    fn(button)
                end
            end
        end
        return
    end
    for k = 1, flatCount do
        fn(flat[k])
    end
end

-- The client repaints button art in passes that also lay out party/raid frames and refuse them health values once our
-- code is inside: so watched, not hooked. Our skin leaves slot art hidden and the socket at 0.4; either changed means a repaint.
local function Repainted(button)
    if button.fcuiBand ~= walkBand then return true end
    local art = button.SlotArt
    -- The game's own bar keeps its slot art; its hidden socket there is the game's.
    if KeepsSlotArt(button) then return art:GetAlpha() < 0.99 end
    if art and art:GetAlpha() > 0.01 then return true end
    local socket = button.SlotBackground
    -- The client hides the socket outright on a bar with art on, leaving our fade. On the classic bar the band has the
    -- sockets; off it an empty slot was nothing at all.
    if socket and not socket:IsShown() and not walkBand then return true end
    if socket and math.abs(socket:GetAlpha() - 0.4) > 0.01 then return true end
    return false
end

-- Slot, page, bar and layout changes (a spec change re-applies the layout): the next frame checks the buttons they touch.
-- Art is repainted only in UpdateButtonArt (load, layout applies, edit mode below).
local WATCH_EVENTS = { "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
    "UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_VEHICLE_ACTIONBAR", "SPELLS_CHANGED", "PLAYER_ENTERING_WORLD",
    "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID", "EDIT_MODE_LAYOUTS_UPDATED", "PLAYER_SPECIALIZATION_CHANGED",
    "UPDATE_SHAPESHIFT_FORM", "UPDATE_SHAPESHIFT_FORMS", "UPDATE_SHAPESHIFT_USABLE", "PET_BAR_UPDATE", "UPDATE_POSSESS_BAR" }

local function RepaintVisit(button)
    if button and Repainted(button) then Skin(button) end
    -- A slot filled or emptied, or the theme changed.
    IconBorder(button)
    NewSpellFrameOff(button)
end

-- Own frame, not a driver job, which would look a frame late and show the client's art that long.
-- No period: walks only on a kick or when the pre asks; asleep while the module is off.
local watch, watchJob
-- A page change touches bar 1's buttons, a stance, pet or possess change its own row's, a slot change the buttons showing
-- that slot (a stance change sends several); any other event every button.
local BAR_EVENTS = { ACTIONBAR_PAGE_CHANGED = "main", UPDATE_BONUS_ACTIONBAR = "main", UPDATE_SHAPESHIFT_FORM = "StanceBar",
    UPDATE_SHAPESHIFT_FORMS = "StanceBar", UPDATE_SHAPESHIFT_USABLE = "StanceBar", PET_BAR_UPDATE = "PetActionBar",
    UPDATE_POSSESS_BAR = "PossessActionBar" }
local walk = { all = false, bars = {}, slots = {} }
local function OnWatchEvent(_, event, slot)
    local name = BAR_EVENTS[event]
    if name then
        local bar = name == "main" and ns.GetMainBar() or _G[name]
        if bar then walk.bars[bar] = true end
    elseif event == "ACTIONBAR_SLOT_CHANGED" and type(slot) == "number" and not ns.IsSecret(slot) then
        walk.slots[slot] = true
    else
        walk.all = true
    end
    watchJob:Kick()
end

local function SlotVisit(button)
    if button and walk.slots[button.action] then RepaintVisit(button) end
end

-- all: every button (edit mode's walks); else what the events since the last walk touched.
local function RepaintPass(all)
    if not active then return end
    ReadWalk()
    if all == true or walk.all then
        ForEachButton(RepaintVisit)
    else
        for bar in pairs(walk.bars) do
            for _, button in ipairs(ButtonsOf(bar)) do RepaintVisit(button) end
        end
        if next(walk.slots) then ForEachButton(SlotVisit) end
    end
    walk.all = false
    wipe(walk.bars)
    wipe(walk.slots)
end

-- Edit mode repaints slot art with no event (UpdateButtonArt, MarkBarArtDirty): walked every frame while it is open, by our
-- child under its manager's Border (ignoreInLayout; runs only while shown), and on the frame it shuts, by a watch it arms.
local function EditWatch()
    local host = EditModeManagerFrame and EditModeManagerFrame.Border
    if not host then return end
    local shutJob = ns.Sched.OnFrame(CreateFrame("Frame"), { name = "buttons.editShut", every = 0, awake = false, fn = function(job)
        if ns.EditMode.Live() then return end
        job:Sleep()
        -- On the frame it shuts, as the old per-frame look did.
        if active then RepaintPass(true) end
    end })
    ns.Sched.Attach(host, { name = "buttons.editWalk", every = 0, fn = function()
        if not active then return end
        shutJob:Wake()
        RepaintPass(true)
    end })
end

local function StartWatch()
    if watch then return end
    watch = ns.EventFrame(WATCH_EVENTS, OnWatchEvent)
    -- Kick-only: off the frame loop at rest.
    watchJob = ns.Sched.OnFrame(watch, { name = "buttons.repaint", every = math.huge, fn = RepaintPass })
    EditWatch()
    -- A classic bar or theme toggle in a fight holds its Apply; the walk follows it now.
    ns.OnToggle(function()
        if active and SettingsMoved() then
            walk.all = true
            watchJob:Kick()
        end
    end)
end

-- Anything else that dresses action buttons walks them from here.
ns.ForEachActionButton = ForEachButton

ns.KEY_TEXT_MIN, ns.KEY_TEXT_MAX = 8, 20

-- Key text size (options stepper); applies live.
function ns.SetKeyTextSize(size)
    size = math.max(ns.KEY_TEXT_MIN, math.min(ns.KEY_TEXT_MAX, math.floor(tonumber(size) or KEY_BASE)))
    ns.db.keyTextSize = size
    if active then
        ReadWalk()
        ForEachButton(function(button) KeyText(button, (Geometry(button, walkBand))) end)
    end
    return size
end

-- The watch is awake exactly while active is set (made awake by the first StartWatch).
local function Apply()
    active = true
    if watchJob then watchJob:Wake() end
    ReadWalk()
    ForEachButton(Skin)
    StartWatch()
end

local function Restore()
    if not active then return end
    active = false
    if watchJob then watchJob:Sleep() end
    ForEachButton(Unskin)
end

ns.RegisterModule("buttons", { apply = Apply, restore = Restore, barPiece = true })
