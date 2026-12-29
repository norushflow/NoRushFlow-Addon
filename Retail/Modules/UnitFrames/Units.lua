local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local addonName, UI = ...
local Style = UI.Style
local Color = Style.Color
local media = "Interface\\AddOns\\NoRushFlow\\Retail\\Media\\"
local unitFade = media .. "UnitFade.tga"
local unitInset = 8
local frames = {}
-- NoRushFlow UI: flat bars, Fira text, compact cards.
local K = UI.Kompakt

-- Use the central font preference while retaining label sizes and health colours.
function UI.UnitText(parent, size, point, x, y, r, g, b)
    local text = parent:CreateFontString(nil, "OVERLAY")
    K.Font(text, size, "")
    text:SetShadowColor(0, 0, 0, .85)
    text:SetShadowOffset(1, -1)
    text:SetPoint(point, parent, point, x, y)
    text:SetTextColor(r or .92, g or .95, b or 1)
    return text
end

-- Percent colours by remaining health. Health percentages are secret in
-- Midnight, so comparing or formatting them in Lua is barred. Instead each of
-- the three overlapping labels gets a step-curve result as its alpha: the
-- native UnitHealthPercent curve evaluation does the thresholding, the addon
-- never reads the value. Boundaries sit at the display rounding edge so 40 %
-- stays red and 41 % turns yellow.
local function alphaCurve(points)
    if not C_CurveUtil or not C_CurveUtil.CreateCurve or not Enum or not Enum.LuaCurveType then return nil end
    local curve = C_CurveUtil.CreateCurve()
    curve:SetType(Enum.LuaCurveType.Step)
    for _, point in ipairs(points) do curve:AddPoint(point[1], point[2]) end
    return curve
end
local percentAlpha = {
    low = alphaCurve({{0, 1}, {.405, 0}}),
    warn = alphaCurve({{0, 0}, {.405, 1}, {.755, 0}}),
    high = alphaCurve({{0, 0}, {.755, 1}}),
    -- Kompakt group cards: the percentage only appears below full health.
    damaged = alphaCurve({{0, 1}, {.995, 0}}),
    partyHigh = alphaCurve({{0, 0}, {.755, 1}, {.995, 0}}),
}
local function bar(parent, x, y, width, height)
    local status = CreateFrame("StatusBar", nil, parent)
    status:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    status:SetSize(width, height)
    status:SetMinMaxValues(0, 1)
    return status
end
-- Kompakt, single units: text row on top (level, name, percent) and a flat slim bar below it, without a
-- frame, plate or edge mask. Under the bar a thin power line.
local function createKompaktMeters(frame, width, height)
    local pal = K.pal
    local Model = NRF.KompaktModel
    local healthHeight, powerHeight = Model.BAR_HEIGHT, Model.POWER_HEIGHT
    local top = -(height - healthHeight - 1 - powerHeight)
    frame.health = bar(frame, 0, top, width, healthHeight)
    frame.power = bar(frame, 0, top - healthHeight - 1, width, powerHeight)
    for _, status in ipairs({frame.health, frame.power}) do
        status:SetStatusBarTexture(Style.WHITE)
        local track = status:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints(status)
        track:SetColorTexture(unpack(pal.track))
    end
    frame.kompaktFlat = true
end
-- Player, target, party and raid. The body itself is the only HP
-- gauge. The fixed left rail identifies the class, independently of health.
-- Frame dimensions, secure attributes, resource bar and all unit drivers stay.
local function fullHeight(frame, width, height, compact)
    local pal = K.pal
    local hp = bar(frame, 0, 0, width, height)
    hp:SetStatusBarTexture(Style.WHITE)
    hp:SetOrientation("HORIZONTAL")
    hp:SetReverseFill(false)
    local track = hp:CreateTexture(nil, "BACKGROUND", nil, -1)
    track:SetAllPoints(hp)
    track:SetColorTexture(unpack(pal.track))
    local rail = hp:CreateTexture(nil, "OVERLAY", nil, 1)
    rail:SetPoint("TOPLEFT")
    rail:SetPoint("BOTTOMLEFT", hp, "BOTTOMLEFT", 0, 3)
    rail:SetWidth(3)
    local inset = compact and 1 or 0
    local power = bar(frame, inset, 2 + inset - height, width-2*inset, 2)
    power:SetFrameLevel(hp:GetFrameLevel()+1)
    power:SetStatusBarTexture(Style.WHITE)
    local empty = power:CreateTexture(nil, "BACKGROUND")
    empty:SetAllPoints(power)
    empty:SetColorTexture(unpack(pal.track))
    frame.health, frame.power, frame.classRail = hp, power, rail
end

local function classTint(frame, r, g, b)
    if not (UI.Public(r) and UI.Public(g) and UI.Public(b)
        and type(r) == "number" and type(g) == "number" and type(b) == "number") then
        r, g, b = unpack(K.pal.accent)
    end
    if frame.lastR == r and frame.lastG == g and frame.lastB == b then return end
    frame.classRail:SetColorTexture(r, g, b, 1)
    frame.health:SetStatusBarColor(NRF.Mondstahl.HealthTint(r, g, b))
    frame.lastR, frame.lastG, frame.lastB = r, g, b
end

-- A small dark backing under the warning only. Each mark and its number
-- receive the same native curve value, never branch on a health percentage.
local function warnBacking(overlay, point, x, y, width, height)
    local bg = overlay:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(width, height)
    bg:SetPoint(point, overlay, point, x + 2, y + (point == "TOPRIGHT" and 1 or -1))
    bg:SetColorTexture(unpack(K.pal.track))
    bg:SetAlpha(0)
    return bg
end

local function levelText(frame, unit)
    local level = UnitLevel(unit)
    if not UI.Public(level) or type(level) ~= "number" then frame.level:SetText(""); return end
    frame.level:SetText(level > 0 and tostring(level) or "??")
end
-- Bar colour of a single unit in Kompakt: your own class colour (mint without one), mint for friendly
-- units, class colour for other players, red for attackable units, green for the pet.
local function kompaktColor(unit, color)
    local pal = K.pal
    if unit == "pet" then return pal.pet[1], pal.pet[2], pal.pet[3] end
    if unit == "player" then
        if color then return color.r, color.g, color.b end
        return pal.accent[1], pal.accent[2], pal.accent[3]
    end
    if color then return color.r, color.g, color.b end
    local attack = UnitCanAttack and UnitCanAttack("player", unit)
    local hostile = (UI.Public(attack) and attack) or (not UI.Public(attack) and (unit == "target" or unit == "focus"))
        or unit:match("^boss") ~= nil
    local pick = hostile and pal.hostile or pal.accent
    return pick[1], pick[2], pick[3]
end
local function update(frame, event)
    local unit = frame.unit
    -- The targettarget alias can change between polls; always refresh it fully.
    if unit == "targettarget" then event = nil end
    -- Maximum/resource-type changes still refresh both bars (e.g. shapeshifts).
    local healthChanged = event ~= "UNIT_POWER_UPDATE"
    -- Health and power may be secret in Midnight: pass straight to native widgets.
    if healthChanged then
        local maximum, health = UnitHealthMax(unit), UnitHealth(unit)
        frame.health:SetMinMaxValues(0, maximum)
        frame.health:SetValue(health)
    end
    if event ~= "UNIT_HEALTH" then
        frame.power:SetMinMaxValues(0, UnitPowerMax(unit))
        frame.power:SetValue(UnitPower(unit))
    end
    frame.name:SetText(UnitName(unit))
    if frame.level then levelText(frame, unit) end
    if healthChanged and UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
        -- Pass the value straight to the widget. Midnight renders protected
        -- numbers there; reading or formatting them ourselves is what is barred.
        local percent = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
        frame.percent:SetFormattedText("%.0f%%", percent)
        if frame.percentDamaged then frame.percent:SetAlpha(UnitHealthPercent(unit, true, frame.percentDamaged)) end
        if frame.percentWarn and percentAlpha.warn then
            local low, warn = UnitHealthPercent(unit, true, percentAlpha.low), UnitHealthPercent(unit, true, percentAlpha.warn)
            frame.percentWarn:SetFormattedText(frame.warnBack and "! %.0f%%" or "%.0f%%", percent)
            frame.percentLow:SetFormattedText(frame.lowBack and "!! %.0f%%" or "%.0f%%", percent)
            frame.percentLow:SetAlpha(low)
            frame.percentWarn:SetAlpha(warn)
            if frame.warnBack then
                frame.warnBack:SetAlpha(warn)
                frame.lowBack:SetAlpha(low)
            end
            frame.percent:SetAlpha(UnitHealthPercent(unit, true, frame.partyHigh or percentAlpha.high))
        end
    end
    local _, class = UnitClass(unit)
    local color = UI.Public(class) and class and RAID_CLASS_COLORS[class]
    if frame.raidCard then
        UI.SetRaidClass(frame, color)
    elseif frame.classRail then
        classTint(frame, kompaktColor(unit, color))
    elseif frame.kompaktFlat then
        local r, g, b = kompaktColor(unit, color)
        frame.health:SetStatusBarColor(r, g, b)
        -- The level wears the colour of the bar (mint for you, red for enemies, class colour for players).
        if frame.level then frame.level:SetTextColor(r, g, b) end
        if unit == "player" then frame.name:SetTextColor(r, g, b) end
    end
    local _, token = UnitPowerType(unit)
    local powerColor = UI.Public(token) and token and PowerBarColor[token]
    if powerColor then frame.power:SetStatusBarColor(powerColor.r, powerColor.g, powerColor.b)
    else frame.power:SetStatusBarColor(.15, .55, 1) end
    if frame.role then
        local role = UnitGroupRolesAssigned(unit)
        if UI.Public(role) then
            frame.role:SetText(role == "TANK" and "T" or role == "HEALER" and "+" or "")
        else frame.role:SetText("") end
    end
end
local function textOverlay(frame)
    local overlay = CreateFrame("Frame", nil, frame)
    overlay:SetAllPoints(frame)
    overlay:SetFrameLevel(frame.health:GetFrameLevel()+2)
    return overlay
end

-- Raid B shares the party HP treatment, but retains plain percentages and
-- compact role labels. Only the live button binds a unit and private auras.
function UI.CreateRaidCard(frame, width, height)
    frame.raidCard = true
    fullHeight(frame, width, height, true)
    local overlay = textOverlay(frame)
    local size = K.Size("group")
    -- Reserve the bottom row for private auras and percentage at large fonts.
    local nameSize = math.min(size, 14)
    local row = math.ceil(nameSize * 1.3)
    frame.role = UI.UnitText(overlay, nameSize, "TOPLEFT", 4, -5, unpack(K.pal.muted))
    frame.role:SetHeight(row)
    frame.role:SetJustifyV("MIDDLE")
    frame.name = UI.UnitText(overlay, nameSize, "TOPLEFT", 4, -5, unpack(K.pal.ink))
    frame.name:SetHeight(row)
    frame.name:SetJustifyV("MIDDLE")
    frame.name:ClearAllPoints()
    frame.name:SetPoint("LEFT", frame.role, "RIGHT", 1, 0)
    frame.name:SetPoint("RIGHT", overlay, "RIGHT", -3, 0)
    frame.name:SetWordWrap(false)
    frame.name:SetJustifyH("LEFT")
    frame.percent = UI.UnitText(overlay, math.min(size, 13), "BOTTOMRIGHT", -3, 6, unpack(K.pal.ink))
    frame.percentDamaged = percentAlpha.damaged
    return overlay
end

function UI.SetRaidClass(frame, color)
    if color then classTint(frame, color.r, color.g, color.b)
    else classTint(frame, unpack(K.pal.accent)) end
end

local function createDisplay(frame, width, height, compact, full, nameSize, percentSize)
    if compact and not full then
        UI.CreateRaidCard(frame, width, height)
        return
    end
    if full then
        fullHeight(frame, width, height, compact)
    else
        createKompaktMeters(frame, width, height)
    end
    local overlay = textOverlay(frame)
    nameSize = compact and K.Size("group") or nameSize
    if full and compact then nameSize = math.min(nameSize, 14) end
    percentSize = compact and K.Size("group") or percentSize
    if full and compact then
        -- The two fixed rows fit the existing 84 x 46 click target even at
        -- large font settings. Keep the private aura strip at bottom left clear.
        percentSize = math.min(percentSize, 13)
        frame.role = UI.UnitText(overlay, nameSize, "TOPLEFT", 5, -4, unpack(K.pal.ink))
        frame.name = UI.UnitText(overlay, nameSize, "TOPLEFT", 14, -4, unpack(K.pal.ink))
        frame.name:SetWidth(width-16)
    elseif full then
        frame.level = UI.UnitText(overlay, nameSize, "TOPLEFT", 7, -1, unpack(K.pal.ink))
        local left = 8 + math.ceil(nameSize * 1.7)
        frame.name = UI.UnitText(overlay, nameSize, "TOPLEFT", left, -1, unpack(K.pal.ink))
        frame.name:SetWidth(width - left - math.ceil(percentSize * 3.6) - 12)
    else
        -- Level and name share the left of the text row, the percentage sits right.
        frame.level = UI.UnitText(overlay, K.Size("level"), "TOPLEFT", 0, -1, unpack(K.pal.muted))
        frame.name = UI.UnitText(overlay, nameSize, "TOPLEFT", 0, -1, unpack(K.pal.ink))
        frame.name:ClearAllPoints()
        frame.name:SetPoint("LEFT", frame.level, "RIGHT", 5, 0)
        frame.name:SetWidth(width - 62)
    end
    frame.name:SetWordWrap(false)
    frame.name:SetJustifyH("LEFT")
    local point, x, y
    if compact then point, x, y = "BOTTOMRIGHT", -3, 6 else point, x, y = "TOPRIGHT", 0, -1 end
    if full and not compact then x = -6 end
    frame.percent = UI.UnitText(overlay, percentSize, point, x, y, unpack(K.pal.ink))
    if full and percentAlpha.warn and percentAlpha.low and percentAlpha.high then
        if compact then frame.partyHigh = percentAlpha.partyHigh end
        frame.percentWarn = UI.UnitText(overlay, percentSize, point, x, y, unpack(K.pal.warning))
        frame.percentLow = UI.UnitText(overlay, percentSize, point, x, y, unpack(K.pal.danger))
        local w = compact and 41 or math.ceil(percentSize * 3.4)
        local h = math.ceil(percentSize * 1.25) + 1
        frame.warnBack = warnBacking(overlay, point, x, y, w, h)
        frame.lowBack = warnBacking(overlay, point, x, y, w, h)
        -- Preserve the warning object and its secret alpha curve. Only the
        -- yellow party backing stays hidden. UnitText already casts a shadow.
        if compact then frame.warnBack:Hide() end
    elseif percentAlpha.warn then
        frame.percentWarn = UI.UnitText(overlay, percentSize, point, x, y, 1, .82, .1)
        frame.percentLow = UI.UnitText(overlay, percentSize, point, x, y, .92, .12, .09)
    end
end
local function unitFrame(unit, width, height, compact, parent, nameSize, percentSize)
    local frame = CreateFrame("Button", "AzerothBuddyUI_"..unit..(compact and "Group" or ""), parent, "SecureUnitButtonTemplate")
    frame.unit = unit
    frame:SetSize(width, height)
    frame:SetAttribute("unit", unit)
    frame:SetAttribute("type1", "target")
    frame:SetAttribute("type2", "togglemenu")
    frame:RegisterForClicks("AnyUp")
    local full = NRF.Mondstahl and (unit == "player" or unit == "target" or unit:match("^party%d+$"))
    createDisplay(frame, width, height, compact, full, nameSize, percentSize)
    if compact then UI.CreateGroupDebuffs(frame) end
    frame:SetScript("OnEnter", function(self)
        UI.ShowUnitTooltip(self, compact)
    end)
    frame:SetScript("OnLeave", UI.HideUnitTooltip)
    frame:SetScript("OnEvent", update)
    for _, event in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_CONNECTION"}) do
        frame:RegisterUnitEvent(event, unit)
    end
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("GROUP_ROSTER_UPDATE")
    if unit == "target" or unit == "targettarget" then frame:RegisterEvent("PLAYER_TARGET_CHANGED") end
    if unit == "focus" then frame:RegisterEvent("PLAYER_FOCUS_CHANGED") end
    if unit:match("^boss") then frame:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT") end
    if unit == "targettarget" then
        frame:RegisterUnitEvent("UNIT_TARGET", "target")
        -- Ziel-des-Ziels ändert sich auch ohne PLAYER_TARGET_CHANGED. Statt
        -- eines dauerhaften OnUpdate läuft ein 0,2-s-Ticker nur bei sichtbarer
        -- Anzeige; Poll bleibt der testbare Einzelabruf.
        local poll
        local function stopPoll()
            if poll and poll.Cancel then pcall(poll.Cancel, poll) end
            poll = nil
        end
        local function syncPoll()
            if not frame:IsShown() then stopPoll(); return end
            if poll then return end
            poll = C_Timer.NewTicker(.2, function() update(frame) end)
        end
        frame.Poll = function() update(frame) end
        frame.SyncPoll = syncPoll
        frame:SetScript("OnShow", syncPoll)
        frame:SetScript("OnHide", stopPoll)
    end
    frames[#frames+1] = frame
    return frame
end
local function auraAccessAllowed()
    -- Check BEFORE calling the restricted API, not after receiving its result.
    -- On builds without the predicate, do not guess whether access is permitted.
    if InCombatLockdown() then return false end
    if not C_Secrets or not C_Secrets.ShouldAurasBeSecret then return false end
    local restricted = C_Secrets.ShouldAurasBeSecret()
    return UI.Public(restricted) and not restricted
end
local function addAuras(parent, unit, count, size, filter, offset, inset)
    if not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then return end
    -- These are unprotected children: aura visibility never controls the unit button.
    local host = CreateFrame("Frame", nil, parent)
    host:SetSize(count*(size+2), size)
    host:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", inset or 0, offset)
    local icons = {}
    for i=1,count do
        local icon = CreateFrame("Frame", nil, host)
        icon:SetSize(size, size)
        icon:SetPoint("LEFT", host, "LEFT", (i-1)*(size+2), 0)
        icon.image = icon:CreateTexture(nil, "ARTWORK")
        icon.image:SetAllPoints()
        icon.image:SetTexCoord(.07, .93, .07, .93)
        Style.Border(icon, filter == "HARMFUL" and K.pal.rimHarm or K.pal.rim, "OVERLAY")
        icon:EnableMouse(true)
        icon:SetScript("OnEnter", function(self)
            if not auraAccessAllowed() then UI.HideUnitTooltip(self); return end
            UI.ShowAuraTooltip(self, unit, i, filter)
        end)
        icon:SetScript("OnLeave", UI.HideUnitTooltip)
        icons[i] = icon
    end
    local function refresh()
        if not auraAccessAllowed() then
            for _, icon in ipairs(icons) do icon:Hide() end
            return
        end
        for i, icon in ipairs(icons) do
            local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, filter)
            if UI.Public(aura) and aura then
                icon.image:SetTexture(aura.icon)
                icon:Show()
            else
                icon:Hide()
            end
        end
    end
    host:RegisterUnitEvent("UNIT_AURA", unit)
    host:RegisterEvent("PLAYER_ENTERING_WORLD")
    host:RegisterEvent("PLAYER_REGEN_DISABLED")
    host:RegisterEvent("PLAYER_REGEN_ENABLED")
    host:RegisterEvent("ENCOUNTER_START")
    host:RegisterEvent("ENCOUNTER_END")
    -- Encounter-/Kampf-/PvP-Einschränkungen können sich ohne UNIT_AURA ändern.
    -- Statt eines dauerhaften OnUpdate löst jedes registrierte Ereignis genau
    -- einen kurzen Nachlauf aus, der sich danach selbst beendet.
    local followUp
    local function onAuraEvent()
        refresh()
        if followUp then return end
        followUp = true
        C_Timer.After(.5, function()
            followUp = nil
            refresh()
        end)
    end
    host.RefreshAuras = refresh
    host:RegisterEvent("GROUP_ROSTER_UPDATE")
    if unit == "target" then host:RegisterEvent("PLAYER_TARGET_CHANGED") end
    if unit == "focus" then host:RegisterEvent("PLAYER_FOCUS_CHANGED") end
    if unit:match("^boss") then host:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT") end
    host:SetScript("OnEvent", onAuraEvent)
    refresh()
end
-- Size and spacing of one group or raid cell at scale 1 (RaidTest draws the same cells).
do
    local Model = NRF.KompaktModel
    UI.GroupCell = {width = Model.CARD_WIDTH, height = Model.CARD_HEIGHT, scale = 1, partyScale = 1.1, -- party cards only
        stepX = Model.CARD_WIDTH + Model.CARD_GAP, stepY = Model.CARD_HEIGHT + Model.CARD_GAP}
end
function UI.CreateUnits()
    -- Stable anchor for the three action rows, independent of target visibility.
    UI.combatAnchor = CreateFrame("Frame", nil, UIParent)
    UI.combatAnchor:SetSize(264, 112)
    -- Secure group/raid buttons depend on this static layout frame, never on
    -- the cast bar whose visibility changes during combat.
    UI.playerCastAnchor = CreateFrame("Frame", nil, UIParent)
    UI.playerCastAnchor:SetSize(264, 18)
    -- Kompakt: 300 wide player/target (text row + slim bar, height follows the font), 240 focus/boss,
    -- 150 pet/target of target.
    local bigW, bigH, bigName, bigValue = 300, 46, 20, 19
    local midW, midH, midName, midValue = 240, 38, 15, 14
    local smallW, smallH, smallName, smallValue = 148, 28, 12, 11
    local auraSize, harmfulRow = 15, -22
    do
        local Model = NRF.KompaktModel
        -- 12 % of the screen width (the reference: player 34-46 %, target 54-66 %).
        bigW = math.max(260, math.min(360, math.floor(UIParent:GetWidth() * .12 + .5)))
        bigName, bigValue = K.Size("name"), K.Size("value")
        midW, midName, midValue = 240, K.Size("name") - 2, K.Size("value") - 2
        smallW, smallName, smallValue = 150, K.Size("small"), K.Size("small")
        bigH, midH, smallH = Model.UnitHeight(bigName), Model.UnitHeight(midName), Model.UnitHeight(smallName)
        auraSize, harmfulRow = 16, -24
    end
    UI.player = unitFrame("player", bigW, bigH, false, UIParent, bigName, bigValue)
    UI.target = unitFrame("target", bigW, bigH, false, UIParent, bigName, bigValue)
    UI.targettarget = unitFrame("targettarget", smallW, smallH, false, UIParent, smallName, smallValue)
    RegisterStateDriver(UI.targettarget, "visibility", "[petbattle] hide; [@targettarget,exists] show; hide")
    UI.focus = unitFrame("focus", midW, midH, false, UIParent, midName, midValue)
    RegisterStateDriver(UI.focus, "visibility", "[petbattle] hide; [@focus,exists] show; hide")
    addAuras(UI.focus, "focus", 10, auraSize, "HARMFUL", -3)
    UI.bossAnchor = CreateFrame("Frame", nil, UIParent)
    UI.bossAnchor:SetSize(midW, (MAX_BOSS_FRAMES or 5)*88)
    UI.bosses = {}
    for i=1,MAX_BOSS_FRAMES or 5 do
        local unit = "boss"..i
        local boss = unitFrame(unit, midW, midH, false, UI.bossAnchor, midName, midValue)
        boss:SetPoint("TOPLEFT", UI.bossAnchor, "TOPLEFT", 0, -(i-1)*88)
        RegisterStateDriver(boss, "visibility", "[petbattle] hide; [@"..unit..",exists] show; hide")
        addAuras(boss, unit, 10, auraSize, "HARMFUL", -3)
        UI.bosses[i] = boss
    end
    UI.pet = unitFrame("pet", smallW, smallH, false, UIParent, smallName, smallValue)
    RegisterStateDriver(UI.pet, "visibility", "[petbattle] hide; [vehicleui] hide; [@pet,exists] show; hide")
    addAuras(UI.target, "target", 12, auraSize, "HELPFUL", -4, 0)
    addAuras(UI.target, "target", 12, auraSize, "HARMFUL", harmfulRow)
    RegisterStateDriver(UI.player, "visibility", "[petbattle] hide; [vehicleui] hide; show")
    RegisterStateDriver(UI.target, "visibility", "[petbattle] hide; [@target,exists] show; hide")
    if uiDB.groupFrames ~= false then
        UI.group = CreateFrame("Frame", "AzerothBuddyUIGroup", UIParent)
        local cell = UI.GroupCell
        UI.group:SetSize(cell.width*cell.partyScale, (5*cell.stepY - 3)*cell.partyScale)
        local units = {"party1", "party2", "party3", "party4", "player"}
        for i, unit in ipairs(units) do
            local frame = unitFrame(unit, cell.width, cell.height, true, UI.group, 10, 11)
            frame:SetScale(cell.partyScale)
            -- One column of five, the player's own card at the bottom.
            frame:SetPoint("TOPLEFT", UI.group, "TOPLEFT", 0, -(i-1)*cell.stepY)
            RegisterStateDriver(frame, "visibility", "[petbattle] hide; [vehicleui] hide; [group:raid] hide; [group:party,@"..unit..",exists] show; hide")
        end
        -- Own raid grid; debuffs are rendered by Blizzard's private containers,
        -- without per-member aura queries or addon refresh timers.
        UI.raidAnchor = CreateFrame("Frame", "AzerothBuddyUIRaid", UIParent)
        UI.raidAnchor:SetSize(cell.width, 4*cell.stepY + cell.height)
        UI.raid = {}
        for i = 1, 40 do
            local unit = "raid"..i
            local frame = unitFrame(unit, cell.width, cell.height, true, UI.raidAnchor, 10, 11)
            frame:SetScale(cell.scale)
            RegisterStateDriver(frame, "visibility", "[petbattle] hide; [vehicleui] hide; [group:raid,@"..unit..",exists] show; hide")
            UI.raid[i] = frame
        end
    end
    for _, frame in ipairs(frames) do update(frame) end
end
function UI.PositionUnits()
    local h = UIParent:GetHeight()
    -- Align unit centres with the upper action row (38 above block centre).
    -- Each unit frame keeps a 20-point gap to the central action block.
    do
        -- Player left and target right of the screen centre (bottoms at 27.5 % of the height), the group
        -- cards stand in one column above the player bar and the raid grid hangs from the same corner.
        local w = UIParent:GetWidth()
        UI.Anchor(UI.combatAnchor, "combatOrigin", "BOTTOM", 0, h*.275)
        UI.Anchor(UI.player, "player", "BOTTOMRIGHT", -w*.04, 0, UI.combatAnchor, "BOTTOM")
        UI.Anchor(UI.target, "target", "BOTTOMLEFT", w*.04, 0, UI.combatAnchor, "BOTTOM")
        if UI.group then
            -- One column above the player bar: left edges aligned, the bottom card just above the pet row.
            -- One card column further left (the raid grid hangs from the same corner and grows left).
            -- Hand-set offset (/nrf ui kompakt gruppe, 0 by default): x positive = right, y positive = up. The raid grid
            -- hangs from the same corner, so it moves with it.
            local offsetX, offsetY = NRF.KompaktModel.GroupOffset(uiDB)
            UI.Anchor(UI.group, "group", "BOTTOMLEFT", -UI.GroupCell.stepX + offsetX, 66 + offsetY, UI.player, "TOPLEFT")
            UI.raidAnchor:ClearAllPoints()
            -- From the column's bottom left corner, so the party scale does not move or resize the raid grid.
            UI.raidAnchor:SetPoint("TOPRIGHT", UI.group, "BOTTOMLEFT", UI.GroupCell.width, 5*UI.GroupCell.stepY - 3)
            UI.PositionRaid()
        end
    end
    UI.targettarget:ClearAllPoints()
    -- Above the target's cast bar, which ends 33 above the target (5 gap, 28 high).
    UI.targettarget:SetPoint("BOTTOMRIGHT", UI.target, "TOPRIGHT", 0, 41)
    UI.Anchor(UI.bossAnchor, "bosses", "TOPRIGHT", -390, -410)
    if uiDB.positions.focus then
        UI.Anchor(UI.focus, "focus", "TOPRIGHT", -390, -314)
    else
        UI.focus:ClearAllPoints()
        UI.focus:SetPoint("BOTTOMLEFT", UI.bossAnchor, "TOPLEFT", 0, 58)
    end
    UI.pet:ClearAllPoints()
    UI.pet:SetPoint("BOTTOMLEFT", UI.player, "TOPLEFT", 0, 32)
end
-- Both the fixed secure slots and the temporary preview grow left from
-- the same top-right corner. Never move a secure slot during combat.
function UI.PlaceRaidCell(frame, anchor, index)
    local column, row = math.floor((index-1)/5), (index-1)%5
    frame:ClearAllPoints()
    frame:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", -column*UI.GroupCell.stepX, -row*UI.GroupCell.stepY)
end
function UI.RaidSlotScale(count)
    if not UI.Public(count) or type(count) ~= "number" then return nil end
    count = math.max(1, math.min(40, math.floor(count)))
    return 1 -- five per column, eight columns still fit left of the player bar
end
function UI.PositionRaid()
    if not UI.raid then return end
    if not UI.raidSlotsPlaced then
        if InCombatLockdown() then return end
        UI.raidSlotsPlaced = true
        for i, frame in ipairs(UI.raid) do
            UI.PlaceRaidCell(frame, UI.raidAnchor, i)
        end
    end
    if InCombatLockdown() then return end
    local scale = UI.RaidSlotScale(GetNumGroupMembers())
    if not scale or UI.raidSlotScale == scale then return end
    UI.raidSlotScale = scale
    UI.raidAnchor:SetSize(UI.GroupCell.width, 4*UI.GroupCell.stepY + UI.GroupCell.height)
    for _, frame in ipairs(UI.raid) do frame:SetScale(scale) end
end
end)
