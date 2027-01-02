local _, ns = ...

-- Forever characters have surnames: zero every surname setting and trim the names we draw.
-- Re-enabling the game's own setting turns the toggle off.

local IsSecret = ns.IsSecret

local CANDIDATES = { "UnitSurnameOwn", "UnitSurname", "UnitSurnameOther", "UnitSurnameFriendly",
    "UnitSurnameEnemy", "ShowSurnames", "showSurnames" }
local TRIM_EVENTS = { "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
    "UNIT_PET", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "INSTANCE_ENCOUNTER_ENGAGE_UNIT" }
-- Plates are the Nameplates module's: heard only while it is loaded (ns.NP).
local PLATE_EVENTS = { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }
local WATCH_EVENTS = {}
for _, event in ipairs(TRIM_EVENTS) do WATCH_EVENTS[event] = true end
for _, event in ipairs(PLATE_EVENTS) do WATCH_EVENTS[event] = true end
-- The client writes names in its handlers for these too (UnitFrame, CompactUnitFrame).
local NAME_EVENTS = { "UNIT_NAME_UPDATE", "PLAYER_SOFT_FRIEND_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED",
    "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "UNIT_THREAT_LIST_UPDATE" }
local active = false
local wroteAt = 0
local writing = false
-- text -> unit getter for every name text seen; Restore lengthens them all.
local watched = {}
-- What the trim walks: unit frame names plus currently added plates.
local trimmed = {}
-- The unit frames' name texts, whose frames' shows are heard.
local frameText = {}
-- plate token -> name text: by NAME_PLATE_UNIT_REMOVED the plate's unit frame is gone.
local plateText = {}
-- One frame's names alone, the game's surname settings left as they are: kind -> chosen, its name texts -> kind.
local chosen, kindOf = {}, {}
-- text -> the short name we wrote: a frame's choice going off gives back only that.
local wrote = setmetatable({}, { __mode = "k" })

local function Live() return active or next(chosen) ~= nil end
-- Party names are trimmed by their own choice only: the toggle leaves them to the game's settings, as before.
local function Wanted(text)
    local kind = kindOf[text]
    if kind == "party" then return chosen.party == true end
    return active or (kind ~= nil and chosen[kind] == true)
end

-- Sole writer of active.
local function SetActive(on)
    active = on
end

-- Settings are fixed per session and the scan lowercases every command: cache the first non-empty result.
local knownCache
local function Known()
    if knownCache then return knownCache end
    local found, seen = {}, {}
    local function add(name)
        if type(name) ~= "string" or seen[name] then return end
        seen[name] = true
        found[#found + 1] = name
    end
    if C_Console and C_Console.GetAllCommands then
        local ok, commands = pcall(C_Console.GetAllCommands)
        if ok and type(commands) == "table" then
            for _, entry in ipairs(commands) do
                local name = type(entry) == "table" and entry.command or nil
                if type(name) == "string" and name:lower():find("surname", 1, true) then add(name) end
            end
        end
    end
    if C_CVar and C_CVar.GetCVar then
        for _, name in ipairs(CANDIDATES) do
            local value = ns.GetCVar(name)
            if value ~= nil then add(name) end
        end
    end
    if #found > 0 then knownCache = found end
    return found
end
-- /fcui debug: the surname settings this client knows.
ns.SurnameSettings = Known

-- First word of a name; nil for one-word or secret (dungeon) names, left as the client wrote them.
local function Trim(value)
    if IsSecret(value) then return nil end
    if type(value) ~= "string" or value == "" then return nil end
    local first = value:match("^(%S+)")
    if first and first ~= value then return first end
    return nil
end

local function Shorten(text, unit, value)
    if writing or not text or not text.SetText or not Wanted(text) then return end
    if not unit or not UnitIsPlayer then return end
    local isPlayer = UnitIsPlayer(unit)
    if IsSecret(isPlayer) or not isPlayer then return end
    local source = value
    if type(source) == "nil" then source = text.GetText and text:GetText() end
    local short = Trim(source)
    if not short then return end
    writing = true
    text:SetText(short)
    writing = false
    wrote[text] = short
end

-- A unit's name as the client's frames write it: UnitName gives a player's last name as its second value, and your own
-- is left out while the game's "My Secondary Name" setting is off.
local function WholeName(unit)
    local name, last = UnitName(unit)
    if IsSecret(name) or type(name) ~= "string" or name == "" then return nil end
    if IsSecret(last) or type(last) ~= "string" or last == "" or name:find("%s") then return name end
    local own, info = UnitIsUnit(unit, "player"), C_PlayerInfo
    if not IsSecret(own) and own and info and info.ShouldDisplaySurname and not info.ShouldDisplaySurname() then return name end
    local seps = Constants and Constants.CharacterNameSeparatorConsts
    return name .. (seps and seps.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. last
end

-- Full name back when the toggle goes off; mine: only over the short name we wrote, while it still stands.
local function Lengthen(text, unit, mine)
    if not text or not text.SetText or not unit then return end
    if mine then
        local shown = text.GetText and text:GetText()
        if IsSecret(shown) or shown == nil or shown ~= wrote[text] then return end
    end
    if not (UnitExists and UnitExists(unit)) then return end
    local full = WholeName(unit)
    if full then
        writing = true
        text:SetText(full)
        writing = false
    end
end

-- Trimmed from our own pass after the client writes: code inside its write would get that pass refused unit health.
local function Watch(text, unitOf)
    if not text or not text.SetText or not unitOf then return end
    if watched[text] then return end
    watched[text] = unitOf
    trimmed[text] = unitOf
    Shorten(text, unitOf(), nil)
end

local unitGetters = {}
local function Unit(token)
    local fn = unitGetters[token]
    if not fn then
        fn = function() return token end
        unitGetters[token] = fn
    end
    return fn
end

local function WatchFrame(text, unitOf, kind)
    if text and kind then kindOf[text] = kind end
    Watch(text, unitOf)
    if watched[text] then frameText[text] = true end
end

-- Our unit frames' name texts, each with its unit.
local function WatchFrames()
    local target, focus = TargetFrame, FocusFrame
    WatchFrame(PlayerName, Unit("player"))
    WatchFrame(PetName, Unit("pet"))
    WatchFrame(ns.Path(target, "TargetFrameContent", "TargetFrameContentMain", "Name"), Unit("target"), "target")
    WatchFrame(ns.Path(target, "totFrame", "Name"), Unit("targettarget"))
    WatchFrame(ns.Path(focus, "TargetFrameContent", "TargetFrameContentMain", "Name"), Unit("focus"), "focus")
    WatchFrame(ns.Path(focus, "totFrame", "Name"), Unit("focustarget"))
    -- Party frames come from the game's pool, each holding its own unit; empty until the party frame first shows.
    local pool = chosen.party and PartyFrame and PartyFrame.PartyMemberFramePool
    local count = pool and pool.GetNumActive and pool:GetNumActive()
    if pool and (IsSecret(count) or count ~= 0) then
        for frame in pool:EnumerateActive() do
            local name = frame.Name
            if name and not watched[name] then WatchFrame(name, function() return frame.unit end, "party") end
        end
    end
    for i = 1, 5 do
        local boss = _G["Boss" .. i .. "TargetFrame"]
        local name = boss and (ns.Path(boss, "TargetFrameContent", "TargetFrameContentMain", "Name") or boss.Name)
        if name then WatchFrame(name, Unit("boss" .. i)) end
    end
end

-- A plate name belongs to whatever unit the plate holds at write time.
local function WatchPlate(frame)
    if type(frame) ~= "table" or not frame.name then return end
    local name = frame.name
    -- A plate name is never ours to hide; in an instance its alpha can answer secret.
    local alpha = name:GetAlpha()
    if not IsSecret(alpha) and alpha < 1 then name:SetAlpha(1) end
    if not watched[name] then
        Watch(name, function() return frame.unit or frame.displayedUnit end)
    end
    trimmed[name] = watched[name]
    if frame.unit then plateText[frame.unit] = name end
    Shorten(name, frame.unit or frame.displayedUnit, nil)
end

local function TrimText(text, unitOf)
    if not Wanted(text) then return end
    local shown = text.GetText and text:GetText()
    if not IsSecret(shown) and type(shown) == "string" and shown:find("%s") then
        Shorten(text, unitOf(), shown)
    end
end

local function TrimAll()
    if not Live() then return end
    for text, unitOf in pairs(trimmed) do TrimText(text, unitOf) end
end

-- Events naming one unit (these come for every unit around, threat all fight long) re-trim only that unit's texts:
-- its frame names and its plate. UNIT_PET names the owner, so it keeps the full pass.
local UNIT_TRIM = { UNIT_NAME_UPDATE = true, UNIT_ENTERED_VEHICLE = true, UNIT_EXITED_VEHICLE = true,
    UNIT_THREAT_LIST_UPDATE = true }
local owedSoon, owedNext = {}, {}
local function TrimUnit(unit)
    local plate = plateText[unit]
    if plate and trimmed[plate] then TrimText(plate, trimmed[plate]) end
    for text in pairs(frameText) do
        local unitOf = trimmed[text]
        if unitOf and unitOf() == unit then TrimText(text, unitOf) end
    end
end
local function TrimOwed(owed)
    for unit in pairs(owed) do
        owed[unit] = nil
        if Live() then TrimUnit(unit) end
    end
end
local function TrimSoon() TrimOwed(owedSoon) end
local function TrimNext() TrimOwed(owedNext) end
-- Like QueueTrim: this frame's pass and the next, after the client's own name writes.
local function QueueUnitTrim(unit)
    if not Live() or type(unit) ~= "string" or IsSecret(unit) then return end
    owedSoon[unit], owedNext[unit] = true, true
    ns.Sched.Soon("lastNames.unitTrim", TrimSoon)
    ns.Sched.NextFrame("lastNames.unitTrim", TrimNext)
end

-- After the client's handlers: this frame's pass, before a draw, and the next frame for a late writer.
local function QueueTrim()
    if not Live() then return end
    ns.Sched.Soon("lastNames.trim", TrimAll)
    ns.Sched.NextFrame("lastNames.trim", TrimAll)
end

-- A unit frame's show rewrites its name inside the client's pass: the frame after.
local function FrameShown()
    if Live() then ns.Sched.NextFrame("lastNames.trim", TrimAll) end
end

-- The target of target frames rewrite their names every frame while shown (TargetOfTargetMixin OnUpdate).
local function WatchTot(text, unitOf, tot)
    if not tot then return end
    ns.Sched.Attach(tot, { name = "lastNames.tot", every = 0, fn = function()
        if active then TrimText(text, unitOf) end
    end })
end

-- Out of combat: new children under the client's unit frames.
local function WatchFrameEdges()
    if InCombatLockdown() then return end
    for text in pairs(frameText) do
        local holder = text:GetParent()
        if holder then ns.Sched.OnVisible(holder, "lastNames", FrameShown) end
    end
    local target, focus = TargetFrame, FocusFrame
    WatchTot(ns.Path(target, "totFrame", "Name"), Unit("targettarget"), target and target.totFrame)
    WatchTot(ns.Path(focus, "totFrame", "Name"), Unit("focustarget"), focus and focus.totFrame)
end

local function WatchAll()
    WatchFrames()
    -- Plates are the Nameplates module's: with it off, the game's plates keep their names.
    if active and ns.NP then ns.NP.EachPlate(WatchPlate, true) end
    WatchFrameEdges()
end

-- The game lays a changed party out a moment after its event: its new frames and their names then.
local function PartyLater()
    if not chosen.party then return end
    WatchAll()
    TrimAll()
end

local hooked = false

local function Hook()
    if hooked then return end
    hooked = true
    local driver = CreateFrame("Frame")

    -- Plates rewrite names on mouseover: heard after them, re-registered behind each new plate.
    local after = CreateFrame("Frame")
    local function Requeue()
        after:UnregisterEvent("UPDATE_MOUSEOVER_UNIT")
        after:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
    end
    Requeue()
    if ns.NP then ns.RegisterEvents(after, { "NAME_PLATE_CREATED" }) end
    after:SetScript("OnEvent", function(_, event)
        if event == "NAME_PLATE_CREATED" then
            Requeue()
            return
        end
        TrimAll()
    end)
    ns.RegisterEvents(driver, TRIM_EVENTS)
    if ns.NP then ns.RegisterEvents(driver, PLATE_EVENTS) end
    ns.RegisterEvents(driver, NAME_EVENTS)
    driver:RegisterEvent("CVAR_UPDATE")
    driver:SetScript("OnEvent", function(_, event, name, value)
        if event == "NAME_PLATE_UNIT_REMOVED" then
            -- A removed plate is not drawn; ADDED brings it back.
            local text = name and plateText[name]
            if text then
                plateText[name] = nil
                trimmed[text] = nil
            end
            return
        end
        if event == "CVAR_UPDATE" then
            -- The plates' own settings callbacks rewrite names on it.
            QueueTrim()
            if not active or not name then return end
            if not tostring(name):lower():find("surname", 1, true) then return end
            if value == "0" or value == 0 or value == false then return end
            -- Read the live value, not the event's: answering the event looped writes, each redrawing every name.
            local now = ns.GetCVar(name)
            if now == nil or tostring(now) == "0" then return end
            -- Our own write echoes and the client replays saved settings after login: re-zero without extending the window.
            if (GetTime() - wroteAt) < 3 then
                ns.SetCVar(name, "0")
                return
            end
            -- The player re-enabled surnames in the game's settings: follow.
            ns.db.hideLastNames = false
            ns.db.savedSurnames = nil
            SetActive(false)
            if ns.RefreshOptionsWindow then ns.RefreshOptionsWindow() end
            return
        end
        if not Live() or (event == "NAME_PLATE_UNIT_ADDED" and not active) then return end
        if UNIT_TRIM[event] then
            QueueUnitTrim(name)
            return
        end
        -- Entering the world may lay the client's saved settings back over ours.
        if active and event == "PLAYER_ENTERING_WORLD" then ns.SurnamesOff() end
        if WATCH_EVENTS[event] then WatchAll() end
        QueueTrim()
        if chosen.party and (event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD") then
            ns.Sched.AfterPerFrame("lastNames.party", 0.3, PartyLater)
        end
    end)
end

-- Zero every surname setting, saving each original value once for restore.
function ns.SurnamesOff()
    if not (C_CVar and C_CVar.GetCVar and C_CVar.SetCVar) then return end
    ns.DbTable("savedSurnames")
    for _, name in ipairs(Known()) do
        local value = ns.GetCVar(name)
        if value ~= nil and value ~= "0" then
            if ns.db.savedSurnames[name] == nil then ns.db.savedSurnames[name] = value end
            wroteAt = GetTime()
            ns.SetCVar(name, "0")
        end
    end
end

-- Once, at logout: settings zeroed while the beta kept no saved variables (before 70009) were never given back.
-- Never while the toggle holds them off, nor on a fresh install (Core marks it done).
function ns.RepairSurnames()
    if not ns.db or ns.db.surnamesRepaired then return end
    ns.db.surnamesRepaired = true
    if ns.db.hideLastNames == true then return end
    for _, name in ipairs(Known()) do ns.TurnCVarBackOn(name) end
end

local function Apply()
    SetActive(true)
    Hook()
    ns.SurnamesOff()
    WatchAll()
end

local function Restore()
    SetActive(false)
    local saved = ns.db.savedSurnames
    ns.db.savedSurnames = nil
    if saved and C_CVar and C_CVar.SetCVar then
        wroteAt = GetTime()
        for name, value in pairs(saved) do ns.SetCVar(name, value) end
    end
    for text, unitOf in pairs(watched) do
        if not chosen[kindOf[text] or ""] then Lengthen(text, unitOf()) end
    end
end

ns.RegisterModule("hideLastNames", { apply = Apply, restore = Restore })

-- Hide last names on one frame: the same watcher and trim, that frame's names alone, and no game setting written.
local function FrameChoice(kind)
    local function On()
        chosen[kind] = true
        Hook()
        WatchAll()
        TrimAll()
    end
    local function Off()
        chosen[kind] = nil
        for text, unitOf in pairs(watched) do
            if kindOf[text] == kind and not Wanted(text) then Lengthen(text, unitOf(), true) end
        end
    end
    return { apply = On, restore = Off }
end
ns.RegisterModule("hideLastNamesParty", FrameChoice("party"))
ns.RegisterModule("hideLastNamesTarget", FrameChoice("target"))
ns.RegisterModule("hideLastNamesFocus", FrameChoice("focus"))

-- Forever's own frames write no name for you with "My Secondary Name" off (its first name split finds nothing to split
-- and returns nil), so the last unit's name stayed: yours written after it, whatever our toggle.
local SELF_FRAMES = {
    { "TargetFrame", "target", "TargetFrameContent", "TargetFrameContentMain", "Name" },
    { "TargetFrame", "targettarget", "totFrame", "Name" },
    { "FocusFrame", "focus", "TargetFrameContent", "TargetFrameContentMain", "Name" },
    { "FocusFrame", "focustarget", "totFrame", "Name" },
}

local function SelfNames()
    local info = C_PlayerInfo
    if not (info and info.ShouldDisplaySurname) or info.ShouldDisplaySurname() then return end
    local mine = UnitName("player")
    if IsSecret(mine) or type(mine) ~= "string" or mine == "" then return end
    for _, spec in ipairs(SELF_FRAMES) do
        local text = ns.Path(_G[spec[1]], select(3, unpack(spec)))
        local me = text and text:IsVisible() and UnitIsUnit(spec[2], "player")
        -- Secret first: a secret boolean may not even be tested.
        if not IsSecret(me) and me then
            local shown = text:GetText()
            if IsSecret(shown) or shown ~= mine then text:SetText(mine) end
        end
    end
end

-- A tenth of a second after the client's own writes, only while the target or focus frame shows.
for _, name in ipairs({ "TargetFrame", "FocusFrame" }) do
    if _G[name] then ns.Sched.Attach(_G[name], { name = "names.self", every = 0.1, fn = SelfNames }) end
end
