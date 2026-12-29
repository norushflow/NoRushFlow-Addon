-- Zentrale #42: the Forever look, measured with the real modules against the approved draft (Forever-42-Astra-Spielansicht).
-- The draft is 2048 pixels wide, the screen here 2867 units: every measure of the draft times 1.4. Not seen in the game.
local build = dofile("tests/forever_layout.lua")
local look = build({unit = {health = {player = 74, target = 98, targettarget = 92}}})
local UI, unit, rect, secret = look.UI, look.unit, look.rect, look.secret
local Look = look.project.ForeverLook
local function close(a, b, what, by) assert(math.abs(a - b) <= (by or 2), what .. ": " .. a .. " statt " .. b) end
local function at(f, x0, y0, x1, y1, what)
    local a, b, c, d = rect(f)
    close(a, x0, what .. " links") close(b, y0, what .. " oben") close(c, x1, what .. " rechts") close(d, y1, what .. " unten")
end
local function draft(f, x, y, w, h, what) at(f, x * 1.4, y * 1.4, (x + w) * 1.4, (y + h) * 1.4, what) end
local function apart(a, b, what)
    local l, t, r, u = rect(a)
    local L, T, R, U = rect(b)
    assert(r <= L + .01 or R <= l + .01 or u <= T + .01 or U <= t + .01, what)
end

-- Places and measures of the draft, in its own pixels.
draft(UI.player.health, 682, 563, 227, 5, "Leben")
draft(UI.player.power, 682, 570.5, 227, 1.7, "Ressource")
draft(UI.target.health, 1139, 563, 227, 5, "Leben Ziel")
assert(not UI.target.power and not UI.target.powerText and UI.focus.powerText and UI.bosses[1].powerText and UI.player.powerText, "nur das Ziel ohne Ressource")
draft(UI.targettarget, 1260, 505, 106, 19.5, "Ziel des Ziels")
draft(UI.targettarget.health, 1260, 522, 106, 2.5, "Leben Ziel des Ziels")
draft(UI.playerCast.icon, 930, 649, 21, 21, "Zaubersymbol")
draft(UI.playerCast.fill, 958, 667, 160, 2, "Zauberlinie")
draft(UI.targetCast.icon, 1139, 505, 17.5, 17.5, "Zaubersymbol Ziel")
draft(UI.targetCast.fill, 1161, 520.4, 85, 1.5, "Zauberlinie Ziel")
at(UI.player, 954, 753, 1272, 801, "Spieler")
at(UI.target, 1595, 753, 1913, 801, "Ziel")
at(UI.pet, 954, 707, 1102, 735, "Begleiter")
local cells, raid = {}, {}
for _, f in ipairs(look.all) do
    if f.cell == "party" then cells[#cells + 1] = f elseif f.cell == "raid" then raid[#raid + 1] = f end
end
assert(#cells == 5 and #raid == 40)
draft(cells[1].health, 851, 726, 59.6, 4, "Gruppe 1")
draft(cells[5].health, 1137.5, 726, 59.6, 4, "Gruppe 5")

-- Nothing overlaps: frames, casts, aura rows, class resource, group and the three action rows.
local auras = {}
for _, f in ipairs(UI.target.kids) do if f.scripts.OnEvent and f.height == 17 then auras[#auras + 1] = f end end
assert(#auras == 2)
local boxes = {player = UI.player, target = UI.target, tot = UI.targettarget, pet = UI.pet, cast = UI.playerCast, targetCast = UI.targetCast,
    buffs = auras[1], debuffs = auras[2], holy = UI.holyPower, focus = UI.focus, focusCast = UI.focusCast, boss1 = UI.bosses[1],
    boss1cast = UI.bosses[1].cast, boss2 = UI.bosses[2], party1 = cells[1], party2 = cells[2], party5 = cells[5]}
for a, first in pairs(boxes) do for b, second in pairs(boxes) do if a < b then apart(first, second, a .. " über " .. b) end end end
local rows = {points = {{"TOPLEFT", look.screen, "TOPLEFT", 1285.5, -772}}, width = 296, height = 130}
for key, box in pairs(boxes) do apart(rows, box, "Leisten über " .. key) end

-- One row of text: name, level, resource, percentage. Long names and large numbers never run into each other.
local function face(text, size) assert(text.font:find("OpenSans-Semibold", 1, true) and text.size == size and text.flags == "" and text.wrap == false, size) end
face(UI.player.name, 22) face(UI.player.percent, 22) face(UI.player.level, 16) face(UI.playerCast.label, 18) face(cells[1].name, 15)
local function fire(f, event) f.scripts.OnEvent(f, event) end
for _, name in ipairs({"Elin", "Wolkenbrechersturm"}) do for _, power in ipairs({185, 15800}) do
    look.env.UnitName = function() return name end
    look.env.UnitPower, look.env.UnitPowerMax = function() return power end, function() return power end
    look.env.UnitHealthPercent = function(_, _, curve) return curve == "percent" and 100 or 1 end
    look.env.MANA = "Mana"
    for _, f in ipairs({UI.player, UI.target, UI.focus, UI.bosses[1]}) do
        fire(f, "UNIT_FACTION")
        local _, _, a = rect(f.name)
        local b, _, c = rect(f.level)
        local g = rect(f.percent)
        if f == UI.target then
            assert(a <= b and c < g, name .. " Ziel: " .. table.concat({a, b, c, g}, " "))
        else
            local d, _, e = rect(f.powerText)
            assert(a <= b and c < d and e < g, name .. " " .. power .. " " .. f.unit .. ": " .. table.concat({a, b, c, d, e, g}, " "))
        end
    end
    local _, _, a = rect(UI.targettarget.name)
    assert(a < rect(UI.targettarget.percent))
    for _, cell in ipairs({cells[1], raid[1]}) do
        fire(cell, "UNIT_FACTION")
        local _, _, right = rect(cell)
        for i, copy in ipairs(cell.identity) do
            local _, _, edge = rect(copy.signs.HEALER)
            assert(copy.signs.HEALER.shown and not copy.signs.TANK.shown and edge <= right - (i == 2 and 4 + 24 or 4) + .01, "Zeichen " .. edge .. " " .. right)
        end
    end
end end
fire(UI.player, "UNIT_FACTION")
assert(UI.player.powerText.text == "%d / %d")
-- The target (zentrale #53): the name takes the room of the resource, and nothing of the resource is asked for any more.
do
    local asked, target, before = {}, UI.target, {}
    for _, key in ipairs({"UnitPower", "UnitPowerMax", "UnitPowerType"}) do
        before[key] = look.env[key]
        look.env[key] = function(u) asked[u] = true return before[key](u) end
    end
    local function row(name, level)
        look.env.UnitName, look.env.UnitLevel = function() return name end, function() return level end
        fire(target, "PLAYER_TARGET_CHANGED")
        local l, _, r = rect(target.name)
        local _, _, last = rect(target.level)
        assert(last + 4 <= rect(target.percent), name .. " " .. level)
        return r - l
    end
    assert(target.limit == 209 and UI.player.limit == 98 and UI.focus.limit == 71)
    for _, level in ipairs({6, 60, -1}) do
        assert(row("Elin", level) < 60, "a short name keeps its own width")
        assert(row(("Greater Duskbat "):rep(4), level) == 209, "a long name ends at the limit")
        row("Greater Duskbat", level)
    end
    look.env.UnitLevel = function() return secret end
    fire(target, "UNIT_LEVEL") assert(target.level.text == "")
    for _, event in ipairs({"UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_HEALTH"}) do fire(target, event) end
    assert(not asked.target and target.percent.args[1] == 100 and target.attributes.type1 == "target" and target.attributes.type2 == "togglemenu")
    fire(UI.player, "UNIT_POWER_UPDATE") assert(asked.player)
end
look = build({unit = {health = {player = 74, target = 98}}})
UI, unit, rect, secret, Look = look.UI, look.unit, look.rect, look.secret, look.project.ForeverLook
cells, raid = {}, {}
for _, f in ipairs(look.all) do
    if f.cell == "party" then cells[#cells + 1] = f elseif f.cell == "raid" then raid[#raid + 1] = f end
end

-- Colours: every class, relation and cast is told apart, and the fill stands out from the dark rest of its line.
local function linear(v) return v <= .04045 and v / 12.92 or ((v + .055) / 1.055) ^ 2.4 end
local function luminance(c) return .2126 * linear(c[1]) + .7152 * linear(c[2]) + .0722 * linear(c[3]) end
local function lab(c)
    local R, G, B = linear(c[1]), linear(c[2]), linear(c[3])
    local function f(t) return t > .008856 and t ^ (1 / 3) or 7.787 * t + 16 / 116 end
    local x, y, z = f((.4124 * R + .3576 * G + .1805 * B) / .9505), f(.2126 * R + .7152 * G + .0722 * B), f((.0193 * R + .1192 * G + .9505 * B) / 1.089)
    return {116 * y - 16, 500 * (x - y), 200 * (y - z)}
end
local function distance(a, b) a, b = lab(a), lab(b) return ((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) ^ .5 end
local function contrast(a, b) a, b = luminance(a), luminance(b) return (math.max(a, b) + .05) / (math.min(a, b) + .05) end
local bars, classes = {}, 0
for token, c in pairs(Look.Class) do bars[token] = {c.r, c.g, c.b} classes = classes + 1 end
assert(classes == 9)
for _, key in ipairs({"hostile", "neutral", "friendly", "other"}) do bars[key] = Look[key] end
for a, first in pairs(bars) do
    assert(contrast(first, Look.track) >= 4.5, a .. " Kontrast " .. contrast(first, Look.track))
    for b, second in pairs(bars) do if a < b then assert(distance(first, second) >= 10, a .. " wie " .. b .. " " .. distance(first, second)) end end
end
for _, key in ipairs({"cast", "channel", "empower", "locked"}) do
    assert(contrast(Look[key], Look.track) >= 4.5, key)
    assert(key == "locked" or distance(Look[key], Look.locked) >= 30, key .. " wie nicht unterbrechbar")
end
for _, key in ipairs({"ink", "linen", "readout", "warn", "urgent", "down", "dim"}) do assert(contrast(Look[key], Look.shade) >= 7, key) end
local function painted(bar, c) for i = 1, 3 do if math.abs(bar.barColor[i] - (c[i] or c[({"r", "g", "b"})[i]])) > 1e-6 then return false end end return true end
assert(painted(UI.player.health, Look.Class.PALADIN) and painted(UI.target.health, Look.hostile) and painted(UI.player.power, Look.mana))
unit.reaction.target = 4 fire(UI.target, "UNIT_FACTION") assert(painted(UI.target.health, Look.neutral))
unit.attack.target = false fire(UI.target, "UNIT_FACTION") assert(painted(UI.target.health, Look.friendly))
unit.attack.target, unit.reaction.target = true, secret fire(UI.target, "UNIT_FACTION") assert(painted(UI.target.health, Look.hostile))

-- The number of the units: always one of three colours, its sign with it.
for _, case in ipairs({{100, "percent"}, {60, "percent"}, {59, "percentWarn"}, {36, "percentWarn"}, {35, "percentLow"}, {0, "percentLow"}}) do
    unit.health.player = case[1]
    fire(UI.player, "UNIT_HEALTH")
    for _, key in ipairs({"percent", "percentWarn", "percentLow"}) do
        local alpha = key == case[2] and 1 or 0
        assert(UI.player[key].alpha == alpha and UI.player[key].sign.alpha == alpha, case[1] .. " " .. key)
    end
end

-- Casts, also with a restricted answer about the interrupt.
assert(not UI.targetCast.shown)
unit.casting.target, unit.casting.player = true, true
UI.targetCast.Refresh() UI.playerCast.Refresh()
assert(UI.targetCast.shown and UI.targetCast.icon.texture == 135920 and UI.targetCast.label.text == "Heiliges Licht")
assert(painted(UI.targetCast.fill, Look.cast) and UI.targetCast.events.UNIT_SPELLCAST_NOT_INTERRUPTIBLE)
local _, _, labelEnd = rect(UI.playerCast.label)
assert(labelEnd < rect(UI.playerCast.timeText))
unit.locked = true UI.targetCast.Refresh() UI.playerCast.Refresh()
assert(painted(UI.targetCast.fill, Look.locked) and painted(UI.playerCast.fill, Look.cast))
unit.locked = secret UI.targetCast.Refresh()
assert(painted(UI.targetCast.fill, Look.cast) and UI.targetCast.fill.bar.fromBoolean[1] == secret)
unit.casting.target = nil UI.targetCast.Refresh()
assert(not UI.targetCast.shown)

-- Group and raid cells share one drawing. What each says besides the line:
for _, cell in ipairs({cells[1], raid[1]}) do
    local u = cell.unit
    assert(cell.attributes.type1 == "target" and cell.attributes.type2 == "togglemenu" and cell.auraStrip.unit == u and cell.auraStrip.debuffs)
    -- number, short name and tint: 100 and 86 only the line, up to 85 the number, below 60 and up to 35 in the warning colours
    for _, case in ipairs({{100}, {86}, {85, "percent"}, {60, "percent"}, {59, "percentWarn", 2}, {35, "percentLow", 1}}) do
        unit.health[u] = case[1]
        fire(cell, "UNIT_HEALTH")
        for _, key in ipairs({"percent", "percentWarn", "percentLow"}) do assert(cell[key].alpha == (key == case[2] and 1 or 0), case[1] .. key) end
        for i = 1, 2 do assert(cell.tints[i].alpha == (i == case[3] and 1 or 0) and cell.tints[i].value == case[1]) end
        assert(cell.identity[1].alpha == (case[2] and 0 or 1) and cell.identity[2].alpha == (case[2] and 1 or 0))
    end
    unit.health[u] = secret
    fire(cell, "UNIT_HEALTH")
    assert(cell.health.value == secret and cell.percentLow.alpha == secret and cell.tints[1].alpha == secret and cell.identity[2].alpha == secret)
    unit.health[u] = 70
    unit.dead = true fire(cell, "UNIT_HEALTH")
    assert(cell.state.text == "Tot" and cell.lines.alpha == 0 and cell.numbers.alpha == 0 and cell.identity[1].alpha == 1)
    unit.dead, unit.connected = false, false fire(cell, "UNIT_CONNECTION")
    assert(cell.state.text == "Offline" and cell.lines.alpha == 0)
    unit.connected = true fire(cell, "UNIT_HEALTH")
    assert(cell.state.text == "" and cell.lines.alpha == 1 and cell.numbers.alpha == 1 and painted(cell.health, Look.Class.PALADIN))
    unit.near = false fire(cell, "UNIT_IN_RANGE_UPDATE") assert(cell.body.alpha == .45 and cell.alpha == 1)
    unit.checked = false fire(cell, "UNIT_IN_RANGE_UPDATE") assert(cell.body.alpha == 1)
    unit.near, unit.checked = secret, secret fire(cell, "UNIT_IN_RANGE_UPDATE")
    assert(cell.body.fromBoolean[1] == secret and cell.body.fromBoolean[2] == 1 and cell.body.fromBoolean[3] == .45)
    unit.near, unit.checked = true, true
    assert(not cell.threat.shown and not cell.mark.shown)
    unit.threat = 3 fire(cell, "UNIT_THREAT_SITUATION_UPDATE") assert(cell.threat.shown)
    unit.threat = secret fire(cell, "UNIT_THREAT_SITUATION_UPDATE") assert(not cell.threat.shown)
    unit.threat = 0
    assert(cell.events.PLAYER_TARGET_CHANGED)
    unit.same[u] = true fire(cell, "PLAYER_TARGET_CHANGED") assert(cell.mark.shown)
    unit.same[u] = secret fire(cell, "PLAYER_TARGET_CHANGED") assert(not cell.mark.shown)
    unit.same[u] = nil
    for _, amount in ipairs({25, secret}) do
        unit.incoming = amount fire(cell, "UNIT_HEAL_PREDICTION")
        assert(cell.heal.value == amount and cell.heal.max == 100 and cell.heal.parent.clips and cell.heal.points[1][2] == cell.health.bar)
    end
    unit.incoming = nil fire(cell, "UNIT_HEAL_PREDICTION") assert(cell.heal.value == 0)
end
assert(cells[5].unit == "player" and cells[5].body.alpha == 1, "the own cell is never out of range")

-- The raid: rows of five right below the cast, a second block from 21 on, inside every common screen.
for _, screen in ipairs({{2867, 1200}, {2133, 1200}, {1920, 1080}, {1600, 1200}, {1365, 768}}) do
    look.screen.GetWidth, look.screen.GetHeight = function() return screen[1] end, function() return screen[2] end
    for _, count in ipairs({1, 10, 20, 21, 40}) do
        local scale, width, height, x, y = UI.RaidLayout(count)
        assert(scale >= .6 and x >= 0 and x + width <= screen[1] and -y + height <= screen[2] - 39.9, table.concat({screen[1], count, scale, x, y}, " "))
        close(x + width / 2, screen[1] / 2, "Raid Mitte", .01)
        for i = 1, count do
            local cx, cy = UI.RaidCell(i)
            assert((cx + 84) * scale <= width + .01 and (34 - cy) * scale <= height + .01, "Platz " .. i)
        end
    end
end
look.screen.GetWidth, look.screen.GetHeight = nil, nil
unit.members = 20
UI.PositionRaid(true)
draft(raid[1].health, 851, 700, 59.6, 3.6, "Raid 1")
draft(raid[20].health, 1137.5, 782.8, 59.6, 3.6, "Raid 20")
apart(UI.playerCast, raid[1], "Raid über Zauberleiste")
for i = 1, 40 do for j = i + 1, 40 do apart(raid[i], raid[j], i .. " über " .. j) end end
-- In combat the ground follows new members, the secure buttons stay.
look.combat(true)
unit.members = 25
fire(UI.raidField, "GROUP_ROSTER_UPDATE")
assert(UI.raidField.blocks[1].shown and UI.raidField.blocks[2].shown)
unit.members = 5
fire(UI.raidField, "GROUP_ROSTER_UPDATE")
assert(not UI.raidField.blocks[2].shown and UI.raidField.blocks[1].height < 100)
look.combat(false)

-- The previews show the same cells with the values of the draft.
UI.RaidTest("5")
local shown = UI.partyPreview.cells
assert(shown[5].percentLow.args[1] == 32 and shown[5].percentLow.alpha == 1 and shown[5].tints[1].alpha == 1 and shown[2].percent.alpha == 0)
assert(shown[1].identity[1].signs.TANK.shown and shown[4].mark.shown and not shown[1].mark.shown)
UI.RaidTest("20")
shown = UI.raidPreview.cells
assert(not UI.partyPreview.shown and shown[14].state.text == "Tot" and shown[19].state.text == "Offline" and shown[20].shown and not shown[21].shown)
assert(rect(shown[7]) == rect(raid[7]))
UI.RaidTest("off")

-- Minimap: only the fine dark edge of the map, no frame around it. Slots: a filled one has a fine edge, an empty one only its foot.
local function painter(root, c)
    local found = {}
    for _, f in ipairs(look.all) do
        if f.kind == "Texture" and f.color and f.parent == root then
            local ok = true
            for i = 1, 3 do ok = ok and math.abs(f.color[i] - c[i]) < 1e-6 end
            if ok then found[#found + 1] = f end
        end
    end
    return found
end
local rims = 0
for _, f in ipairs(look.all) do if f.kind == "Frame" and f.parent == look.env.Minimap then
    for _, line in ipairs(f.kids) do if line.kind == "Texture" and line.color then rims = rims + 1 end end
end end
assert(rims == 0 and #painter(look.env.Minimap, UI.Style.Color.mapEdge) == 4)
for i, alphas in ipairs({{1, 1, 1, 1}, {0, .14 / .24, 0, 0}}) do
    local edges = painter(look.env["ActionButton" .. i], Look.edge)
    assert(#edges == 4)
    for n, alpha in ipairs(alphas) do close(edges[n].alpha, alpha, "slot " .. i .. " " .. n, .001) end
end

-- In combat nothing secure moves; events and casts still draw.
look.combat(true)
UI.ApplyLayout()
for _, f in ipairs({UI.player, UI.target, cells[1], raid[1]}) do fire(f, "UNIT_HEALTH") fire(f, "UNIT_FACTION") end
UI.targetCast.Refresh()
look.combat(false)
-- A moved action block takes the raid along, a place of its own wins.
look.config.account.ui.positions.combatOrigin = {x = 1400, y = 500}
UI.PositionRaid(true)
assert(UI.raidAnchor.points[1][2] == UI.playerCastAnchor)
look.config.account.ui.positions.raid = {x = 300, y = 500}
UI.PositionRaid(true)
assert(UI.raidAnchor.points[1][1] == "CENTER" and UI.raidAnchor.points[1][4] == 300)
-- "bisher": the measures, faces and colours of before, no trace of the look.
local old = build({design = "classic"})
UI, rect = old.UI, old.rect
assert(not UI.Style.look and not old.project.ForeverLook)
at(UI.player, 966, 772, 1266, 818, "bisher Spieler")
at(UI.target, 1601, 772, 1901, 818, "bisher Ziel")
at(UI.playerCast, 1286, 905, 1582, 932, "bisher Zauberleiste")
at(UI.targetCast, 1621, 744, 1881, 767, "bisher Zauberleiste Ziel")
at(UI.targettarget, 1753, 712, 1901, 740, "bisher Ziel des Ziels")
assert(UI.player.health.height == 12 and UI.player.power.height == 4 and not UI.playerCast.icon and not UI.player.state)
for _, f in ipairs(old.all) do
    assert(not (f.font and f.font:find("OpenSans", 1, true)) and not f.gradient and not f.clips and not f.LookUpdate
        and not (type(f.texture) == "string" and f.texture:find("Look", 1, true)), "bisher zeigt etwas vom neuen Look")
    if f.partyCell then assert(f.health.height == 8 and f.width == 84) end
end

-- Without the font file, and in Korean and Chinese, the names take the normal face of that client.
assert(build({missing = "OpenSans"}).UI.player.name.font:find("FiraSansCondensed", 1, true))
for _, locale in ipairs({"koKR", "zhCN", "zhTW"}) do
    local ui = build({locale = locale}).UI
    assert(not ui.player.name.font:find("OpenSans", 1, true) and not ui.player.percent.font:find("Fira", 1, true), locale)
end
assert(build({locale = "ruRU"}).UI.player.name.font:find("OpenSans", 1, true))
print("test_forever_look: ok")
