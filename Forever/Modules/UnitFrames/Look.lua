local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI = ...
local Style = UI.Style
local look = Style.look
if not look then return end
-- The units of the Forever look (zentrale #42), measured from the approved draft: 2048 pixels there are 2867 units here.
-- Units.lua owns the secure buttons, their events and places; this file only draws. Health and power may be secret:
-- they go straight to native widgets, and the client picks the colour through a step curve.
local Label, Fit = Style.Label, Style.Fit

local function curve(points)
    if not C_CurveUtil or not C_CurveUtil.CreateCurve or not Enum or not Enum.LuaCurveType then return nil end
    local c = C_CurveUtil.CreateCurve()
    c:SetType(Enum.LuaCurveType.Step)
    for _, point in ipairs(points) do c:AddPoint(point[1], point[2]) end
    return c
end
-- Up to 35 % urgent, below 60 % a warning. A group cell shows its number up to 85 %, above that the line says enough.
local bands = {
    {key = "percentLow", color = look.urgent, curve = curve({{0, 1}, {.355, 0}})},
    {key = "percentWarn", color = look.warn, curve = curve({{0, 0}, {.355, 1}, {.595, 0}})},
    {key = "percent", color = look.ink, curve = curve({{0, 0}, {.595, 1}}), cell = curve({{0, 0}, {.595, 1}, {.855, 0}})},
}
local hurt, well = curve({{0, 1}, {.855, 0}}), curve({{0, 0}, {.855, 1}})

local function public(fn, ...)
    if not fn then return end
    local ok, value = pcall(fn, ...)
    if ok and UI.Public(value) then return value end
end

local function line(parent, x, y, width, height)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    bar:SetSize(width, height)
    bar:SetMinMaxValues(0, 1)
    bar:SetStatusBarTexture(Style.WHITE)
    return bar
end
-- The dark rest of a line and the bright edge at its end.
local function finish(bar)
    local rest = bar:CreateTexture(nil, "BACKGROUND")
    rest:SetAllPoints(bar)
    rest:SetColorTexture(unpack(look.track))
    local fill, tick = bar:GetStatusBarTexture(), bar:CreateTexture(nil, "OVERLAY", nil, 2)
    tick:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    tick:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    tick:SetWidth(1)
    tick:SetColorTexture(unpack(look.tick))
    return bar
end

local function value(bar, maximum, current)
    bar:SetMinMaxValues(0, maximum)
    bar:SetValue(current)
end

-- alone: the room for the name where no resource stands beside it, as on the target.
-- text: the centre of the text row below the top edge. Smaller type sits lower to share the base line.
local FACE = {
    primary = {width = 318, height = 48, text = 13, life = 35, lifeHeight = 7, power = 45.5, powerHeight = 2.5,
        name = 22, info = 16, percent = 22, sign = 17, limit = 98, alone = 226},
    middle = {width = 240, height = 36, text = 11, life = 26, lifeHeight = 5, power = 34, powerHeight = 2,
        name = 17, info = 13, percent = 17, sign = 13, limit = 71},
    small = {width = 148, height = 28, text = 8, life = 24, lifeHeight = 4, name = 16, percent = 15.5, sign = 12, limit = 92},
}
local function drop(face, size) return -face.text - (face.name - size) * .36 end

local function relationColor(unit, base)
    if base == Style.Color.success then return look.friendly end
    if base == Style.Color.muted then return look.other end
    local reaction = not unit:match("^boss") and UnitReaction and UnitReaction(unit, "player")
    return UI.Public(reaction) and reaction == 4 and look.neutral or look.hostile
end

local function percent(frame, unit, maximum)
    if not UnitHealthPercent or not CurveConstants or not CurveConstants.ScaleTo100 then return end
    local number = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
    for _, band in ipairs(bands) do
        local text = frame[band.key]
        if text then
            text:SetFormattedText("%.0f", number)
            local step = frame.cell and band.cell or band.curve
            if step then
                local alpha = UnitHealthPercent(unit, true, step)
                text:SetAlpha(alpha)
                if text.sign then text.sign:SetAlpha(alpha) end
            end
        end
    end
end

local function power(frame, unit)
    local maximum, current = UnitPowerMax(unit), UnitPower(unit)
    value(frame.power, maximum, current)
    local _, token = UnitPowerType(unit)
    local known = UI.Public(token)
    local mana = known and token == "MANA"
    local color = known and not mana and token and PowerBarColor[token]
    if color then frame.power:SetStatusBarColor(color.r, color.g, color.b)
    else frame.power:SetStatusBarColor(unpack(look.mana)) end
    local plain = UI.Public(maximum)
    local empty = plain and maximum == 0
    frame.power:SetAlpha(empty and 0 or 1)
    if not frame.powerText then return end
    frame.powerText:SetTextColor(unpack(mana and look.readout or look.linen))
    if empty then frame.powerText:SetText("")
    -- The word only next to short numbers: long ones need its room.
    elseif mana and unit == "player" and MANA and plain and maximum < 1000 then
        frame.powerText:SetFormattedText("%d / %d %s", current, maximum, MANA)
    else frame.powerText:SetFormattedText("%d / %d", current, maximum) end
end

local function updateUnit(frame, event)
    local unit = frame.unit
    -- The targettarget alias can change between polls; always refresh it fully.
    if unit == "targettarget" then event = nil end
    if event ~= "UNIT_POWER_UPDATE" then
        value(frame.health, UnitHealthMax(unit), UnitHealth(unit))
        percent(frame, unit)
    end
    if frame.power and event ~= "UNIT_HEALTH" then power(frame, unit) end
    if event == "UNIT_HEALTH" or event == "UNIT_POWER_UPDATE" then return end
    frame.name:SetText(UnitName(unit))
    Fit(frame.name, frame.limit)
    local base = UI.UnitRelation(unit)
    local class = base == Style.Color.success and NRF.UnitClassColor(unit == "pet" and "player" or unit)
    if class then frame.health:SetStatusBarColor(class.r, class.g, class.b)
    else frame.health:SetStatusBarColor(unpack(relationColor(unit, base))) end
    if frame.level then
        local level = UnitLevel and UnitLevel(unit)
        local shown = UI.Public(level) and type(level) == "number"
        frame.level:SetText(shown and (level > 0 and tostring(level) or "??") or "")
    end
end

-- Player, target, focus, bosses, pet and the target's target.
function UI.LookSize(unit)
    return unit == "pet" or unit == "targettarget" and FACE.small or (unit == "player" or unit == "target") and FACE.primary or FACE.middle
end
function UI.LookFrame(frame, unit)
    local face = UI.LookSize(unit)
    if unit == "pet" then face = FACE.small end
    local width = face.width
    frame:SetSize(width, face.height)
    look.Ground(frame, "Shade", look.shade, face == FACE.small and 17 or 22, face == FACE.small and 14 or 13)
    frame.health = finish(line(frame, 0, -face.life, width, face.lifeHeight))
    -- The target shows no resource, neither line nor numbers: its name takes that room (zentrale #53).
    local resource = unit ~= "target"
    if face.power and resource then frame.power = finish(line(frame, 0, -face.power, width, face.powerHeight)) end
    local overlay = CreateFrame("Frame", nil, frame)
    overlay:SetAllPoints(frame)
    overlay:SetFrameLevel(frame.health:GetFrameLevel() + 2)
    local start = 0
    if unit == "target" then
        look.Shape(overlay, "Diamond", 9, look.gold):SetPoint("CENTER", overlay, "TOPLEFT", 4, -face.text)
        start = 17
    end
    frame.limit = (resource and face.limit or face.alone) - start
    frame.name = Label(overlay, face.name)
    frame.name:SetPoint("LEFT", overlay, "TOPLEFT", start, -face.text)
    frame.name:SetJustifyH("LEFT")
    for _, band in ipairs(bands) do
        if band.curve or band.key == "percent" then
            local sign = Label(overlay, face.sign, band.color)
            sign:SetPoint("RIGHT", overlay, "TOPRIGHT", 0, drop(face, face.sign))
            sign:SetText("%")
            local number = Label(overlay, face.percent, band.color)
            number:SetPoint("RIGHT", overlay, "TOPRIGHT", -face.sign * .9 - 1, drop(face, face.percent))
            number.sign = sign
            frame[band.key] = number
        end
    end
    if face.info then
        frame.level = Label(overlay, face.info, look.linen)
        frame.level:SetPoint("LEFT", frame.name, "RIGHT", face.info * .5, -(face.name - face.info) * .36)
        if resource then
            -- The room for "100 %" is fixed: a width must never depend on a restricted number.
            frame.powerText = Label(overlay, face.info, look.readout)
            frame.powerText:SetPoint("RIGHT", overlay, "TOPRIGHT", -face.percent * 1.72 - face.sign - 8, drop(face, face.info))
            frame.powerText:SetJustifyH("RIGHT")
        end
    end
    frame.LookUpdate = updateUnit
end

-- One member of a group or raid: name and sign, the number when hurt, one line. The secure button around it is larger.
local CELL = {
    party = {x = 4, width = 76, text = 17, life = 31, lifeHeight = 5, name = 15, number = 15, low = 16.5, mark = 43, aura = 37, state = 31},
    raid = {x = 4, width = 76, text = 9, life = 21.5, lifeHeight = 4.5, name = 14.5, number = 14, low = 15, mark = 30, aura = 27, state = 24},
}
local ROW = 4 * 90 + 84 -- five cells side by side
UI.LookCells = {row = ROW, party = {width = 84, height = 56, step = 90}, raid = {width = 84, height = 34, step = 90, row = 35, block = 474}}

-- Two copies of name and sign: the short one stands while the number is shown. The client chooses by the health.
local function identity(body, face, limit)
    local copy = CreateFrame("Frame", nil, body)
    copy:SetAllPoints(body)
    copy:SetFrameLevel(body:GetFrameLevel() + 4)
    copy.limit = limit
    copy.name = Label(copy, face.name)
    copy.name:SetPoint("LEFT", copy, "TOPLEFT", face.x, -face.text)
    copy.name:SetJustifyH("LEFT")
    copy.signs = {TANK = look.Shape(copy, "Shield", 11, look.sign), HEALER = look.Shape(copy, "Cross", 11, look.sign)}
    for _, sign in pairs(copy.signs) do
        sign:SetPoint("LEFT", copy.name, "RIGHT", 4, 0)
        sign:Hide()
    end
    return copy
end

local function writeIdentity(frame, name, role, color)
    for _, copy in ipairs(frame.identity) do
        copy.name:SetText(name)
        copy.name:SetTextColor(unpack(frame.down and look.down or look.ink))
        Fit(copy.name, copy.limit - (copy.signs[role] and 15 or 0))
        for key, sign in pairs(copy.signs) do sign:SetShown(key == role) end
    end
    if color then frame.health:SetStatusBarColor(color.r, color.g, color.b)
    else frame.health:SetStatusBarColor(unpack(look.friendly)) end
end

-- down: the text instead of the line, for the dead and the offline.
local function writeDown(frame, down)
    frame.down = down
    frame.state:SetText(down or "")
    frame.lines:SetAlpha(down and 0 or 1)
    frame.numbers:SetAlpha(down and 0 or 1)
end

local function updateCell(frame, event)
    if event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then return end
    local unit = frame.unit
    local offline = public(UnitIsConnected, unit) == false
    local down = offline and (PLAYER_OFFLINE or "Offline") or public(UnitIsDeadOrGhost, unit) and (DEAD or "Dead") or nil
    local changed = down ~= frame.down
    if changed then writeDown(frame, down) end
    local maximum, current = UnitHealthMax(unit), UnitHealth(unit)
    value(frame.health, maximum, current)
    for _, tint in ipairs(frame.tints) do
        value(tint, maximum, current)
        tint:SetAlpha(tint.curve and UnitHealthPercent and UnitHealthPercent(unit, true, tint.curve) or 0)
    end
    percent(frame, unit)
    if hurt and UnitHealthPercent and not down then
        frame.identity[1]:SetAlpha(UnitHealthPercent(unit, true, well))
        frame.identity[2]:SetAlpha(UnitHealthPercent(unit, true, hurt))
    else
        frame.identity[1]:SetAlpha(1)
        frame.identity[2]:SetAlpha(0)
    end
    if UnitGetIncomingHeals then
        local ok, amount = pcall(UnitGetIncomingHeals, unit)
        if not ok or (UI.Public(amount) and not amount) then amount = 0 end
        value(frame.heal, maximum, amount)
    end
    if event == "UNIT_HEALTH" and not changed then return end
    writeIdentity(frame, UnitName(unit), public(UnitGroupRolesAssigned, unit), NRF.UnitClassColor(unit))
    if unit ~= "player" and UnitInRange then
        local body = frame.body
        local ok, near, checked = pcall(UnitInRange, unit)
        if not ok then body:SetAlpha(1)
        elseif UI.Public(near) and UI.Public(checked) then body:SetAlpha(checked and not near and .45 or 1)
        elseif body.SetAlphaFromBoolean then pcall(body.SetAlphaFromBoolean, body, near, 1, .45) end
    end
    local threat = public(UnitThreatSituation, unit)
    frame.threat:SetShown(type(threat) == "number" and threat >= 2)
    frame.mark:SetShown(public(UnitIsUnit, unit, "target") and true or false)
end

function UI.LookCell(frame, kind)
    local face, size = CELL[kind], UI.LookCells[kind]
    frame.cell = kind
    frame:SetSize(size.width, size.height)
    -- Range fades the content, never the secure button itself.
    local body = CreateFrame("Frame", nil, frame)
    body:SetAllPoints(frame)
    frame.body = body
    local lines = CreateFrame("Frame", nil, body)
    lines:SetAllPoints(body)
    frame.lines = lines
    frame.health = finish(line(lines, face.x, -face.life, face.width, face.lifeHeight))
    frame.tints = {}
    for i = 1, 2 do
        local tint = line(lines, face.x, -face.life, face.width, face.lifeHeight)
        tint:SetFrameLevel(frame.health:GetFrameLevel() + 1)
        tint:SetStatusBarColor(unpack(bands[i].color))
        tint:SetAlpha(0)
        tint.curve = bands[i].curve
        frame.tints[i] = tint
    end
    -- Incoming heals continue the line and end with it.
    local clip = CreateFrame("Frame", nil, lines)
    clip:SetAllPoints(frame.health)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(frame.health:GetFrameLevel() + 2)
    local heal = CreateFrame("StatusBar", nil, clip)
    heal:SetSize(face.width, face.lifeHeight)
    heal:SetPoint("TOPLEFT", frame.health:GetStatusBarTexture(), "TOPRIGHT")
    heal:SetStatusBarTexture(Style.WHITE)
    heal:SetStatusBarColor(unpack(look.heal))
    value(heal, 1, 0)
    frame.heal = heal
    -- Threat: a second line right below the first, so that it also reads without its colour.
    local threat = lines:CreateTexture(nil, "OVERLAY")
    threat:SetPoint("TOPLEFT", frame.health, "BOTTOMLEFT", 0, -1.5)
    threat:SetSize(face.width, 1.5)
    threat:SetColorTexture(unpack(look.urgent))
    threat:Hide()
    frame.threat = threat
    frame.identity = {identity(body, face, face.width), identity(body, face, face.width - 27)}
    frame.identity[2]:SetAlpha(0)
    frame.name = frame.identity[1].name
    local numbers = CreateFrame("Frame", nil, body)
    numbers:SetAllPoints(body)
    numbers:SetFrameLevel(body:GetFrameLevel() + 4)
    frame.numbers = numbers
    for _, band in ipairs(bands) do
        if band.curve or band.key == "percent" then
            local text = Label(numbers, band.key == "percentLow" and face.low or face.number, band.color)
            text:SetPoint("RIGHT", numbers, "TOPLEFT", face.x + face.width, -face.text)
            frame[band.key] = text
        end
    end
    frame.state = Label(body, 12, look.down)
    frame.state:SetPoint("LEFT", body, "TOPLEFT", face.x, -face.state)
    frame.mark = look.Shape(numbers, "Diamond", 6, look.gold)
    frame.mark:SetPoint("CENTER", body, "TOP", 0, -face.mark)
    frame.mark:Hide()
    frame.LookUpdate = updateCell
end

-- Private debuffs hang below the line, in the free part of the button.
function UI.LookAuras(frame, unit)
    local face = CELL[frame.cell]
    local strip = CreateFrame("Frame", nil, frame)
    strip.unit = unit
    strip:SetSize(84, frame.cell == "raid" and 12 or 19)
    strip:SetPoint("TOP", frame, "TOP", 0, -face.aura)
    UI.CreateGroupDebuffs(strip)
    frame.auraStrip = strip
end

-- The preview draws the same cells with fixed values.
local samples = {
    {"Kael", 92, "WARRIOR", "TANK"}, {"Mira", 100, "MAGE"}, {"Aren", 54, "ROGUE"}, {"Taro", 98, "PALADIN", "HEALER"}, {"Liora", 32, "HUNTER"},
    {"Nora", 77, "HUNTER"}, {"Finn", 100, "PALADIN"}, {"Jule", 66, "WARRIOR"}, {"Edda", 85, "MAGE"}, {"Varo", 100, "ROGUE"},
    {"Rike", 45, "PRIEST"}, {"Tom", 90, "HUNTER"}, {"Isa", 100, "PALADIN", "HEALER"}, {"Bero", "dead", "PALADIN"}, {"Lune", 100, "MAGE"},
    {"Ole", 95, "ROGUE"}, {"Hedi", 28, "PRIEST"}, {"Falk", 100, "HUNTER", "TANK"}, {"Ylva", "offline", "WARRIOR"}, {"Gero", 60, "WARRIOR"},
}
function UI.LookSample(cell, index)
    local name, health, class, role = unpack(samples[(index - 1) % #samples + 1], 1, 4)
    local down = health == "dead" and (DEAD or "Dead") or health == "offline" and (PLAYER_OFFLINE or "Offline") or nil
    writeDown(cell, down)
    writeIdentity(cell, name, role, look.Class[class])
    if down then return end
    local band = health <= 35 and "percentLow" or health < 60 and "percentWarn" or health <= 85 and "percent" or ""
    value(cell.health, 100, health)
    for i, tint in ipairs(cell.tints) do
        value(tint, 100, health)
        tint:SetAlpha(bands[i].key == band and 1 or 0)
    end
    for _, entry in ipairs(bands) do
        if cell[entry.key] then
            cell[entry.key]:SetFormattedText("%.0f", health)
            cell[entry.key]:SetAlpha(entry.key == band and 1 or 0)
        end
    end
    cell.identity[1]:SetAlpha(band == "" and 1 or 0)
    cell.identity[2]:SetAlpha(band == "" and 0 or 1)
    cell.mark:SetShown(name == "Taro")
end

-- Five in a row like the group, four rows to a block. A second block takes the players 21 to 40.
function UI.LookRaidCell(index)
    local size, block = UI.LookCells.raid, math.floor((index - 1) / 20)
    return ((index - 1) % 5) * size.step + block * size.block, -math.floor(((index - 1) % 20) / 5) * size.row
end
function UI.LookRaidLayout(count)
    local h, w = UIParent:GetHeight(), UIParent:GetWidth()
    local size = UI.LookCells.raid
    local two = not UI.Public(count) or type(count) ~= "number" or count > 20
    local width, height = two and size.block + ROW or ROW, 3 * size.row + size.height
    -- The upper edge lies right below the player's cast bar, the lower one stays above the clock.
    local top = math.min(h * 244 / 1200, h * .278 - 70)
    local scale = math.min(math.max(.85, math.min(1.35, h / 1080)), (w - 2 * math.min(430, w * .2)) / width, (top - 40) / height)
    return scale, width * scale, height * scale, (w - width * scale) / 2, top - h
end

-- The ground of the raid follows the rows in use. Nothing secure hangs on it, so it may change in combat.
function UI.LookField(anchor, preview)
    local host = CreateFrame("Frame", nil, preview or UIParent)
    host:SetFrameStrata("BACKGROUND")
    host:SetAllPoints(anchor)
    host.blocks = {}
    for i = 1, 2 do
        local t = look.Ground(host, "Field", look.raidField, 0, 0)
        t:ClearAllPoints()
        host.blocks[i] = t
    end
    function host:Refresh(count, scale)
        local size = UI.LookCells.raid
        if not UI.Public(count) or type(count) ~= "number" then count = 40 end
        for i, t in ipairs(self.blocks) do
            local members = math.min(20, count - (i - 1) * 20)
            t:SetShown(members > 0)
            if members > 0 then
                local left = (i - 1) * size.block * scale
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", self, "TOPLEFT", left - 29 * scale, 23 * scale)
                t:SetSize((ROW + 58) * scale, (math.ceil(members / 5) * size.row + 42) * scale)
            end
        end
    end
    return host
end
end)
